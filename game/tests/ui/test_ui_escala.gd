extends "res://tests/_support/contract_test.gd"
## Escala da interface (bug do usuario: em 1280x720 o menu corta "Historico"/"Controles").
## Toda tela cabe e continua legivel em qualquer janela 16:9 de 1280x720 para cima e em 16:10 1440x900.
## Contrato: tests/CONTRATO_ui_escala.md.
##
## Como o headless nao redimensiona janela de verdade, cada tela e montada dentro de um SubViewport
## com o tamanho LOGICO que o Godot daria para aquela janela segundo as configuracoes de
## display/window/stretch do projeto (mesma conta do motor). Com stretch "disabled" o tamanho logico
## e a propria janela (escala 1): e isso que corta o menu hoje.

const MENU: String = "res://src/ui/menu.tscn"
const RESULT: String = "res://src/ui/resultado.tscn"
const HISTORY: String = "res://src/ui/historico.tscn"
const CONTROLS: String = "res://src/ui/controles.tscn"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const PROGRESS_STORE: String = "res://src/core/progress_store.gd"

const BASE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
## Janelas alvo (pixels de tela).
const WINDOWS: Array[Vector2] = [
	Vector2(1280.0, 720.0),
	Vector2(1366.0, 768.0),
	Vector2(1600.0, 900.0),
	Vector2(1920.0, 1080.0),
	Vector2(2560.0, 1440.0),
	Vector2(1440.0, 900.0),
]
## Botao clicavel: altura minima em pixels de TELA.
const MIN_BUTTON_SCREEN_HEIGHT: float = 36.0
## Texto legivel: tamanho de fonte minimo em pixels de TELA.
const MIN_FONT_SCREEN_PX: float = 12.0
## Folga de arredondamento (pixels logicos).
const EPS: float = 1.0
const MODES: Array[String] = ["kiting", "farm", "wave", "combos", "reflexo"]
const SETTLE_FRAMES: int = 3


# --- modelo de escala (igual ao Window do Godot 4) ---------------------------

## {"logical": Vector2 (area visivel em unidades da UI), "scale": float (pixels de tela por unidade)}.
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
		var win_ratio: float = win.y / win.x
		var base_ratio: float = base.y / base.x
		match aspect:
			"expand":
				var s: float = minf(win.x / base.x, win.y / base.y)
				logical = win / s
			"keep_width":
				logical = Vector2(base.x, base.x * win_ratio) if win_ratio >= base_ratio else base
			"keep_height":
				logical = Vector2(base.y / win_ratio, base.y) if win_ratio <= base_ratio else base
			_:  # "keep" e "ignore"
				logical = base
	var scale: float = minf(win.x / logical.x, win.y / logical.y)
	return {"logical": logical / factor, "scale": scale * factor}


func _tag(win: Vector2) -> String:
	return "%dx%d" % [int(win.x), int(win.y)]


# --- montagem -----------------------------------------------------------------

func _viewport(logical: Vector2) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(roundi(logical.x), roundi(logical.y))
	vp.own_world_3d = true
	vp.disable_3d = false
	add_child_autofree(vp)
	return vp


func _screen(path: String) -> Node:
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return null
	var n: Node = packed.instantiate()
	if "auto_navigate" in n:
		n.set("auto_navigate", false)
	return n


func _settle() -> void:
	for i: int in SETTLE_FRAMES:
		await get_tree().process_frame


