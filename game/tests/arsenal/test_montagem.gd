extends "res://tests/_support/progressao_d158.gd"
## D-116 etapa A: tela de montagem antes da partida do Kiting (1 armadura + ate 2 armas liberadas),
## o botao Jogar do menu abrindo a montagem, e a montagem chegando ao modo (Flow).
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Montagem e Flow".
## D-158 (emenda): desbloquear e comprar na loja e a montagem comeca com 1 espaco de arma. Estes
## testes da D-116 partem de um save da D-116 (formato 2), que a migracao da D-158 deixa com o que as
## missoes liberavam desbloqueado e com 2 espacos (tests/CONTRATO_progressao_d158_f1.md).

const LOADOUT_METHODS: PackedStringArray = ["setup", "get_armor", "select_armor", "get_weapons", "toggle_weapon",
	"confirm", "back"]


func _loadout(setup: Dictionary = {"level": "medio", "submode": "misto", "duration_s": 300.0}) -> Node:
	var s: Node = spawn_nav(LOADOUT_SCENE, null, setup)
	if s == null:
		return null
	for meth: String in LOADOUT_METHODS:
		if not need_method(s, meth):
			return null
	await step(1)
	return s


func _unlock(stats: Dictionary) -> void:
	# D-158: save da D-116 com estes contadores (migra: liberado = desbloqueado, 2 espacos).
	legacy_unlock(tmp_save, stats)


func _name_button(root: Node, item_name: String) -> Button:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.contains(item_name):
			return b
	fail_test("montagem: falta o botao de '%s'" % item_name)
	return null


func test_save_novo_so_traje_e_jato_habilitados() -> void:
	var s: Node = await _loadout()
	var a: Resource = arsenal()
	if s == null or a == null:
		return
	for v: Variant in (a.get("armors") as Array):
		var r: Resource = v as Resource
		var b: Button = _name_button(s, str(r.get("name")))
		if b == null:
			continue
		assert_true(b.is_visible_in_tree(), "%s aparece (mesmo travada)" % r.get("id"))
		assert_eq(b.disabled, str(r.get("id")) != DEFAULT_ARMOR, "%s habilitada so se liberada" % r.get("id"))
	for v: Variant in (a.get("weapons") as Array):
		var w: Resource = v as Resource
		var b: Button = _name_button(s, str(w.get("name")))
		if b == null:
			continue
		assert_true(b.is_visible_in_tree(), "%s aparece (mesmo travada)" % w.get("id"))
		assert_eq(b.disabled, str(w.get("id")) != DEFAULT_WEAPON, "%s habilitada so se liberada" % w.get("id"))
	assert_eq(str(s.call(&"get_armor")), DEFAULT_ARMOR)
	assert_eq(s.call(&"get_weapons") as Array, [DEFAULT_WEAPON])


func test_item_travado_mostra_a_missao_que_libera() -> void:
	var s: Node = await _loadout()
	if s == null:
		return
	for pair: Array in [["arco_longo", "abates_50"], ["armadura_vento", "quase_40"], ["lanca_geada", "survivor_6min"]]:
		var w: Resource = weapon(str(pair[0])) if WEAPON_IDS.has(str(pair[0])) else armor(str(pair[0]))
		var mi: Resource = mission(str(pair[1]))
		if w == null or mi == null:
			continue
		var b: Button = _name_button(s, str(w.get("name")))
		if b == null:
			continue
		var shown: String = b.text + "\n" + b.tooltip_text + "\n" + visible_text(s)
		assert_true(shown.contains(str(mi.get("name"))),
			"%s travado mostra a missao '%s' (no botao, na dica ou na tela)" % [pair[0], mi.get("name")])


func test_abre_com_a_montagem_salva() -> void:
	_unlock({"kills": 50, "phase_won_any": 3, "survivor_seconds": 200.0})
	var st: Object = arsenal_store(tmp_save)
	if st == null:
		return
	assert_true(bool(st.call(&"set_loadout", "armadura_pedra", ["besta_rapida", "arco_longo"])))
	var s: Node = await _loadout()
	if s == null:
		return
	assert_eq(str(s.call(&"get_armor")), "armadura_pedra", "abre com a armadura salva")
	assert_eq(s.call(&"get_weapons") as Array, ["besta_rapida", "arco_longo"], "abre com as armas salvas, em ordem")


