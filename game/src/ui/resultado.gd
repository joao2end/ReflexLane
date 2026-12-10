extends Control
## Result screen (D-009, D-036, D-047): overlay shown by a mode when the match
## ends, with the elo earned and the numbers behind it. setup() before the tree.

signal scene_requested(next: Node)

const PANEL_MIN_WIDTH: float = 760.0
const TILE_MIN_WIDTH: float = 200.0
const BUTTON_SIZE: Vector2 = Vector2(320.0, 72.0)
const SECTION_GAP: int = 24
const TILE_GAP: int = 20
const PERCENT: float = 100.0
const SECONDS_PER_MINUTE: int = 60
const STATE_TITLES: Dictionary = {
	"won": "Vitória!",
	"time_up": "Tempo esgotado",
	"max_hits": "Limite de acertos",
}
const DEFAULT_TITLE: String = "Fim da partida"
const WAVE_MET_TITLE: String = "Objetivo cumprido!"
const WAVE_NOT_MET_TITLE: String = "Tempo esgotado"
const WAVE_MET_TEXT: String = "Cumprido"
const WAVE_NOT_MET_TEXT: String = "Não cumprido"
## D-065: Farm objectives, one line each with a mark (these marks appear nowhere else here).
const OBJECTIVES_CAPTION: String = "Objetivos"
const MARK_DONE: String = "✓"
const MARK_NOT_DONE: String = "✗"
const OBJECTIVE_GAP: int = 4
## D-060: chosen Reflexo augments, as chips under the tiles.
const AUGMENTS_CAPTION: String = "Aprimoramentos escolhidos"
const CHIP_GAP: int = 12
const CHIP_PAD: Vector2 = Vector2(16.0, 6.0)

var auto_navigate: bool = true

var _result: Dictionary = {}
var _again_button: Button
var _next_button: Button


func setup(result: Dictionary) -> void:
	_result = result


func get_result() -> Dictionary:
	return _result


func get_rating() -> String:
	return str(_result.get("rating", ""))


func play_again() -> void:
	var extra: Dictionary = {}
	if _result.has("objective"):
		extra["objective"] = str(_result.get("objective"))
	if _result.has("exercise"):
		extra["exercise"] = str(_result.get("exercise"))
	var next: Node = Flow.build_mode(str(_result.get("mode", "")), str(_result.get("elo_played", "")), extra)
	_request(next)


## D-054: elo unlocked by this result ("" unless a won Kiting below the top).
func get_next_elo() -> String:
	if str(_result.get("mode", "")) != MatchResult.MODE_KITING or str(_result.get("state", "")) != "won":
		return ""
	return ProgressStore.next_elo(str(_result.get("elo_played", "")))


## D-054: plays Kiting at the next elo; null (and no navigation) when there is none.
func next_elo() -> Node:
	var elo: String = get_next_elo()
	if elo == "":
		return null
	var next: Node = Flow.build_mode(MatchResult.MODE_KITING, elo)
	_request(next)
	return next


func go_to_menu() -> void:
	_request(Flow.build_menu())


func _request(next: Node) -> void:
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


func _ready() -> void:
	UiStyle.full_rect(self)
	_build()
	var main_button: Button = _next_button if _next_button != null else _again_button
	main_button.grab_focus.call_deferred()


