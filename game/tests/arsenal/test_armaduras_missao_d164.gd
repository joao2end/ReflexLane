extends "res://tests/_support/progressao_d158.gd"
## D-164 (emenda a D-158 fase 1): na partida, concluir a missao de uma armadura a CONQUISTA na hora
## (gravada antes do fim) e o aviso diz "Armadura conquistada"; o aviso de arma segue "Liberado na
## Loja". A montagem so oferece armaduras conquistadas, sem passar pela loja.
## Contrato: tests/CONTRATO_armaduras_missao_d164.md.

const LOADOUT_METHODS: PackedStringArray = ["setup", "get_armor", "select_armor", "get_weapons", "toggle_weapon",
	"confirm", "back"]
const CONQUERED_TEXT: String = "Armadura conquistada"


func _seed(stats: Dictionary) -> void:
	var st: Object = arsenal_store(tmp_save)
	if st != null:
		st.call(&"add_mission_stats", stats)


func _completed_logs() -> Array:
	var out: Array = []
	for ev: Dictionary in Log.find("mission", "completed"):
		out.append(str((ev["data"] as Dictionary).get("id", "")))
	return out


func _loadout() -> Node:
	var s: Node = spawn_nav(LOADOUT_SCENE, null, {"level": "medio", "submode": "misto", "duration_s": 300.0})
	if s == null:
		return null
	for meth: String in LOADOUT_METHODS:
		if not need_method(s, meth):
			return null
	await step(1)
	return s


func _armor_button(root: Node, id: String) -> Button:
	var nm: String = str(armor(id).get("name")) if armor(id) != null else ""
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if nm != "" and b.text.contains(nm):
			return b
	fail_test("montagem: falta o botao da armadura '%s'" % id)
	return null


# --- partida ---------------------------------------------------------------------------------

func test_missao_da_armadura_conquista_na_hora_e_avisa() -> void:
	_seed({"near_misses": 39})
	var m: Node = await arsenal_mode()
	if not mode_arsenal_api(m):
		return
	var mi: Resource = mission("quase_40")
	var ar: Resource = armor("armadura_vento")
	if mi == null or ar == null:
		return
	assert_eq(toast_text(m), "", "sem aviso antes")
	var o: Vector3 = hero(m).global_position
	m.call(&"fire_shot", o + Vector3(7.0, 0.0, 0.85), o + Vector3(-7.0, 0.0, 0.85), "teste")
	await until(func() -> bool: return _completed_logs().has("quase_40"), 240)
	assert_true(_completed_logs().has("quase_40"), "missao 3 concluida")
	await step(2)
	var txt: String = toast_text(m)
	assert_true(txt.to_lower().contains(CONQUERED_TEXT.to_lower()), "D-164: o aviso diz '%s' (veio '%s')" % [CONQUERED_TEXT, txt])
	assert_true(txt.contains(str(mi.get("name"))), "o aviso traz o nome da missao (veio '%s')" % txt)
	assert_true(txt.contains(str(ar.get("name"))), "o aviso traz o nome da armadura (veio '%s')" % txt)
	assert_false(txt.to_lower().contains("loja"), "D-164: armadura nao passa pela loja (veio '%s')" % txt)
	var st: Object = arsenal_store(tmp_save)
	if st != null:
		assert_eq(str(st.call(&"shop_state", "armadura_vento")), CONQUERED, "conquistada e gravada antes do fim da partida")
		assert_true(bool(st.call(&"is_unlocked", "armadura_vento")))
		assert_eq(int(st.call(&"pearls")), 0, "sem Perolas pela armadura")
	var ev: Array[Dictionary] = Log.find("mission", "completed")
	if ev.size() >= 1:
		assert_eq(str((ev[0]["data"] as Dictionary).get("reward", "")), "armadura_vento", "completed.reward = armadura")


