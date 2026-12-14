extends "res://tests/_support/pista_d113.gd"
## Bug do usuario (D-113 item 6): "as 3 primeiras fases nao tem quase nenhum desafio... quando
## chega na terceira fase, a area que o personagem pode andar e muito reduzida... estou ficando
## travado no comeco da tela e nao consigo andar".
## Reproduz com a partida de verdade (configuracao do menu, estrada e levas ligadas) e um robo que
## anda para a frente e desvia. Medido no main com "Registra D-113" (contrato
## tests/CONTRATO_pista_d113.md, secao "Medida do bug"): andando para a frente ela chega ao limite
## da frente (s = -29,6, a linha onde os elementos nascem) em ~5 s e fica presa ali: 35% das
## ordens de andar nas levas 2-3 nao movem nada; a area andavel na tela cai de 0,43 para 0,00
## (alem do limite e nevoa e `is_walkable` e falso fora do quadrado de 36 m); levas 1-2 so tem
## pisos molhados (0 barreiras/buracos).

const ELOS: PackedStringArray = ["bronze", "ouro", "desafiante"]
const SEED: int = 7
## Tempo maximo para atravessar os 3 primeiros trechos (o robo anda a ~5 m/s; a pista ate o fim
## do trecho 3 tem ~150 m com a proposta).
const MAX_SECONDS: float = 75.0
## No maximo 1% das ordens de andar (sem obstaculo parado encostado) sem movimento.
const PINNED_MAX: float = 0.01
## Area andavel na tela no trecho 3: media e minimo.
const AREA_AVG_MIN: float = 0.30
const AREA_MIN: float = 0.15
const AREA_EVERY: int = 10


## Roda a partida com o robo andador ate o fim do trecho 3 (ou MAX_SECONDS) e devolve as medidas.
func walk_run(elo: String) -> Dictionary:
	Log.clear_buffer()
	var m: Node = await game_mode(elo, SEED, {"augments": "off"})
	if m == null:
		return {}
	var p: Player = player(m)
	var st: Dictionary = {"s0": along_of(m, flat(p.global_position))}
	var goal: float = expected_range(3).y
	if has_track(m):
		goal = section_range(m, 3).y
	var best: float = 0.0
	var area: Array[float] = []
	var lanes_bad: Array[String] = []
	var unwalkable: Array[String] = []
	var w3_frames: int = 0
	var wave_of_frame: Dictionary = {}
	var prev: Vector2 = flat(p.global_position)
	for f: int in frames_of(MAX_SECONDS):
		if str(m.call(&"get_state")) != "running":
			break
		walk_tick(m, elo, st, f)
		await tick_frames(1)
		walk_measure(m, st, prev)
		var me: Vector2 = flat(p.global_position)
		prev = me
		var prog: float = prog_of(m, me, float(st["s0"]))
		best = maxf(best, prog)
		var w: int = int(m.call(&"get_wave"))
		var br: bool = bool(m.call(&"is_breather"))
		wave_of_frame[Engine.get_physics_frames()] = w if not br else -w
		if w == 3 and not br:
			w3_frames += 1
			if w3_frames % AREA_EVERY == 1:
				area.append(walkable_screen_fraction(m))
			var near_wall: bool = float(wall_ahead(m, prog - 1.5, 3.0, float(st["s0"]))[0]) < INF
			var free: int = free_lanes_between(m, prog - 0.5, prog + 0.5, float(st["s0"]))
			if not near_wall and free < D113_MIN_FREE and lanes_bad.size() < 6:
				lanes_bad.append("q%d prog %.1f: %d faixas livres" % [Engine.get_physics_frames(), prog, free])
			if not p.is_airborne() and not p.is_falling() and not walkable(m, me.x, me.y) and unwalkable.size() < 6:
				var on_blocker: bool = false
				for b: Dictionary in live_blockers(m):
					if rect_dist(me, b["rect"] as Rect2) <= 0.0:
						on_blocker = true
				if not on_blocker:
					unwalkable.append("q%d s=%.1f" % [Engine.get_physics_frames(), along_of(m, me)])
		if best >= goal:
			break
	var out: Dictionary = {
		"m": m, "goal": goal, "best": best, "cmd": int(st.get("cmd", 0)), "pinned": int(st.get("pinned", 0)),
		"pinned_at": st.get("pinned_at", []), "area": area, "lanes_bad": lanes_bad, "unwalkable": unwalkable,
		"w3_frames": w3_frames, "wave_of_frame": wave_of_frame, "s0": float(st["s0"]),
	}
	return out


func finish(r: Dictionary) -> void:
	var m: Node = r.get("m", null) as Node
	if m != null and is_instance_valid(m):
		drop(m)


