class_name AbilityHud
extends CanvasLayer
## D-044: ability bar (Q, W, E, R, D, F) at the bottom center of the screen and a
## fixed hint with the action keys, shared by every mode. Nothing here takes the mouse.

const NODE_NAME: String = "AbilityHud"
const SLOT_SPACING: int = 8
const BOTTOM_MARGIN: float = 16.0
const HINT_GAP: float = 8.0
const HINT_FONT_SIZE: int = 20
const BAR_HEIGHT: float = AbilitySlot.SIZE.y
## Slot id -> [Input Map action, ability name shown under the key].
const SLOTS: Array[Array] = [
	["q", &"ability_q", "Deslize"],
	["w", &"ability_w", "Correnteza"],
	["e", &"ability_e", "Escudo da Maré"],
	["r", &"ability_r", "Hora da Cheia"],
	["d", &"spell_d", "Flash"],
	["f", &"spell_f", "Curar"],
]
## Dica de controles do Reflexo com a estrada ligada (D-085/D-092/D-106): sem attack-move nem
## centralizar câmera; Espaço pula e R é o gancho.
const ROAD_CONTROLS_HINT: String = "Clique direito: mover   |   E: investida   |   R: gancho   |   Espaço: pular   |   S: parar"
const CONTROLS_HINT: String = "Clique direito: mover/atacar   |   A + clique: attack-move   |   S: parar   |   Espaço (segurar): centralizar câmera"
## D-086: extra hint of the Kiting camera (Y locks/frees it).
const CAMERA_LOCK_HINT: String = "Y: travar/soltar câmera"
const HINT_SEPARATOR: String = "   |   "

var _slots: Dictionary = {}
var _hint: Label


## Builds the HUD for `player` under `parent` and returns it.
## `extra_hint` (optional) is appended to the controls hint (mode-specific keys).
## `hint_override` (optional) replaces the base controls hint (before `extra_hint`).
static func build(parent: Node, player: Player, extra_hint: String = "", hint_override: String = "") -> AbilityHud:
	var hud: AbilityHud = AbilityHud.new()
	hud.name = NODE_NAME
	var root: Control = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)
	var bar: HBoxContainer = HBoxContainer.new()
	bar.name = "Bar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override(&"separation", SLOT_SPACING)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -BOTTOM_MARGIN
	bar.offset_top = -BOTTOM_MARGIN - BAR_HEIGHT
	root.add_child(bar)
	for entry: Array in SLOTS:
		var id: String = entry[0]
		var s: AbilitySlot = AbilitySlot.create(player, id, entry[1], entry[2])
		bar.add_child(s)
		hud._slots[id] = s
	hud._hint = Label.new()
	hud._hint.name = "ControlsHint"
	var base_hint: String = CONTROLS_HINT if hint_override == "" else hint_override
	hud._hint.text = base_hint if extra_hint == "" else base_hint + HINT_SEPARATOR + extra_hint
	hud._hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._hint.add_theme_font_size_override(&"font_size", HINT_FONT_SIZE)
	hud._hint.add_theme_color_override(&"font_color", Palette.NEUTRO_CLARO)
	hud._hint.add_theme_color_override(&"font_outline_color", Palette.NEUTRO_ESCURO)
	hud._hint.add_theme_constant_override(&"outline_size", 4)
	hud._hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hud._hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud._hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud._hint.offset_bottom = -BOTTOM_MARGIN - BAR_HEIGHT - HINT_GAP
	hud._hint.offset_top = hud._hint.offset_bottom - HINT_FONT_SIZE * 2.0
	root.add_child(hud._hint)
	parent.add_child(hud)
	return hud


## Slot "q", "w", "e", "r", "d" or "f", or null.
func get_slot(slot: String) -> AbilitySlot:
	return _slots.get(slot, null) as AbilitySlot


func get_controls_hint() -> String:
	return _hint.text if _hint != null else CONTROLS_HINT