func test_regras_de_escolha() -> void:
	_unlock({"kills": 50, "phase_won_any": 3, "near_misses": 40})
	var s: Node = await _loadout()
	if s == null:
		return
	assert_false(bool(s.call(&"select_armor", "armadura_pedra")), "armadura travada: recusa")
	assert_eq(str(s.call(&"get_armor")), DEFAULT_ARMOR)
	assert_true(bool(s.call(&"select_armor", "armadura_vento")), "armadura liberada: aceita")
	assert_eq(str(s.call(&"get_armor")), "armadura_vento")
	assert_false(bool(s.call(&"toggle_weapon", "lanca_geada")), "arma travada: recusa")
	assert_true(bool(s.call(&"toggle_weapon", "arco_longo")), "segunda arma: aceita")
	assert_eq(s.call(&"get_weapons") as Array, [DEFAULT_WEAPON, "arco_longo"], "na ordem da escolha")
	assert_false(bool(s.call(&"toggle_weapon", "besta_rapida")), "terceira arma: recusa (maximo 2)")
	assert_true(bool(s.call(&"toggle_weapon", DEFAULT_WEAPON)), "tirar uma arma: aceita")
	assert_eq(s.call(&"get_weapons") as Array, ["arco_longo"])
	assert_false(bool(s.call(&"toggle_weapon", "arco_longo")), "nunca fica sem arma")
	assert_eq(s.call(&"get_weapons") as Array, ["arco_longo"])
	assert_true(bool(s.call(&"toggle_weapon", "besta_rapida")))
	assert_eq(s.call(&"get_weapons") as Array, ["arco_longo", "besta_rapida"])


func test_botoes_mudam_a_escolha() -> void:
	_unlock({"kills": 50})
	var s: Node = await _loadout()
	var arco: Resource = weapon("arco_longo")
	if s == null or arco == null:
		return
	var b: Button = _name_button(s, str(arco.get("name")))
	if b == null:
		return
	b.pressed.emit()
	await step(1)
	assert_true((s.call(&"get_weapons") as Array).has("arco_longo"), "apertar o botao da arma escolhe")


func test_confirmar_abre_o_kiting_com_a_montagem_e_salva() -> void:
	_unlock({"kills": 50, "phase_won_any": 3, "near_misses": 40})
	var s: Node = await _loadout({"level": "dificil", "submode": "range", "duration_s": 120.0})
	if s == null:
		return
	s.call(&"select_armor", "armadura_vento")
	s.call(&"toggle_weapon", DEFAULT_WEAPON)
	s.call(&"toggle_weapon", "besta_rapida")
	s.call(&"toggle_weapon", "arco_longo")
	var got: Array[Node] = capture(s)
	var ret: Node = s.call(&"confirm") as Node
	assert_eq(got.size(), 1, "confirm() emite scene_requested uma vez")
	if got.size() != 1:
		adopt(got)
		return
	assert_eq(ret, got[0], "confirm() devolve o mesmo no")
	var mode: Node = got[0]
	assert_eq(mode.scene_file_path, KITING)
	adopt(got, true)
	await step(2)
	if not mode_arsenal_api(mode):
		return
	assert_eq(str(mode.call(&"get_level")), "dificil", "nivel escolhido no menu")
	assert_eq(str(mode.call(&"get_submode")), "range", "submodo escolhido no menu")
	assert_almost_eq(float(mode.call(&"get_duration_s")), 120.0, EPS, "duracao escolhida no menu")
	assert_eq(str(mode.call(&"get_armor_id")), "armadura_vento", "armadura da montagem")
	assert_eq(mode.call(&"get_weapon_ids") as Array, ["besta_rapida", "arco_longo"], "armas da montagem")
	var p: Node3D = hero(mode)
	if p != null:
		assert_eq(str(p.call(&"get_weapon_id")), "besta_rapida", "comeca com a arma 1")
		assert_eq(str(p.call(&"get_armor_id")), "armadura_vento")
	var st: Object = arsenal_store(tmp_save)
	if st != null:
		var lo: Dictionary = st.call(&"loadout") as Dictionary
		assert_eq(str(lo.get("armor", "")), "armadura_vento", "montagem salva ao confirmar")
		assert_eq(lo.get("weapons", []) as Array, ["besta_rapida", "arco_longo"])


func test_confirmar_no_survivor_sem_duracao() -> void:
	var s: Node = await _loadout({"level": "medio", "submode": "survivor"})
	if s == null:
		return
	var got: Array[Node] = capture(s)
	s.call(&"confirm")
	adopt(got, true)
	await step(2)
	if got.size() != 1 or not need_method(got[0], "get_submode"):
		fail_test("confirm nao abriu o modo")
		return
	assert_eq(str(got[0].call(&"get_submode")), "survivor")


func test_melhoria_do_orbe_chega_ao_modo() -> void:
	_unlock({"phase_won_melee": 5, "phase_won_range": 5})
	var s: Node = await _loadout()
	if s == null:
		return
	s.call(&"toggle_weapon", "orbe_ricochete")
	var got: Array[Node] = capture(s)
	s.call(&"confirm")
	adopt(got, true)
	await step(2)
	if got.size() != 1 or not mode_arsenal_api(got[0]):
		return
	var lv: Dictionary = got[0].call(&"get_weapon_levels") as Dictionary
	assert_eq(int(lv.get("orbe_ricochete", 0)), 1, "nivel da melhoria vai para a partida")


func test_voltar_vai_ao_menu() -> void:
	var s: Node = await _loadout()
	if s == null:
		return
	var got: Array[Node] = capture(s)
	assert_true(press(s, ["Voltar"]), "botao Voltar")
	assert_eq(got.size(), 1)
	if got.size() == 1:
		assert_eq(got[0].scene_file_path, MENU, "Voltar abre o menu")
	adopt(got)


