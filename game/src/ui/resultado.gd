extends Control
## Result screen (D-009, D-047, D-077: Kiting, D-114, D-136): overlay shown by a mode when the match
## ends, with the difficulty level played and the numbers of the match (no rating). setup() before the tree.
## D-158: the Pearls of the match, the balance and the missions completed in it (results without
## those keys, old history/harness ones, show as before).

signal scene_requested(next: Node)

const PANEL_MIN_WIDTH: float = 760.0
const TILE_MIN_WIDTH: float = 200.0
const BUTTON_SIZE: Vector2 = Vector2(320.0, 72.0)
const SECTION_GAP: int = 24
const TILE_GAP: int = 20
const SECONDS_PER_MINUTE: int = 60
const STATE_TITLES: Dictionary = {
	"won": "Vitória!",
	"time_up": "Tempo esgotado",
	"max_hits": "Limite de acertos",
	"dead": "Fim do Survivor",
}
const DEFAULT_TITLE: String = "Fim da partida"
const PEARLS_GAIN: String = "+%d %s"
const PEARLS_TOTAL: String = "Saldo: %d %s"
const MISSIONS_TITLE: String = "Missões concluídas"
const MISSIONS_SEPARATOR: String = "  ·  "

var auto_navigate: bool = true

var _result: Dictionary = {}
var _again_button: Button


func setup(result: Dictionary) -> void:
	_result = result


func get_result() -> Dictionary:
	return _result


## D-136: the difficulty level played ("" for the Survivor).
func get_level() -> String:
	return str(_result.get("level_played", ""))


## Same mode, level (D-136), duration (D-094) and Kiting submode (D-096) again.
## D-116: and the same loadout (armor + weapons of the result, upgrade levels of the save).
func play_again() -> void:
	var extra: Dictionary = Flow.play_extra(str(_result.get("mode", "")), float(_result.get("duration_s", 0.0)),
		_submode())
	if _result.has("armor") or _result.has("weapons"):
		extra.merge(Flow.loadout_extra(str(_result.get("armor", "")), _result.get("weapons", []) as Array), true)
	var next: Node = Flow.build_mode(str(_result.get("mode", "")), get_level(), extra)
	_request(next)


## D-096: the Kiting submode of the result ("" when none).
func _submode() -> String:
	return str(_result.get("submode", ""))


func _is_survivor() -> bool:
	return MatchResult.is_survivor(_result)


func go_to_menu() -> void:
	_request(Flow.build_menu())


func _request(next: Node) -> void:
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


func _ready() -> void:
	UiStyle.full_rect(self)
	_build()
	_again_button.grab_focus.call_deferred()


func _build() -> void:
	var shade: ColorRect = ColorRect.new()
	shade.color = UiStyle.with_alpha(Palette.NEUTRO_ESCURO, UiStyle.OVERLAY_ALPHA)
	add_child(shade)
	UiStyle.full_rect(shade)

	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = UiStyle.box(Palette.PEDRA_CHAO, Palette.PEDRA_BLOCO)
	style.set_content_margin_all(UiStyle.PANEL_PAD)
	panel.add_theme_stylebox_override(&"panel", style)
	panel.custom_minimum_size = Vector2(PANEL_MIN_WIDTH, 0.0)
	center.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", SECTION_GAP)
	panel.add_child(col)

	var mode: String = str(_result.get("mode", ""))
	var muted: Color = UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)
	col.add_child(UiStyle.label(_title(),
		UiStyle.SIZE_HEADING, Palette.AGUA_BASE))
	var mode_text: String = Flow.mode_name(mode)
	var sub: String = _submode()
	if mode == MatchResult.MODE_KITING and sub != "" and sub != MatchResult.SUBMODE_MISTO:
		mode_text = "%s  ·  %s" % [mode_text, Flow.submode_name(sub)]
	var seconds: float = float(_result.get("seconds", 0.0))
	if _is_survivor():
		# D-096: no level; time survived, kills and the record.
		col.add_child(UiStyle.label(mode_text, UiStyle.SIZE_SMALL, muted))
		_survivor_body(col, seconds, muted)
	else:
		col.add_child(UiStyle.label("%s  ·  Dificuldade %s" % [mode_text, Flow.level_name(get_level())],
			UiStyle.SIZE_BODY, Palette.CRISTAL_BASE))
		_match_body(col, mode, seconds)
	if _result.has("pearls"):
		_pearls_body(col, muted)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", TILE_GAP)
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


