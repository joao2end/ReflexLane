extends "res://tests/_support/progress_test.gd"
## D-145: menu principal moderno, na mesma linguagem visual do HUD da D-137 (paleta musgo/creme/
## terra/folha, sem neon nem ciano/roxo), sobre o fundo vivo da clareira (D-122) com a heroina
## em destaque. Contrato: tests/CONTRATO_menu_d145.md.
## Os testes olham so o que se ve e se usa no menu real (res://src/ui/menu.tscn): cores dos
## paineis, textos e botoes, tamanhos e posicoes na tela, foco pelo teclado e as escolhas que
## chegam ao modo. Nao fixam nomes de nos nem a montagem interna.

const FUNDO: String = "res://src/ui/menu_fundo.tscn"
const LOADOUT: String = "res://src/ui/montagem.tscn"

## --- paleta da D-145 (a mesma do HUD da D-137) ---
const MUSGO: Color = Color("#1b2419")
const SLOT: Color = Color("#243020")
const CREME: Color = Color("#f2ead3")
const CREME_SUAVE: Color = Color("#c9bf9f")
const TERRA: Color = Color("#a8875c")
const FOLHA: Color = Color("#9fd36b")
const SOMBRA: Color = Color("#11141c")
## Rampa verde da heroina (icones verdes da D-137, complemento de 2026-12-18).
const RAMPA_VERDE: Array[Color] = [Color("#4f7f2e"), Color("#7aad42"), Color("#b4dc74"), Color("#eef8d8")]
## Distancia RGB maxima ate a paleta (ou ate uma mistura de duas cores dela). Alfa ignorado.
const TOL: float = 0.06
## Painel de escolhas: musgo a ~70%.
const PANEL_ALPHA_MIN: float = 0.6
const PANEL_ALPHA_MAX: float = 0.8
const MIN_RADIUS: int = 8
const MIN_PANEL_RADIUS: int = 12
## Ciano/roxo saturado (neon) proibido: matiz nessa faixa com saturacao e brilho acima disso.
const COOL_HUE_MIN: float = 160.0
const COOL_HUE_MAX: float = 330.0
const COOL_SAT_MAX: float = 0.35
const NEON_SAT: float = 0.85
const NEON_VAL: float = 0.85
## Contraste (WCAG) no painel, com o pior fundo (branco ou preto) por tras.
const CONTRAST_TEXT: float = 4.5
const CONTRAST_MUTED: float = 3.0
## Seletor segmentado: botoes lado a lado, quase colados, mesma altura e largura.
const SEG_MAX_GAP: float = 8.0
const SEG_TRACK_SLACK: float = 24.0
const SEG_UNSELECTED_ALPHA_MAX: float = 0.35
## Jogar: o maior botao (altura) e pelo menos isto vezes a altura dos secundarios.
const PLAY_HEIGHT_RATIO: float = 1.3
## Secundarios discretos: fundo normal com alfa ate isto.
const GHOST_ALPHA_MAX: float = 0.75
## Lado direito livre para a clareira e a heroina: a interface fica a esquerda desta fracao.
const UI_MAX_RIGHT: float = 0.45
## Legibilidade (mesmas regras de tests/ui/test_ui_escala.gd, em pixels de TELA).
const MIN_BUTTON_SCREEN_HEIGHT: float = 36.0
const MIN_FONT_SCREEN_PX: float = 12.0
const EPS: float = 1.0
const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0)]
const SETTLE_FRAMES: int = 4
const HERO_HEIGHT: float = 1.5

const SUBMODE_TEXTS: Array[String] = ["Misto", "Range", "Melee", "Survivor"]
const SUBMODE_IDS: Array[String] = ["misto", "range", "melee", "survivor"]
const DURATION_TEXTS: Array[String] = ["1 min", "2 min", "3 min", "5 min", "10 min"]
const DURATION_VALUES: Array[int] = [1, 2, 3, 5, 10]
const LEVEL_TEXTS: Array[String] = ["Fácil", "Médio", "Difícil", "Expert"]
const SECONDARY_TEXTS: Array[String] = ["Histórico", "Controles", "Opções", "Sair"]
const BUTTON_FONT_COLORS: Array[StringName] = [
	&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color",
]
const BUTTON_STYLES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]


# --- montagem ------------------------------------------------------------------------------

## Menu na arvore de teste, com save temporario.
func _menu() -> Node:
	if use_tmp_default() == "":
		return null
	var m: Node = spawn_nav(MENU)
	if m == null:
		return null
	for meth: String in ["get_background", "get_content_panel", "select_submode", "get_submode",
			"select_duration", "get_duration", "select_level", "get_level", "start", "press_quit"]:
		if not need_method(m, meth):
			return null
	await _settle()
	return m


func _settle() -> void:
	for i: int in SETTLE_FRAMES:
		await get_tree().process_frame


## Igual ao modelo de tests/ui/test_ui_escala.gd: area logica e escala de uma janela.
func _view(win: Vector2) -> Dictionary:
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


## Menu dentro de um SubViewport do tamanho logico da janela (como em test_ui_escala).
func _menu_in(view: Dictionary) -> Array:
	if use_tmp_default() == "":
		return []
	var logical: Vector2 = view["logical"]
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(roundi(logical.x), roundi(logical.y))
	vp.own_world_3d = true
	vp.disable_3d = false
	add_child_autofree(vp)
	var packed: PackedScene = need_scene(MENU)
	if packed == null:
		return []
	var m: Node = packed.instantiate()
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	vp.add_child(m)
	await _settle()
	return [vp, m]


