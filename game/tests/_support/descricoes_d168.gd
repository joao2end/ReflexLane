extends "res://tests/_support/imagens_d162.gd"
## D-168: apoio dos testes das descricoes da Loja (campo de descricao nos dados, painel "Detalhes",
## dica nos cartoes). Contrato: tests/CONTRATO_descricoes_d168.md. Nao e teste (nao comeca com test_).

const LOOT: String = "res://data/itens_partida.tres"
const MAX_LEN: int = 120
## Tolerancia ao comparar um numero do texto com o dos dados (inteiros / valores com decimal).
const NUM_EPS_INT: float = 0.51
const NUM_EPS_DEC: float = 0.06
## Tamanho de cada cartao da Loja em 1920x1080 no main cfd42e1 (D-162, medido): a largura vem do painel, a
## altura da linha da grade (texto que quebra). A D-168 nao pode mexer nisto.
const CARD_BASELINE: Dictionary = {
	"arco_longo": Vector2(336, 80), "besta_rapida": Vector2(336, 80), "canhao_mare": Vector2(336, 80),
	"disco_bumerangue": Vector2(336, 93), "orbe_ricochete": Vector2(336, 93), "lanca_geada": Vector2(336, 93),
	"traje_mare": Vector2(336, 80), "armadura_vento": Vector2(336, 80), "armadura_pedra": Vector2(336, 80),
	"armadura_relampago": Vector2(336, 120), "slot_2": Vector2(298, 93), "slot_3": Vector2(298, 93),
	"seletor": Vector2(298, 93), "ampulheta_de_areia": Vector2(335, 93), "casco_de_tartaruga": Vector2(335, 93),
	"concha_dourada": Vector2(335, 93), "coracao_do_rio": Vector2(335, 93), "escama_reativa": Vector2(335, 93),
	"lagrima_da_lua": Vector2(335, 93), "lasca_de_vidro_marinho": Vector2(335, 93),
	"seixo_saltitante": Vector2(335, 93), "tridente_partido": Vector2(335, 93), "veu_de_nevoa": Vector2(335, 93),
}
const DETAIL_NODES: PackedStringArray = ["Nome", "Raridade", "Efeito", "Obtencao"]
## Letras/palavras que denunciam portugues (ao menos uma) e palavras de ingles (nenhuma).
const PT_HINTS: PackedStringArray = [" de ", " do ", " da ", " dos ", " das ", " e ", " com ", " por ", " em ", " ao ",
	"á", "ã", "ç", "é", "ê", "ó", "í", "ú", "â", "õ"]
const EN_WORDS: PackedStringArray = [" the ", " and ", " of ", " per ", " with "]


# --- dados -------------------------------------------------------------------------------

func loot() -> Resource:
	var r: Resource = load(LOOT)
	if r == null:
		fail_test("apoio D-168: nao carregou %s" % LOOT)
	return r


## Peca (recurso de dados) por id: arma/armadura (arsenal), espaco/Seletor (progressao), item (loot).
func piece_res(id: String) -> Resource:
	var a: Resource = arsenal()
	if a != null:
		var w: Variant = a.call(&"get_weapon", id)
		if w != null:
			return w as Resource
		var ar: Variant = a.call(&"get_armor", id)
		if ar != null:
			return ar as Resource
	var p: Resource = load(PROGRESSION)
	if p != null:
		var s: Variant = p.call(&"get_item", id)
		if s != null:
			return s as Resource
	var l: Resource = load(LOOT)
	if l != null:
		var it: Variant = l.call(&"get_item", id)
		if it != null:
			return it as Resource
	return null


## Texto de descricao guardado nos dados da peca (campo `description`); "" se o campo nao existe.
func data_description(id: String) -> String:
	var r: Resource = piece_res(id)
	if r == null:
		fail_test("apoio D-168: sem recurso de dados para '%s'" % id)
		return ""
	if not ("description" in r):
		fail_test("D-168: o recurso de '%s' (%s) precisa do campo `description`" % [id, r.get_script().resource_path])
		return ""
	return str(r.get("description"))


func all_item_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var l: Resource = loot()
	if l == null:
		return out
	for it: Variant in l.get("items"):
		out.append(str((it as Resource).get("id")))
	return out


## Todas as pecas com descricao: armas, armaduras, espacos, Seletor e itens da partida.
func described_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(WEAPON_IDS)
	out.append_array(ARMOR_IDS)
	out.append_array(SLOT_IDS)
	out.append("seletor")
	out.append_array(all_item_ids())
	return out


