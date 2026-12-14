extends "res://tests/_support/levas_d109.gd"
## D-110: apoio dos testes da progressao dos projeteis/perigos lancados do Reflexo com a estrada e
## as levas (tests/CONTRATO_projeteis_d110.md). Nao e teste: dados, plano esperado de cada leva a
## partir do log, regras dos lancamentos e o robo de escape.

const HAZ_FIELDS: PackedStringArray = ["hazard_order", "hazard_debut_every", "hazard_steps"]
const HAZ_STEP_KEYS: PackedStringArray = ["max_hazards_in_air", "min_launch_interval", "hazard_mix"]
## Campos novos do log reflexo/wave.
const HAZ_LOG_KEYS: PackedStringArray = ["hazard_level", "hazard_new", "hazard_types", "hazard_mix", "max_in_air", "min_interval"]
## Tipos de perigo (ReflexoSkill.TYPES): o resto do log hit/dodge/blocked e do terreno.
const HAZARD_TYPES: PackedStringArray = ["skillshot", "circle", "dash", "bolha", "leque", "orbe", "anel", "cone", "bumerangue"]
## Propostas (usadas so quando o dado falta; test_d110_dados_* cobra a falta).
const PROPOSAL_ORDER: PackedStringArray = ["skillshot", "circle", "dash", "orbe", "bolha", "leque", "anel", "cone", "bumerangue"]
const PROPOSAL_EVERY: int = 2
const PROPOSAL_HAZ_STEPS: Array = [
	{"max_hazards_in_air": 1, "min_launch_interval": 1.2, "hazard_mix": 1},
	{"max_hazards_in_air": 1, "min_launch_interval": 1.1, "hazard_mix": 1},
	{"max_hazards_in_air": 2, "min_launch_interval": 1.0, "hazard_mix": 2},
	{"max_hazards_in_air": 2, "min_launch_interval": 0.9, "hazard_mix": 2},
	{"max_hazards_in_air": 2, "min_launch_interval": 0.8, "hazard_mix": 3},
	{"max_hazards_in_air": 3, "min_launch_interval": 0.7, "hazard_mix": 3},
	{"max_hazards_in_air": 3, "min_launch_interval": 0.6, "hazard_mix": 4},
]
## Limites da D-110.
const IN_AIR_CEIL: int = 3
const INTERVAL_FIRST_MIN: float = 1.0
const INTERVAL_FIRST_MAX: float = 1.4
const INTERVAL_FLOOR: float = 0.6
## Robo de escape: folga alem do corpo, passo da busca atravessada, alvos ao longo da estrada,
## janela (s) em que um bloqueio vindo pela estrada ja conta.
const BOT_MARGIN: float = 0.3
const BOT_STEP: float = 0.5
const BOT_ALONG: PackedFloat32Array = [0.0, -1.5, 1.5]
const BOT_LOOKAHEAD: float = 0.8
## Rota livre: folga alem do corpo de um ponto livre fora das zonas dos perigos no ar.
const BLOCK_PAD: float = 0.1


# --- dados ----------------------------------------------------------------------------

func has_haz_data() -> bool:
	if not has_waves_data():
		return false
	var w: Resource = ResourceLoader.load(WAVES_DATA, "", ResourceLoader.CACHE_MODE_IGNORE)
	if w == null:
		return false
	for f: String in HAZ_FIELDS:
		if not (f in w):
			return false
	return true


func haz_order() -> PackedStringArray:
	if not has_haz_data():
		return PROPOSAL_ORDER
	return PackedStringArray(waves().get("hazard_order"))


func haz_every() -> int:
	if not has_haz_data():
		return PROPOSAL_EVERY
	return int(waves().get("hazard_debut_every"))


func haz_steps() -> Array:
	if not has_haz_data():
		return PROPOSAL_HAZ_STEPS
	var s: Array = waves().get("hazard_steps") as Array
	for v: Variant in s:
		var d: Dictionary = v as Dictionary
		if d == null:
			fail_test("contrato D-110: hazard_steps tem item que nao e Dictionary")
			return PROPOSAL_HAZ_STEPS
		for k: String in HAZ_STEP_KEYS:
			if not d.has(k):
				fail_test("contrato D-110: degrau de hazard_steps sem '%s' (%s)" % [k, d])
				return PROPOSAL_HAZ_STEPS
	return s


