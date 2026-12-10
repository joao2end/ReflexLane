extends "res://tests/_support/contract_test.gd"
## Integracao da cena do modo Farm (D-007, D-008, D-011).
## Setup aceito por scenario_setup: elo, first_wave_delay (s), wave_damage_enabled (bool).

const SCENE: String = "res://src/modes/farm/farm_mode.tscn"


func _mode(cfg: Dictionary) -> Node:
	var full: Dictionary = {"elo": "bronze", "first_wave_delay": 0.0, "wave_damage_enabled": true}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	for meth: String in ["get_player", "get_minions", "get_cs", "get_clock", "is_match_over"]:
		if not need_method(m, meth):
			return null
	return m


func _minions(m: Node) -> Array:
	return m.call(&"get_minions") as Array


func _wave(m: Node) -> bool:
	await wait_until(func() -> bool: return _minions(m).size() > 0, 3.0)
	if _minions(m).is_empty():
		fail_test("nenhuma wave de minions apareceu em 3 s")
		return false
	return true


func test_wave_aparece() -> void:
	var m: Node = _mode({})
	if m == null:
		return
	assert_true(await _wave(m))


func test_minions_tomam_dano_progressivo_sem_o_jogador() -> void:
	var m: Node = _mode({})
	if m == null or not await _wave(m):
		return
	var target: Node = _minions(m)[0] as Node
	var max_hp: float = num(target, "max_hp")
	var seen: Dictionary = {}
	var t: float = 0.0
	while t < 15.0 and is_instance_valid(target) and not bool(target.call(&"is_dead")):
		seen[snappedf(float(target.get("hp")), 0.01)] = true
		await wait_physics_frames(6)
		t += 0.1
	if is_instance_valid(target):
		seen[snappedf(float(target.get("hp")), 0.01)] = true
	assert_false(seen.has(max_hp) and seen.size() == 1, "o minion nao tomou dano nenhum em 15 s")
	assert_gte(seen.size(), 3, "D-007: o dano deveria ser progressivo (varios golpes), viu %s" % [seen.keys()])
	assert_eq(int(m.call(&"get_cs")), 0, "jogador parado nao pode ganhar CS")


func test_last_hit_do_jogador_conta_cs() -> void:
	var m: Node = _mode({"wave_damage_enabled": false})
	if m == null or not await _wave(m):
		return
	var target: Node3D = _minions(m)[0] as Node3D
	var player: Node = m.call(&"get_player") as Node
	if not need_method(player, "command_attack"):
		return
	target.set("hp", 1.0)
	Log.clear_buffer()
	player.call(&"command_attack", target)
	await wait_until(func() -> bool: return int(m.call(&"get_cs")) == 1, 6.0)
	assert_eq(int(m.call(&"get_cs")), 1, "o jogador deveria ganhar 1 CS pelo ultimo golpe")
	assert_gte(Log.find("farm", "last_hit").size(), 1, "falta log farm/last_hit")


func test_kill_de_outro_inimigo_nao_conta_cs() -> void:
	var m: Node = _mode({"wave_damage_enabled": false})
	if m == null or not await _wave(m):
		return
	var target: Node = _minions(m)[0] as Node
	target.call(&"take_damage", 1.0e6, false)
	await wait_physics_frames(3)
	assert_eq(int(m.call(&"get_cs")), 0)


func test_partida_acaba_em_5_minutos() -> void:
	var m: Node = _mode({})
	if m == null:
		return
	var clock: Object = m.call(&"get_clock") as Object
	if not need_method(clock, "tick"):
		return
	Log.clear_buffer()
	clock.call(&"tick", Rules.MAX_MATCH_SECONDS - 0.5)
	assert_false(bool(m.call(&"is_match_over")))
	await wait_seconds(1.0)
	assert_true(bool(m.call(&"is_match_over")), "D-008: a partida deveria acabar em 5 min")
	assert_eq(Log.find("match", "ended").size(), 1, "falta log match/ended (uma vez)")


func test_d011_marcador_visivel_em_bronze_e_escondido_em_desafiante() -> void:
	for pair: Array in [["bronze", true], ["desafiante", false]]:
		var m: Node = _mode({"elo": pair[0]})
		if m == null:
			return
		await wait_physics_frames(2)
		var mk: Node3D = (m.call(&"get_player") as Node).get_node_or_null("RangeMarker") as Node3D
		assert_not_null(mk, "contrato: falta Player/RangeMarker")
		if mk != null:
			assert_eq(mk.is_visible_in_tree(), pair[1], "marcador em %s" % pair[0])
