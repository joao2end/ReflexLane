extends "res://tests/_support/progressao_d158.gd"
## D-158 fase 1: espacos de arma. A montagem comeca com 1 espaco; o 2o e o 3o vem por numero de
## missoes concluidas e sao comprados na loja. A montagem so usa pecas compradas; o modo aceita ate
## 3 armas, a tecla 3 troca para a arma 3 e o HUD mostra as 3.
## Contrato: tests/CONTRATO_progressao_d158_f1.md, secoes "Espacos de arma" e "Montagem".

const LOADOUT_METHODS: PackedStringArray = ["setup", "get_armor", "select_armor", "get_weapons", "toggle_weapon",
	"get_weapon_slots", "confirm"]


func _loadout() -> Node:
	var s: Node = spawn_nav(LOADOUT_SCENE, null, {"level": "medio", "submode": "misto", "duration_s": 300.0})
	if s == null:
		return null
	for meth: String in LOADOUT_METHODS:
		if not need_method(s, meth):
			return null
	await step(1)
	return s


## Compra Arco e Besta e `slots` espacos extras (0, 1 ou 2) no save temporario.
func _own(slots: int) -> Object:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return null
	earn_and_buy(st, {"kills": 50}, "arco_longo")
	earn_and_buy(st, {"phase_won_any": 3}, "besta_rapida")
	if slots >= 1:
		complete_missions(st, SLOT_MISSIONS[0])
		assert_true(bool(st.call(&"buy", "slot_2")), "apoio: compra o 2o espaco")
	if slots >= 2:
		complete_missions(st, SLOT_MISSIONS[1])
		assert_true(bool(st.call(&"buy", "slot_3")), "apoio: compra o 3o espaco")
	return st


func _name_button(root: Node, item_name: String) -> Button:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.contains(item_name):
			return b
	fail_test("montagem: falta o botao de '%s'" % item_name)
	return null


func test_save_novo_montagem_com_1_espaco() -> void:
	var s: Node = await _loadout()
	if s == null:
		return
	assert_eq(int(s.call(&"get_weapon_slots")), 1, "D-158: a montagem comeca com 1 espaco de arma")
	assert_eq(s.call(&"get_weapons") as Array, [DEFAULT_WEAPON])


func test_1_espaco_troca_a_arma_em_vez_de_somar() -> void:
	if _own(0) == null:
		return
	var s: Node = await _loadout()
	if s == null:
		return
	assert_false(bool(s.call(&"toggle_weapon", "arco_longo")), "D-158: 1 espaco cheio: a segunda arma e recusada")
	assert_eq(s.call(&"get_weapons") as Array, [DEFAULT_WEAPON])


func test_2o_espaco_comprado_aceita_duas() -> void:
	if _own(1) == null:
		return
	var s: Node = await _loadout()
	if s == null:
		return
	assert_eq(int(s.call(&"get_weapon_slots")), 2)
	assert_true(bool(s.call(&"toggle_weapon", "arco_longo")), "2 espacos: segunda arma aceita")
	assert_false(bool(s.call(&"toggle_weapon", "besta_rapida")), "2 espacos: terceira recusada")
	assert_eq(s.call(&"get_weapons") as Array, [DEFAULT_WEAPON, "arco_longo"])


func test_3o_espaco_leva_tres_armas_ao_modo() -> void:
	if _own(2) == null:
		return
	var s: Node = await _loadout()
	if s == null:
		return
	assert_eq(int(s.call(&"get_weapon_slots")), 3)
	assert_true(bool(s.call(&"toggle_weapon", "arco_longo")))
	assert_true(bool(s.call(&"toggle_weapon", "besta_rapida")), "3 espacos: terceira arma aceita")
	assert_eq(s.call(&"get_weapons") as Array, [DEFAULT_WEAPON, "arco_longo", "besta_rapida"])
	var got: Array[Node] = capture(s)
	s.call(&"confirm")
	adopt(got, true)
	await step(2)
	if got.size() != 1 or not mode_arsenal_api(got[0]):
		fail_test("confirm nao abriu o modo")
		return
	assert_eq(got[0].call(&"get_weapon_ids") as Array, [DEFAULT_WEAPON, "arco_longo", "besta_rapida"],
		"as 3 armas chegam a partida")
	var st: Object = shop_store(tmp_save)
	if st != null:
		assert_eq((st.call(&"loadout") as Dictionary).get("weapons", []) as Array,
			[DEFAULT_WEAPON, "arco_longo", "besta_rapida"], "montagem de 3 salva")