func test_d113_bug_andar_para_frente_nunca_trava() -> void:
	for elo: String in ELOS:
		var r: Dictionary = await walk_run(elo)
		if r.is_empty():
			return
		var cmd: int = int(r["cmd"])
		var pinned: int = int(r["pinned"])
		assert_gt(cmd, 0, "%s: o robo deu ordens de andar" % elo)
		assert_true(float(pinned) <= PINNED_MAX * float(maxi(cmd, 1)),
			"D-113 (bug 'travada no comeco da tela'): %s: %d de %d quadros com ordem de andar adiante sem obstaculo parado nao moveram (max %.0f%%); primeiros: %s"
			% [elo, pinned, cmd, PINNED_MAX * 100.0, r["pinned_at"]])
		assert_true(float(r["best"]) >= float(r["goal"]) - 0.01,
			"D-113 (2): %s: o robo anda do inicio ao fim do trecho 3 (progresso %.1f m de %.1f m em %.0f s)"
			% [elo, float(r["best"]), float(r["goal"]), MAX_SECONDS])
		finish(r)


func test_d113_bug_area_reduzida_na_leva_3() -> void:
	for elo: String in ELOS:
		var r: Dictionary = await walk_run(elo)
		if r.is_empty():
			return
		assert_gt(int(r["w3_frames"]), 0, "%s: a partida chegou a leva/trecho 3" % elo)
		var area: Array[float] = r["area"]
		if not area.is_empty():
			var sum: float = 0.0
			var lo: float = INF
			for a: float in area:
				sum += a
				lo = minf(lo, a)
			var avg: float = sum / float(area.size())
			assert_true(avg >= AREA_AVG_MIN,
				"D-113 (bug 'area muito reduzida na 3a fase'): %s: chao andavel na tela no trecho 3 em media %.2f (min %.2f)" % [elo, avg, AREA_AVG_MIN])
			assert_true(lo >= AREA_MIN,
				"D-113: %s: chao andavel na tela no trecho 3 nunca abaixo de %.2f (pior %.2f)" % [elo, AREA_MIN, lo])
		var bad: Array = r["lanes_bad"]
		assert_true(bad.is_empty(), "D-113 (5): %s: no trecho 3 sempre >= %d faixas livres na altura dela fora das paredes de habilidade: %s" % [elo, D113_MIN_FREE, bad])
		var unw: Array = r["unwalkable"]
		assert_true(unw.is_empty(), "D-113: %s: o chao onde ela esta (fora de bloqueio) e andavel em toda a pista (is_walkable): %s" % [elo, unw])
		finish(r)


func test_d113_bug_tres_primeiras_fases_tem_desafio() -> void:
	## D-113 (4): trecho 1 ja tem barreiras e buracos, trecho 2 traz o primeiro projetil e o 3
	## mistura terreno e projetil; minimos por trecho nos dados (min_barriers/min_holes/min_hazards).
	for elo: String in ELOS:
		var r: Dictionary = await walk_run(elo)
		if r.is_empty():
			return
		var m: Node = r["m"] as Node
		var barriers: Array[int] = [0, 0, 0, 0]
		var holes: Array[int] = [0, 0, 0, 0]
		var hazards: Array[int] = [0, 0, 0, 0]
		if has_track(m):
			for e: Dictionary in track(m):
				var n: int = int(e.get("section", 0))
				if n >= 1 and n <= 3:
					if str(e.get("type", "")) == "barreira":
						barriers[n] += 1
					elif str(e.get("type", "")) == "buraco":
						holes[n] += 1
		else:
			for e: Dictionary in events("terrain_spawn"):
				var d: Dictionary = data_of(e)
				var n2: int = int(d.get("wave", 0))
				if n2 >= 1 and n2 <= 3:
					if str(d.get("type", "")) == "barreira":
						barriers[n2] += 1
					elif str(d.get("type", "")) == "buraco":
						holes[n2] += 1
		var wof: Dictionary = r["wave_of_frame"]
		for e: Dictionary in events("warn"):
			var w: int = int(wof.get(frame_of(e), 0))
			if w >= 1 and w <= 3:
				hazards[w] += 1
		for n: int in [1, 2, 3]:
			assert_true(barriers[n] >= int(pv_at("min_barriers", n)),
				"D-113 (4): %s trecho %d: %d barreiras (min %d)" % [elo, n, barriers[n], int(pv_at("min_barriers", n))])
			assert_true(holes[n] >= int(pv_at("min_holes", n)),
				"D-113 (4): %s trecho %d: %d buracos (min %d)" % [elo, n, holes[n], int(pv_at("min_holes", n))])
			assert_true(hazards[n] >= int(pv_at("min_hazards", n)),
				"D-113 (4): %s trecho %d: %d projeteis lancados enquanto ela estava nele (min %d)" % [elo, n, hazards[n], int(pv_at("min_hazards", n))])
		assert_gt(barriers[1], 0, "D-113 (4): %s: o trecho 1 ja tem barreira" % elo)
		assert_gt(holes[1], 0, "D-113 (4): %s: o trecho 1 ja tem buraco" % elo)
		assert_gt(hazards[2], 0, "D-113 (4): %s: o trecho 2 traz o primeiro projetil" % elo)
		assert_true(hazards[3] > 0 and barriers[3] + holes[3] > 0, "D-113 (4): %s: o trecho 3 mistura terreno e projetil" % elo)
		finish(r)
