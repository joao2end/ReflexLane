extends "res://tests/_support/progressao_d158.gd"
## D-162: apoio dos testes das imagens das pecas na Loja e na Montagem (miniaturas pre-renderizadas
## dos modelos 3D em res://assets/miniaturas/, icones simples para espacos de arma e Seletor).
## Contrato: tests/CONTRATO_imagens_loja_d162.md. Nao e teste (nao comeca com test_).
## Herda de progressao_d158.gd (save temporario por teste, arsenal, loja, compra).

const I := preload("res://tests/_support/itens_d158.gd")

const MINI_DIR: String = "res://assets/miniaturas/"
const MINI_SCRIPT: String = "res://src/ui/miniaturas.gd"
const MANIFEST: String = "res://assets/miniaturas/manifest.json"
const GENERATOR: String = "res://harness/miniaturas/gerar_miniaturas.gd"
## Relativo a raiz do repositorio (um nivel acima de res://).
const GENERATOR_PS1: String = "scripts/miniaturas.ps1"
const ITEM_MODELS: String = "res://data/modelos_itens.tres"
const OUTFITS: String = "res://data/armaduras_vestidas.tres"
const BACKGROUND_SCENE: String = "res://src/ui/menu_fundo.tscn"
const PLACEHOLDER_ICON: String = "res://icon.svg"

## Pecas desenhadas como icone simples (sem modelo 3D).
const ICON_IDS: PackedStringArray = ["slot_2", "slot_3", "seletor"]
const SCREEN_METHODS: PackedStringArray = ["get_item_image"]

## PNG quadrado, entre estes lados (px).
const IMG_MIN: int = 128
const IMG_MAX: int = 512
## Lado minimo da imagem NA TELA LOGICA (referencia 1920x1080): 64 -> ~43 px de tela em 1280x720.
const MIN_IMAGE_LOGICAL: float = 64.0
## Quadrada: diferenca maxima entre largura e altura do retangulo (px logicos).
const SQUARE_EPS: float = 1.5
## Miniatura de modelo: cobertura (pixels opacos que nao sao fundo) e variedade de tons.
const MODEL_COVERAGE_MIN: float = 0.08
const MODEL_COVERAGE_MAX: float = 0.97
const MODEL_LUM_STD_MIN: float = 0.04
const MODEL_COLORS_MIN: int = 48
## Icone simples: menos exigente.
const ICON_COVERAGE_MIN: float = 0.05
const ICON_LUM_STD_MIN: float = 0.02
const ICON_COLORS_MIN: int = 3
## Diferenca media minima entre duas imagens (32x32, RGBA premultiplicado).
const DIFF_MIN: float = 0.04
## Neon: pixel opaco com saturacao e brilho altos; fracao maxima.
const NEON_S: float = 0.8
const NEON_V: float = 0.9
const NEON_FRACTION_MAX: float = 0.03
## Paleta (D-137): distancia RGB maxima ate uma cor do HudTheme ou mistura de duas.
const PALETTE_TOL: float = 0.06
const CORNER_TOL: float = 0.08
## Travada: tinta efetiva apagada (canal maximo) mas ainda visivel (alfa).
const DIM_MAX: float = 0.7
const DIM_ALPHA_MIN: float = 0.35
const DIM_SAT_MAX: float = 0.35
## Liberada/comprada: tinta viva.
const LIVE_MIN: float = 0.85
## Layout (pixels logicos e de tela, mesmo modelo de tests/ui/test_ui_escala.gd).
const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0)]
const MIN_BUTTON_SCREEN_HEIGHT: float = 36.0
const MIN_FONT_SCREEN_PX: float = 12.0
const LAYOUT_EPS: float = 1.0
## D-145: a Montagem fica a esquerda desta fracao da largura; a Loja (D-162) ate esta outra.
const LOADOUT_MAX_RIGHT: float = 0.45
const SHOP_MAX_RIGHT: float = 0.96
const SETTLE_FRAMES: int = 4


# --- ids ------------------------------------------------------------------------------

## A fase 3 da D-158 (itens passivos) ja existe no codigo?
func has_phase3() -> bool:
	return ResourceLoader.exists(I.PARAMS_SCRIPT) and ResourceLoader.exists(I.PARAMS)


## Itens da fase 3 que aparecem na Loja (os que comecam travados), pelo contrato da fase 3.
func phase3_shop_ids() -> PackedStringArray:
	return I.locked_ids()


## Pecas da Loja: as 11 da fase 1, o Seletor (fase 4) e, com a fase 3, os 10 itens vendidos.
func shop_piece_ids(with_items: bool = true) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(SHOP_IDS)
	out.append("seletor")
	if with_items and has_phase3():
		out.append_array(phase3_shop_ids())
	return out


