extends "res://tests/_support/contract_test.gd"
## D-121: cada slot da barra mostra o icone da habilidade (no `Icone`), o escurecimento da
## recarga fica por cima, a troca de kit (D-116) muda o icone pelos mesmos dados e a
## atualizacao nao aloca por frame. Contrato: tests/CONTRATO_icones_habilidades.md.

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/icones_habilidades.tres"
const SLOT_IDS: Dictionary = {
	"q": "deslize", "w": "correnteza", "e": "escudo_mare", "r": "hora_cheia", "d": "flash", "f": "curar",
}


func _kiting() -> Node:
	return spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})


func _slot(m: Node, s: String) -> Control:
	if not need_method(m, "get_hud"):
		return null
	var h: Node = m.call(&"get_hud") as Node
	if h == null or not need_method(h, "get_slot"):
		return null
	var n: Control = h.call(&"get_slot", s) as Control
	if n == null:
		fail_test("falta o slot %s" % s)
	return n


func _icone(slot: Control) -> TextureRect:
	var t: TextureRect = slot.get_node_or_null("Icone") as TextureRect
	if t == null:
		fail_test("o slot %s nao tem o TextureRect 'Icone'" % slot.name)
	return t


func _data() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("falta %s" % DATA)
		return null
	return load(DATA) as Resource


func test_cada_slot_tem_icone_da_sua_habilidade() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var d: Resource = _data()
	if d == null:
		return
	for s: String in SLOT_IDS:
		var slot: Control = _slot(m, s)
		if slot == null:
			return
		var ic: TextureRect = _icone(slot)
		if ic == null:
			return
		if not need_method(slot, "get_ability_id"):
			return
		assert_eq(str(slot.call(&"get_ability_id")), str(SLOT_IDS[s]), "id do slot %s" % s)
		assert_not_null(ic.texture, "icone sem textura no slot %s" % s)
		assert_same(ic.texture, d.call(&"get_texture", SLOT_IDS[s]), "icone do slot %s vem dos dados" % s)
		assert_eq(ic.mouse_filter, Control.MOUSE_FILTER_IGNORE, "icone nao toma o mouse")
		assert_true(ic.is_visible_in_tree(), "icone visivel no slot %s" % s)
		assert_true(slot.get_global_rect().encloses(ic.get_global_rect()), "icone dentro do slot %s" % s)


func test_icones_dos_seis_slots_sao_diferentes() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var seen: Array = []
	for s: String in SLOT_IDS:
		var slot: Control = _slot(m, s)
		if slot == null:
			return
		var ic: TextureRect = _icone(slot)
		if ic == null:
			return
		assert_false(seen.has(ic.texture), "slot %s repete o icone de outro" % s)
		seen.append(ic.texture)


func test_icone_nao_cobre_tecla_nem_nome() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var slot: Control = _slot(m, "q")
	if slot == null:
		return
	var ic: TextureRect = _icone(slot)
	if ic == null:
		return
	var r: Rect2 = ic.get_global_rect()
	var checked: int = 0
	for c: Node in slot.get_children():
		var l: Label = c as Label
		if l != null and (l.text == "Deslize" or l.text == "Q"):
			checked += 1
			assert_false(r.intersects(l.get_global_rect()), "o icone cobre o rotulo '%s'" % l.text)
	assert_eq(checked, 2, "achou o rotulo da tecla e o do nome")


func test_escurecimento_da_recarga_fica_por_cima_do_icone() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var slot: Control = _slot(m, "r")
	var p: Node = m.call(&"get_player") as Node
	if slot == null or p == null:
		return
	var ic: TextureRect = _icone(slot)
	if ic == null:
		return
	var ov: ColorRect = slot.get_node_or_null("Recarga") as ColorRect
	if ov == null:
		fail_test("falta o ColorRect 'Recarga' (overlay de recarga) no slot")
		return
	assert_gt(ov.get_index(), ic.get_index(), "Recarga desenha depois (por cima) do Icone")
	assert_gt(ov.color.a, 0.0, "overlay com alfa")
	assert_almost_eq(ov.anchor_bottom, 0.0, 0.001, "pronto: overlay sem altura")
	p.call(&"cast_r")
	await wait_physics_frames(3)
	var ratio: float = float(slot.call(&"get_cooldown_ratio"))
	assert_gt(ratio, 0.5, "R em recarga")
	assert_almost_eq(ov.anchor_bottom, ratio, 0.05, "overlay segue a recarga")
	assert_true(ov.get_global_rect().intersects(ic.get_global_rect()), "overlay cobre o icone")
	assert_true(ic.is_visible_in_tree(), "icone continua visivel sob o overlay")