## Labels e botoes visiveis (com texto/tamanho) dentro de `root`.
func _items(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	_collect(root, out)
	return out


func _collect(n: Node, out: Array[Control]) -> void:
	if n is Control:
		var c: Control = n as Control
		if not c.is_visible_in_tree():
			return
		if (c is Button or c is Label) and c.size.x > 0.0 and c.size.y > 0.0:
			if not (c is Label and (c as Label).text.strip_edges() == ""):
				out.append(c)
	elif n is CanvasItem and not (n as CanvasItem).visible:
		return
	elif n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	for ch: Node in n.get_children():
		_collect(ch, out)


func _name(c: Control) -> String:
	var t: String = ""
	if c is Button:
		t = (c as Button).text
	elif c is Label:
		t = (c as Label).text
	return "%s \"%s\"" % [c.get_class(), t.left(40)]


## Confere uma tela ja montada no SubViewport: tudo dentro da area visivel, botoes altos o
## bastante, fonte legivel e botoes sem sobreposicao. Devolve quantos itens conferiu.
func _check(root: Node, win: Vector2, view: Dictionary, what: String) -> int:
	var logical: Vector2 = view["logical"]
	var scale: float = view["scale"]
	var area: Rect2 = Rect2(Vector2.ZERO, logical).grow(EPS)
	var items: Array[Control] = _items(root)
	var buttons: Array[Rect2] = []
	var bad_out: Array[String] = []
	var bad_small: Array[String] = []
	var bad_font: Array[String] = []
	for c: Control in items:
		var r: Rect2 = c.get_global_rect()
		if not area.encloses(r):
			bad_out.append("%s em %s" % [_name(c), r])
		var font_px: float = float(c.get_theme_font_size(&"font_size")) * scale
		if font_px + 0.01 < MIN_FONT_SCREEN_PX:
			bad_font.append("%s fonte %.1f px" % [_name(c), font_px])
		if c is Button:
			buttons.append(r)
			if r.size.y * scale + 0.01 < MIN_BUTTON_SCREEN_HEIGHT:
				bad_small.append("%s altura %.1f px" % [_name(c), r.size.y * scale])
	var tag: String = "%s @%s (logico %dx%d, escala %.3f)" % [what, _tag(win), int(logical.x), int(logical.y), scale]
	assert_true(bad_out.is_empty(), "%s: fora da tela: %s" % [tag, ", ".join(bad_out)])
	assert_true(bad_small.is_empty(), "%s: botao baixo demais (< %d px): %s" % [tag, int(MIN_BUTTON_SCREEN_HEIGHT), ", ".join(bad_small)])
	assert_true(bad_font.is_empty(), "%s: texto pequeno demais (< %d px): %s" % [tag, int(MIN_FONT_SCREEN_PX), ", ".join(bad_font)])
	var overlaps: Array[String] = []
	for i: int in buttons.size():
		for j: int in range(i + 1, buttons.size()):
			var inter: Rect2 = buttons[i].intersection(buttons[j])
			if inter.size.x > EPS and inter.size.y > EPS:
				overlaps.append("%s x %s" % [buttons[i], buttons[j]])
	assert_true(overlaps.is_empty(), "%s: botoes sobrepostos: %s" % [tag, ", ".join(overlaps)])
	return items.size()


# --- (1) guardrail das configuracoes do projeto ------------------------------

func test_projeto_escala_a_ui_com_canvas_items() -> void:
	assert_eq(str(ProjectSettings.get_setting("display/window/stretch/mode", "disabled")), "canvas_items",
		"display/window/stretch/mode deve ser canvas_items (a UI escala com a janela)")
	var aspect: String = str(ProjectSettings.get_setting("display/window/stretch/aspect", "keep"))
	assert_true(aspect == "expand" or aspect == "keep",
		"display/window/stretch/aspect deve ser expand (ou keep); esta %s" % aspect)
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)), int(BASE_SIZE.x),
		"tamanho base 1920 de largura")
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)), int(BASE_SIZE.y),
		"tamanho base 1080 de altura")
	assert_almost_eq(float(ProjectSettings.get_setting("display/window/stretch/scale", 1.0)), 1.0, 0.001,
		"display/window/stretch/scale fica 1")


func test_janela_raiz_usa_a_escala_do_projeto() -> void:
	var root: Window = get_tree().root
	assert_eq(root.content_scale_mode, Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"a janela raiz roda com content_scale_mode = CANVAS_ITEMS")
	assert_eq(root.content_scale_size, Vector2i(BASE_SIZE), "content_scale_size = 1920x1080")


func test_modelo_de_escala_em_1280x720() -> void:
	# Com o contrato cumprido, 1280x720 vira uma area logica 1920x1080 em escala 2/3.
	var v: Dictionary = _view(Vector2(1280.0, 720.0))
	assert_almost_eq((v["logical"] as Vector2).x, 1920.0, 1.0, "largura logica em 1280x720")
	assert_almost_eq((v["logical"] as Vector2).y, 1080.0, 1.0, "altura logica em 1280x720")
	assert_almost_eq(float(v["scale"]), 1280.0 / 1920.0, 0.001, "escala em 1280x720")


# --- (2) cada tela em cada janela --------------------------------------------

func test_menu_cabe_com_cada_modo() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		var vp: SubViewport = _viewport(view["logical"])
		var menu: Node = _screen(MENU)
		if menu == null:
			return
		vp.add_child(menu)
		await _settle()
		if not need_method(menu, "select_mode"):
			return
		for mode: String in MODES:
			menu.call(&"select_mode", mode)
			await _settle()
			var n: int = _check(menu, win, view, "menu[%s]" % mode)
			assert_gt(n, 10, "menu[%s] mostra botoes e textos" % mode)
		# O botao "Historico" e o "Controles" existem e estao visiveis (o bug original).
		var names: Array[String] = []
		for c: Control in _items(menu):
			if c is Button:
				names.append((c as Button).text)
		assert_has(names, "Histórico", "menu @%s tem o botao Historico" % _tag(win))
		assert_has(names, "Controles", "menu @%s tem o botao Controles" % _tag(win))
		vp.queue_free()
		await _settle()


