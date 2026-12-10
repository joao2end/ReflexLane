class_name ReflexoAugmentHud
extends CanvasLayer
## D-060 feedback (tests/CONTRATO_bug_aprimoramentos.md): what the player chose is visible
## during the match.
## - AugmentPanel: active augments (first-choice order, xN stacks, rarity color), top right.
## - ShieldIndicator: shield icon + charges while the player has charges (and a translucent
##   bubble around the hero model).
## - AugmentToast: name of the augment just chosen, for TOAST_SECONDS of game time.
## Everything is driven by signals (choice, block); only the toast timer ticks, and only
## while the toast is shown. Nothing here takes the mouse.

const NODE_NAME: String = "AugmentHud"
const PANEL_NAME: String = "AugmentPanel"
const SHIELD_NAME: String = "ShieldIndicator"
const TOAST_NAME: String = "AugmentToast"
const BUBBLE_NAME: String = "ShieldBubble"
const TEAM_RING_NODE: String = "TeamRing"
## Below the augment cards (ReflexoAugments.LAYER), above the ability bar.
const LAYER: int = 2
const MARGIN: float = 16.0
const PANEL_WIDTH: float = 280.0
const PANEL_GAP: int = 4
const PANEL_ALPHA: float = 0.85
const PANEL_PAD: float = 10.0
const ENTRY_FONT: int = 20
const HEADER_FONT: int = 16
const HEADER_TEXT: String = "Aprimoramentos"
const SHIELD_SIZE: Vector2 = Vector2(92.0, 44.0)
const SHIELD_GAP: float = 8.0
const SHIELD_FONT: int = 24
const SHIELD_GLYPH: String = "◈"
const TOAST_SECONDS: float = 2.5
const TOAST_FADE_SECONDS: float = 0.4
const TOAST_TOP: float = 120.0
const TOAST_FONT: int = 30
const TOAST_PREFIX: String = "Aprimoramento: "
const OUTLINE: int = 4
## Shield bubble around the hero (world units).
const BUBBLE_RADIUS: float = 0.85
const BUBBLE_CENTER_Y: float = 0.9
const BUBBLE_ALPHA: float = 0.16
## Brief flash of the team ring right after a choice.
const FLASH_SECONDS: float = 0.35
const FLASH_SCALE: float = 1.6

var _player: Player
var _set: AugmentSet
var _ids: Array[String] = []
var _stacks: Array[int] = []
var _entry_labels: Array[Label] = []

var _panel: AugmentPanel
var _list: VBoxContainer
var _shield: ShieldIndicator
var _shield_label: Label
var _toast: AugmentToast
var _toast_label: Label
var _toast_left: float = 0.0
var _flash_left: float = 0.0
var _bubble: MeshInstance3D
var _ring: Node3D
var _ring_scale: float = 1.0


## Builds the HUD under `parent` for `player`, listening to `augments`.
static func build(parent: Node, player: Player, augments: ReflexoAugments, data: AugmentSet) -> ReflexoAugmentHud:
	var hud: ReflexoAugmentHud = ReflexoAugmentHud.new()
	hud.name = NODE_NAME
	hud.layer = LAYER
	hud._player = player
	hud._set = data
	hud._build()
	parent.add_child(hud)
	augments.augment_chosen.connect(hud._on_chosen)
	player.hit_blocked.connect(hud._on_blocked)
	hud._build_bubble()
	hud.set_physics_process(false)
	return hud


func get_panel() -> AugmentPanel:
	return _panel


# --- build --------------------------------------------------------------------

func _build() -> void:
	var root: Control = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	UiStyle.full_rect(root)

	_panel = AugmentPanel.new()
	_panel.name = PANEL_NAME
	_panel.hud = self
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(Palette.NEUTRO_ESCURO, PANEL_ALPHA),
		UiStyle.with_alpha(Palette.ARENA_LINHA, PANEL_ALPHA))
	box.set_content_margin_all(PANEL_PAD)
	_panel.add_theme_stylebox_override(&"panel", box)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -MARGIN
	_panel.offset_left = -MARGIN - PANEL_WIDTH
	_panel.offset_top = MARGIN
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_panel.visible = false
	root.add_child(_panel)
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override(&"separation", PANEL_GAP)
	_panel.add_child(_list)
	var header: Label = _label(HEADER_TEXT, HEADER_FONT, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
	_list.add_child(header)

	_shield = ShieldIndicator.new()
	_shield.name = SHIELD_NAME
	_shield.hud = self
	_shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sbox: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(Palette.NEUTRO_ESCURO, PANEL_ALPHA), Palette.ALCANCE)
	sbox.set_content_margin_all(0.0)
	_shield.add_theme_stylebox_override(&"panel", sbox)
	_shield.custom_minimum_size = SHIELD_SIZE
	_shield.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_shield.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_shield.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var bar_top: float = AbilityHud.BOTTOM_MARGIN + AbilityHud.BAR_HEIGHT
	# Left of the bar's top edge, above the controls hint.
	_shield.offset_bottom = -bar_top - AbilityHud.HINT_GAP - AbilityHud.HINT_FONT_SIZE * 2.0 - SHIELD_GAP
	_shield.offset_top = _shield.offset_bottom - SHIELD_SIZE.y
	_shield.offset_left = -SHIELD_SIZE.x * 0.5
	_shield.offset_right = SHIELD_SIZE.x * 0.5
	_shield.visible = false
	root.add_child(_shield)
	_shield_label = _label("", SHIELD_FONT, Palette.ALCANCE)
	_shield_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shield_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shield.add_child(_shield_label)

	_toast = AugmentToast.new()
	_toast.name = TOAST_NAME
	_toast.hud = self
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = TOAST_TOP
	_toast.add_theme_stylebox_override(&"panel", UiStyle.box(UiStyle.with_alpha(Palette.NEUTRO_ESCURO, PANEL_ALPHA), Palette.AGUA_BASE))
	_toast.visible = false
	root.add_child(_toast)
	_toast_label = _label("", TOAST_FONT, Palette.AGUA_ACENTO)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_child(_toast_label)


