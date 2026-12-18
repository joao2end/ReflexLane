extends "res://tests/_support/contract_test.gd"
## D-141 (D-002): a ocultacao pela luz e amostrada por inimigo, sem alocar por quadro e barata,
## mesmo com muitos inimigos e o pool de luzes da D-144 aceso. Contrato:
## tests/CONTRATO_ocultacao_luz_d141.md.

const OL = preload("res://tests/_support/ocultacao_luz.gd")
const DN = preload("res://tests/_support/dia_noite.gd")

const MAP_SEED: int = 1001
const ENEMIES: int = 24
const LIGHTS: int = 16
const WARMUP: int = 5
const CALLS: int = 300
const REAL_FRAMES: int = 60
## Generoso (PC compartilhado com outros agentes): media de um refresh() completo.
const MAX_REFRESH_MS: float = 1.5


func _mode() -> Node:
	var list: Array = []
	for k: int in ENEMIES:
		var a: float = TAU * float(k) / float(ENEMIES)
		var d: float = 2.0 + float(k % 6) * 1.8
		list.append({"pos": [cos(a) * d, 0, sin(a) * d], "type": "ranged" if k % 2 == 0 else "melee"})
	var m: Node = spawn_mode(OL.SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": list,
		"enemies_passive": true, "map_seed": MAP_SEED, "pickups": false})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await wait_physics_frames(3)
	return m


func _setup() -> Array:
	var m: Node = await _mode()
	if m == null or not need_method(m, "get_light_concealment"):
		return []
	var s: Node = m.call(&"get_light_concealment") as Node
	if s == null or not need_method(s, "refresh") or not need_method(s, "get_registry"):
		fail_test("contrato: no %s" % OL.NODE_NAME)
		return []
	var dn: Node = m.call(&"get_day_night") as Node
	dn.call(&"set_match_time", DN.mid_of(DN.params(), DN.PHASE_NIGHT))
	await wait_physics_frames(1)
	var reg: Object = s.call(&"get_registry")
	var ids: Array[int] = []
	for k: int in LIGHTS:
		var id: int = int(reg.call(&"add_light", Vector3(k - 8.0, 0.0, float(k % 4) * 3.0 - 6.0), 3.0, 0.8))
		if id < 0:
			fail_test("o registro recusou a luz %d (capacidade < %d)" % [k, LIGHTS])
			return []
		ids.append(id)
	for k: int in WARMUP:
		s.call(&"refresh")
	return [m, s, reg, ids]


func test_refresh_sem_alocacao() -> void:
	var a: Array = await _setup()
	if a.is_empty():
		return
	var s: Node = a[1]
	var reg: Object = a[2]
	var ids: Array[int] = a[3]
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for k: int in CALLS:
		var id: int = ids[k % ids.size()]
		reg.call(&"set_light", id, Vector3(float(k % 11) - 5.0, 0.0, float(k % 7) - 3.0), 3.0, 0.8)
		s.call(&"refresh")
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(after, before, "%d refresh com %d inimigos e %d luzes: nenhum objeto novo (D-002)" % [CALLS, ENEMIES, LIGHTS])


func test_quadros_reais_sem_alocacao_da_ocultacao() -> void:
	var a: Array = await _setup()
	if a.is_empty():
		return
	var s: Node = a[1]
	var reg: Object = a[2]
	var ids: Array[int] = a[3]
	# So a ocultacao trabalha: o resto do modo fica parado (inimigos passivos, heroina parada).
	await wait_physics_frames(10)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for k: int in REAL_FRAMES:
		reg.call(&"set_light", ids[k % ids.size()], Vector3(float(k % 9) - 4.0, 0.0, 2.0), 3.0, 0.8)
		await wait_physics_frames(1)
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(after, before, "%d quadros com luzes mudando: a ocultacao nao aloca por quadro" % REAL_FRAMES)
	assert_not_null(s, "(no ativo)")


func test_refresh_barato() -> void:
	var a: Array = await _setup()
	if a.is_empty():
		return
	var s: Node = a[1]
	var t0: int = Time.get_ticks_usec()
	for k: int in CALLS:
		s.call(&"refresh")
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / float(CALLS)
	assert_lt(ms, MAX_REFRESH_MS, "refresh com %d inimigos e %d luzes: %.3f ms (amostragem por inimigo)" % [ENEMIES, LIGHTS, ms])
