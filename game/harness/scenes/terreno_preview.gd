extends Node
## Screenshot helper (D-085): shot.ps1 -Scene res://harness/scenes/terreno_preview.tscn
## shows the moving road of the Reflexo with one of each element coming down it (terrain
## "manual", ouro) and a ramp right behind the heroine: she jumps at ~1.1 s and lands at
## ~2.3 s (at the 30 fps of the shot: -Frames 48 = near the top of the jump, -Frames 20 =
## on the ramp). --auto plays the automatic road (D-088 patterns) of the desafiante instead
## (--elo=<id> picks another elo); --hazard adds an enemy circle warning around the heroine
## (--hazard_type=<type> another hazard: D-095 travellers come from the horizon gate down the
## road to 10 m in front of her, the area ones fall from the sky). D-106: --rings adds floating
## rings over the road; --hook also throws the R hook at HOOK_DELAY s (she hangs ~1.5 s).

const ARG_AUTO: String = "--auto"
const ARG_HAZARD: String = "--hazard"
const ARG_ELO: String = "--elo="
const ARG_HAZARD_TYPE: String = "--hazard_type="
const AUTO_ELO: String = "desafiante"
const ELO: String = "ouro"
## [type, s (along the road, negative = up the road), c (across)]; inside the 4-lane road of
## the ouro (D-090: 16 m wide).
const ELEMENTS: Array = [
	["rampa", -4.0, 0.0], ["pegajoso", -7.0, 5.0], ["barreira", -12.0, -4.0], ["buraco", -17.0, 4.0],
	["molhado", -22.0, -4.0], ["rampa", -27.0, 4.0], ["barreira", -30.0, 1.0], ["buraco", -6.0, -5.0],
]
const HAZARD_DELAY: float = 0.6
const ARG_RINGS: String = "--rings"
const ARG_HOOK: String = "--hook"
const HOOK_DELAY: float = 0.4
## [s, c, height] of the D-106 rings.
const RINGS: Array = [[-3.5, 1.5, 3.1], [-11.0, -4.0, 3.0], [-19.0, 4.0, 3.3]]

var _mode: Node
var _left: float = HAZARD_DELAY
var _hook_left: float = HOOK_DELAY


func _ready() -> void:
	var auto: bool = OS.get_cmdline_user_args().has(ARG_AUTO)
	var elo: String = AUTO_ELO if auto else ELO
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(ARG_ELO):
			elo = a.substr(ARG_ELO.length())
	_mode = Flow.build_mode("reflexo", elo, {
		"augments": "off", "spawn": "manual", "terrain": "auto" if auto else "manual", "seed": 3,
		"player_pos": [0.0, 0.0, 0.0],
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	if OS.get_cmdline_user_args().has(ARG_RINGS) or OS.get_cmdline_user_args().has(ARG_HOOK):
		var rd: Vector3 = _mode.call(&"get_road_direction") as Vector3
		var rc: Vector3 = Vector3(-rd.z, 0.0, rd.x)
		for r: Array in RINGS:
			_mode.call(&"add_ring", rd * float(r[0]) + rc * float(r[1]) + Vector3.UP * float(r[2]))
	if auto:
		return
	var d: Vector3 = _mode.call(&"get_road_direction") as Vector3
	var c: Vector3 = Vector3(-d.z, 0.0, d.x)
	for e: Array in ELEMENTS:
		_mode.call(&"add_terrain", str(e[0]), d * float(e[1]) + c * float(e[2]))


func _physics_process(delta: float) -> void:
	if OS.get_cmdline_user_args().has(ARG_HOOK) and _hook_left > 0.0:
		_hook_left -= delta
		if _hook_left <= 0.0:
			(_mode.call(&"get_player") as Player).cast_r()
	if not OS.get_cmdline_user_args().has(ARG_HAZARD) or _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		var at: Vector3 = Vector3.ZERO
		var type: String = "circle"
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with(ARG_HAZARD_TYPE):
				type = a.substr(ARG_HAZARD_TYPE.length())
		var d: Vector3 = _mode.call(&"get_road_direction") as Vector3
		match type:
			"circle", "anel":
				_mode.call(&"fire_skill", type, at + Vector3(6, 0, 0), at)
			"cone":
				_mode.call(&"fire_skill", type, at - d * 2.5, at + d * 5.0)
			_:
				_mode.call(&"fire_skill", type, at - d * 10.0, at + d * 6.0)