func _build() -> void:
	var shade: ColorRect = ColorRect.new()
	shade.color = UiStyle.with_alpha(Palette.NEUTRO_ESCURO, UiStyle.OVERLAY_ALPHA)
	add_child(shade)
	UiStyle.full_rect(shade)

	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = UiStyle.box(Palette.ARENA_CHAO, Palette.ARENA_LINHA)
	style.set_content_margin_all(UiStyle.PANEL_PAD)
	panel.add_theme_stylebox_override(&"panel", style)
	panel.custom_minimum_size = Vector2(PANEL_MIN_WIDTH, 0.0)
	center.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", SECTION_GAP)
	panel.add_child(col)

	var mode: String = str(_result.get("mode", ""))
	var muted: Color = UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)
	col.add_child(UiStyle.label(_title(mode),
		UiStyle.SIZE_HEADING, Palette.AGUA_BASE))
	col.add_child(UiStyle.label("%s  ·  jogado no elo %s" % [
		Flow.mode_name(mode), Flow.elo_name(str(_result.get("elo_played", "")))], UiStyle.SIZE_SMALL, muted))

	var elo_box: VBoxContainer = VBoxContainer.new()
	elo_box.add_child(UiStyle.label("Seu elo", UiStyle.SIZE_BODY, muted))
	elo_box.add_child(UiStyle.label(Flow.elo_name(get_rating()), UiStyle.SIZE_TITLE, Palette.CRISTAL_BASE))
	col.add_child(elo_box)

	var tiles: HBoxContainer = HBoxContainer.new()
	tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	tiles.add_theme_constant_override(&"separation", TILE_GAP)
	col.add_child(tiles)
	var seconds: float = float(_result.get("seconds", 0.0))
	if mode == MatchResult.MODE_FARM:
		var cpm: String = ("%.1f" % float(_result.get("cs_per_min", 0.0))).replace(".", ",")
		var hp: int = roundi(float(_result.get("hp_ratio", 0.0)) * PERCENT)
		_tile(tiles, cpm, "CS/min")
		_tile(tiles, str(int(_result.get("cs", 0))), "CS")
		_tile(tiles, "%d%%" % hp, "Vida restante")
	elif mode == MatchResult.MODE_KITING:
		_tile(tiles, "%d/%d" % [int(_result.get("phases_cleared", 0)), Rules.KITING_MAX_ENEMIES], "Fases vencidas")
		_tile(tiles, str(int(_result.get("restarts", 0))), "Reinícios")
	elif mode == MatchResult.MODE_WAVE:
		_tile(tiles, WaveObjectives.display_name(str(_result.get("objective", ""))), "Objetivo")
		_tile(tiles, WAVE_MET_TEXT if bool(_result.get("met", false)) else WAVE_NOT_MET_TEXT, "Status")
	elif mode == MatchResult.MODE_COMBOS:
		_tile(tiles, ComboTable.display_name_of(str(_result.get("exercise", ""))), "Exercício")
		_tile(tiles, "%d/%d" % [int(_result.get("successes", 0)), int(_result.get("attempts", 0))], "Acertos")
		_tile(tiles, "%s s" % ("%.1f" % float(_result.get("avg_seconds", 0.0))).replace(".", ","), "Tempo médio")
	elif mode == MatchResult.MODE_REFLEXO:
		var avg: float = float(_result.get("avg_reaction_ms", -1.0))
		_tile(tiles, "%d%%" % roundi(float(_result.get("dodge_rate", 0.0)) * PERCENT), "Taxa de desvio")
		_tile(tiles, "%d ms" % roundi(avg) if avg >= 0.0 else "-", "Reação média")
		_tile(tiles, "%d / %d" % [int(_result.get("dodged", 0)), int(_result.get("hit", 0))], "Desvios / acertos")
	_tile(tiles, _clock_text(seconds), "Tempo")
	if mode == MatchResult.MODE_REFLEXO:
		_augment_chips(col, muted)
	if mode == MatchResult.MODE_FARM:
		_objective_list(col, muted)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", TILE_GAP)
	if get_next_elo() != "":
		_next_button = UiStyle.button("Próximo elo", UiStyle.SIZE_BODY, Palette.CRISTAL_BASE)
		_next_button.custom_minimum_size = BUTTON_SIZE
		_next_button.pressed.connect(_on_next_pressed)
		buttons.add_child(_next_button)
	_again_button = UiStyle.button("Jogar de novo", UiStyle.SIZE_BODY, Palette.PLANTA_BASE)
	_again_button.custom_minimum_size = BUTTON_SIZE
	_again_button.pressed.connect(play_again)
	buttons.add_child(_again_button)
	var menu_button: Button = UiStyle.button("Menu", UiStyle.SIZE_BODY, Palette.AGUA_BASE)
	menu_button.custom_minimum_size = BUTTON_SIZE
	menu_button.pressed.connect(go_to_menu)
	buttons.add_child(menu_button)
	col.add_child(buttons)
	col.add_child(UiStyle.label("Enter: escolher   ·   Esc: menu", UiStyle.SIZE_SMALL, muted))