func haz_step(level: int) -> Dictionary:
	var s: Array = haz_steps()
	return s[clampi(level, 0, s.size() - 1)] as Dictionary


# --- plano esperado -------------------------------------------------------------------

## Plano esperado de cada leva logada (D-110, contrato): wave -> {level, new, pool, mix, in_air,
## interval}; level = -1 sem perigos. `first` = primeira leva com perigos da partida,
## `level0`/`debuted0` = chave hazard_start (0/0 sem ela). Usa hits_prev do proprio log.
func expected_plan(first: int, level0: int, debuted0: int) -> Dictionary:
	var out: Dictionary = {}
	var order: PackedStringArray = haz_order()
	var every: int = maxi(haz_every(), 1)
	var last: int = haz_steps().size() - 1
	var level: int = -1
	var debuted: int = mini(debuted0, order.size())
	var shift: int = 1 if debuted0 > 0 else 0
	for e: Dictionary in wave_events():
		var d: Dictionary = data_of(e)
		var n: int = int(d.get("wave", 0))
		if n < first:
			out[n] = {"level": -1, "new": "", "pool": PackedStringArray(), "mix": 0, "in_air": 0, "interval": 0.0}
			continue
		var new_type: String = ""
		var j: int = n - first
		if j % every == 0:
			var k: int = debuted0 + j / every - shift
			if j / every - shift >= 0 and k < order.size() and k >= debuted0:
				new_type = order[k]
		if level < 0:
			level = clampi(level0, 0, last)
		elif int(d.get("hits_prev", 0)) > 0:
			level = maxi(level - 1, 0)
		elif new_type == "":
			level = mini(level + 1, last)
		var pool: PackedStringArray = PackedStringArray()
		if new_type != "":
			debuted += 1
			pool.append(new_type)
		else:
			for i: int in debuted:
				pool.append(order[i])
		var st: Dictionary = haz_step(level)
		var mix: int = 1 if new_type != "" else mini(int(st["hazard_mix"]), debuted)
		out[n] = {"level": level, "new": new_type, "pool": pool, "mix": mix,
			"in_air": int(st["max_hazards_in_air"]), "interval": float(st["min_launch_interval"])}
	return out


## Lancamentos automaticos do log: [{id, type, frame, t, aim, wave, breather, end}] em ordem;
## end = quadro do hit/dodge/blocked do perigo (-1 se nao resolveu).
func launches() -> Array[Dictionary]:
	var res: Dictionary = {}
	for nm: String in ["hit", "dodge", "blocked"]:
		for e: Dictionary in events(nm):
			var d: Dictionary = data_of(e)
			if str(d.get("type", "")) in HAZARD_TYPES:
				res[int(d.get("id", -1))] = frame_of(e)
	var out: Array[Dictionary] = []
	for e: Dictionary in events("warn"):
		var d: Dictionary = data_of(e)
		var at: Array = wave_at_frame(frame_of(e))
		out.append({"id": int(d.get("id", -1)), "type": str(d.get("type", "")), "frame": frame_of(e),
			"t": float(d.get("t", NAN)), "aim": d.get("aim", null), "wave": int(at[0]), "breather": bool(at[1]),
			"end": int(res.get(int(d.get("id", -1)), -1))})
	return out


## Perigos no ar no quadro do lancamento `i` (ele incluso).
static func in_air_at(list: Array[Dictionary], i: int) -> int:
	var f: int = int(list[i]["frame"])
	var n: int = 0
	for j: int in range(i + 1):
		var end: int = int(list[j]["end"])
		if int(list[j]["frame"]) <= f and (end < 0 or end > f):
			n += 1
	return n


func hazard_hits_between(f0: int, f1: int) -> int:
	var n: int = 0
	for e: Dictionary in events("hit"):
		if str(data_of(e).get("type", "")) in HAZARD_TYPES and frame_of(e) >= f0 and frame_of(e) < f1:
			n += 1
	return n


# --- partida --------------------------------------------------------------------------

