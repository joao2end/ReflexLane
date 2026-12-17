extends "res://tests/_support/contract_test.gd"
## D-134 no Survivor (leitura do gerente): um chefe a cada 2 minutos (dados), junto do fluxo
## normal de surgimentos. Mesmo chefe das fases (meta "chefe", maior, mais vida e velocidade),
## com os numeros do base_level da curva; surge fora da visao num ponto andavel; nao conta no
## limite de vivos (max_alive); no maximo um vivo; morto conta como abate. Barra e aviso valem.
## Contrato: tests/CONTRATO_chefe_d134.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SURVIVOR_DATA: String = "res://data/survivor.tres"
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const MAP_SEED: int = 1001
const INTERVAL_S: float = 120.0
const TYPES: PackedStringArray = ["melee", "ranged", "goo", "stunner"]
const SPAWN_SLACK: float = 0.6


func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _data() -> Resource:
	if not ResourceLoader.exists(SURVIVOR_DATA):
		fail_test("contrato: falta %s" % SURVIVOR_DATA)
		return null
	var p: Resource = load(SURVIVOR_DATA)
	for f: String in ["boss_interval_s", "boss_type", "base_level", "times", "max_alive"]:
		if not need_prop(p, f):
			return null
	return p


func _survivor() -> Node:
	Log.clear_buffer()
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "submode": "survivor", "pickups": false, "map_seed": MAP_SEED,
		"player_pos": [0, 0, 0], "enemies_passive": true})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_player", "get_enemies", "get_run", "get_params", "get_boss", "get_boss_bar", "get_kills",
			"get_fog", "is_walkable", "get_survivor_level"]:
		if not need_method(m, meth):
			return null
	return m


func _enemies(m: Node) -> Array:
	return m.call(&"get_enemies") as Array


func _clock(m: Node) -> float:
	return float(((m.call(&"get_run") as Object).get("clock") as Object).get("elapsed"))


## Avanca o relogio da partida ate `t` segundos (como os testes do Survivor) e roda `frames`.
func _go_to(m: Node, t: float, frames: int = 3) -> void:
	var run: Object = m.call(&"get_run") as Object
	var now: float = _clock(m)
	if t > now:
		run.call(&"tick", t - now)
	await _step(frames)


func _boss(m: Node) -> Node3D:
	var b: Array = CHEFE.bosses(_enemies(m))
	return b[0] as Node3D if not b.is_empty() else null


func _ready_survivor() -> Node:
	var m: Node = _survivor()
	if m == null:
		return null
	await _step(1)
	(m.call(&"get_player") as Object).call(&"grant_invulnerability", 1.0e6)
	return m


func test_dados_chefe_a_cada_2_minutos() -> void:
	var p: Resource = _data()
	if p == null:
		return
	assert_almost_eq(float(p.get("boss_interval_s")), INTERVAL_S, 0.001, "D-134: um chefe a cada 2 minutos")
	assert_eq(str(p.get("boss_type")), "melee", "chefe do Survivor = versao maior do tipo principal (corpo a corpo)")
	var base: EloParams = Difficulty.level_params(str(p.get("base_level")))
	if base != null and need_prop(base, "boss_speed_mult"):
		assert_lt(base.enemy_move_speed * float(base.get("boss_speed_mult")), base.player_move_speed,
			"chefe corpo a corpo do Survivor mais lento que a heroina (D-055)")


func test_sem_chefe_antes_de_2_minutos() -> void:
	var m: Node = await _ready_survivor()
	if m == null:
		return
	await _go_to(m, INTERVAL_S - 1.0, 5)
	assert_null(_boss(m), "nenhum chefe antes de 120 s")
	assert_null(m.call(&"get_boss"))
	assert_eq(Log.find("boss", "spawn").size(), 0)