func _tag(win: Vector2) -> String:
	return "%dx%d" % [int(win.x), int(win.y)]


# --- coleta do que se ve ---------------------------------------------------------------------

## Controles visiveis do menu, fora do fundo 3D.
func _controls(menu: Node) -> Array[Control]:
	var out: Array[Control] = []
	var bg: Node = menu.call(&"get_background") as Node if menu.has_method("get_background") else null
	_walk(menu, bg, out)
	return out


func _walk(n: Node, skip: Node, out: Array[Control]) -> void:
	if n == skip:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Control:
		out.append(n as Control)
	for c: Node in n.get_children():
		_walk(c, skip, out)


func _buttons(menu: Node) -> Array[Button]:
	var out: Array[Button] = []
	for c: Control in _controls(menu):
		if c is Button:
			out.append(c as Button)
	return out


func _labels(menu: Node) -> Array[Label]:
	var out: Array[Label] = []
	for c: Control in _controls(menu):
		if c is Label and (c as Label).text.strip_edges() != "":
			out.append(c as Label)
	return out


func _visible_button(menu: Node, text: String) -> Button:
	for b: Button in _buttons(menu):
		if b.text.strip_edges().to_lower() == text.to_lower():
			return b
	fail_test("contrato: falta o botao visivel \"%s\" no menu" % text)
	return null


func _group(menu: Node, texts: Array[String]) -> Array[Button]:
	var out: Array[Button] = []
	for t: String in texts:
		var b: Button = _visible_button(menu, t)
		if b == null:
			return []
		out.append(b)
	return out


func _name(c: Control) -> String:
	var t: String = ""
	if c is Button:
		t = (c as Button).text
	elif c is Label:
		t = (c as Label).text
	return "%s \"%s\"" % [c.get_class(), t.left(30)]


## Toda cor visivel de um controle: [Color, onde].
func _colors_of(c: Control) -> Array:
	var out: Array = []
	var who: String = _name(c)
	if c is Label:
		var l: Label = c as Label
		out.append([l.get_theme_color(&"font_color"), "%s font_color" % who])
		if _has_shadow(l):
			out.append([l.get_theme_color(&"font_shadow_color"), "%s font_shadow_color" % who])
		if l.get_theme_constant(&"outline_size") > 0:
			out.append([l.get_theme_color(&"font_outline_color"), "%s font_outline_color" % who])
	elif c is Button:
		for key: StringName in BUTTON_FONT_COLORS:
			out.append([c.get_theme_color(key), "%s %s" % [who, key]])
		if c.get_theme_constant(&"outline_size") > 0:
			out.append([c.get_theme_color(&"font_outline_color"), "%s font_outline_color" % who])
		for key: StringName in BUTTON_STYLES:
			out.append_array(_style_colors(c.get_theme_stylebox(key), "%s %s" % [who, key]))
	elif c is PanelContainer or c is Panel:
		out.append_array(_style_colors(c.get_theme_stylebox(&"panel"), "%s panel" % who))
	elif c is ColorRect:
		out.append([(c as ColorRect).color, "%s color" % who])
	elif c is TextureRect:
		var tex: Texture2D = (c as TextureRect).texture
		var g: Gradient = null
		if tex is GradientTexture1D:
			g = (tex as GradientTexture1D).gradient
		elif tex is GradientTexture2D:
			g = (tex as GradientTexture2D).gradient
		if g != null:
			for i: int in g.get_point_count():
				out.append([g.get_color(i), "%s gradiente[%d]" % [who, i]])
	return out


func _style_colors(sb: StyleBox, where: String) -> Array:
	var out: Array = []
	if not (sb is StyleBoxFlat):
		return out
	var f: StyleBoxFlat = sb as StyleBoxFlat
	if f.draw_center:
		out.append([f.bg_color, "%s bg" % where])
	if _border_width(f) > 0:
		out.append([f.border_color, "%s borda" % where])
	if f.shadow_size > 0:
		out.append([f.shadow_color, "%s sombra" % where])
	return out


func _border_width(f: StyleBoxFlat) -> int:
	return maxi(maxi(f.border_width_left, f.border_width_right), maxi(f.border_width_top, f.border_width_bottom))


func _min_radius(f: StyleBoxFlat) -> int:
	return mini(mini(f.corner_radius_top_left, f.corner_radius_top_right),
		mini(f.corner_radius_bottom_left, f.corner_radius_bottom_right))


func _has_shadow(l: Control) -> bool:
	var sc: Color = l.get_theme_color(&"font_shadow_color")
	if sc.a <= 0.02:
		return false
	return l.get_theme_constant(&"shadow_offset_x") != 0 or l.get_theme_constant(&"shadow_offset_y") != 0 \
		or l.get_theme_constant(&"shadow_outline_size") > 0


# --- cor --------------------------------------------------------------------------------------

func _tokens() -> Array[Color]:
	var t: Array[Color] = [MUSGO, SLOT, CREME, CREME_SUAVE, TERRA, FOLHA, SOMBRA]
	t.append_array(RAMPA_VERDE)
	return t


func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab: Vector3 = b - a
	var len2: float = ab.length_squared()
	var t: float = 0.0 if len2 <= 0.0 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Distancia RGB ate a cor da paleta mais proxima, ou ate a mistura de duas delas.