## Pecas da Montagem: as 4 armaduras e as 7 armas.
func loadout_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(ARMOR_IDS)
	out.append_array(WEAPON_IDS)
	return out


## Todas as pecas com imagem (sem repetir).
func all_image_ids(with_items: bool = true) -> PackedStringArray:
	var out: PackedStringArray = loadout_ids()
	for id: String in shop_piece_ids(with_items):
		if not out.has(id):
			out.append(id)
	return out


func is_icon(id: String) -> bool:
	return ICON_IDS.has(id)


func mini_path(id: String) -> String:
	return MINI_DIR + id + ".png"


## Nome mostrado no cartao (arsenal; espacos/Seletor pelo item da loja; itens pela fase 3).
func piece_name(id: String) -> String:
	if WEAPON_IDS.has(id) or ARMOR_IDS.has(id):
		var a: Resource = arsenal()
		return str(a.call(&"item_name", id)) if a != null else ""
	if I.ids().has(id):
		if not has_phase3():
			return ""
		var p: Resource = load(I.PARAMS)
		if p == null or not p.has_method(&"get_item"):
			return ""
		var it: Resource = p.call(&"get_item", id) as Resource
		return str(it.get("name")) if it != null else ""
	var s: Resource = shop_item(id)
	return str(s.get("name")) if s != null else ""


# --- imagens ---------------------------------------------------------------------------

func miniaturas() -> GDScript:
	return need_script(MINI_SCRIPT)


## Le o PNG direto do disco (funciona no headless, sem depender do renderizador).
func read_png(path: String) -> Image:
	var abs_path: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(abs_path):
		return null
	var img: Image = Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Imagem de uma textura: o PNG de origem quando ela vem de arquivo; senao get_image().
func image_of(tex: Texture2D) -> Image:
	if tex == null:
		return null
	if tex.resource_path.ends_with(".png"):
		return read_png(tex.resource_path)
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Cor media de um quadrado `n`x`n` num canto (0 TL, 1 TR, 2 BL, 3 BR).
func corner_color(img: Image, corner: int, n: int = 4) -> Color:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var x0: int = 0 if corner % 2 == 0 else w - n
	var y0: int = 0 if corner < 2 else h - n
	var acc: Color = Color(0, 0, 0, 0)
	for y: int in range(y0, y0 + n):
		for x: int in range(x0, x0 + n):
			acc += img.get_pixel(x, y)
	return acc / float(n * n)


## Estatisticas da imagem: cobertura (pixels opacos diferentes do fundo dos cantos), desvio de
## luminancia e numero de cores quantizadas (5 bits) entre eles, e fracao de neon.
func stats(img: Image) -> Dictionary:
	var bg: Color = corner_color(img, 0)
	var transparent_bg: bool = bg.a <= 0.1
	var n: int = 0
	var cover: int = 0
	var neon: int = 0
	var sum: float = 0.0
	var sum2: float = 0.0
	var colors: Dictionary = {}
	var step_px: int = maxi(1, img.get_width() / 128)
	for y: int in range(0, img.get_height(), step_px):
		for x: int in range(0, img.get_width(), step_px):
			n += 1
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if not transparent_bg and rgb_dist(c, bg) < 0.03:
				continue
			cover += 1
			var l: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum += l
			sum2 += l * l
			colors[(int(c.r * 31.0) << 10) | (int(c.g * 31.0) << 5) | int(c.b * 31.0)] = true
			if c.s >= NEON_S and c.v >= NEON_V:
				neon += 1
	var mean: float = sum / float(maxi(cover, 1))
	var var_l: float = maxf(sum2 / float(maxi(cover, 1)) - mean * mean, 0.0)
	return {"coverage": float(cover) / float(maxi(n, 1)), "lum_std": sqrt(var_l), "colors": colors.size(),
		"neon": float(neon) / float(maxi(cover, 1))}


## Diferenca media entre duas imagens reduzidas a 32x32 (RGBA, cor premultiplicada pelo alfa).
func diff32(a: Image, b: Image) -> float:
	var x: Image = a.duplicate() as Image
	var y: Image = b.duplicate() as Image
	x.resize(32, 32, Image.INTERPOLATE_BILINEAR)
	y.resize(32, 32, Image.INTERPOLATE_BILINEAR)
	var acc: float = 0.0
	for j: int in 32:
		for i: int in 32:
			var p: Color = x.get_pixel(i, j)
			var q: Color = y.get_pixel(i, j)
			acc += (absf(p.r * p.a - q.r * q.a) + absf(p.g * p.a - q.g * q.a) + absf(p.b * p.a - q.b * q.a)
				+ absf(p.a - q.a)) / 4.0
	return acc / 1024.0