## The numbers of the match (Kiting Misto/Range/Melee).
func _match_body(col: Container, mode: String, seconds: float) -> void:
	var tiles: HBoxContainer = _tiles_row(col)
	if mode == MatchResult.MODE_KITING:
		_tile(tiles, "%d/%d" % [int(_result.get("phases_cleared", 0)), Rules.KITING_MAX_ENEMIES], "Fases vencidas")
		_tile(tiles, str(int(_result.get("restarts", 0))), "Reinícios")
		_tile(tiles, "%d min" % roundi(float(_result.get("duration_s", Rules.MAX_MATCH_SECONDS)) / SECONDS_PER_MINUTE), "Duração")
	_tile(tiles, _clock_text(seconds), "Tempo")


## D-096 Survivor: time survived, kills and the record (the best of the saved one and this).
func _survivor_body(col: Container, seconds: float, muted: Color) -> void:
	var best_s: float = float(ProgressStore.new().survivor_best().get("seconds", 0.0))
	var box: VBoxContainer = VBoxContainer.new()
	box.add_child(UiStyle.label("Tempo sobrevivido", UiStyle.SIZE_BODY, muted))
	box.add_child(UiStyle.label(_clock_text(seconds), UiStyle.SIZE_TITLE, Palette.CRISTAL_BASE))
	if seconds > 0.0 and seconds >= best_s:
		box.add_child(UiStyle.label("Novo recorde!", UiStyle.SIZE_BODY, Palette.PLANTA_BASE))
	col.add_child(box)
	var tiles: HBoxContainer = _tiles_row(col)
	_tile(tiles, str(int(_result.get("kills", 0))), "Abates")
	_tile(tiles, _clock_text(maxf(best_s, seconds)), "Recorde")


## D-158: "+62 Pérolas", the balance and the names of the missions completed in the match.
func _pearls_body(col: Container, muted: Color) -> void:
	var currency: String = Progression.get_default().currency_name
	var box: VBoxContainer = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", TILE_GAP)
	row.add_child(UiStyle.label(PEARLS_GAIN % [int(_result.get("pearls", 0)), currency], UiStyle.SIZE_HEADING,
		Palette.PLANTA_BASE))
	if _result.has("pearls_total"):
		row.add_child(UiStyle.label(PEARLS_TOTAL % [int(_result.get("pearls_total", 0)), currency],
			UiStyle.SIZE_BODY, muted))
	box.add_child(row)
	var names: PackedStringArray = PackedStringArray()
	var done: Variant = _result.get("missions_done", [])
	if done is Array:
		for id: Variant in (done as Array):
			var m: MissionDef = Arsenal.get_default().get_mission(str(id))
			if m != null:
				names.append(m.name)
	if not names.is_empty():
		box.add_child(UiStyle.label(MISSIONS_TITLE, UiStyle.SIZE_SMALL, muted))
		var l: Label = UiStyle.label(MISSIONS_SEPARATOR.join(names), UiStyle.SIZE_BODY, Palette.CRISTAL_BASE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(PANEL_MIN_WIDTH - UiStyle.PANEL_PAD * 2.0, 0.0)
		box.add_child(l)
	col.add_child(box)


func _tiles_row(col: Container) -> HBoxContainer:
	var tiles: HBoxContainer = HBoxContainer.new()
	tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	tiles.add_theme_constant_override(&"separation", TILE_GAP)
	col.add_child(tiles)
	return tiles


func _title() -> String:
	return str(STATE_TITLES.get(str(_result.get("state", "")), DEFAULT_TITLE))


## Value on top, caption below (reads "4 / Reinícios").
func _tile(parent: Container, value: String, caption: String) -> void:
	var tile: PanelContainer = PanelContainer.new()
	tile.add_theme_stylebox_override(&"panel", UiStyle.box(Palette.NEUTRO_ESCURO, Palette.PEDRA_BLOCO))
	tile.custom_minimum_size = Vector2(TILE_MIN_WIDTH, 0.0)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_child(UiStyle.label(value, UiStyle.SIZE_BIG_VALUE))
	v.add_child(UiStyle.label(caption, UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))
	tile.add_child(v)
	parent.add_child(tile)


static func _clock_text(seconds: float) -> String:
	var s: int = maxi(roundi(seconds), 0)
	return "%d:%02d" % [s / SECONDS_PER_MINUTE, s % SECONDS_PER_MINUTE]