func _palette_dist(c: Color) -> float:
	var p: Vector3 = _v(c)
	var tk: Array[Color] = _tokens()
	var best: float = INF
	for i: int in tk.size():
		for j: int in range(i, tk.size()):
			best = minf(best, _seg_dist(p, _v(tk[i]), _v(tk[j])))
	return best


func _near(c: Color, token: Color) -> bool:
	return _v(c).distance_to(_v(token)) <= TOL


func _is_cool_saturated(c: Color) -> bool:
	var hue: float = c.h * 360.0
	return hue >= COOL_HUE_MIN and hue <= COOL_HUE_MAX and c.s > COOL_SAT_MAX and c.v > 0.35


func _is_neon(c: Color) -> bool:
	return c.s >= NEON_SAT and c.v >= NEON_VAL


func _lum(c: Color) -> float:
	var out: Array[float] = []
	for v: float in [c.r, c.g, c.b]:
		out.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * out[0] + 0.7152 * out[1] + 0.0722 * out[2]


func _contrast(a: Color, b: Color) -> float:
	var la: float = _lum(a)
	var lb: float = _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _opaque(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 1.0)


func _flat(c: Control, key: StringName) -> StyleBoxFlat:
	var sb: StyleBox = c.get_theme_stylebox(key)
	return sb as StyleBoxFlat if sb is StyleBoxFlat else null


## Alfa do fundo que o estilo `key` desenha (0 se nao desenha fundo).
func _bg_alpha(c: Control, key: StringName) -> float:
	var f: StyleBoxFlat = _flat(c, key)
	if f == null or not f.draw_center:
		return 0.0
	return f.bg_color.a


func _check_palette(colors: Array, where: String) -> void:
	var off: Array[String] = []
	var cool: Array[String] = []
	for pair: Array in colors:
		var c: Color = pair[0]
		if c.a <= 0.02:
			continue
		var d: float = _palette_dist(c)
		if d > TOL:
			off.append("%s = #%s (dist %.2f)" % [pair[1], c.to_html(false), d])
		if _is_cool_saturated(c) or _is_neon(c):
			cool.append("%s = #%s" % [pair[1], c.to_html(false)])
	assert_gt(colors.size(), 0, "%s: ha cores para conferir" % where)
	assert_true(off.is_empty(), "D-145: %s fora da paleta musgo/creme/terra/folha (%d): %s" % [where, off.size(), "; ".join(off.slice(0, 12))])
	assert_true(cool.is_empty(), "D-145: %s com neon ou ciano/roxo saturado (%d): %s" % [where, cool.size(), "; ".join(cool.slice(0, 12))])


# === 1. paleta ==================================================================================

func test_paleta_d145_nos_paineis_textos_e_botoes() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	var colors: Array = []
	for c: Control in _controls(m):
		colors.append_array(_colors_of(c))
	_check_palette(colors, "menu")


func test_sem_neon_nem_ciano_roxo() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	var bad: Array[String] = []
	for c: Control in _controls(m):
		for pair: Array in _colors_of(c):
			var col: Color = pair[0]
			if col.a > 0.02 and (_is_cool_saturated(col) or _is_neon(col)):
				bad.append("%s = #%s" % [pair[1], col.to_html(false)])
	assert_true(bad.is_empty(), "D-145: sem neon nem ciano/roxo saturado no menu (%d): %s" % [bad.size(), "; ".join(bad.slice(0, 12))])


func test_dialogo_sair_na_paleta() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	m.call(&"press_quit")
	await _settle()
	var dlg: Control = m.call(&"get_quit_dialog") as Control if m.has_method("get_quit_dialog") else null
	assert_not_null(dlg, "get_quit_dialog()")
	if dlg == null:
		return
	assert_true(dlg.is_visible_in_tree(), "o dialogo Sair do jogo? aparece")
	var colors: Array = []
	var nodes: Array[Control] = []
	_walk(dlg, null, nodes)
	for c: Control in nodes:
		colors.append_array(_colors_of(c))
	_check_palette(colors, "dialogo Sair do jogo?")
	m.call(&"cancel_quit")


# === 2. painel, titulo, Jogar e secundarios =======================================================

func test_painel_de_escolhas_musgo_translucido_com_cantos_suaves() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	var panel: PanelContainer = m.call(&"get_content_panel") as PanelContainer
	assert_not_null(panel, "get_content_panel() e um PanelContainer")
	if panel == null:
		return
	var f: StyleBoxFlat = _flat(panel, &"panel")
	assert_not_null(f, "o painel usa StyleBoxFlat")
	if f == null:
		return
	assert_true(_near(f.bg_color, MUSGO), "D-145: painel verde-musgo #1b2419 (e #%s)" % f.bg_color.to_html(false))
	assert_between(f.bg_color.a, PANEL_ALPHA_MIN, PANEL_ALPHA_MAX, "D-145: painel translucido (~70%%), alfa %.2f" % f.bg_color.a)
	assert_gte(_min_radius(f), MIN_PANEL_RADIUS, "D-145: cantos suaves no painel (raio >= %d)" % MIN_PANEL_RADIUS)
	if _border_width(f) > 0:
		assert_true(_near(f.border_color, TERRA), "D-145: contorno terra #a8875c (e #%s)" % f.border_color.to_html(false))
	var rect: Rect2 = panel.get_global_rect().grow(EPS)
	var inside: Array[Button] = []
	inside.append_array(_group(m, SUBMODE_TEXTS))
	inside.append_array(_group(m, DURATION_TEXTS))
	inside.append_array(_group(m, LEVEL_TEXTS))
	var play: Button = _visible_button(m, "Jogar")
	if play != null:
		inside.append(play)
	for b: Button in inside:
		assert_true(rect.encloses(b.get_global_rect()), "o painel de escolhas contem \"%s\"" % b.text)