# --- paleta (D-137) -----------------------------------------------------------------------

func palette() -> Array[Color]:
	var t: HudTheme = HudTheme.get_default()
	var out: Array[Color] = [t.painel, t.slot, t.texto, t.texto_suave, t.contorno, t.destaque, t.sombra]
	for c: Color in t.icone_rampa:
		out.append(c)
	return out


func rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _seg_dist(c: Color, a: Color, b: Color) -> float:
	var p: Vector3 = Vector3(c.r, c.g, c.b)
	var va: Vector3 = Vector3(a.r, a.g, a.b)
	var ab: Vector3 = Vector3(b.r, b.g, b.b) - va
	var t: float = 0.0 if ab.length_squared() < 1e-6 else clampf((p - va).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return (p - (va + ab * t)).length()


func palette_dist(c: Color) -> float:
	var pal: Array[Color] = palette()
	var best: float = INF
	for i: int in pal.size():
		best = minf(best, rgb_dist(c, pal[i]))
		for j: int in range(i + 1, pal.size()):
			best = minf(best, _seg_dist(c, pal[i], pal[j]))
	return best


# --- telas ---------------------------------------------------------------------------------

## Tinta efetiva de um CanvasItem: self_modulate x modulate dele e de todos os ancestrais.
func tint_of(c: CanvasItem) -> Color:
	var t: Color = c.self_modulate
	var n: Node = c
	while n != null:
		if n is CanvasItem:
			t *= (n as CanvasItem).modulate
		n = n.get_parent()
	return t


func is_dim(t: Color) -> bool:
	return maxf(t.r, maxf(t.g, t.b)) <= DIM_MAX and t.a >= DIM_ALPHA_MIN and t.s <= DIM_SAT_MAX


func is_live(t: Color) -> bool:
	return minf(t.r, minf(t.g, t.b)) >= LIVE_MIN and t.a >= LIVE_MIN


## A imagem da peca `id` na tela (get_item_image), conferindo o tipo; null com falha clara.
func image_node(screen: Node, id: String) -> TextureRect:
	if not need_method(screen, "get_item_image"):
		return null
	var n: Variant = screen.call(&"get_item_image", id)
	if not (n is TextureRect):
		fail_test("D-162: get_item_image(\"%s\") deve devolver o TextureRect da imagem da peca (veio %s)" % [id, n])
		return null
	return n as TextureRect


## Botao (cartao) da peca: o que tem o nome dela no texto.
func card_of(screen: Node, id: String) -> Button:
	var nm: String = piece_name(id)
	if nm == "":
		fail_test("apoio D-162: sem nome para a peca '%s'" % id)
		return null
	var all: Array[Button] = []
	_collect_buttons(screen, all)
	for b: Button in all:
		if b.text.contains(nm):
			return b
	fail_test("D-162: falta o cartao da peca '%s' (%s)" % [nm, id])
	return null


func settle(frames: int = SETTLE_FRAMES) -> void:
	for i: int in frames:
		await get_tree().process_frame


## Controles visiveis da tela, fora do fundo 3D (menu_fundo.tscn).
func screen_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	_walk(root, out)
	return out


func _walk(n: Node, out: Array[Control]) -> void:
	if n.scene_file_path == BACKGROUND_SCENE:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Control:
		out.append(n as Control)
	for c: Node in n.get_children():
		_walk(c, out)


## Quantos nos ha na tela fora do fundo 3D (para "nada criado por quadro").
func ui_node_count(root: Node) -> int:
	var count: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.scene_file_path == BACKGROUND_SCENE and n != root:
			continue
		count += 1
		stack.append_array(n.get_children())
	return count


## SubViewports na tela fora do fundo 3D (D-162: miniaturas pre-renderizadas, nada renderizado na tela).
func ui_subviewports(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.scene_file_path == BACKGROUND_SCENE and n != root:
			continue
		if n is SubViewport:
			out.append(n)
		stack.append_array(n.get_children())
	return out


## Area logica e escala de uma janela (mesma conta de tests/ui/test_ui_escala.gd).
func view_of(win: Vector2) -> Dictionary:
	var mode: String = str(ProjectSettings.get_setting("display/window/stretch/mode", "disabled"))
	var aspect: String = str(ProjectSettings.get_setting("display/window/stretch/aspect", "keep"))
	var factor: float = float(ProjectSettings.get_setting("display/window/stretch/scale", 1.0))
	if factor <= 0.0:
		factor = 1.0
	var base: Vector2 = Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 648)))
	var logical: Vector2 = win
	if mode != "disabled":
		match aspect:
			"expand":
				var s: float = minf(win.x / base.x, win.y / base.y)
				logical = win / s
			"keep_width":
				logical = Vector2(base.x, base.x * win.y / win.x) if win.y / win.x >= base.y / base.x else base
			"keep_height":
				logical = Vector2(base.y * win.x / win.y, base.y) if win.y / win.x <= base.y / base.x else base
			_:
				logical = base
	var scale: float = minf(win.x / logical.x, win.y / logical.y)
	return {"logical": logical / factor, "scale": scale * factor}


