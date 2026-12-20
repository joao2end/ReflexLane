extends Node
## D-168: a Loja mostra o que cada peca faz, NO JOGO RENDERIZADO. NAO e teste GUT: roda renderizando de
## verdade, na area de trabalho invisivel (D-022), pelo shot.ps1, em 1920x1080 e em 1280x720:
##   .\scripts\shot.ps1 -Name d168_1080 -Scene res://tests/visual/descricoes_d168.tscn -Resolution 1920x1080 -Frames 400
##   .\scripts\shot.ps1 -Name d168_720  -Scene res://tests/visual/descricoes_d168.tscn -Resolution 1280x720  -Frames 400
## Abre a Loja, passa o mouse (mouse_entered) por algumas pecas (arma, armadura, espaco, Seletor, item) e,
## em cada uma, confere o painel "Detalhes": nome e efeito da peca, tudo dentro da tela, sem cobrir
## cartoes, sem texto cortado (o texto cabe no rotulo). Salva a captura de cada passagem em
## out/d168/<peca>_<largura>.png (a ultima e a do shot.ps1), imprime "D168 DESCRICOES OK" ou
## "D168 DESCRICOES FAIL: ..." e sai com 0 (ok) ou 1 (falha). Contrato: tests/CONTRATO_descricoes_d168.md.

const SHOP: String = "res://src/ui/loja.tscn"
const PIECES: PackedStringArray = ["arco_longo", "armadura_vento", "slot_2", "seletor", "orbe_ricochete"]
const SETTLE_FRAMES: int = 20
const EPS: float = 1.0

var _fails: PackedStringArray = PackedStringArray()
var _out_dir: String = ProjectSettings.globalize_path("res://").path_join("../out/d168")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _run() -> void:
	var packed: PackedScene = load(SHOP) as PackedScene
	if packed == null:
		_fails.append("sem a cena da Loja")
		_finish()
		return
	var shop: Node = packed.instantiate()
	if "auto_navigate" in shop:
		shop.set("auto_navigate", false)
	add_child(shop)
	await _frames(SETTLE_FRAMES)
	if not shop.has_method(&"get_description"):
		_fails.append("a Loja nao tem get_description(id)")
	var d: Control = shop.find_child("Detalhes", true, false) as Control
	if d == null:
		_fails.append("sem o painel Detalhes")
		_save("loja")
		_finish()
		return
	var ids: PackedStringArray = PIECES.duplicate()
	# Mais uma: um item vendido (o primeiro cartao "Item_*").
	var item: Node = _first_item_card(shop)
	if item != null:
		ids.append(String(item.name).trim_prefix("Item_"))
	for id: String in ids:
		var b: Button = _card(shop, id)
		if b == null:
			_fails.append("sem cartao " + id)
			continue
		b.mouse_entered.emit()
		await _frames(SETTLE_FRAMES)
		_check(shop, d, id)
		_save(id)
	_finish()


func _card(shop: Node, id: String) -> Button:
	var n: Node = shop.find_child("Peca_" + id, true, false)
	if n == null:
		n = shop.find_child("Item_" + id, true, false)
	return n as Button


func _first_item_card(shop: Node) -> Node:
	var stack: Array[Node] = [shop]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and String(n.name).begins_with("Item_"):
			return n
		stack.append_array(n.get_children())
	return null


func _label(d: Node, child: String) -> Label:
	return d.find_child(child, true, false) as Label


func _check(shop: Node, d: Control, id: String) -> void:
	var view: Rect2 = Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(EPS)
	var r: Rect2 = d.get_global_rect()
	if not d.is_visible_in_tree():
		_fails.append("%s: Detalhes invisivel" % id)
	if not view.encloses(r):
		_fails.append("%s: Detalhes fora da tela %s" % [id, r])
	var desc: String = str(shop.call(&"get_description", id)) if shop.has_method(&"get_description") else ""
	var efeito: Label = _label(d, "Efeito")
	var nome: Label = _label(d, "Nome")
	if nome == null or efeito == null:
		_fails.append("%s: faltam os rotulos Nome/Efeito no Detalhes" % id)
		return
	if desc == "" or not efeito.text.contains(desc):
		_fails.append("%s: o Efeito nao mostra a descricao (\"%s\")" % [id, efeito.text])
	if nome.text.strip_edges() == "":
		_fails.append("%s: Detalhes sem nome" % id)
	# Texto cortado: o rotulo precisa ser do tamanho do texto (ou maior).
	for l: Label in [nome, efeito, _label(d, "Obtencao")]:
		if l != null and l.text != "" and l.size.y + EPS < l.get_minimum_size().y:
			_fails.append("%s: o texto de %s esta cortado (%s < %s)" % [id, l.name, l.size.y, l.get_minimum_size().y])
	var stack: Array[Node] = [shop]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and (String(n.name).begins_with("Peca_") or String(n.name).begins_with("Item_")):
			var inter: Rect2 = r.intersection((n as Control).get_global_rect())
			if inter.size.x > EPS and inter.size.y > EPS:
				_fails.append("%s: Detalhes cobre o cartao %s" % [id, n.name])
		stack.append_array(n.get_children())


func _save(id: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_out_dir.path_join("%s_%d.png" % [id, int(get_viewport().get_visible_rect().size.x)]))


func _finish() -> void:
	if _fails.is_empty():
		print("D168 DESCRICOES OK")
	else:
		print("D168 DESCRICOES FAIL: " + " | ".join(_fails))
	get_tree().quit(0 if _fails.is_empty() else 1)
