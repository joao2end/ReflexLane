extends "res://tests/_support/contract_test.gd"
## Integracao da cena do modo Kiting (D-003, D-006, D-010, D-011).

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
## D-134: a fase so termina quando o chefe cai (apoio que mata os comuns e o chefe).
const CHEFE := preload("res://tests/_support/chefe_d134.gd")


func _mode(elo: String = "bronze") -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": elo})
	if m == null:
		return null
	for meth: String in ["get_player", "get_enemies", "get_run"]:
		if not need_method(m, meth):
			return null
	return m


func _player(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _enemies(m: Node) -> Array:
	return m.call(&"get_enemies") as Array


func test_cena_tem_camera_isometrica() -> void:
	var m: Node = _mode()
	if m == null:
		return
	await wait_physics_frames(2)
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	assert_not_null(cam, "D-003: falta camera 3D")
	if cam != null:
		# Camera looks along -Z: forward = -basis.z, so "down" = -forward.y = basis.z.y.
		var down: float = cam.global_basis.z.y
		assert_between(down, 0.3, 0.95, "D-003: camera deveria olhar inclinada para baixo")


func test_fase_1_comeca_com_1_inimigo() -> void:
	var m: Node = _mode()
	if m == null:
		return
	await wait_physics_frames(5)
	assert_eq(_enemies(m).size(), 1)


func test_inimigo_persegue_jogador_parado() -> void:
	var m: Node = _mode()
	if m == null:
		return
	await wait_physics_frames(5)
	var p: Node3D = _player(m)
	var es: Array = _enemies(m)
	if p == null or es.is_empty():
		fail_test("sem jogador ou inimigo")
		return
	var e: Node3D = es[0] as Node3D
	var d0: float = e.global_position.distance_to(p.global_position)
	await wait_seconds(1.0)
	var d1: float = e.global_position.distance_to(p.global_position)
	assert_lt(d1, d0, "o inimigo deveria se aproximar do jogador")


func test_d023_ficar_parado_leva_acerto_e_a_fase_recomeca() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var run: Object = m.call(&"get_run") as Object
	if run == null:
		fail_test("get_run() devolveu null")
		return
	Log.clear_buffer()
	await wait_until(func() -> bool: return int(run.get("hits_taken")) >= 1, 10.0)
	assert_gte(int(run.get("hits_taken")), 1, "parado, o jogador deveria levar um acerto")
	assert_eq(str(run.get("state")), "running", "D-023: acerto nao encerra a partida")
	assert_eq(int(run.get("phase")), 1)
	assert_gte(Log.find("combat", "hit_taken").size(), 1, "falta log combat/hit_taken")
	assert_gte(Log.find("kiting", "phase_restarted").size(), 1, "falta log kiting/phase_restarted")
	await wait_physics_frames(3)
	assert_eq(_enemies(m).size(), 1, "a fase recomeca com o mesmo numero de inimigos")


func test_d037_reinicio_volta_o_personagem_ao_estado_inicial() -> void:
	var m: Node = _mode()
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = _player(m)
	var run: Object = m.call(&"get_run") as Object
	if p == null or run == null or not need_method(p, "command_move") or not need_prop(p, "hp") or not need_prop(p, "max_hp"):
		return
	var start: Vector3 = p.global_position
	p.call(&"command_move", start + Vector3(2.5, 0.0, 0.0))
	await wait_until(func() -> bool: return int(run.get("hits_taken")) >= 1, 10.0)
	assert_gte(int(run.get("hits_taken")), 1, "o jogador deveria levar um acerto")
	await wait_physics_frames(2)
	assert_almost_eq(p.global_position.distance_to(start), 0.0, 0.3, "D-037: o personagem volta a posicao inicial da fase")
	assert_almost_eq(num(p, "hp"), num(p, "max_hp"), 0.001, "D-037: o personagem volta com a vida cheia")
	await wait_physics_frames(30)
	assert_almost_eq(p.global_position.distance_to(start), 0.0, 0.3, "D-037: o comando de mover pendente deveria ser cancelado")


func test_matar_inimigos_da_fase_avanca_para_2_inimigos() -> void:
	var m: Node = _mode()
	if m == null:
		return
	await wait_physics_frames(5)
	var run: Object = m.call(&"get_run") as Object
	# D-134: matar os comuns chama o chefe; a fase 2 so comeca com ele derrubado.
	await CHEFE.clear_phase(get_tree(), m)
	await wait_until(func() -> bool: return int(run.get("phase")) == 2 and _enemies(m).size() == 2, 3.0)
	assert_eq(int(run.get("phase")), 2)
	assert_eq(_enemies(m).size(), 2)


## D-131 (substitui "visivel em bronze"): o circulo de alcance fica escondido por padrao em todo
## elo e so aparece com o A armado (tests/hud/test_alcance_so_com_a_d131.gd cobre o ciclo todo).
func test_d131_marcador_de_alcance_escondido_por_padrao_em_bronze() -> void:
	var m: Node = _mode("bronze")
	if m == null:
		return
	await wait_physics_frames(2)
	var mk: Node3D = _player(m).get_node_or_null("RangeMarker") as Node3D
	assert_not_null(mk, "contrato: falta Player/RangeMarker")
	if mk != null:
		assert_false(mk.is_visible_in_tree(), "D-131: sem o A, o alcance nao aparece (nem em bronze)")


func test_d011_marcador_de_alcance_escondido_em_desafiante() -> void:
	var m: Node = _mode("desafiante")
	if m == null:
		return
	await wait_physics_frames(2)
	var mk: Node3D = _player(m).get_node_or_null("RangeMarker") as Node3D
	assert_not_null(mk, "contrato: falta Player/RangeMarker")
	if mk != null:
		assert_false(mk.is_visible_in_tree())
