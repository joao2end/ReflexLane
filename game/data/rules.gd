class_name Rules
extends RefCounted
## Fixed game rules that come straight from accepted decisions (docs/decisoes.md).
## Guardrail: tests/guardrails/test_decisoes.gd pins these values. Changing one
## requires a new decision entry first, then updating the test.

## D-008: a match lasts at most 5 minutes.
const MAX_MATCH_SECONDS: float = 300.0

## D-006: kiting phases grow up to 5 enemies.
const KITING_MAX_ENEMIES: int = 5
const KITING_MIN_ENEMIES: int = 1

## D-004: LoL default bindings. Action name -> physical key (or mouse button).
const KEY_ACTIONS: Dictionary = {
	"attack_move": KEY_A,
	"ability_q": KEY_Q,
	"ability_w": KEY_W,
	"ability_e": KEY_E,
	"ability_r": KEY_R,
	"spell_d": KEY_D,
	"spell_f": KEY_F,
	## D-116: 1 and 2 switch between the two weapons of the loadout.
	"weapon_1": KEY_1,
	"weapon_2": KEY_2,
	## D-158: 3 switches to weapon 3 (3rd slot bought in the shop).
	"weapon_3": KEY_3,
	## D-033: S stops the champion; space (held) centers the camera on it.
	"stop": KEY_S,
	"center_camera": KEY_SPACE,
	## D-086: Y locks/frees the Kiting camera (LoL style).
	"toggle_camera_lock": KEY_Y,
	## D-047: Esc inside a mode goes back to the menu.
	"menu_back": KEY_ESCAPE,
	## D-158 phase 3: G opens the chest nearby (interact).
	"interact": KEY_G,
}
const MOUSE_ACTIONS: Dictionary = {
	"move_command": MOUSE_BUTTON_RIGHT,
	"select": MOUSE_BUTTON_LEFT,
	## D-086: dragging with the middle button moves the free Kiting camera.
	"camera_drag": MOUSE_BUTTON_MIDDLE,
}

## D-009/D-010: ids of the calibration rows of res://data/elos.tres, lowest to highest (D-136: internal only;
## the player picks a difficulty level, res://data/dificuldades.tres).
const ELOS: PackedStringArray = [
	"ferro", "bronze", "prata", "ouro", "platina",
	"esmeralda", "diamante", "mestre", "grao_mestre", "desafiante",
]