func test_overlay_some_quando_a_habilidade_fica_pronta() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var slot: Control = _slot(m, "q")
	var p: Node = m.call(&"get_player") as Node
	if slot == null or p == null:
		return
	var ov: ColorRect = slot.get_node_or_null("Recarga") as ColorRect
	if ov == null:
		fail_test("falta o ColorRect 'Recarga' (overlay de recarga) no slot")
		return
	p.call(&"cast_q", p.global_position + Vector3(2, 0, 0))
	await wait_physics_frames(3)
	assert_gt(ov.anchor_bottom, 0.0, "Q em recarga escurece")
	await wait_seconds(float(p.call(&"cooldown_duration", "q")) + 0.5)
	assert_true(bool(slot.call(&"is_ready")), "Q pronta de novo")
	assert_almost_eq(ov.anchor_bottom, 0.0, 0.001, "pronta: overlay limpo")


func test_trocar_habilidade_troca_icone_pelos_dados() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var slot: Control = _slot(m, "q")
	var d: Resource = _data()
	if slot == null or d == null:
		return
	var ic: TextureRect = _icone(slot)
	if ic == null or not need_method(slot, "set_ability"):
		return
	slot.call(&"set_ability", "flash", "Nome de Armadura")
	assert_eq(str(slot.call(&"get_ability_id")), "flash")
	assert_same(ic.texture, d.call(&"get_texture", "flash"), "Q passa a mostrar o icone do flash")
	slot.call(&"set_ability", "deslize", "Deslize")
	assert_same(ic.texture, d.call(&"get_texture", "deslize"), "volta ao icone do deslize")


func test_id_desconhecido_cai_no_generico_sem_erro() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var slot: Control = _slot(m, "w")
	var d: Resource = _data()
	if slot == null or d == null:
		return
	var ic: TextureRect = _icone(slot)
	if ic == null or not need_method(slot, "set_ability"):
		return
	slot.call(&"set_ability", "habilidade_de_armadura_futura", "Futura")
	assert_not_null(ic.texture, "sem textura para id desconhecido")
	assert_same(ic.texture, d.call(&"get_texture", "id_que_nao_existe"), "cai no generico")
	slot.call(&"set_ability", "", "Vazia")
	assert_same(ic.texture, d.call(&"get_texture", ""), "id vazio tambem")
	await wait_physics_frames(2)
	assert_true(slot.is_inside_tree(), "slot continua vivo")


func test_recurso_de_icones_proprio_no_slot() -> void:
	# Armaduras (D-116) podem trazer o proprio mapa id -> arquivo pelo mesmo tipo de recurso.
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var slot: Control = _slot(m, "e")
	var d: Resource = _data()
	if slot == null or d == null:
		return
	var ic: TextureRect = _icone(slot)
	if ic == null or not need_method(slot, "set_ability"):
		return
	var custom: Resource = d.duplicate() as Resource
	var map: Dictionary = (d.get(&"icons") as Dictionary).duplicate()
	map["rajada_vento"] = map["curar"]
	custom.set(&"icons", map)
	slot.call(&"set_ability", "rajada_vento", "Rajada", custom)
	assert_same(ic.texture, custom.call(&"get_texture", "curar"), "id novo resolvido pelo recurso do slot")
	assert_eq(str(slot.call(&"get_ability_id")), "rajada_vento")


func test_atualizacao_da_barra_nao_aloca_por_frame() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var slot: Control = _slot(m, "r")
	var p: Node = m.call(&"get_player") as Node
	if slot == null or p == null:
		return
	var ic: TextureRect = _icone(slot)
	if ic == null:
		return
	p.call(&"cast_r")
	await wait_physics_frames(2)
	var tex: Texture2D = ic.texture
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for i: int in 300:
		slot._process(0.016)
	var after: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_eq(after, before, "o _process do slot nao pode criar objetos")
	assert_same(ic.texture, tex, "a textura nao e recriada")
