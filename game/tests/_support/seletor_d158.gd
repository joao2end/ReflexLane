extends "res://tests/_support/progressao_d158.gd"
## D-158 fase 4: apoio dos testes do seletor do sorteio (desbloqueio na loja, tela, cartas, save).
## Contrato: tests/CONTRATO_progressao_d158_f4.md. Nao e teste (nao comeca com test_).

const SELECTOR_ID: String = "seletor"
const SELECTOR_MISSIONS: int = 20
const SELECTOR_PARAMS: String = "res://data/seletor.tres"
const SELECTOR_PARAMS_SCRIPT: String = "res://src/core/selector_params.gd"
const SELECTOR_SCENE: String = "res://src/ui/seletor.tscn"
const MODE_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const CATEGORIES_SEL: PackedStringArray = ["arma", "tomo", "item"]
const TOMES: PackedStringArray = ["velocidade", "ataque", "recarga", "dano", "vida", "coleta", "experiencia",
	"multiplicacao", "volume", "impeto", "sanguessuga", "couraca"]  # D-171: 12 tomos (5 novos)
const TOME_MIN: int = 3
const STORE_SELECTOR_METHODS: PackedStringArray = ["selector_unlocked", "selector_off", "selector_enabled",
	"set_selector_enabled"]
const SCREEN_METHODS: PackedStringArray = ["is_unlocked", "category_ids", "option_ids", "is_enabled", "toggle", "back"]
const META_KEY: String = "option_key"


func selector_params() -> Resource:
	need_script(SELECTOR_PARAMS_SCRIPT)
	if not ResourceLoader.exists(SELECTOR_PARAMS):
		fail_test("contrato D-158 f4: falta o recurso %s" % SELECTOR_PARAMS)
		return null
	var p: Resource = load(SELECTOR_PARAMS)
	if p == null:
		fail_test("contrato D-158 f4: %s nao carregou" % SELECTOR_PARAMS)
		return null
	if not need_prop(p, "categories"):
		return null
	for meth: String in ["category_ids", "category_name", "min_enabled", "option_ids", "key", "card_category"]:
		if not need_method(p, meth):
			return null
	return p


## Store com os metodos do seletor (save temporario do teste).
func selector_store(path: String) -> Object:
	var st: Object = shop_store(path)
	if st == null:
		return null
	for m: String in STORE_SELECTOR_METHODS:
		if not need_method(st, m):
			return null
	return st


## Leva o save ate ter o seletor comprado (20 missoes, Perolas de sobra, compra).
func buy_selector(st: Object) -> bool:
	if st == null:
		return false
	complete_missions(st, SELECTOR_MISSIONS)
	st.call(&"add_pearls", 100000)
	var ok: bool = bool(st.call(&"buy", SELECTOR_ID))
	if not ok:
		fail_test("apoio: nao consegui comprar o seletor (20 missoes + Perolas)")
	return ok


## Compra (liberando pela missao) uma arma da loja para ela aparecer no seletor.
func buy_weapon(st: Object, weapon_id: String) -> bool:
	var stats: Dictionary = {"arco_longo": {"kills": 50}, "besta_rapida": {"phase_won_any": 3}}
	return earn_and_buy(st, stats.get(weapon_id, {}) as Dictionary, weapon_id)


func key(cat: String, id: String) -> String:
	return "%s:%s" % [cat, id]


## Lista de chaves como conjunto ordenado (a ordem das opcoes e do implementador, menos onde o contrato fixa).
func sorted_keys(v: Variant) -> Array:
	var out: Array = Array(v as Array).duplicate()
	out.sort()
	return out


## Botao do seletor (toggle) com a chave "categoria:id" na meta `option_key`.
func option_button(root: Node, cat: String, id: String) -> Button:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.has_meta(META_KEY) and str(b.get_meta(META_KEY)) == key(cat, id):
			return b
	fail_test("seletor: falta o botao da opcao '%s'" % key(cat, id))
	return null


func open_screen() -> Node:
	var s: Node = spawn_nav(SELECTOR_SCENE)
	if s == null:
		return null
	for m: String in SCREEN_METHODS:
		if not need_method(s, m):
			return null
	await step(1)
	return s