func _build_bubble() -> void:
	if _player == null:
		return
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = BUBBLE_RADIUS
	sphere.height = BUBBLE_RADIUS * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	var mat: StandardMaterial3D = Arena.material(UiStyle.with_alpha(Palette.ALCANCE, BUBBLE_ALPHA), true)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_bubble = MeshInstance3D.new()
	_bubble.name = BUBBLE_NAME
	_bubble.mesh = sphere
	_bubble.material_override = mat
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.position = Vector3(0.0, BUBBLE_CENTER_Y, 0.0)
	_bubble.visible = false
	_player.add_child(_bubble)
	_ring = _player.get_node_or_null(TEAM_RING_NODE) as Node3D


static func _label(text: String, size: int, color: Color) -> Label:
	var l: Label = UiStyle.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override(&"font_outline_color", Palette.NEUTRO_ESCURO)
	l.add_theme_constant_override(&"outline_size", OUTLINE)
	return l


# --- queries --------------------------------------------------------------------

func get_entries() -> Array:
	var out: Array = []
	for i: int in _ids.size():
		var aug: Augment = _set.find(_ids[i]) if _set != null else null
		out.append({"id": _ids[i], "name": aug.name if aug != null else _ids[i], "stacks": _stacks[i]})
	return out


func get_charges() -> int:
	return _player.get_shield_charges() if _player != null else 0


func get_toast_text() -> String:
	return _toast_label.text


# --- events -----------------------------------------------------------------------

func _on_chosen(id: String, _index: int) -> void:
	var aug: Augment = _set.find(id) if _set != null else null
	var shown: String = aug.name if aug != null else id
	var i: int = _ids.find(id)
	if i < 0:
		_ids.append(id)
		_stacks.append(1)
		var l: Label = _label("", ENTRY_FONT, UiStyle.rarity_color(aug.rarity) if aug != null else Palette.AGUA_BASE)
		_list.add_child(l)
		_entry_labels.append(l)
		i = _ids.size() - 1
	else:
		_stacks[i] += 1
	_entry_labels[i].text = shown if _stacks[i] < 2 else "%s  x%d" % [shown, _stacks[i]]
	_panel.visible = true
	_toast_label.text = TOAST_PREFIX + shown
	_toast.modulate.a = 1.0
	_toast.visible = true
	_toast_left = TOAST_SECONDS
	_refresh_shield()
	_refresh_ring()
	_flash_left = FLASH_SECONDS
	set_physics_process(true)


func _on_blocked(_kind: String) -> void:
	_refresh_shield()


func _refresh_shield() -> void:
	var n: int = get_charges()
	_shield.visible = n > 0
	_shield_label.text = "%s %d" % [SHIELD_GLYPH, n] if n > 0 else ""
	if _bubble != null:
		_bubble.visible = n > 0


## Team ring follows the body radius (Forma Fluida shrinks it).
func _refresh_ring() -> void:
	if _player == null:
		return
	_ring_scale = _player.get_stat("body_radius") / Player.BODY_RADIUS
	if _ring != null:
		_ring.scale = Vector3(_ring_scale, 1.0, _ring_scale)


func _physics_process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false
		elif _toast_left < TOAST_FADE_SECONDS:
			_toast.modulate.a = _toast_left / TOAST_FADE_SECONDS
	if _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
		if _ring != null:
			var k: float = 1.0 + (FLASH_SCALE - 1.0) * (_flash_left / FLASH_SECONDS)
			_ring.scale = Vector3(_ring_scale * k, 1.0, _ring_scale * k)
	if _toast_left <= 0.0 and _flash_left <= 0.0:
		set_physics_process(false)


## Contract nodes: thin Controls that answer the HUD queries.
class AugmentPanel extends PanelContainer:
	var hud: ReflexoAugmentHud

	## [{"id", "name", "stacks"}] in first-choice order.
	func get_entries() -> Array:
		return hud.get_entries()


class ShieldIndicator extends PanelContainer:
	var hud: ReflexoAugmentHud

	func get_charges() -> int:
		return hud.get_charges()


class AugmentToast extends PanelContainer:
	var hud: ReflexoAugmentHud

	func get_text() -> String:
		return hud.get_toast_text()