func test_chefe_surge_aos_2_minutos_com_os_numeros_do_base_level() -> void:
	var p: Resource = _data()
	if p == null:
		return
	var m: Node = await _ready_survivor()
	if m == null:
		return
	await _go_to(m, INTERVAL_S - 1.0, 2)
	Log.clear_buffer()
	await _go_to(m, INTERVAL_S + 0.5, 3)
	var b: Node3D = _boss(m)
	assert_not_null(b, "D-134: chefe aos 120 s")
	if b == null:
		return
	assert_same(m.call(&"get_boss"), b)
	assert_eq(str(b.get("enemy_type")), str(p.get("boss_type")), "tipo do chefe = boss_type")
	var logs: Array[Dictionary] = Log.find("boss", "spawn")
	assert_eq(logs.size(), 1, "log boss/spawn")
	if logs.size() == 1:
		assert_eq(str((logs[0]["data"] as Dictionary).get("submode", "")), "survivor")
	var base: EloParams = Difficulty.level_params(str(p.get("base_level")))
	if base != null and need_prop(base, "boss_hp_mult"):
		assert_almost_eq(num(b, "max_hp"), base.enemy_max_hp * float(base.get("boss_hp_mult")), 0.5, "vida do chefe (base_level)")
		assert_almost_eq(num(b, "move_speed"), base.enemy_move_speed * float(base.get("boss_speed_mult")), 0.02,
			"movimento do chefe = enemy_move_speed x boss_speed_mult (sem o multiplicador da curva)")
	var hero: Vector3 = (m.call(&"get_player") as Node3D).global_position
	var vision: float = float((m.call(&"get_fog") as Object).get("vision_radius"))
	var d: float = Vector2(b.global_position.x - hero.x, b.global_position.z - hero.z).length()
	assert_gt(d, vision - 0.05, "fora da visao (%.1f m)" % d)
	assert_lte(d, vision + KitingWorldParams.get_default().spawn_ring.y + SPAWN_SLACK, "no anel da D-115")
	assert_true(bool(m.call(&"is_walkable", b.global_position.x, b.global_position.z)), "ponto andavel")
	await _step(2)
	var bar: CanvasItem = m.call(&"get_boss_bar") as CanvasItem
	assert_true(bar != null and bar.is_visible_in_tree(), "barra do chefe tambem no Survivor")


func test_fluxo_normal_continua_e_chefe_fora_do_limite_de_vivos() -> void:
	var p: Resource = _data()
	if p == null:
		return
	var m: Node = await _ready_survivor()
	if m == null:
		return
	var times: PackedFloat32Array = p.get("times")
	var cap_t: float = times[times.size() - 1] + 1.0
	await _go_to(m, cap_t, 3)
	var limit: int = int((m.call(&"get_survivor_level") as Dictionary).get("max_alive", 0))
	var interval: float = float((m.call(&"get_survivor_level") as Dictionary).get("spawn_interval_s", 1.0))
	var frames: int = int(ceil(float(limit + 2) * interval * _tps())) + 120
	var most_regular: int = 0
	var most_boss: int = 0
	for i: int in frames:
		await _step(1)
		most_regular = maxi(most_regular, CHEFE.regulars(_enemies(m)).size())
		most_boss = maxi(most_boss, CHEFE.bosses(_enemies(m)).size())
	assert_eq(most_boss, 1, "um chefe (e so um) junto do fluxo normal")
	assert_eq(most_regular, limit, "os comuns chegam ao limite de vivos (%d): o chefe nao ocupa vaga" % limit)


func test_matar_o_chefe_conta_abate_e_o_proximo_vem_no_proximo_intervalo() -> void:
	var m: Node = await _ready_survivor()
	if m == null:
		return
	await _go_to(m, INTERVAL_S + 0.5, 3)
	var b: Node3D = _boss(m)
	assert_not_null(b, "chefe aos 120 s")
	if b == null:
		return
	var kills0: int = int(m.call(&"get_kills"))
	Log.clear_buffer()
	b.call(&"take_damage", 1.0e9, true)
	await _step(2)
	assert_eq(int(m.call(&"get_kills")), kills0 + 1, "o chefe morto e um abate")
	assert_eq(Log.find("boss", "defeated").size(), 1, "log boss/defeated")
	assert_eq(str((m.call(&"get_run") as Object).get("state")), "running", "o Survivor continua")
	assert_null(m.call(&"get_boss"))
	await _go_to(m, 2.0 * INTERVAL_S - 1.0, 3)
	assert_null(_boss(m), "o proximo chefe so no proximo intervalo")
	await _go_to(m, 2.0 * INTERVAL_S + 0.5, 3)
	assert_not_null(_boss(m), "chefe aos 240 s")


func test_no_maximo_um_chefe_vivo() -> void:
	var m: Node = await _ready_survivor()
	if m == null:
		return
	await _go_to(m, INTERVAL_S + 0.5, 3)
	var b: Node3D = _boss(m)
	if b == null:
		fail_test("chefe aos 120 s")
		return
	await _go_to(m, 2.0 * INTERVAL_S + 0.5, 5)
	assert_eq(CHEFE.bosses(_enemies(m)).size(), 1, "com o chefe vivo, o de 240 s nao soma outro")
	await _go_to(m, 5.0 * INTERVAL_S + 0.5, 5)
	assert_eq(CHEFE.bosses(_enemies(m)).size(), 1, "pular o relogio nao cria varios chefes")