func test_titulo_creme_e_o_maior_texto() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	var title: Label = null
	var biggest: int = 0
	for l: Label in _labels(m):
		biggest = maxi(biggest, l.get_theme_font_size(&"font_size"))
		if l.text.strip_edges().to_upper() == "REFLEX LANE":
			title = l
	assert_not_null(title, "D-145: o titulo REFLEX LANE esta visivel")
	if title == null:
		return
	var fc: Color = title.get_theme_color(&"font_color")
	assert_true(_near(fc, CREME), "D-145: titulo creme #f2ead3 (e #%s)" % fc.to_html(false))
	assert_almost_eq(fc.a, 1.0, 0.01, "titulo opaco")
	assert_eq(title.get_theme_font_size(&"font_size"), biggest, "o titulo e o maior texto do menu")
	assert_gte(title.get_theme_font_size(&"font_size"), 64, "titulo grande (>= 64 px na base 1920x1080)")
	var panel: Control = m.call(&"get_content_panel") as Control
	var on_panel: bool = panel != null and panel.get_global_rect().grow(EPS).encloses(title.get_global_rect())
	if not on_panel:
		assert_true(_dark_shadow(title), "D-145: titulo sobre a cena 3D tem sombra/contorno escuro")


func test_jogar_em_destaque() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	var play: Button = _visible_button(m, "Jogar")
	if play == null:
		return
	var f: StyleBoxFlat = _flat(play, &"normal")
	assert_not_null(f, "Jogar com StyleBoxFlat no estado normal")
	if f == null:
		return
	assert_true(f.draw_center and _near(f.bg_color, FOLHA), "D-145: Jogar preenchido de verde-folha #9fd36b (e #%s)" % f.bg_color.to_html(false))
	assert_gte(f.bg_color.a, 0.95, "Jogar opaco")
	assert_gte(_min_radius(f), MIN_RADIUS, "Jogar com cantos suaves")
	for key: StringName in [&"font_color", &"font_focus_color", &"font_hover_color"]:
		var fc: Color = play.get_theme_color(key)
		assert_gte(_contrast(_opaque(fc), _opaque(f.bg_color)), CONTRAST_TEXT, "texto do Jogar (%s) legivel sobre o verde" % key)
	var pr: Rect2 = play.get_global_rect()
	var pfont: int = play.get_theme_font_size(&"font_size")
	for b: Button in _buttons(m):
		if b == play:
			continue
		assert_lt(b.size.y, pr.size.y + 0.01, "D-145: Jogar e o botao mais alto (\"%s\" tem %.0f, Jogar %.0f)" % [b.text, b.size.y, pr.size.y])
		assert_lt(b.get_theme_font_size(&"font_size"), pfont + 1, "D-145: Jogar tem a maior fonte entre os botoes (\"%s\")" % b.text)
		var nb: StyleBoxFlat = _flat(b, &"normal")
		if nb != null and nb.draw_center and nb.bg_color.a > 0.5:
			assert_false(_near(nb.bg_color, FOLHA), "D-145: so o Jogar e um bloco verde-folha cheio (\"%s\" tambem e)" % b.text)


func test_secundarios_discretos_numa_linha_abaixo_do_jogar() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	var play: Button = _visible_button(m, "Jogar")
	var sec: Array[Button] = _group(m, SECONDARY_TEXTS)
	if play == null or sec.is_empty():
		return
	var pr: Rect2 = play.get_global_rect()
	var cy: float = sec[0].get_global_rect().get_center().y
	for b: Button in sec:
		var r: Rect2 = b.get_global_rect()
		assert_almost_eq(r.get_center().y, cy, 4.0, "D-145: %s na mesma linha dos outros secundarios" % b.text)
		assert_gte(r.position.y, pr.end.y - EPS, "D-145: %s abaixo do Jogar" % b.text)
		assert_lte(r.size.y * PLAY_HEIGHT_RATIO, pr.size.y + 0.01, "D-145: %s bem mais baixo que o Jogar" % b.text)
		assert_lt(r.size.x, pr.size.x, "D-145: %s mais estreito que o Jogar" % b.text)
		assert_lt(b.get_theme_font_size(&"font_size"), play.get_theme_font_size(&"font_size"), "D-145: %s com fonte menor que a do Jogar" % b.text)
		assert_lte(_bg_alpha(b, &"normal"), GHOST_ALPHA_MAX, "D-145: %s discreto (fundo translucido ou sem fundo)" % b.text)
		var nb: StyleBoxFlat = _flat(b, &"normal")
		if nb != null and nb.draw_center and nb.bg_color.a > 0.02:
			assert_false(_near(nb.bg_color, FOLHA), "D-145: %s nao usa o verde do Jogar" % b.text)


# === 3. seletores segmentados ======================================================================

