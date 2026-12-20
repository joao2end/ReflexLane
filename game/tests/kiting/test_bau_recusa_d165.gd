extends "res://tests/_support/contract_test.gd"
## D-165: tentar abrir um bau pago (tecla G ou clique) sem ouro suficiente mostra o motivo no bau: texto
## "Faltam N de ouro" no mundo por denied_feedback_s, tremor do modelo e som de recusa. Nunca em bau gratis,
## aberto, abertura bem-sucedida ou de longe. Contrato: tests/CONTRATO_bau_recusa_d165.md.

const I := preload("res://tests/_support/itens_d158.gd")
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const API: PackedStringArray = ["get_gold", "add_gold", "get_chests", "get_chest_price", "open_chest", "open_nearest",
	"spawn_chest", "get_chest_node", "get_chest_label", "get_denied_feedback", "get_denied_label",
	"is_chest_shaking", "get_chest_shake_offset"]
const FPS: float = 60.0


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _step(int(ceil(s * FPS)))


func _params() -> Resource:
	if not ResourceLoader.exists(I.PARAMS):
		fail_test("falta %s" % I.PARAMS)
		return null
	return load(I.PARAMS)


func _pnum(prop: String) -> float:
	var p: Resource = _params()
	if p == null or not need_prop(p, prop):
		return -1.0
	return float(p.get(prop))


func _sound() -> String:
	var p: Resource = _params()
	if p == null or not need_prop(p, "denied_sound"):
		return ""
	return str(p.get("denied_sound"))


func _loot_in() -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [], "enemies_passive": true,
		"map_seed": 1001, "loot": true, "pickup_drop_chance": 0.0, "item_drop_chance": 0.0, "elite_chance": 0.0,
		"elite_chest_chance": 0.0, "chest_count": 0, "unlocked_items": Array(I.ids())}
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await _step(3)
	var l: Node = m.call(&"get_loot") as Node
	if l == null:
		fail_test("get_loot() devolveu null")
		return null
	for meth: String in API:
		if not need_method(l, meth):
			return null
	return l


## Um bau pago ao lado da heroina.
func _paid(l: Node, dx: float = 0.8) -> int:
	var m: Node = l.get_parent()
	var at: Vector3 = (m.call(&"get_player") as Node3D).global_position
	return int(l.call(&"spawn_chest", at.x + dx, at.z, false, "comum"))


func _fb(l: Node, i: int) -> Dictionary:
	return l.call(&"get_denied_feedback", i) as Dictionary


func _price(l: Node) -> int:
	return int(l.call(&"get_chest_price"))


func _vis(l: Node, i: int) -> bool:
	return bool(_fb(l, i).get("visible", false))


func test_dados_da_recusa() -> void:
	var feedback: float = _pnum("denied_feedback_s")
	assert_between(feedback, 1.0, 2.0, "denied_feedback_s em torno de 1,5 s")
	var shake: float = _pnum("denied_shake_s")
	assert_gt(shake, 0.0, "denied_shake_s > 0")
	assert_lt(shake, feedback, "o tremor acaba antes do texto sumir")
	var amp: float = _pnum("denied_shake_amp")
	assert_gt(amp, 0.0, "denied_shake_amp > 0")
	assert_lte(amp, 0.5, "denied_shake_amp <= 0,5 m")
	var snd: String = _sound()
	assert_ne(snd, "", "denied_sound nomeado nos dados")
	assert_true(Sfx.has_event(snd), "denied_sound '%s' e um evento existente do Sfx" % snd)


func test_g_sem_ouro_mostra_faltam_n() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var i: int = _paid(l)
	assert_false(_vis(l, i), "antes de tentar: sem aviso")
	l.call(&"add_gold", 7.6)
	var price: int = _price(l)
	assert_false(bool(l.call(&"open_nearest")), "G sem ouro suficiente nao abre")
	var fb: Dictionary = _fb(l, i)
	assert_true(bool(fb.get("visible", false)), "aviso visivel apos a recusa")
	assert_eq(str(fb.get("text", "")), "Faltam %d de ouro" % (price - 7), "N = preco - piso(ouro)")
	assert_gt(float(fb.get("remaining", 0.0)), 0.0, "remaining > 0 enquanto visivel")
	var lab: Label3D = l.call(&"get_denied_label", i) as Label3D
	assert_not_null(lab, "get_denied_label devolve um Label3D")
	if lab != null:
		assert_true(lab.visible, "o Label3D esta visivel")
		assert_eq(lab.text, str(fb.get("text", "")), "texto do Label3D = texto do dicionario")
		assert_ne(lab, l.call(&"get_chest_label", i), "nao e o rotulo de preco")
		var node: Node3D = l.call(&"get_chest_node", i) as Node3D
		assert_gt(lab.global_position.y, node.global_position.y, "o texto fica acima do bau")
		assert_lte(lab.global_position.distance_to(node.global_position), 4.0, "e perto do bau (mundo)")
	assert_eq(int(l.call(&"get_gold")), 7, "nada cobrado")


