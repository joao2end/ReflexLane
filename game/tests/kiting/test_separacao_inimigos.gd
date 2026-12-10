extends "res://tests/_support/contract_test.gd"
## Separacao de unidades: ninguem fica em cima de ninguem (pedido do usuario;
## contrato em tests/CONTRATO_separacao_unidades.md). Toda dupla de unidades vivas
## dos tipos listados mantem distancia no chao >= (r1 + r2) * SEP_FACTOR, onde r e o
## body_radius() de cada uma (ou a constante BODY_RADIUS do script, para Player e
## WaveLaner). Medido em TODO frame de fisica de uma janela (frames reais, headless).
## Decisoes: D-002 (custo limitado), D-006/D-023/D-037 (kiting continua igual),
## D-030 (elenco), D-048 (wave).

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const FARM: String = "res://src/modes/farm/farm_mode.tscn"
const WAVE: String = "res://src/modes/wave/wave_mode.tscn"
## Folga de um frame de fisica de sobrepasso (o contrato fala em 0.9).
const SEP_FACTOR: float = 0.9
## Invulnerabilidade longa: o jogador parado nao reinicia a fase (D-023) e as
## posicoes nao voltam ao comeco no meio da medicao.
const LONG_INVULN: float = 1000.0
## Meio lado da arena do Kiting (kiting_mode.gd ARENA_SIZE = 30 x 30, centro na origem).
const KITING_HALF: float = 15.0
## Alcance em que o corpo a corpo ainda acerta (KitingEnemy.ATTACK_RANGE * WINDUP_LEASH).
const MELEE_HIT_REACH: float = 1.6 * 1.25
const PHYSICS_FPS: float = 60.0


# --- helpers -------------------------------------------------------------------

## Raio no chao: body_radius() ou a constante BODY_RADIUS do script; NAN se nenhum.
func _radius(n: Node) -> float:
	if n.has_method(&"body_radius"):
		return float(n.call(&"body_radius"))
	var s: Script = n.get_script() as Script
	while s != null:
		var c: Dictionary = s.get_script_constant_map()
		if c.has("BODY_RADIUS"):
			return float(c["BODY_RADIUS"])
		s = s.get_base_script()
	return NAN


func _alive(n: Variant) -> bool:
	if n == null or not is_instance_valid(n):
		return false
	var node: Node = n as Node
	if node == null or not node.is_inside_tree():
		return false
	if node.has_method(&"is_dead") and bool(node.call(&"is_dead")):
		return false
	return true


func _ground(a: Node3D, b: Node3D) -> float:
	var d: Vector3 = b.global_position - a.global_position
	return Vector2(d.x, d.z).length()


## Mede em cada frame de fisica, por `frames` frames. `groups` devolve
## {nome: Array de nos} a cada frame; `pairs` = [[g1, g2], ...] (g1 == g2: duplas
## dentro do grupo). Devolve {min_ratio, worst, frames, bounds_out}: menor
## distancia / (r1 + r2) vista e a dupla pior. `half` > 0 confere tambem se todo no
## dos grupos fica com |x| e |z| <= half (limites da arena).
func _measure(frames: int, groups: Callable, pairs: Array, half: float = -1.0) -> Dictionary:
	var out: Dictionary = {"min_ratio": INF, "worst": "nenhuma dupla medida", "frames": 0, "bounds_out": ""}
	for f: int in frames:
		await get_tree().physics_frame
		var g: Dictionary = groups.call()
		out["frames"] = int(out["frames"]) + 1
		for pr: Array in pairs:
			var la: Array = g.get(pr[0], [])
			var lb: Array = g.get(pr[1], [])
			var same: bool = pr[0] == pr[1]
			for i: int in la.size():
				if not _alive(la[i]):
					continue
				var a: Node3D = la[i] as Node3D
				var start: int = i + 1 if same else 0
				for j: int in range(start, lb.size()):
					if not _alive(lb[j]) or lb[j] == la[i]:
						continue
					var b: Node3D = lb[j] as Node3D
					var need: float = _radius(a) + _radius(b)
					if is_nan(need) or need <= 0.0:
						fail_test("contrato: sem raio de corpo em %s ou %s" % [a.name, b.name])
						return out
					var r: float = _ground(a, b) / need
					if r < float(out["min_ratio"]):
						out["min_ratio"] = r
						out["worst"] = "%s x %s: d=%.3f, minimo %.3f (frame %d)" % [
							a.name, b.name, _ground(a, b), need * SEP_FACTOR, f]
		if half > 0.0 and str(out["bounds_out"]) == "":
			for k: Variant in g.keys():
				for n: Variant in g[k]:
					if not _alive(n):
						continue
					var p: Vector3 = (n as Node3D).global_position
					if absf(p.x) > half + 0.001 or absf(p.z) > half + 0.001:
						out["bounds_out"] = "%s saiu da arena em %s (frame %d)" % [(n as Node).name, p, f]
	return out


