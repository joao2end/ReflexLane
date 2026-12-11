extends Node
## Screenshot helper (D-079): shot.ps1 -Scene res://harness/scenes/terreno_preview.tscn
## shows the four dynamic terrain types of the Reflexo around the player (terrain
## "manual", ouro: warning 1.7 s = ~51 frames at the shot fps; the ramp rises 0.8 s more).
## Pick -Frames for the warning (~30) or the active floors (~110). --walk sends the player
## onto the ramp; --hazard adds an enemy circle warning on the ramp.

const ARG_WALK: String = "--walk"
const ARG_HAZARD: String = "--hazard"
const PLAYER_AT: Vector3 = Vector3(0.0, 0.0, 0.0)
const SPOTS: Dictionary = {
	"rampa": Vector3(-7.0, 0.0, -4.5), "buraco": Vector3(6.5, 0.0, -4.0),
	"molhado": Vector3(-6.0, 0.0, 5.0), "pegajoso": Vector3(6.0, 0.0, 5.0),
}
const WALK_TO: Vector3 = Vector3(-7.0, 0.0, -4.5)
const HAZARD_DELAY: float = 2.4

var _mode: Node
var _left: float = HAZARD_DELAY


func _ready() -> void:
	_mode = Flow.build_mode("reflexo", "ouro", {
		"augments": "off", "spawn": "manual", "terrain": "manual", "seed": 3,
		"player_pos": [PLAYER_AT.x, PLAYER_AT.y, PLAYER_AT.z],
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	for t: String in SPOTS:
		_mode.call(&"add_terrain", t, SPOTS[t])
	if OS.get_cmdline_user_args().has(ARG_WALK):
		(_mode.call(&"get_player") as Player).command_move(WALK_TO)


func _physics_process(delta: float) -> void:
	if not OS.get_cmdline_user_args().has(ARG_HAZARD) or _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		var at: Vector3 = SPOTS["rampa"]
		_mode.call(&"fire_skill", "circle", at, at)