func test_tecla_interact_pelo_input_mostra_o_aviso() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var i: int = _paid(l)
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	l.call(&"_input", ev)
	assert_true(_vis(l, i), "G (acao interact) sem ouro mostra o aviso")
	assert_eq(str(_fb(l, i).get("text", "")), "Faltam %d de ouro" % _price(l), "com 0 de ouro falta o preco inteiro")


func test_open_chest_do_clique_tambem_mostra() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var i: int = _paid(l)
	assert_false(bool(l.call(&"open_chest", i)), "recusado")
	assert_true(_vis(l, i), "o caminho do clique mostra o aviso")


func test_aviso_some_depois_do_tempo() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var feedback: float = _pnum("denied_feedback_s")
	var i: int = _paid(l)
	l.call(&"open_nearest")
	await _secs(feedback * 0.5)
	assert_true(_vis(l, i), "na metade do tempo ainda visivel")
	await _secs(feedback * 0.5 + 0.3)
	var fb: Dictionary = _fb(l, i)
	assert_false(bool(fb.get("visible", true)), "depois de denied_feedback_s some")
	assert_eq(float(fb.get("remaining", 1.0)), 0.0, "remaining 0")
	var lab: Label3D = l.call(&"get_denied_label", i) as Label3D
	assert_not_null(lab, "rotulo existe")
	if lab != null:
		assert_false(lab.visible, "Label3D escondido")


func test_nova_recusa_reinicia_o_tempo_e_o_texto() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var feedback: float = _pnum("denied_feedback_s")
	var i: int = _paid(l)
	l.call(&"open_nearest")
	await _secs(feedback * 0.8)
	l.call(&"add_gold", 5.0)
	l.call(&"open_nearest")
	assert_eq(str(_fb(l, i).get("text", "")), "Faltam %d de ouro" % (_price(l) - 5), "texto refeito com o ouro novo")
	await _secs(feedback * 0.5)
	assert_true(_vis(l, i), "o tempo reiniciou: 0,8 + 0,5 do tempo ainda visivel")


func test_tremor_e_volta_exato() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var shake: float = _pnum("denied_shake_s")
	var amp: float = _pnum("denied_shake_amp")
	var i: int = _paid(l)
	var node: Node3D = l.call(&"get_chest_node", i) as Node3D
	var home: Vector3 = node.global_position
	assert_false(bool(l.call(&"is_chest_shaking", i)), "parado antes")
	assert_eq(l.call(&"get_chest_shake_offset", i), Vector3.ZERO, "sem deslocamento antes")
	l.call(&"open_nearest")
	assert_true(bool(l.call(&"is_chest_shaking", i)), "tremendo logo apos a recusa")
	var peak: float = 0.0
	var vertical: float = 0.0
	for k: int in int(ceil(shake * FPS)) + 3:
		await get_tree().physics_frame
		var off: Vector3 = l.call(&"get_chest_shake_offset", i) as Vector3
		peak = maxf(peak, Vector3(off.x, 0.0, off.z).length())
		vertical = maxf(vertical, absf(off.y))
	assert_gt(peak, 0.0, "o modelo se deslocou na horizontal durante o tremor")
	assert_lte(peak, amp + 0.0001, "sem passar de denied_shake_amp")
	assert_eq(vertical, 0.0, "sem deslocamento vertical")
	assert_false(bool(l.call(&"is_chest_shaking", i)), "o tremor acabou depois de denied_shake_s")
	assert_eq(l.call(&"get_chest_shake_offset", i), Vector3.ZERO, "volta exatamente a posicao original")
	assert_eq(node.global_position, home, "o no do bau nao saiu do lugar")


func test_som_de_recusa() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var snd: String = _sound()
	var i: int = _paid(l)
	Log.clear_buffer()
	l.call(&"open_nearest")
	assert_eq(Log.find("sfx", snd).size(), 1, "uma recusa toca '%s' uma vez" % snd)
	l.call(&"open_chest", i)
	assert_eq(Log.find("sfx", snd).size(), 2, "cada recusa toca o som")
	assert_gt(Log.find("loot", "chest_denied").size(), 0, "o log chest_denied continua")