func _assert_no_overlap(res: Dictionary, what: String) -> void:
	assert_gt(int(res["frames"]), 0, "nenhum frame medido")
	assert_true(float(res["min_ratio"]) >= SEP_FACTOR,
		"%s: unidades sobrepostas (menor d/(r1+r2) = %.3f < %.2f); pior: %s" % [
			what, float(res["min_ratio"]), SEP_FACTOR, str(res["worst"])])


func _frames(seconds: float) -> int:
	return int(round(seconds * PHYSICS_FPS))


## Kiting com o jogador parado e invulneravel (fase nao reinicia).
func _kiting(cfg: Dictionary) -> Node:
	var m: Node = spawn_mode(KITING, cfg)
	if m == null:
		return null
	for meth: String in ["get_player", "get_enemies", "get_run"]:
		if not need_method(m, meth):
			return null
	return m


func _hero(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _kiting_groups(m: Node) -> Callable:
	var hero: Node3D = _hero(m)
	return func() -> Dictionary:
		return {"enemies": m.call(&"get_enemies") as Array, "hero": [hero]}


func _invuln(m: Node) -> bool:
	var p: Node3D = _hero(m)
	if not need_method(p, "grant_invulnerability"):
		return false
	p.call(&"grant_invulnerability", LONG_INVULN)
	return true


# --- (1) fase 5 mista, jogador parado -------------------------------------------

## Fase 5 (3 corpo a corpo + 2 atiradores) vindo em bando do mesmo lado: ao convergir
## no jogador parado, nenhuma dupla de inimigos se sobrepoe em nenhum frame; os
## corpo a corpo ainda chegam ao alcance de acerto e ninguem sai da arena.
func test_fase5_mista_inimigos_nao_se_sobrepoem_com_jogador_parado() -> void:
	var m: Node = _kiting({
		"elo": "bronze", "phase": 5, "player_pos": [0, 0, 0],
		"enemies": [
			[7.0, 0.0, 0.0], [7.0, 0.0, 1.2], [7.0, 0.0, -1.2],
			{"pos": [9.0, 0.0, 0.6], "type": "ranged"},
			{"pos": [9.0, 0.0, -0.6], "type": "ranged"},
		],
	})
	if m == null or not _invuln(m):
		return
	var enemies: Array = m.call(&"get_enemies") as Array
	assert_eq(enemies.size(), 5, "setup: 5 inimigos na fase 5")
	var res: Dictionary = await _measure(_frames(4.0), _kiting_groups(m), [["enemies", "enemies"]], KITING_HALF)
	_assert_no_overlap(res, "fase 5 parado")
	assert_eq(str(res["bounds_out"]), "", "a separacao nao empurra inimigo para fora da arena")
	# Os corpo a corpo ainda alcancam o jogador (a separacao nao os deixa de fora).
	var hero: Node3D = _hero(m)
	for e: Variant in m.call(&"get_enemies") as Array:
		var n: Node3D = e as Node3D
		if str(n.get("enemy_type")) == "melee":
			assert_lte(_ground(n, hero), MELEE_HIT_REACH,
				"%s (corpo a corpo) deveria estar no alcance de acerto do jogador" % n.name)
	assert_eq(int(m.call(&"get_run").get("phase_restarts")), 0, "setup: a fase nao deveria reiniciar")


# --- (2) inimigos nascidos no mesmo ponto -----------------------------------------

## 5 inimigos no MESMO ponto se separam em ~0.5 s e nunca mais se sobrepoem.
func test_inimigos_no_mesmo_ponto_se_separam_em_meio_segundo() -> void:
	var same: Array = [6.0, 0.0, 2.0]
	var m: Node = _kiting({
		"elo": "bronze", "phase": 5, "player_pos": [0, 0, 0],
		"enemies": [same, same, same, {"pos": same, "type": "ranged"}, {"pos": same, "type": "ranged"}],
	})
	if m == null or not _invuln(m):
		return
	await wait_physics_frames(_frames(0.5))
	var res: Dictionary = await _measure(_frames(2.5), _kiting_groups(m), [["enemies", "enemies"]], KITING_HALF)
	_assert_no_overlap(res, "mesmo ponto, depois de 0.5 s")
	assert_eq(str(res["bounds_out"]), "", "a separacao nao empurra inimigo para fora da arena")


## No canto da arena, empilhados e com o jogador encostado no canto: separam sem
## atravessar os limites da arena.
func test_empilhados_no_canto_nao_saem_da_arena() -> void:
	var corner: Array = [14.5, 0.0, 14.5]
	var m: Node = _kiting({
		"elo": "bronze", "phase": 4, "player_pos": [13.0, 0.0, 13.0],
		"enemies": [corner, corner, corner, corner],
	})
	if m == null or not _invuln(m):
		return
	var all: Dictionary = await _measure(_frames(0.5), _kiting_groups(m), [], KITING_HALF)
	assert_eq(str(all["bounds_out"]), "", "a separacao nao empurra inimigo para fora da arena")
	var res: Dictionary = await _measure(_frames(2.0), _kiting_groups(m), [["enemies", "enemies"]], KITING_HALF)
	_assert_no_overlap(res, "canto, depois de 0.5 s")
	assert_eq(str(res["bounds_out"]), "", "a separacao nao empurra inimigo para fora da arena")


# --- (3) jogador x inimigos -------------------------------------------------------

## Nenhum inimigo fica em cima do jogador: parado com 5 em volta e andando atraves
## de um grupo de corpo a corpo (que o persegue).
func test_inimigo_nao_fica_em_cima_do_jogador() -> void:
	var m: Node = _kiting({
		"elo": "bronze", "phase": 3, "player_pos": [-6.0, 0.0, 0.0],
		"enemies": [[0.0, 0.0, 0.0], [0.0, 0.0, 0.9], [0.0, 0.0, -0.9]],
	})
	if m == null or not _invuln(m):
		return
	var hero: Node3D = _hero(m)
	if not need_method(hero, "command_move"):
		return
	hero.call(&"command_move", Vector3(6.0, 0.0, 0.0))
	var res: Dictionary = await _measure(_frames(4.0), _kiting_groups(m), [["hero", "enemies"]], KITING_HALF)
	_assert_no_overlap(res, "jogador atravessando o grupo")


func test_inimigos_parados_em_volta_nao_entram_no_jogador() -> void:
	var m: Node = _kiting({
		"elo": "bronze", "phase": 5, "player_pos": [0, 0, 0],
		"enemies": [[5.0, 0.0, 0.0], [5.0, 0.0, 0.5], [5.0, 0.0, -0.5], [-5.0, 0.0, 0.0], [0.0, 0.0, 5.0]],
	})
	if m == null or not _invuln(m):
		return
	var res: Dictionary = await _measure(_frames(3.0), _kiting_groups(m), [["hero", "enemies"]], KITING_HALF)
	_assert_no_overlap(res, "jogador parado cercado")


# --- (4) guarda de regressao: o corpo a corpo ainda acerta ---------------------------

## D-006/D-023: parado diante de um corpo a corpo, o jogador leva acerto.
func test_corpo_a_corpo_ainda_acerta_jogador_parado() -> void:
	var m: Node = _kiting({"elo": "bronze", "phase": 1, "player_pos": [0, 0, 0], "enemies": [[5.0, 0.0, 0.0]]})
	if m == null:
		return
	var run: Object = m.call(&"get_run") as Object
	await wait_until(func() -> bool: return int(run.get("hits_taken")) >= 1, 6.0)
	assert_gte(int(run.get("hits_taken")), 1, "parado, o corpo a corpo deveria acertar o jogador")


## Com um bando de corpo a corpo empurrando entre si, algum ainda acerta o jogador parado.
func test_bando_de_corpo_a_corpo_ainda_acerta_jogador_parado() -> void:
	var m: Node = _kiting({
		"elo": "bronze", "phase": 5, "player_pos": [0, 0, 0],
		"enemies": [[6.0, 0.0, 0.0], [6.0, 0.0, 1.0], [6.0, 0.0, -1.0], [7.0, 0.0, 0.5], [7.0, 0.0, -0.5]],
	})
	if m == null:
		return
	var run: Object = m.call(&"get_run") as Object
	await wait_until(func() -> bool: return int(run.get("hits_taken")) >= 1, 6.0)
	assert_gte(int(run.get("hits_taken")), 1, "parado, o bando deveria acertar o jogador")


# --- (5) Farm ------------------------------------------------------------------------

func _farm() -> Node:
	var m: Node = spawn_mode(FARM, {"elo": "bronze", "first_wave_delay": 0.0, "wave_damage_enabled": false})
	if m == null:
		return null
	if not need_method(m, "get_minions") or not need_method(m, "get_player"):
		return null
	return m


func _farm_groups(m: Node) -> Callable:
	var hero: Node3D = m.call(&"get_player") as Node3D
	return func() -> Dictionary:
		return {"minions": m.call(&"get_minions") as Array, "hero": [hero]}


## Os minions da wave nao se sobrepoem marchando nem amontoados na frente.
func test_farm_minions_nao_se_sobrepoem_marchando_e_na_frente() -> void:
	var m: Node = _farm()
	if m == null:
		return
	# ~4 s de marcha (12 m a 3 m/s) e mais 3 s parados no amontoado da frente.
	var res: Dictionary = await _measure(_frames(7.0), _farm_groups(m), [["minions", "minions"]])
	assert_gt((m.call(&"get_minions") as Array).size(), 1, "setup: a wave deveria ter nascido")
	_assert_no_overlap(res, "farm, minions entre si")


## O jogador andando atraves da frente da wave nao fica em cima de um minion.
func test_farm_minion_nao_fica_em_cima_do_jogador() -> void:
	var m: Node = _farm()
	if m == null:
		return
	await wait_physics_frames(_frames(4.5))
	var hero: Node3D = m.call(&"get_player") as Node3D
	if not need_method(hero, "command_move"):
		return
	hero.call(&"command_move", Vector3(12.0, 0.0, 0.0))
	var res: Dictionary = await _measure(_frames(4.0), _farm_groups(m), [["hero", "minions"], ["minions", "minions"]])
	_assert_no_overlap(res, "farm, jogador atravessando a wave")


# --- (6) Wave ------------------------------------------------------------------------

func _wave(cfg: Dictionary) -> Node:
	var full: Dictionary = {
		"elo": "bronze", "objective": "freeze", "first_wave_delay": 0.1,
		"waves_enabled": false, "minions_ai": true, "towers_active": false,
	}
	full.merge(cfg, true)
	var packed: PackedScene = need_scene(WAVE)
	if packed == null:
		return null
	var m: Node = packed.instantiate()
	if not need_prop(m, "auto_navigate") or not need_method(m, "scenario_setup"):
		m.free()
		return null
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", full)
	add_child_autofree(m)
	for meth: String in ["get_minions", "spawn_minion", "get_player", "get_enemy_laner", "get_towers"]:
		if not need_method(m, meth):
			return null
	return m


func _wave_groups(m: Node) -> Callable:
	var hero: Node3D = m.call(&"get_player") as Node3D
	return func() -> Dictionary:
		var laner: Node3D = m.call(&"get_enemy_laner") as Node3D
		return {
			"allies": m.call(&"get_minions", "ally") as Array,
			"enemies": m.call(&"get_minions", "enemy") as Array,
			"laner": [laner] if laner != null else [],
			"hero": [hero],
		}


func _lane_mid(m: Node) -> Vector3:
	var towers: Array = m.call(&"get_towers") as Array
	var sum: Vector3 = Vector3.ZERO
	for t: Variant in towers:
		sum += (t as Node3D).global_position
	sum = sum / maxf(float(towers.size()), 1.0)
	return Vector3(sum.x, 0.0, sum.z)


## Minions aliados nascidos no mesmo ponto se separam em ~0.5 s e nao se sobrepoem depois.
func test_wave_aliados_no_mesmo_ponto_nao_se_sobrepoem() -> void:
	var m: Node = _wave({})
	if m == null:
		return
	await wait_physics_frames(2)
	var mid: Vector3 = _lane_mid(m)
	for i: int in 5:
		if m.call(&"spawn_minion", "ally", mid) == null:
			fail_test("contrato: spawn_minion(ally) devolveu null")
			return
	await wait_physics_frames(_frames(0.5))
	var res: Dictionary = await _measure(_frames(3.0), _wave_groups(m), [["allies", "allies"]])
	_assert_no_overlap(res, "wave, aliados entre si")


## Waves dos dois times se encontrando com o laner inimigo (objetivo deny): aliados
## entre si, inimigos entre si, laner com os minions do proprio time e com os aliados,
## aliados x inimigos (podem encostar, nao sobrepor) e nenhum inimigo em cima do jogador.
func test_wave_choque_de_waves_e_laner_nao_se_sobrepoem() -> void:
	var m: Node = _wave({"objective": "deny", "waves_enabled": true})
	if m == null:
		return
	await wait_physics_frames(2)
	if m.call(&"get_enemy_laner") == null:
		fail_test("contrato: get_enemy_laner() nulo no deny")
		return
	var res: Dictionary = await _measure(_frames(12.0), _wave_groups(m), [
		["allies", "allies"], ["enemies", "enemies"], ["allies", "enemies"],
		["laner", "enemies"], ["laner", "allies"], ["hero", "enemies"], ["hero", "laner"],
	])
	_assert_no_overlap(res, "wave, choque das waves com o laner")