func _check_segmented(m: Node, texts: Array[String], what: String) -> void:
	var g: Array[Button] = _group(m, texts)
	if g.is_empty():
		return
	var group: ButtonGroup = g[0].button_group
	assert_not_null(group, "%s: segmentos num ButtonGroup" % what)
	var rects: Array[Rect2] = []
	for b: Button in g:
		assert_true(b.toggle_mode, "%s: \"%s\" e um botao de alternar" % [what, b.text])
		assert_eq(b.button_group, group, "%s: \"%s\" no mesmo ButtonGroup" % [what, b.text])
		rects.append(b.get_global_rect())
	rects.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	for i: int in rects.size():
		assert_almost_eq(rects[i].position.y, rects[0].position.y, 1.0, "%s: segmentos numa linha so" % what)
		assert_almost_eq(rects[i].size.y, rects[0].size.y, 1.0, "%s: segmentos da mesma altura" % what)
		assert_almost_eq(rects[i].size.x, rects[0].size.x, 2.0, "%s: segmentos da mesma largura" % what)
		if i > 0:
			var gap: float = rects[i].position.x - rects[i - 1].end.x
			assert_between(gap, -EPS, SEG_MAX_GAP, "D-145: %s colados como um seletor segmentado (vao %.0f px)" % [what, gap])
	# Trilho: um painel que abraca so este seletor (antes de chegar no painel de escolhas).
	var all: Rect2 = rects[0]
	for r: Rect2 in rects:
		all = all.merge(r)
	var track: PanelContainer = null
	var content: Node = m.call(&"get_content_panel") as Node
	var n: Node = g[0].get_parent()
	while n != null and n != content and n != m:
		if n is PanelContainer and (n as Control).get_global_rect().grow(EPS).encloses(all):
			track = n as PanelContainer
			break
		n = n.get_parent()
	assert_not_null(track, "D-145: %s dentro de um trilho proprio (PanelContainer)" % what)
	if track != null:
		var tf: StyleBoxFlat = _flat(track, &"panel")
		assert_not_null(tf, "%s: trilho com StyleBoxFlat" % what)
		if tf != null:
			assert_true(tf.draw_center and (_near(tf.bg_color, SLOT) or _near(tf.bg_color, MUSGO)),
				"D-145: trilho de %s em musgo escuro #243020 (e #%s)" % [what, tf.bg_color.to_html(false)])
			assert_gte(_min_radius(tf), MIN_RADIUS, "%s: trilho de cantos suaves" % what)
		assert_lte(track.size.y, rects[0].size.y + SEG_TRACK_SLACK, "%s: trilho justo nos segmentos" % what)
	# Escolhido: verde-folha cheio com texto escuro; os outros deixam o trilho aparecer.
	for b: Button in g:
		var nf: StyleBoxFlat = _flat(b, &"normal")
		var a: float = nf.bg_color.a if nf != null and nf.draw_center else 0.0
		assert_lte(a, SEG_UNSELECTED_ALPHA_MAX, "D-145: %s \"%s\" sem escolha nao e um bloco cheio" % [what, b.text])
		var pf: StyleBoxFlat = _flat(b, &"pressed")
		assert_not_null(pf, "%s \"%s\": estilo de escolhido (pressed) e StyleBoxFlat" % [what, b.text])
		if pf != null:
			assert_true(pf.draw_center and _near(pf.bg_color, FOLHA) and pf.bg_color.a >= 0.95,
				"D-145: %s \"%s\" escolhido fica verde-folha cheio (e #%s)" % [what, b.text, pf.bg_color.to_html()])
			var fc: Color = b.get_theme_color(&"font_pressed_color")
			assert_gte(_contrast(_opaque(fc), _opaque(pf.bg_color)), CONTRAST_TEXT, "%s \"%s\": texto do escolhido legivel" % [what, b.text])


func test_seletores_segmentados_de_submodo_duracao_e_dificuldade() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	m.call(&"select_submode", "misto")
	await _settle()
	_check_segmented(m, SUBMODE_TEXTS, "submodo")
	_check_segmented(m, DURATION_TEXTS, "duracao")
	_check_segmented(m, LEVEL_TEXTS, "dificuldade")
	var a: Array[Button] = _group(m, SUBMODE_TEXTS)
	var b: Array[Button] = _group(m, DURATION_TEXTS)
	var c: Array[Button] = _group(m, LEVEL_TEXTS)
	if a.is_empty() or b.is_empty() or c.is_empty():
		return
	assert_ne(a[0].button_group, b[0].button_group, "submodo e duracao em grupos separados")
	assert_ne(b[0].button_group, c[0].button_group, "duracao e dificuldade em grupos separados")
	assert_ne(a[0].button_group, c[0].button_group, "submodo e dificuldade em grupos separados")


func _only_pressed(g: Array[Button], chosen: Button, what: String) -> void:
	for b: Button in g:
		assert_eq(b.button_pressed, b == chosen, "%s: so \"%s\" marcado (\"%s\" esta %s)" % [what, chosen.text, b.text, b.button_pressed])