func test_bau_gratis_nunca_mostra() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var at: Vector3 = (l.get_parent().call(&"get_player") as Node3D).global_position
	var i: int = int(l.call(&"spawn_chest", at.x + 0.8, at.z, true, "comum"))
	Log.clear_buffer()
	assert_true(bool(l.call(&"open_chest", i)), "o gratis abre sem ouro")
	assert_false(_vis(l, i), "bau gratis nao mostra aviso")
	assert_false(bool(l.call(&"is_chest_shaking", i)), "nem treme")
	assert_eq(Log.find("sfx", _sound()).size(), 0, "nem toca o som")


func test_abertura_com_ouro_apaga_o_aviso_e_aberto_nao_mostra() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var i: int = _paid(l)
	l.call(&"open_nearest")
	assert_true(_vis(l, i), "pre-condicao: aviso visivel")
	l.call(&"add_gold", float(_price(l)))
	assert_true(bool(l.call(&"open_nearest")), "com ouro abre")
	assert_false(_vis(l, i), "abrir apaga o aviso na hora")
	var lab: Label3D = l.call(&"get_denied_label", i) as Label3D
	assert_not_null(lab, "rotulo existe")
	if lab != null:
		assert_false(lab.visible, "Label3D escondido")
	assert_false(bool(l.call(&"open_chest", i)), "aberto nao abre de novo")
	assert_false(_vis(l, i), "bau aberto nunca mostra o aviso")
	assert_false(bool(l.call(&"is_chest_shaking", i)), "nem treme")


func test_sucesso_nao_toca_o_som_de_recusa() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var i: int = _paid(l)
	l.call(&"add_gold", float(_price(l)))
	Log.clear_buffer()
	assert_true(bool(l.call(&"open_chest", i)), "abre")
	assert_false(_vis(l, i), "sem aviso")
	assert_ne(_sound(), "", "denied_sound definido")
	assert_eq(Log.find("sfx", _sound()).size(), 0, "sem som de recusa no sucesso")


func test_de_longe_nao_mostra() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var at: Vector3 = (l.get_parent().call(&"get_player") as Node3D).global_position
	var far: float = _pnum("chest_open_radius") + 6.0
	var i: int = int(l.call(&"spawn_chest", at.x + far, at.z, false, "comum"))
	assert_false(bool(l.call(&"open_chest", i)), "longe nao abre")
	assert_false(_vis(l, i), "tentativa de longe nao mostra aviso")
	assert_false(bool(l.call(&"is_chest_shaking", i)), "nem treme")
	assert_ne(l.call(&"get_denied_label", i), null, "mas o rotulo do aviso ja existe")


func test_avisos_sao_por_bau() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var a: int = _paid(l, 0.8)
	var b: int = _paid(l, -0.8)
	l.call(&"open_chest", a)
	assert_true(_vis(l, a), "o bau tentado mostra")
	assert_false(_vis(l, b), "o outro nao")
	assert_false(bool(l.call(&"is_chest_shaking", b)), "o outro nao treme")
	assert_ne(l.call(&"get_denied_label", a), l.call(&"get_denied_label", b), "um rotulo por bau")


func test_sem_alocacao_por_recusa() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	var i: int = _paid(l)
	var lab0: Label3D = l.call(&"get_denied_label", i) as Label3D
	assert_not_null(lab0, "o rotulo do aviso existe desde que o bau existe (nao e criado na recusa)")
	var n0: int = _count(l)
	for k: int in 12:
		l.call(&"open_nearest")
		await _step(2)
	assert_eq(_count(l), n0, "nenhum no novo na arvore do Loot apos 12 recusas")
	assert_eq(l.call(&"get_denied_label", i), lab0, "o mesmo Label3D reaproveitado")


func _count(n: Node) -> int:
	var c: int = 1
	for ch: Node in n.get_children():
		c += _count(ch)
	return c


func test_indice_invalido() -> void:
	var l: Node = await _loot_in()
	if l == null:
		return
	for bad: int in [-1, 99]:
		var fb: Dictionary = _fb(l, bad)
		assert_false(bool(fb.get("visible", true)), "indice %d: invisivel" % bad)
		assert_eq(str(fb.get("text", "x")), "", "indice %d: texto vazio" % bad)
		assert_null(l.call(&"get_denied_label", bad), "indice %d: sem rotulo" % bad)
		assert_false(bool(l.call(&"is_chest_shaking", bad)), "indice %d: sem tremor" % bad)