## Tela dentro de um SubViewport do tamanho logico da janela: [vp, tela].
func screen_in(path: String, view: Dictionary, setup: Variant = null) -> Array:
	var logical: Vector2 = view["logical"]
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(roundi(logical.x), roundi(logical.y))
	vp.own_world_3d = true
	vp.disable_3d = false
	add_child_autofree(vp)
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return []
	var s: Node = packed.instantiate()
	if "auto_navigate" in s:
		s.set("auto_navigate", false)
	if setup is Dictionary and s.has_method(&"setup"):
		s.call(&"setup", setup)
	vp.add_child(s)
	await settle()
	return [vp, s]


func _cname(c: Control) -> String:
	var t: String = ""
	if c is Button:
		t = (c as Button).text
	elif c is Label:
		t = (c as Label).text
	elif c is TextureRect:
		t = "imagem " + ((c as TextureRect).texture.resource_path if (c as TextureRect).texture != null else "")
	return "%s \"%s\"" % [c.get_class(), t.replace("\n", " | ").left(40)]


## Confere o layout de uma tela ja montada: textos, botoes e imagens dentro da tela, fonte e botao
## legiveis, imagens quadradas >= MIN_IMAGE_LOGICAL, nada sobreposto (fora pai/filho e imagem
## dentro do proprio cartao), e a interface ate `max_right` da largura. Devolve a lista de problemas.
func layout_problems(root: Node, view: Dictionary, max_right: float, images: Array[TextureRect]) -> Array[String]:
	var logical: Vector2 = view["logical"]
	var scale: float = view["scale"]
	var area: Rect2 = Rect2(Vector2.ZERO, logical).grow(LAYOUT_EPS)
	var items: Array[Control] = []
	for c: Control in screen_controls(root):
		if c.size.x <= 0.0 or c.size.y <= 0.0:
			continue
		if c is Label and (c as Label).text.strip_edges() == "":
			continue
		if c is Button or c is Label or (c is TextureRect and images.has(c)):
			items.append(c)
	var bad: Array[String] = []
	for c: Control in items:
		var r: Rect2 = c.get_global_rect()
		if not area.encloses(r):
			bad.append("%s fora da tela em %s" % [_cname(c), r])
		if (c is Button or c is Label) and float(c.get_theme_font_size(&"font_size")) * scale + 0.01 < MIN_FONT_SCREEN_PX:
			bad.append("%s fonte %.1f px na tela" % [_cname(c), c.get_theme_font_size(&"font_size") * scale])
		if c is Button and r.size.y * scale + 0.01 < MIN_BUTTON_SCREEN_HEIGHT:
			bad.append("%s altura %.1f px na tela" % [_cname(c), r.size.y * scale])
	for img: TextureRect in images:
		var r: Rect2 = img.get_global_rect()
		if minf(r.size.x, r.size.y) + 0.01 < MIN_IMAGE_LOGICAL or absf(r.size.x - r.size.y) > SQUARE_EPS:
			bad.append("%s com %s (quadrada, >= %d px logicos)" % [_cname(img), r.size, int(MIN_IMAGE_LOGICAL)])
	for i: int in items.size():
		for j: int in range(i + 1, items.size()):
			var a: Control = items[i]
			var b: Control = items[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			# A imagem fica dentro do proprio cartao: imagem x botao que e seu ancestral ja saiu acima.
			var inter: Rect2 = a.get_global_rect().intersection(b.get_global_rect())
			if inter.size.x > LAYOUT_EPS and inter.size.y > LAYOUT_EPS:
				bad.append("%s sobre %s" % [_cname(a), _cname(b)])
	var right: float = 0.0
	for c: Control in screen_controls(root):
		if c.size.x <= 0.0 or c.size.y <= 0.0:
			continue
		if c.size.x >= logical.x * 0.6 and c.size.y >= logical.y * 0.6:
			continue
		if c is Label and (c as Label).text.strip_edges() == "":
			continue
		if c is Label or c is Button or c is PanelContainer or c is Panel or c is TextureRect or c is ColorRect:
			right = maxf(right, c.get_global_rect().end.x)
	if right > logical.x * max_right + LAYOUT_EPS:
		bad.append("interface vai ate %.0f px (limite %.0f%% = %.0f px)" % [right, max_right * 100.0,
			logical.x * max_right])
	return bad