func test_peca_liberada_mas_nao_comprada_fica_travada_na_montagem() -> void:
	var st: Object = shop_store(tmp_save)
	var arco: Resource = weapon("arco_longo")
	if st == null or arco == null:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	var s: Node = await _loadout()
	if s == null:
		return
	var b: Button = _name_button(s, str(arco.get("name")))
	if b == null:
		return
	assert_true(b.disabled, "D-158: liberada na loja, ainda nao comprada: nao entra na montagem")
	assert_false(bool(s.call(&"toggle_weapon", "arco_longo")))
	var shown: String = b.text + "\n" + b.tooltip_text + "\n" + visible_text(s)
	assert_true(shown.contains("Loja"), "mostra que a peca esta a venda na Loja")


func test_modo_aceita_ate_3_armas() -> void:
	var m: Node = await arsenal_mode({"weapons": ["x", "arco_longo", "besta_rapida", "canhao_mare", "lanca_geada"]})
	if not mode_arsenal_api(m):
		return
	assert_eq(m.call(&"get_weapon_ids") as Array, ["arco_longo", "besta_rapida", "canhao_mare"],
		"D-158: ids desconhecidos saem; no maximo 3 (max_weapons)")


func test_tecla_3_troca_para_a_arma_3() -> void:
	assert_eq(int(Rules.KEY_ACTIONS.get("weapon_3", -1)), KEY_3, "D-158: tecla 3 = arma 3")
	assert_true(InputMap.has_action(&"weapon_3"), "acao weapon_3 no Input Map")
	var m: Node = await arsenal_mode({"weapons": ["arco_longo", "besta_rapida", "canhao_mare"]})
	var p: Node3D = hero(m)
	if p == null:
		return
	await press_key(KEY_3)
	assert_eq(str(p.call(&"get_weapon_id")), "canhao_mare", "tecla 3 = arma 3")
	assert_eq(int(p.call(&"get_weapon_slot")), 2)
	await press_key(KEY_1)
	assert_eq(str(p.call(&"get_weapon_id")), "arco_longo", "tecla 1 volta")
	p.call(&"select_weapon", 2)
	assert_eq(str(p.call(&"get_weapon_id")), "canhao_mare", "select_weapon(2)")


func test_com_duas_armas_a_tecla_3_nao_faz_nada() -> void:
	var m: Node = await arsenal_mode({"weapons": ["arco_longo", "besta_rapida"]})
	var p: Node3D = hero(m)
	if p == null:
		return
	await press_key(KEY_3)
	assert_eq(str(p.call(&"get_weapon_id")), "arco_longo", "sem arma 3: nada muda")


func test_hud_mostra_as_tres_armas() -> void:
	var m: Node = await arsenal_mode({"weapons": ["arco_longo", "besta_rapida", "canhao_mare"]})
	if m == null:
		return
	var slots: Control = m.find_child("WeaponSlots", true, false) as Control
	if slots == null:
		fail_test("WeaponSlots no HUD")
		return
	var txt: String = visible_text(slots)
	for id: String in ["arco_longo", "besta_rapida", "canhao_mare"]:
		var w: Resource = weapon(id)
		if w != null:
			assert_true(txt.contains(str(w.get("name"))), "WeaponSlots mostra %s (veio '%s')" % [id, txt])
	assert_true(txt.contains("3"), "WeaponSlots mostra a tecla 3")


func test_nome_da_tecla_3_nos_controles() -> void:
	var s: GDScript = load("res://src/ui/controles.gd") as GDScript
	if s == null:
		fail_test("controles.gd")
		return
	var names: Dictionary = s.get_script_constant_map().get("ACTION_NAMES", {}) as Dictionary
	assert_eq(str(names.get("weapon_3", "")), "Arma 3", "D-158: a tela de controles nomeia a tecla da arma 3")
