extends "res://tests/_support/contract_test.gd"
## D-121: cada slot da barra mostra o icone da habilidade (no `Icone`), o escurecimento da
## recarga fica por cima, a troca de kit (D-116) muda o icone pelos mesmos dados e a
## atualizacao nao aloca por frame. Contrato: tests/CONTRATO_icones_habilidades.md.
## D-137 (prevista aprovada em 2026-12-18): no HUD o icone e a versao VERDE do icone dos dados
## (mesma silhueta, tons da heroina), e a recarga virou uma varredura radial ('Recarga' e um
## TextureProgressBar) em vez do ColorRect que descia; o nome da habilidade saiu da tela.
## Contrato: tests/CONTRATO_hud_d137.md.

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/icones_habilidades.tres"
const H := preload("res://tests/_support/hud_d137.gd")
## Silhueta igual a do icone dos dados (IoU das mascaras de alfa) e fracao de pixels verdes.
const SILHOUETTE_MIN: float = 0.90
const GREEN_MIN_FRAC: float = 0.90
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


## D-137: o icone do slot e o icone `expected` dos dados recolorido em verde (mesma silhueta).
func _assert_icon_from(ic: TextureRect, expected: Texture2D, what: String) -> void:
	var iou: float = H.silhouette_iou(ic.texture, expected)
	assert_gte(iou, SILHOUETTE_MIN, "%s: silhueta do icone dos dados (IoU %.2f)" % [what, iou])
	var rep: Dictionary = H.green_report(ic.texture, ic.modulate * ic.self_modulate)
	assert_gte(float(rep["green_frac"]), GREEN_MIN_FRAC, "%s: icone em tons de verde (D-137)" % what)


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
		_assert_icon_from(ic, d.call(&"get_texture", SLOT_IDS[s]) as Texture2D, "icone do slot %s vem dos dados" % s)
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
	# D-137: o nome saiu da tela (menos texto); a tecla fica num chip creme que nao cobre o icone.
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
	var key_found: bool = false
	for n: Node in slot.find_children("*", "Label", true, false):
		var l: Label = n as Label
		if l.text == "Q" and l.is_visible_in_tree():
			key_found = true
			assert_false(r.intersects(l.get_global_rect()), "o icone cobre a tecla 'Q'")
		if l.text == "Deslize":
			assert_false(l.is_visible_in_tree(), "D-137: o nome 'Deslize' nao aparece no slot")
	assert_true(key_found, "achou o rotulo visivel da tecla")


## D-137: a recarga e uma varredura radial ('Recarga', TextureProgressBar) por cima do icone.
func _sweep(slot: Control) -> TextureProgressBar:
	var ov: TextureProgressBar = slot.get_node_or_null("Recarga") as TextureProgressBar
	if ov == null:
		fail_test("falta o TextureProgressBar 'Recarga' (varredura da recarga, D-137) no slot")
	return ov


func _sweep_ratio(ov: TextureProgressBar) -> float:
	if not ov.is_visible_in_tree():
		return 0.0
	return (ov.value - ov.min_value) / maxf(ov.max_value - ov.min_value, 1e-6)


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
	var ov: TextureProgressBar = _sweep(slot)
	if ov == null:
		return
	assert_gt(ov.get_index(), ic.get_index(), "Recarga desenha depois (por cima) do Icone")
	assert_almost_eq(_sweep_ratio(ov), 0.0, 0.001, "pronto: sem varredura")
	p.call(&"cast_r")
	await wait_physics_frames(3)
	var ratio: float = float(slot.call(&"get_cooldown_ratio"))
	assert_gt(ratio, 0.5, "R em recarga")
	assert_almost_eq(_sweep_ratio(ov), ratio, 0.05, "varredura segue a recarga")
	assert_true(ov.get_global_rect().intersects(ic.get_global_rect()), "varredura cobre o icone")
	assert_true(ic.is_visible_in_tree(), "icone continua visivel sob a varredura")


func test_overlay_some_quando_a_habilidade_fica_pronta() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var slot: Control = _slot(m, "q")
	var p: Node = m.call(&"get_player") as Node
	if slot == null or p == null:
		return
	var ov: TextureProgressBar = _sweep(slot)
	if ov == null:
		return
	p.call(&"cast_q", p.global_position + Vector3(2, 0, 0))
	await wait_physics_frames(3)
	assert_gt(_sweep_ratio(ov), 0.0, "Q em recarga mostra a varredura")
	await wait_seconds(float(p.call(&"cooldown_duration", "q")) + 0.5)
	assert_true(bool(slot.call(&"is_ready")), "Q pronta de novo")
	assert_almost_eq(_sweep_ratio(ov), 0.0, 0.001, "pronta: varredura limpa")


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
	_assert_icon_from(ic, d.call(&"get_texture", "flash") as Texture2D, "Q passa a mostrar o icone do flash")
	assert_lt(H.silhouette_iou(ic.texture, d.call(&"get_texture", "deslize") as Texture2D), SILHOUETTE_MIN,
		"o icone mudou de fato (nao e mais o do deslize)")
	slot.call(&"set_ability", "deslize", "Deslize")
	_assert_icon_from(ic, d.call(&"get_texture", "deslize") as Texture2D, "volta ao icone do deslize")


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
	_assert_icon_from(ic, d.call(&"get_texture", "id_que_nao_existe") as Texture2D, "cai no generico")
	slot.call(&"set_ability", "", "Vazia")
	_assert_icon_from(ic, d.call(&"get_texture", "") as Texture2D, "id vazio tambem")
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
	_assert_icon_from(ic, custom.call(&"get_texture", "curar") as Texture2D, "id novo resolvido pelo recurso do slot")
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