## Modo com levas e perigos automaticos (D-110), jogador em s = 2.
func haz_mode(cfg: Dictionary, autofree: bool = false) -> Node:
	var full: Dictionary = {"spawn": "auto"}
	full.merge(cfg, true)
	return await wave_mode(full, autofree)


## Segundos ate o fim da leva `n` (contando do inicio da partida, wave_start = ws).
func seconds_to_wave_end(n: int, ws: int = 1) -> float:
	return g("first_spawn_seconds") + float(n - ws + 1) * (wv("wave_seconds") + wv("breather_seconds"))


# --- robo de escape --------------------------------------------------------------------

## Distancia (chao) do ponto p ao segmento a-b.
static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 0.000001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Folga (m) do ponto p fora da zona de perigo do perigo s (negativa = dentro). Zonas
## conservadoras: o resto do caminho de quem viaja (da frente ate o fim), o disco final do
## anel e do circulo, a cunha do cone, o caminho todo do bumerangue (ida e volta).
func zone_clearance(elo: String, s: Object, p: Vector2) -> float:
	var t: String = str(s.get("type"))
	var o3: Vector3 = s.get("origin") as Vector3
	var t3: Vector3 = s.get("target") as Vector3
	var o: Vector2 = Vector2(o3.x, o3.z)
	var to: Vector2 = Vector2(t3.x, t3.z)
	var size: float = float(s.get("size"))
	var run: float = maxf(float(s.get("elapsed")) - float(s.get("warn_seconds")), 0.0) * float(s.get("speed"))
	match t:
		"circle", "anel":
			return p.distance_to(to) - size
		"cone":
			var axis: Vector2 = (to - o).normalized()
			var half: float = deg_to_rad(Perigos.field(elo, "cone_angle_deg")) * 0.5
			return Perigos.cone_distance(p, o, axis, half, size)
		"bolha", "orbe":
			return seg_dist(p, _ahead(o, to, run - size), to) - size
		"bumerangue":
			var tip3: Vector3 = s.get("tip") as Vector3
			return seg_dist(p, o, Vector2(tip3.x, tip3.z)) - size * 0.5
		"leque":
			var best: float = INF
			var base: Vector2 = to - o
			for ang: float in Perigos.leque_angles(elo):
				var end: Vector2 = o + base.rotated(ang)
				best = minf(best, seg_dist(p, _ahead(o, end, run - size), end) - size * 0.5)
			return best
	return seg_dist(p, _ahead(o, to, run - size), to) - size * 0.5


## Ponto `d` m adiante de a, na direcao de b (no maximo b; d <= 0 = a).
static func _ahead(a: Vector2, b: Vector2, d: float) -> Vector2:
	var l: float = a.distance_to(b)
	if d <= 0.0 or l < 0.0001:
		return a
	return a + (b - a) * minf(d / l, 1.0)


## Bloqueios (buraco/barreira) do quadro, ja varridos pelos proximos BOT_LOOKAHEAD s de estrada
## (refresh_blockers); _use_terrain = false ignora o terreno (checagem so dos perigos).
var _rects: Array[Rect2] = []
var _use_terrain: bool = true


func refresh_blockers(m: Node) -> void:
	_rects.clear()
	var d: Vector2 = dir2(m)
	var sweep: float = road_speed(m) * BOT_LOOKAHEAD
	for v: Variant in patches(m):
		var pd: Dictionary = v as Dictionary
		if not (str(pd.get("type", "")) in BLOCKERS):
			continue
		var r: Rect2 = rect_of(pd)
		_rects.append(r.merge(Rect2(r.position + d * sweep, r.size)))


## O ponto q (chao) esta livre dos bloqueios agora e nos proximos BOT_LOOKAHEAD s.
func terrain_free(_m: Node, q: Vector2, pad: float) -> bool:
	if not _use_terrain:
		return true
	for r: Rect2 in _rects:
		if rect_dist(q, r) < pad:
			return false
	return true


func spot_free(m: Node, elo: String, skills: Array[Object], q: Vector2, pad: float) -> bool:
	if not terrain_free(m, q, pad):
		return false
	for s: Object in skills:
		if zone_clearance(elo, s, q) < pad:
			return false
	return true