func test_seletores_mudam_a_escolha_e_a_mantem() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	var subs: Array[Button] = _group(m, SUBMODE_TEXTS)
	var durs: Array[Button] = _group(m, DURATION_TEXTS)
	var lvls: Array[Button] = _group(m, LEVEL_TEXTS)
	if subs.is_empty() or durs.is_empty() or lvls.is_empty():
		return
	for i: int in 3:  # Misto, Range, Melee (o Survivor esconde duracao e dificuldade)
		subs[i].pressed.emit()
		assert_eq(str(m.call(&"get_submode")), SUBMODE_IDS[i], "segmento %s escolhe o submodo" % SUBMODE_TEXTS[i])
		_only_pressed(subs, subs[i], "submodo")
	for i: int in durs.size():
		durs[i].pressed.emit()
		assert_eq(int(m.call(&"get_duration")), DURATION_VALUES[i], "segmento %s escolhe a duracao" % DURATION_TEXTS[i])
		_only_pressed(durs, durs[i], "duracao")
	for i: int in lvls.size():
		lvls[i].pressed.emit()
		assert_eq(str(m.call(&"get_level")), LEVELS[i], "segmento %s escolhe a dificuldade" % LEVEL_TEXTS[i])
		_only_pressed(lvls, lvls[i], "dificuldade")
	# Escolher de novo o mesmo segmento mantem a escolha (nada fica sem selecao).
	lvls[2].pressed.emit()
	lvls[2].pressed.emit()
	assert_eq(str(m.call(&"get_level")), "dificil", "repetir o segmento mantem a dificuldade")
	_only_pressed(lvls, lvls[2], "dificuldade repetida")
	# Persistencia: um menu novo abre com as mesmas escolhas marcadas.
	subs[1].pressed.emit()
	durs[1].pressed.emit()
	var m2: Node = spawn_nav(MENU)
	if m2 == null:
		return
	await _settle()
	assert_eq(str(m2.call(&"get_submode")), "range", "menu novo lembra o submodo")
	assert_eq(int(m2.call(&"get_duration")), 2, "menu novo lembra a duracao")
	assert_eq(str(m2.call(&"get_level")), "dificil", "menu novo lembra a dificuldade")
	var g2: Array[Button] = _group(m2, SUBMODE_TEXTS)
	if not g2.is_empty():
		_only_pressed(g2, g2[1], "submodo restaurado")
	var d2: Array[Button] = _group(m2, DURATION_TEXTS)
	if not d2.is_empty():
		_only_pressed(d2, d2[1], "duracao restaurada")
	var l2: Array[Button] = _group(m2, LEVEL_TEXTS)
	if not l2.is_empty():
		_only_pressed(l2, l2[2], "dificuldade restaurada")


func test_escolhas_chegam_ao_modo() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	for t: String in ["Melee", "3 min", "Expert"]:
		var b: Button = _visible_button(m, t)
		if b == null:
			return
		b.pressed.emit()
	var got: Array[Node] = capture(m)
	var node: Node = m.call(&"start") as Node
	assert_eq(got.size(), 1, "start() emite scene_requested uma vez")
	if node != null and node.has_method("get_level"):
		assert_eq(str(node.call(&"get_level")), "expert", "a dificuldade chega ao modo")
	if node != null and node.has_method("get_submode"):
		assert_eq(str(node.call(&"get_submode")), "melee", "o submodo chega ao modo")
	adopt(got)


# === 4. teclado ====================================================================================