func _title(mode: String) -> String:
	if mode == MatchResult.MODE_WAVE:
		return WAVE_MET_TITLE if bool(_result.get("met", false)) else WAVE_NOT_MET_TITLE
	return str(STATE_TITLES.get(str(_result.get("state", "")), DEFAULT_TITLE))


func _on_next_pressed() -> void:
	next_elo()


## D-060: one chip per chosen augment (stacked ones once, "Nome x2"), rarity border.
func _augment_chips(parent: Container, muted: Color) -> void:
	var ids: Variant = _result.get("augments", [])
	if not ids is Array or (ids as Array).is_empty():
		return
	var order: Array[String] = []
	var counts: Dictionary = {}
	for v: Variant in ids as Array:
		var id: String = str(v)
		if not counts.has(id):
			order.append(id)
			counts[id] = 0
		counts[id] = int(counts[id]) + 1
	var data: AugmentSet = AugmentSet.load_default()
	var box: VBoxContainer = VBoxContainer.new()
	box.add_child(UiStyle.label(AUGMENTS_CAPTION, UiStyle.SIZE_SMALL, muted))
	var flow: HFlowContainer = HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override(&"h_separation", CHIP_GAP)
	flow.add_theme_constant_override(&"v_separation", CHIP_GAP)
	box.add_child(flow)
	for id: String in order:
		var aug: Augment = data.find(id) if data != null else null
		var text: String = aug.name if aug != null else id
		var n: int = int(counts[id])
		if n > 1:
			text = "%s x%d" % [text, n]
		var chip: PanelContainer = PanelContainer.new()
		var style: StyleBoxFlat = UiStyle.box(Palette.NEUTRO_ESCURO,
			UiStyle.rarity_color(aug.rarity if aug != null else ""))
		style.content_margin_left = CHIP_PAD.x
		style.content_margin_right = CHIP_PAD.x
		style.content_margin_top = CHIP_PAD.y
		style.content_margin_bottom = CHIP_PAD.y
		chip.add_theme_stylebox_override(&"panel", style)
		chip.add_child(UiStyle.label(text, UiStyle.SIZE_SMALL, Palette.AGUA_ACENTO))
		flow.add_child(chip)
	parent.add_child(box)


## D-065: "✓ name" / "✗ name" for each Farm objective (nothing without objectives).
func _objective_list(parent: Container, muted: Color) -> void:
	var objs: Variant = _result.get("objectives", [])
	if not objs is Array or (objs as Array).is_empty():
		return
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", OBJECTIVE_GAP)
	box.add_child(UiStyle.label(OBJECTIVES_CAPTION, UiStyle.SIZE_SMALL, muted))
	for v: Variant in objs as Array:
		if not v is Dictionary:
			continue
		var d: Dictionary = v as Dictionary
		var ok: bool = bool(d.get("done", false))
		var line: Label = UiStyle.label("%s  %s" % [MARK_DONE if ok else MARK_NOT_DONE, str(d.get("name", ""))],
			UiStyle.SIZE_BODY, Palette.VIDA if ok else Palette.DANO)
		box.add_child(line)
	parent.add_child(box)


## Value on top, caption below (reads "4 / Reinícios").
func _tile(parent: Container, value: String, caption: String) -> void:
	var tile: PanelContainer = PanelContainer.new()
	tile.add_theme_stylebox_override(&"panel", UiStyle.box(Palette.NEUTRO_ESCURO, Palette.ARENA_LINHA))
	tile.custom_minimum_size = Vector2(TILE_MIN_WIDTH, 0.0)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_child(UiStyle.label(value, UiStyle.SIZE_BIG_VALUE))
	v.add_child(UiStyle.label(caption, UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))
	tile.add_child(v)
	parent.add_child(tile)


static func _clock_text(seconds: float) -> String:
	var s: int = maxi(roundi(seconds), 0)
	return "%d:%02d" % [s / SECONDS_PER_MINUTE, s % SECONDS_PER_MINUTE]