## Caminho reto de a ate b sem atravessar bloqueios (amostras a cada BOT_STEP).
func path_free(m: Node, a: Vector2, b: Vector2, elo: String = "", skills: Array[Object] = []) -> bool:
	var n: int = maxi(ceili(a.distance_to(b) / BOT_STEP), 1)
	for i: int in range(1, n + 1):
		var q: Vector2 = a.lerp(b, float(i) / float(n))
		if not terrain_free(m, q, body() + 0.05):
			return false
		## Nao atravessa a zona de um perigo ja visto (so no aviso; zona do disco/caminho).
		for s: Object in skills:
			if zone_clearance(elo, s, q) < body() + 0.05:
				return false
	return true


## Ponto livre mais proximo de `me` na estrada (na altura dela ou BOT_ALONG adiante/atras),
## fora das zonas de `skills` e dos bloqueios; com `need_path`, alcancavel em linha reta sem
## atravessar bloqueios. INF = nenhum.
func free_spot(m: Node, elo: String, skills: Array[Object], me: Vector2, need_path: bool, pad_in: float = -1.0) -> Vector2:
	var pad: float = body() + BOT_MARGIN if pad_in < 0.0 else pad_in
	var half: float = road_half_m(m) - body() - 0.1
	var s0: float = along_of(m, me)
	var best: Vector2 = Vector2.INF
	var best_d: float = INF
	for ds: float in BOT_ALONG:
		var sa: float = clampf(s0 + ds, -ARENA_HALF + 1.0, ARENA_HALF - 1.0)
		var c: float = -half
		while c <= half + 0.001:
			var q3: Vector3 = at(m, sa, c)
			var q: Vector2 = Vector2(q3.x, q3.z)
			var dd: float = q.distance_to(me)
			if dd < best_d and spot_free(m, elo, skills, q, pad) and (not need_path or path_free(m, me, q, elo, skills)):
				best = q
				best_d = dd
			c += BOT_STEP
	return best


## Um quadro do robo de escape: so "ve" um perigo `reaction(elo)` s depois do aviso; se o ponto
## dela esta numa zona ou um bloqueio vem chegando, anda ate o ponto livre mais proximo.
## `st` guarda o alvo entre quadros.
func bot_tick(m: Node, elo: String, st: Dictionary) -> void:
	var p: Player = player(m)
	var react_f: int = frames_of(reaction(elo))
	var now: int = Engine.get_physics_frames()
	var known: Array[Object] = []
	for s: Object in m.call(&"get_active_skills") as Array:
		if now - int(s.get("warn_frame")) >= react_f:
			known.append(s)
	var me: Vector2 = flat(p.global_position)
	var pad: float = body() + BOT_MARGIN
	var frozen: int = _frozen_frames(st, me)
	var safe_here: bool = spot_free(m, elo, known, me, body() + 0.15)
	var tgt: Vector2 = st.get("target", Vector2.INF) as Vector2
	if safe_here and (tgt == Vector2.INF or me.distance_to(tgt) < 0.15):
		if tgt != Vector2.INF:
			p.stop()
			st["target"] = Vector2.INF
		return
	if tgt != Vector2.INF and spot_free(m, elo, known, tgt, pad) and path_free(m, me, tgt, elo, known):
		## Alvo ainda livre: so reemite a ordem se ela foi cancelada (D-109: tropeco/parada na
		## barreira) e a heroina parou antes de chegar; sem isso ela fica parada a leva toda.
		if me.distance_to(tgt) >= 0.15 and not p.is_staggered() and frozen >= 3:
			p.command_move(Vector3(tgt.x, 0.0, tgt.y))
			st["still"] = 0
		return
	var best: Vector2 = free_spot(m, elo, known, me, true)
	if best == Vector2.INF:
		best = free_spot(m, elo, known, me, false)
	if best != Vector2.INF:
		st["target"] = best
		p.command_move(Vector3(best.x, 0.0, best.y))