func test_aviso_de_arma_nao_diz_armadura_conquistada() -> void:
	_seed({"kills": 49})
	var m: Node = await arsenal_mode({"enemies": [[5, 0, 0], [-6, 0, 0]]})
	if not mode_arsenal_api(m):
		return
	(enemy(m, 0, false) as Node).call(&"take_damage", 1.0e9, true)
	await until(func() -> bool: return _completed_logs().has("abates_50"), 10)
	await step(2)
	var txt: String = toast_text(m)
	assert_ne(txt, "", "aviso da missao de arma aparece")
	assert_false(txt.to_lower().contains(CONQUERED_TEXT.to_lower()), "D-164: so armadura e 'conquistada' (veio '%s')" % txt)
	var st: Object = arsenal_store(tmp_save)
	if st != null:
		assert_eq(str(st.call(&"shop_state", "arco_longo")), AVAILABLE, "a arma segue so liberada (D-158)")


func test_survivor_3min_conquista_a_pedra_sem_comprar() -> void:
	var m: Node = await arsenal_mode({"submode": "survivor", "enemies": []})
	if not mode_arsenal_api(m):
		return
	hero(m).call(&"grant_invulnerability", 3600.0)
	(m.call(&"get_run") as Object).call(&"tick", 181.0)
	await until(func() -> bool: return _completed_logs().has("survivor_3min"), 30)
	var st: Object = arsenal_store(tmp_save)
	if st != null:
		assert_eq(str(st.call(&"shop_state", "armadura_pedra")), CONQUERED, "D-164: Pedra conquistada na hora")
		assert_true(bool(st.call(&"is_unlocked", "armadura_pedra")))


# --- montagem ----------------------------------------------------------------------------------

func test_montagem_so_oferece_armaduras_conquistadas() -> void:
	_seed({"near_misses": 40})
	var s: Node = await _loadout()
	if s == null:
		return
	var vento: Button = _armor_button(s, "armadura_vento")
	var pedra: Button = _armor_button(s, "armadura_pedra")
	var rel: Button = _armor_button(s, "armadura_relampago")
	var traje: Button = _armor_button(s, DEFAULT_ARMOR)
	if vento == null or pedra == null or rel == null or traje == null:
		return
	assert_false(vento.disabled, "D-164: Vento conquistada pela missao: habilitada")
	assert_false((vento.text + vento.tooltip_text).contains("Loja"), "D-164: nao manda para a loja")
	assert_true(pedra.disabled, "Pedra travada: desabilitada")
	assert_true(rel.disabled, "Relampago travada: desabilitada")
	assert_false(traje.disabled)
	var mi: Resource = mission("survivor_3min")
	if mi != null:
		assert_true((pedra.text + "\n" + pedra.tooltip_text + "\n" + visible_text(s)).contains(str(mi.get("name"))),
			"travada continua mostrando a missao")
	assert_false(bool(s.call(&"select_armor", "armadura_pedra")), "travada: recusa")
	assert_true(bool(s.call(&"select_armor", "armadura_vento")), "conquistada: aceita, sem compra")
	assert_eq(str(s.call(&"get_armor")), "armadura_vento")


func test_confirmar_leva_a_armadura_conquistada_ao_modo() -> void:
	_seed({"near_misses": 40})
	var s: Node = await _loadout()
	if s == null:
		return
	s.call(&"select_armor", "armadura_vento")
	var got: Array[Node] = capture(s)
	s.call(&"confirm")
	if got.size() != 1:
		adopt(got)
		fail_test("confirm nao abriu o modo")
		return
	adopt(got, true)
	await step(2)
	if not mode_arsenal_api(got[0]):
		return
	assert_eq(str(got[0].call(&"get_armor_id")), "armadura_vento", "armadura da montagem vai ao modo")
	var st: Object = arsenal_store(tmp_save)
	if st != null:
		assert_eq(str((st.call(&"loadout") as Dictionary).get("armor", "")), "armadura_vento", "montagem salva")
