extends "res://tests/_support/contract_test.gd"
## D-082: os atiradores do Kiting atiram de mais longe. Em todo elo,
## `ranged_attack_range` >= 7 m, maior que o alcance do ataque basico da heroina
## (`player_attack_range`) e pelo menos 3 m menor que o raio de visao (D-075).
## E o atirador para e comeca a telegrafia no alcance configurado, nao mais perto.
## Contrato: tests/CONTRATO_inimigo_atirador.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const DIFFICULTY: String = "res://src/core/difficulty.gd"
const RANGED: String = "ranged"
## D-082: alcance minimo do atirador em todo elo (m).
const MIN_RANGE: float = 7.0
## D-082/D-075: o alcance fica pelo menos isto abaixo do raio de visao (m).
const VISION_MARGIN: float = 3.0
## Janela da distancia em que a telegrafia comeca: [alcance - ANTES, alcance + DEPOIS].
const START_BELOW: float = 0.5
const START_ABOVE: float = 0.1
## Elo do teste de comportamento.
const BEHAVIOUR_ELO: String = "ouro"
## Distancia extra (alem do alcance) em que o atirador nasce.
const SPAWN_EXTRA: float = 3.0


func _params(elo: String) -> Object:
	var s: GDScript = need_script(DIFFICULTY)
	if s == null:
		return null
	return s.call(&"params", elo) as Object


static func _ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- dados por elo (D-082) -------------------------------------------------

func test_alcance_do_atirador_em_todo_elo_segue_a_d082() -> void:
	for elo: String in Rules.ELOS:
		var p: Object = _params(elo)
		assert_not_null(p, "sem parametros para %s" % elo)
		if p == null:
			return
		for field: String in ["ranged_attack_range", "player_attack_range", "vision_radius"]:
			if not need_prop(p, field):
				return
		var r: float = num(p, "ranged_attack_range")
		var hero: float = num(p, "player_attack_range")
		var vision: float = num(p, "vision_radius")
		assert_gte(r, MIN_RANGE,
			"D-082 %s: ranged_attack_range (%.2f) precisa ser >= %.1f m" % [elo, r, MIN_RANGE])
		assert_gt(r, hero,
			"D-082 %s: ranged_attack_range (%.2f) precisa ser maior que player_attack_range (%.2f)" % [elo, r, hero])
		assert_lte(r, vision - VISION_MARGIN,
			"D-082 %s: ranged_attack_range (%.2f) precisa ser <= vision_radius (%.2f) - %.0f" % [elo, r, vision, VISION_MARGIN])


# --- comportamento (ouro) --------------------------------------------------

func test_atirador_comeca_a_telegrafia_no_alcance_configurado() -> void:
	var p: Object = _params(BEHAVIOUR_ELO)
	if p == null or not need_prop(p, "ranged_attack_range") or not need_prop(p, "enemy_move_speed"):
		return
	var r: float = num(p, "ranged_attack_range")
	var start: float = maxf(r, MIN_RANGE) + SPAWN_EXTRA
	var m: Node = spawn_mode(SCENE, {
		"elo": BEHAVIOUR_ELO, "player_pos": [0, 0, 0],
		"enemies": [{"pos": [start, 0, 0], "type": RANGED}],
	})
	if m == null or not need_method(m, "get_player") or not need_method(m, "get_enemies"):
		return
	var hero: Node3D = m.call(&"get_player") as Node3D
	var es: Array = m.call(&"get_enemies") as Array
	assert_eq(es.size(), 1, "um atirador no setup")
	if hero == null or es.size() != 1:
		return
	var s: Node3D = es[0] as Node3D
	if s == null or not need_method(s, "is_winding_up"):
		return
	var dist_at_start: float = -1.0
	var frames: int = int((start / num(p, "enemy_move_speed") + 3.0) * float(Engine.physics_ticks_per_second))
	for i: int in frames:
		await wait_physics_frames(1)
		if not is_instance_valid(s):
			break
		if bool(s.call(&"is_winding_up")):
			dist_at_start = _ground_dist(s.global_position, hero.global_position)
			break
	assert_gte(dist_at_start, 0.0, "o atirador deveria comecar a telegrafia")
	if dist_at_start < 0.0:
		return
	assert_gte(dist_at_start, MIN_RANGE - START_BELOW,
		"D-082: o atirador comeca a telegrafia a %.2f m; precisa ser de pelo menos %.1f m" % [dist_at_start, MIN_RANGE - START_BELOW])
	assert_between(dist_at_start, r - START_BELOW, r + START_ABOVE,
		"o atirador para no alcance configurado (%.2f m) para atirar, nao mais perto: comecou a %.2f m" % [r, dist_at_start])