func _key(vp: Viewport, code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		vp.push_input(ev)
	await get_tree().process_frame


func test_foco_comeca_no_jogar_e_o_teclado_alcanca_todos_os_botoes() -> void:
	var made: Array = await _menu_in(_view(Vector2(1920.0, 1080.0)))
	if made.is_empty():
		return
	var vp: SubViewport = made[0]
	var m: Node = made[1]
	var play: Button = _visible_button(m, "Jogar")
	if play == null:
		return
	assert_eq(vp.gui_get_focus_owner(), play, "o menu abre com o foco no Jogar")
	var all: Array[Button] = _buttons(m)
	var seen: Array[Button] = [play]
	var queue: Array[Button] = [play]
	var moves: Dictionary = {}
	while not queue.is_empty():
		var at: Button = queue.pop_front()
		for code: Key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			at.grab_focus()
			await _key(vp, code)
			var to: Control = vp.gui_get_focus_owner()
			moves["%s|%d" % [at.text, code]] = to
			if to is Button and all.has(to as Button) and not seen.has(to as Button):
				seen.append(to as Button)
				queue.append(to as Button)
	var missing: Array[String] = []
	for b: Button in all:
		assert_eq(b.focus_mode, Control.FOCUS_ALL, "\"%s\" recebe foco do teclado" % b.text)
		if not seen.has(b):
			missing.append(b.text)
	assert_true(missing.is_empty(), "D-145: setas a partir do Jogar alcancam todos os botoes; faltam %s" % str(missing))
	# Esquerda/direita andam dentro de cada seletor segmentado.
	for texts: Array in [SUBMODE_TEXTS, DURATION_TEXTS, LEVEL_TEXTS]:
		for i: int in texts.size() - 1:
			var to_r: Variant = moves.get("%s|%d" % [texts[i], KEY_RIGHT])
			assert_true(to_r is Button and (to_r as Button).text == texts[i + 1],
				"direita em \"%s\" vai para \"%s\"" % [texts[i], texts[i + 1]])
			var to_l: Variant = moves.get("%s|%d" % [texts[i + 1], KEY_LEFT])
			assert_true(to_l is Button and (to_l as Button).text == texts[i],
				"esquerda em \"%s\" volta para \"%s\"" % [texts[i + 1], texts[i]])
	# Do Jogar: para cima cai na dificuldade (ultimo seletor), para baixo nos secundarios.
	var up: Variant = moves.get("Jogar|%d" % KEY_UP)
	assert_true(up is Button and LEVEL_TEXTS.has((up as Button).text), "seta para cima no Jogar vai para a dificuldade")
	var down: Variant = moves.get("Jogar|%d" % KEY_DOWN)
	assert_true(down is Button and SECONDARY_TEXTS.has((down as Button).text), "seta para baixo no Jogar vai para os secundarios")


func test_enter_escolhe_o_segmento_e_o_jogar_inicia() -> void:
	var made: Array = await _menu_in(_view(Vector2(1920.0, 1080.0)))
	if made.is_empty():
		return
	var vp: SubViewport = made[0]
	var m: Node = made[1]
	var expert: Button = _visible_button(m, "Expert")
	var range_b: Button = _visible_button(m, "Range")
	var ten: Button = _visible_button(m, "10 min")
	var play: Button = _visible_button(m, "Jogar")
	if expert == null or range_b == null or ten == null or play == null:
		return
	for pair: Array in [[expert, "get_level", "expert"], [range_b, "get_submode", "range"], [ten, "get_duration", "10"]]:
		var b: Button = pair[0]
		b.grab_focus()
		await _key(vp, KEY_ENTER)
		assert_eq(str(m.call(StringName(pair[1]))), str(pair[2]), "Enter em \"%s\" escolhe" % b.text)
		assert_true(b.button_pressed, "\"%s\" fica marcado" % b.text)
		await _key(vp, KEY_ENTER)
		assert_true(b.button_pressed, "Enter de novo em \"%s\" mantem a escolha" % b.text)
	var got: Array[Node] = capture(m)
	play.grab_focus()
	await _key(vp, KEY_ENTER)
	assert_eq(got.size(), 1, "Enter no Jogar pede a proxima tela uma vez")
	adopt(got)


func test_foco_visivel_na_paleta() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	for b: Button in _buttons(m):
		var f: StyleBoxFlat = _flat(b, &"focus")
		assert_not_null(f, "\"%s\": foco desenhado (StyleBoxFlat, nao vazio)" % b.text)
		if f == null:
			continue
		assert_gte(_border_width(f), 2, "\"%s\": anel de foco com borda >= 2 px" % b.text)
		assert_true(_near(f.border_color, CREME) or _near(f.border_color, FOLHA),
			"D-145: anel de foco de \"%s\" creme ou folha (e #%s)" % [b.text, f.border_color.to_html(false)])
		assert_gte(f.border_color.a, 0.8, "\"%s\": anel de foco bem visivel" % b.text)


# === 5. legibilidade, 1280x720 e 1920x1080, fundo e heroina ==========================================

func _dark_shadow(c: Control) -> bool:
	if _has_shadow(c):
		var sc: Color = c.get_theme_color(&"font_shadow_color")
		if sc.a >= 0.4 and _lum(sc) <= 0.05:
			return true
	if c.get_theme_constant(&"outline_size") > 0:
		var oc: Color = c.get_theme_color(&"font_outline_color")
		if oc.a >= 0.4 and _lum(oc) <= 0.05:
			return true
	return false


## Fundo escuro proprio (painel ou botao) com alfa >= 0.5 entre o texto e a cena 3D.
func _dark_backing(c: Control, menu: Node) -> bool:
	var n: Node = c
	while n != null and n != menu:
		if n is Control:
			var key: StringName = &"normal" if n is Button else &"panel"
			if n is Button or n is PanelContainer:
				var f: StyleBoxFlat = _flat(n as Control, key)
				if f != null and f.draw_center and f.bg_color.a >= 0.5 and _lum(f.bg_color) <= 0.05:
					return true
		n = n.get_parent()
	return false


func test_textos_legiveis_no_painel_e_sobre_a_cena() -> void:
	var m: Node = await _menu()
	if m == null:
		return
	var panel: PanelContainer = m.call(&"get_content_panel") as PanelContainer
	if panel == null:
		fail_test("get_content_panel() e um PanelContainer")
		return
	var pf: StyleBoxFlat = _flat(panel, &"panel")
	if pf == null:
		fail_test("o painel usa StyleBoxFlat")
		return
	var prect: Rect2 = panel.get_global_rect().grow(EPS)
	var checked: int = 0
	for l: Label in _labels(m):
		var fc: Color = l.get_theme_color(&"font_color")
		if prect.encloses(l.get_global_rect()):
			var need: float = CONTRAST_TEXT if _near(fc, CREME) and fc.a >= 0.99 else CONTRAST_MUTED
			for behind: Color in [Color.WHITE, Color.BLACK]:
				var comp: Color = behind.lerp(_opaque(pf.bg_color), pf.bg_color.a)
				var eff: Color = comp.lerp(_opaque(fc), fc.a)
				assert_gte(_contrast(eff, comp), need, "contraste de \"%s\" no painel (fundo %s por tras)" % [l.text.left(24), behind])
			checked += 1
		else:
			assert_true(_dark_shadow(l) or _dark_backing(l, m),
				"D-145: \"%s\" sobre a cena 3D precisa de sombra/contorno escuro ou fundo escuro proprio" % l.text.left(24))
	for b: Button in _buttons(m):
		if not prect.encloses(b.get_global_rect()):
			assert_true(_dark_shadow(b) or _dark_backing(b, m),
				"D-145: botao \"%s\" fora do painel legivel sobre a cena (fundo escuro proprio ou contorno)" % b.text)
	assert_gt(checked, 2, "ha textos no painel de escolhas")


## Retangulos que tapam a cena: textos, botoes e paineis (o que cobre a tela toda nao conta).
func _blocks(menu: Node, logical: Vector2) -> Array[Control]:
	var out: Array[Control] = []
	for c: Control in _controls(menu):
		if c.size.x <= 0.0 or c.size.y <= 0.0:
			continue
		if c.size.x >= logical.x * 0.6 and c.size.y >= logical.y * 0.6:
			continue
		if c is Label and (c as Label).text.strip_edges() == "":
			continue
		if c is Label or c is Button or c is PanelContainer or c is Panel or c is TextureRect or c is ColorRect:
			out.append(c)
	return out


func test_legivel_sem_sobreposicao_em_1280x720_e_1920x1080() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		var made: Array = await _menu_in(view)
		if made.is_empty():
			return
		var vp: SubViewport = made[0]
		var m: Node = made[1]
		var logical: Vector2 = view["logical"]
		var scale: float = view["scale"]
		var area: Rect2 = Rect2(Vector2.ZERO, logical).grow(EPS)
		var items: Array[Control] = []
		for c: Control in _controls(m):
			if (c is Button or c is Label) and c.size.x > 0.0 and c.size.y > 0.0:
				if c is Label and (c as Label).text.strip_edges() == "":
					continue
				items.append(c)
		var tag: String = "menu @%s" % _tag(win)
		var bad: Array[String] = []
		for c: Control in items:
			var r: Rect2 = c.get_global_rect()
			if not area.encloses(r):
				bad.append("%s fora da tela em %s" % [_name(c), r])
			if float(c.get_theme_font_size(&"font_size")) * scale + 0.01 < MIN_FONT_SCREEN_PX:
				bad.append("%s fonte %.1f px na tela" % [_name(c), c.get_theme_font_size(&"font_size") * scale])
			if c is Button and r.size.y * scale + 0.01 < MIN_BUTTON_SCREEN_HEIGHT:
				bad.append("%s altura %.1f px na tela" % [_name(c), r.size.y * scale])
		for i: int in items.size():
			for j: int in range(i + 1, items.size()):
				if items[i].is_ancestor_of(items[j]) or items[j].is_ancestor_of(items[i]):
					continue
				var inter: Rect2 = items[i].get_global_rect().intersection(items[j].get_global_rect())
				if inter.size.x > EPS and inter.size.y > EPS:
					bad.append("%s sobre %s" % [_name(items[i]), _name(items[j])])
		assert_gt(items.size(), 15, "%s mostra textos e botoes" % tag)
		assert_true(bad.is_empty(), "D-145: %s legivel e sem sobreposicao: %s" % [tag, "; ".join(bad.slice(0, 12))])
		var right: float = 0.0
		for c: Control in _blocks(m, logical):
			right = maxf(right, c.get_global_rect().end.x)
		assert_lte(right, logical.x * UI_MAX_RIGHT,
			"D-145: %s deixa o lado direito livre para a clareira (interface ate %.0f%% da largura; vai ate %.0f px)" % [tag, UI_MAX_RIGHT * 100.0, right])
		vp.queue_free()
		await _settle()


func test_fundo_da_clareira_com_a_heroina_visivel() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		var made: Array = await _menu_in(view)
		if made.is_empty():
			return
		var vp: SubViewport = made[0]
		var m: Node = made[1]
		var logical: Vector2 = view["logical"]
		var tag: String = "@%s" % _tag(win)
		var bg: Node = m.call(&"get_background") as Node
		assert_not_null(bg, "%s: o menu tem o fundo vivo" % tag)
		if bg == null or not need_method(bg, "get_hero") or not need_method(bg, "get_camera") or not need_method(bg, "advance"):
			return
		assert_eq(bg.scene_file_path, FUNDO, "%s: o fundo e a clareira de menu_fundo.tscn (D-122)" % tag)
		var hero: Node3D = bg.call(&"get_hero") as Node3D
		var cam: Camera3D = bg.call(&"get_camera") as Camera3D
		assert_not_null(hero, "%s: a heroina esta no fundo" % tag)
		if hero == null or cam == null:
			return
		assert_true(hero.is_visible_in_tree(), "%s: a heroina esta visivel" % tag)
		for c: Node in m.get_children():
			if c is ColorRect:
				assert_lt((c as ColorRect).color.a, 0.99, "%s: nada opaco de tela cheia por cima da cena" % tag)
		var blocks: Array[Control] = _blocks(m, logical)
		var screen: Rect2 = Rect2(Vector2.ZERO, logical)
		for step: int in 4:
			if step > 0:
				bg.call(&"advance", 7.0)  # outro ponto da orbita lenta
			for h: float in [0.2, HERO_HEIGHT * 0.5, HERO_HEIGHT]:
				var p: Vector3 = hero.global_position + Vector3(0.0, h, 0.0)
				assert_false(cam.is_position_behind(p), "%s: a heroina esta na frente da camera" % tag)
				var s: Vector2 = cam.unproject_position(p)
				assert_true(screen.has_point(s), "%s: a heroina (altura %.1f m) aparece na tela em %s" % [tag, h, s])
				var hits: Array[String] = []
				for c: Control in blocks:
					if c.get_global_rect().has_point(s):
						hits.append(_name(c))
				assert_true(hits.is_empty(), "D-145: %s a heroina (altura %.1f m, em %s) nao fica atras da interface: %s" % [tag, h, s, ", ".join(hits)])
		vp.queue_free()
		await _settle()