func test_botao_comecar_confirma() -> void:
	var s: Node = await _loadout()
	if s == null:
		return
	var got: Array[Node] = capture(s)
	assert_true(press(s, ["Começar", "Comecar"]), "botao Começar")
	assert_eq(got.size(), 1)
	if got.size() == 1:
		assert_eq(got[0].scene_file_path, KITING, "Começar abre o Kiting")
	adopt(got)


# --- menu -----------------------------------------------------------------------------

func test_jogar_no_menu_abre_a_montagem_com_as_escolhas() -> void:
	var m: Node = spawn_nav(MENU)
	if m == null or not need_method(m, "open_loadout"):
		return
	await step(1)
	m.call(&"select_level", "expert")
	m.call(&"select_submode", "melee")
	m.call(&"select_duration", 3)
	var got: Array[Node] = capture(m)
	assert_true(press(m, ["Jogar"]), "botao Jogar")
	assert_eq(got.size(), 1, "Jogar emite scene_requested uma vez")
	if got.size() != 1:
		adopt(got)
		return
	var s: Node = got[0]
	assert_eq(s.scene_file_path, LOADOUT_SCENE, "D-116: Jogar abre a montagem")
	adopt(got, true)
	await step(1)
	var got2: Array[Node] = capture(s)
	s.call(&"confirm")
	adopt(got2, true)
	await step(2)
	if got2.size() != 1:
		fail_test("a montagem nao abriu o modo")
		return
	var mode: Node = got2[0]
	assert_eq(str(mode.call(&"get_level")), "expert", "nivel do menu chega ao modo")
	assert_eq(str(mode.call(&"get_submode")), "melee", "submodo do menu chega ao modo")
	assert_almost_eq(float(mode.call(&"get_duration_s")), 180.0, EPS, "duracao do menu chega ao modo")


func test_start_do_menu_usa_a_montagem_salva() -> void:
	_unlock({"kills": 50})
	var st: Object = arsenal_store(tmp_save)
	if st == null:
		return
	st.call(&"set_loadout", DEFAULT_ARMOR, ["arco_longo", DEFAULT_WEAPON])
	var m: Node = spawn_nav(MENU)
	if m == null:
		return
	await step(1)
	var got: Array[Node] = capture(m)
	var node: Node = m.call(&"start") as Node
	adopt(got, true)
	await step(2)
	if node == null or not mode_arsenal_api(node):
		return
	assert_eq(node.call(&"get_weapon_ids") as Array, ["arco_longo", DEFAULT_WEAPON], "start() usa a montagem salva")


func test_jogar_de_novo_mantem_a_montagem() -> void:
	_unlock({"kills": 50})
	var setup: Dictionary = MatchResult.kiting("ouro", "time_up", 2, 0, 300.0, 300.0, "misto")
	setup["armor"] = DEFAULT_ARMOR
	setup["weapons"] = ["arco_longo"]
	var scr: Node = spawn_nav(RESULT, null, setup)
	if scr == null or not need_method(scr, "play_again"):
		return
	var got: Array[Node] = capture(scr)
	scr.call(&"play_again")
	adopt(got, true)
	await step(2)
	if got.size() != 1 or not mode_arsenal_api(got[0]):
		fail_test("play_again nao abriu o modo")
		return
	assert_eq(got[0].call(&"get_weapon_ids") as Array, ["arco_longo"], "Jogar de novo: mesmas armas")
	assert_eq(str(got[0].call(&"get_armor_id")), DEFAULT_ARMOR, "Jogar de novo: mesma armadura")


func test_modo_sem_montagem_usa_traje_e_jato() -> void:
	var m: Node = await arsenal_mode({})
	if not mode_arsenal_api(m):
		return
	assert_eq(str(m.call(&"get_armor_id")), DEFAULT_ARMOR, "sem chave armor: Traje (cenarios e bots)")
	assert_eq(m.call(&"get_weapon_ids") as Array, [DEFAULT_WEAPON], "sem chave weapons: Jato")
	var p: Node3D = hero(m)
	if p != null:
		assert_eq(str(p.call(&"get_weapon_id")), DEFAULT_WEAPON)


func test_modo_corrige_montagem_invalida() -> void:
	var m: Node = await arsenal_mode({"armor": "nao_existe",
		"weapons": ["x", "arco_longo", "besta_rapida", "canhao_mare", "lanca_geada"]})
	if not mode_arsenal_api(m):
		return
	assert_eq(str(m.call(&"get_armor_id")), DEFAULT_ARMOR, "armadura desconhecida = Traje")
	# D-158: max_weapons passa a 3 (antes, D-116: no maximo 2).
	assert_eq(m.call(&"get_weapon_ids") as Array, ["arco_longo", "besta_rapida", "canhao_mare"],
		"ids desconhecidos saem; no maximo 3")