## Quadros seguidos em que a heroina nao saiu do lugar (para o robo reemitir a ordem).
func _frozen_frames(st: Dictionary, me: Vector2) -> int:
	var last: Vector2 = st.get("last", Vector2.INF) as Vector2
	var n: int = int(st.get("still", 0))
	n = n + 1 if last != Vector2.INF and last.distance_to(me) < 0.001 else 0
	st["last"] = me
	st["still"] = n
	return n


func road_half_m(m: Node) -> float:
	return float(m.call(&"get_lane_count")) * float(m.call(&"get_lane_width")) * 0.5


## Roda `frames` quadros com o robo (se `use_bot`) e devolve {arrivals: chegadas dos elementos a
## hero_line ({id, type, frame, t, cspan}), blocked: quadros (com perigo vivo) sem nenhum ponto
## livre na estrada perto dela, blocked_at: os primeiros desses quadros}.
func bot_run(m: Node, elo: String, frames: int, use_bot: bool = true) -> Dictionary:
	var st: Dictionary = {}
	var line: float = g("hero_line")
	var d: Vector2 = dir2(m)
	var c: Vector2 = cross2(m)
	var prev: Dictionary = {}
	var arrivals: Array[Dictionary] = []
	var blocked: int = 0
	var blocked_at: Array[String] = []
	for i: int in frames:
		if str(m.call(&"get_state")) == "running":
			if use_bot:
				refresh_blockers(m)
				bot_tick(m, elo, st)
			var all: Array[Object] = []
			for s: Object in m.call(&"get_active_skills") as Array:
				all.append(s)
			if not all.is_empty():
				## Rota livre dos perigos (D-110): algum ponto da estrada perto dela fora de todas
				## as zonas dos perigos no ar (o terreno e regra da D-088/D-109).
				var me: Vector2 = flat(player(m).global_position)
				_use_terrain = false
				var spot: Vector2 = free_spot(m, elo, all, me, false, body() + BLOCK_PAD)
				_use_terrain = true
				if spot == Vector2.INF:
					blocked += 1
					if blocked_at.size() < 6:
						var names: Array[String] = []
						for s: Object in all:
							names.append(str(s.get("type")))
						blocked_at.append("q%d [%s]" % [Engine.get_physics_frames(), ",".join(names)])
		await tick_frames(1)
		var now: Dictionary = {}
		for v: Variant in patches(m):
			var pd: Dictionary = v as Dictionary
			var id: int = int(pd.get("id", -1))
			var r: Rect2 = rect_of(pd)
			var front: float = span(r, d).y
			now[id] = front
			if prev.has(id) and float(prev[id]) < line and front >= line:
				arrivals.append({"id": id, "type": str(pd.get("type", "")), "frame": Engine.get_physics_frames(),
					"t": float(m.call(&"get_music_time")), "cspan": span(r, c)})
		prev = now
	return {"arrivals": arrivals, "blocked": blocked, "blocked_at": blocked_at}


## Faixa (0..n-1) do ponto atravessado c, e mascara das faixas que o intervalo cspan cobre.
func lane_index(m: Node, c: float) -> int:
	var n: int = int(m.call(&"get_lane_count"))
	var w: float = float(m.call(&"get_lane_width"))
	return clampi(floori((c + float(n) * w * 0.5) / w), 0, n - 1)


func lanes_mask(m: Node, cspan: Vector2) -> int:
	var n: int = int(m.call(&"get_lane_count"))
	var w: float = float(m.call(&"get_lane_width"))
	var mask: int = 0
	for i: int in n:
		var lo: float = -float(n) * w * 0.5 + float(i) * w
		if cspan.x < lo + w - 0.01 and cspan.y > lo + 0.01:
			mask |= 1 << i
	return mask


## Distancia (s) ate o ponto da grade de batidas mais proximo (D-080).
func grid_err(m: Node, t: float) -> float:
	var clock: RefCounted = m.call(&"get_beat_clock") as RefCounted
	var gs: float = float(clock.call(&"grid_seconds"))
	return absf(t - roundf(t / gs) * gs)


func all_hits_between(f0: int, f1: int) -> int:
	var n: int = 0
	for e: Dictionary in events("hit"):
		if frame_of(e) >= f0 and frame_of(e) < f1:
			n += 1
	return n