func _result_for(mode: String) -> Dictionary:
	var r: Dictionary = {"mode": mode, "elo_played": "grao_mestre", "rating": "grao_mestre", "seconds": 299.0}
	match mode:
		"kiting":
			# Vencido abaixo do topo: tambem mostra "Proximo elo" (3 botoes).
			r.merge({"state": "won", "elo_played": "prata", "phases_cleared": 5, "restarts": 12})
		"farm":
			r.merge({"state": "time_up", "cs": 88, "cs_per_min": 17.6, "hp_ratio": 0.35})
		"wave":
			r.merge({"state": "time_up", "objective": "recall", "met": false})
		"combos":
			r.merge({"state": "time_up", "exercise": "r_q_ataque", "successes": 18, "attempts": 20, "avg_seconds": 1.25})
		"reflexo":
			r.merge({"state": "time_up", "avg_reaction_ms": 312.0, "dodge_rate": 0.85, "dodged": 34, "hit": 6})
	return r


func test_resultado_cabe_em_cada_modo() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		for mode: String in MODES:
			var vp: SubViewport = _viewport(view["logical"])
			var screen: Node = _screen(RESULT)
			if screen == null:
				return
			if not need_method(screen, "setup"):
				screen.free()
				return
			screen.call(&"setup", _result_for(mode))
			vp.add_child(screen)
			await _settle()
			var n: int = _check(screen, win, view, "resultado[%s]" % mode)
			assert_gt(n, 5, "resultado[%s] mostra botoes e textos" % mode)
			vp.queue_free()
	await _settle()


## Save proprio deste teste (unico por processo e por teste): o historico le o caminho padrao
## do ProgressStore no _ready, entao o caminho aponta para ca do seed ate o fim do teste.
var _hist_path: String = ""
var _hist_prev_default: String = ""


func after_each() -> void:
	if _hist_path != "":
		var s: GDScript = load(PROGRESS_STORE) as GDScript
		if s != null:
			s.call(&"set_default_path", _hist_prev_default)
		if FileAccess.file_exists(_hist_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_hist_path))
		_hist_path = ""
	super.after_each()


func _seed_history() -> void:
	var s: GDScript = need_script(PROGRESS_STORE)
	if s == null:
		return
	_hist_prev_default = str(s.call(&"get_default_path"))
	_hist_path = unique_user_path("test_ui_escala_historico", "json")
	s.call(&"set_default_path", _hist_path)
	var store: Object = s.new(_hist_path)
	for mode: String in MODES:
		for i: int in 12:
			var r: Dictionary = _result_for(mode)
			r["rating"] = "grao_mestre" if i % 2 == 0 else "desafiante"
			store.call(&"append", r)
	assert_eq((store.call(&"history", "") as Array).size(), MODES.size() * 12,
		"seed do historico gravou %d partidas em %s" % [MODES.size() * 12, _hist_path])


func test_historico_cabe_com_lista_cheia() -> void:
	_seed_history()
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		var vp: SubViewport = _viewport(view["logical"])
		var screen: Node = _screen(HISTORY)
		if screen == null:
			return
		vp.add_child(screen)
		await _settle()
		if not need_method(screen, "select_mode"):
			return
		for mode: String in MODES:
			screen.call(&"select_mode", mode)
			await _settle()
			var n: int = _check(screen, win, view, "historico[%s]" % mode)
			assert_gt(n, 20, "historico[%s] mostra a lista de partidas" % mode)
		vp.queue_free()
		await _settle()


func test_controles_cabe() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		var vp: SubViewport = _viewport(view["logical"])
		var screen: Node = _screen(CONTROLS)
		if screen == null:
			return
		vp.add_child(screen)
		await _settle()
		var n: int = _check(screen, win, view, "controles")
		assert_gt(n, 12, "controles mostra as acoes")
		vp.queue_free()
		await _settle()


func test_hud_de_habilidades_cabe_no_kiting() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		var vp: SubViewport = _viewport(view["logical"])
		var packed: PackedScene = need_scene(KITING)
		if packed == null:
			return
		var m: Node = packed.instantiate()
		if not need_method(m, "scenario_setup") or not need_method(m, "get_hud"):
			m.free()
			return
		if "auto_navigate" in m:
			m.set("auto_navigate", false)
		m.call(&"scenario_setup", {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
		vp.add_child(m)
		await wait_physics_frames(2)
		await _settle()
		var hud: Node = m.call(&"get_hud") as Node
		assert_not_null(hud, "kiting tem o HUD de habilidades")
		if hud == null:
			return
		var n: int = _check(hud, win, view, "hud_kiting")
		assert_gt(n, 6, "HUD mostra os slots e a dica")
		vp.queue_free()
		await _settle()