# --- texto -------------------------------------------------------------------------------

## Todos os numeros do texto ("1,5" e "1.5" valem 1.5).
func numbers_in(text: String) -> Array[float]:
	var out: Array[float] = []
	var re: RegEx = RegEx.new()
	re.compile("\\d+(?:[.,]\\d+)?")
	for m: RegExMatch in re.search_all(text):
		out.append(float(m.get_string().replace(",", ".")))
	return out


## Os numeros seguidos de "%".
func percents_in(text: String) -> Array[float]:
	var out: Array[float] = []
	var re: RegEx = RegEx.new()
	re.compile("(\\d+(?:[.,]\\d+)?)\\s*%")
	for m: RegExMatch in re.search_all(text):
		out.append(float(m.get_string(1).replace(",", ".")))
	return out


func near(a: float, b: float) -> bool:
	var integral: bool = absf(b - roundf(b)) < 0.001
	return absf(a - b) <= (NUM_EPS_INT if integral else NUM_EPS_DEC)


func has_number(text: String, value: float) -> bool:
	for n: float in numbers_in(text):
		if near(n, value):
			return true
	return false


func has_any_number(text: String, values: Array) -> bool:
	for v: Variant in values:
		if has_number(text, float(v)):
			return true
	return false


## O texto traz "<sinal>N%" com um dos sinais de `sign_chars` (ex.: "+" ou "-−–")?
func has_signed_percent(text: String, value: float, sign_chars: String) -> bool:
	var re: RegEx = RegEx.new()
	re.compile("[" + sign_chars + "]\\s*(\\d+(?:[.,]\\d+)?)\\s*%")
	for m: RegExMatch in re.search_all(text):
		if near(float(m.get_string(1).replace(",", ".")), value):
			return true
	return false


func looks_portuguese(text: String) -> bool:
	var low: String = " " + text.to_lower() + " "
	for w: String in EN_WORDS:
		if low.contains(w):
			return false
	for h: String in PT_HINTS:
		if low.contains(h):
			return true
	return false


# --- tela --------------------------------------------------------------------------------

func shop_screen() -> Node:
	var s: Node = spawn_nav(SHOP_SCENE)
	if s == null:
		return null
	for meth: String in SHOP_METHODS:
		if not need_method(s, meth):
			return null
	if not need_method(s, "get_description"):
		return null
	await settle()
	return s


## Cartao da peca pelo nome do no ("Peca_<id>" ou "Item_<id>").
func card_by_id(s: Node, id: String) -> Button:
	var n: Node = s.find_child("Peca_" + id, true, false)
	if n == null:
		n = s.find_child("Item_" + id, true, false)
	return n as Button


## Cartoes na tela (nos Button "Peca_*" e "Item_*"), por id.
func cards_of_screen(s: Node) -> Dictionary:
	var out: Dictionary = {}
	var stack: Array[Node] = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.scene_file_path == BACKGROUND_SCENE:
			continue
		if n is Button:
			if String(n.name).begins_with("Peca_"):
				out[String(n.name).trim_prefix("Peca_")] = n
			elif String(n.name).begins_with("Item_"):
				out[String(n.name).trim_prefix("Item_")] = n
		stack.append_array(n.get_children())
	return out


func details_of(s: Node) -> Control:
	var d: Node = s.find_child("Detalhes", true, false)
	if d == null or not (d is Control):
		fail_test("D-168: falta o painel (Control) de nome \"Detalhes\" na Loja")
		return null
	return d as Control


func detail_text(d: Node, child: String) -> String:
	var n: Node = d.find_child(child, true, false)
	if n is Label:
		return (n as Label).text
	if n is RichTextLabel:
		return (n as RichTextLabel).text
	return ""


## Passa o mouse pelo cartao (o sinal que o mouse emite) e espera dois quadros.
func hover(s: Node, id: String) -> void:
	var b: Button = card_by_id(s, id)
	if b == null:
		fail_test("D-168: sem cartao para '%s'" % id)
		return
	b.mouse_entered.emit()
	await settle(2)


func focus_card(s: Node, id: String) -> void:
	var b: Button = card_by_id(s, id)
	if b == null:
		fail_test("D-168: sem cartao para '%s'" % id)
		return
	b.focus_entered.emit()
	await settle(2)
