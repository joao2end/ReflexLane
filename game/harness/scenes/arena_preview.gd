extends Node
## Screenshot helper (D-061/D-062): shot.ps1 -Scene res://harness/scenes/arena_preview.tscn
## -ExtraArgs '--arena=<id>' shows a Reflexo arena with enemy warnings (circle and line)
## in flight, so their red reads against the floor. --front puts the player toward the
## +X/+Z edge (low rails); the default is toward the -X/-Z edge (walls, pillars).
## --leque fires only a D-064 fan of bolts at the player (pick -Frames for warning/flight);
## --orbe fires only a D-064 heavy orb along the same path.
## --anel fires only a D-064 expanding ring centered near the player.
## --cone fires only a D-064 cone sweep with its vertex CONE_ORIGIN_DISTANCE from the player
## (bronze warning 1.0 s = 30 frames at the shot fps; pick -Frames for warning/strike).
## --bumerangue fires only a D-064 boomerang along a line passing beside the player (bronze:
## warning ~26 frames, mid-outward ~47, mid-return ~88 at the shot fps).

const ARG_FRONT: String = "--front"
const ARG_LEQUE: String = "--leque"
const ARG_ORBE: String = "--orbe"
const ARG_ANEL: String = "--anel"
const ARG_CONE: String = "--cone"
const ARG_BUMERANGUE: String = "--bumerangue"
## The boomerang line runs this far to the side of the player (misses it, so it flies back).
const BUMERANGUE_SIDE: Vector3 = Vector3(0.0, 0.0, 2.2)
## The cone vertex sits this way from the player (normalized x CONE_ORIGIN_DISTANCE).
const CONE_SIDE: Vector3 = Vector3(-1.0, 0.0, -0.4)
## The ring center sits this far off the player (just outside the final radius, so the
## expansion shows instead of resolving on the player).
const ANEL_OFFSET: Vector3 = Vector3(3.4, 0.0, 3.4)
## The fan comes from this far (SPAWN_DISTANCE) and keeps going past the player.
const LEQUE_FROM: Vector3 = Vector3(-10.0, 0.0, 0.0)
const LEQUE_TO: Vector3 = Vector3(6.0, 0.0, 0.0)
const BACK_POS: Vector3 = Vector3(-4.0, 0.0, -4.0)
const FRONT_POS: Vector3 = Vector3(6.0, 0.0, 6.0)
const LINE_OFFSET: Vector3 = Vector3(-9.0, 0.0, 3.0)
const LINE_SPAN: Vector3 = Vector3(18.0, 0.0, 0.0)
const CIRCLE_OFFSET: Vector3 = Vector3(3.0, 0.0, -3.0)


func _ready() -> void:
	var front: bool = OS.get_cmdline_user_args().has(ARG_FRONT)
	var at: Vector3 = FRONT_POS if front else BACK_POS
	var mode: Node = Flow.build_mode("reflexo", "bronze", {
		"augments": "off", "spawn": "manual", "player_pos": [at.x, at.y, at.z],
	})
	mode.set(&"auto_navigate", false)
	add_child(mode)
	if OS.get_cmdline_user_args().has(ARG_LEQUE):
		mode.call(&"fire_skill", "leque", at + LEQUE_FROM, at + LEQUE_TO)
		return
	if OS.get_cmdline_user_args().has(ARG_ORBE):
		mode.call(&"fire_skill", "orbe", at + LEQUE_FROM, at + LEQUE_TO)
		return
	if OS.get_cmdline_user_args().has(ARG_ANEL):
		mode.call(&"fire_skill", "anel", at + LEQUE_FROM, at + ANEL_OFFSET)
		return
	if OS.get_cmdline_user_args().has(ARG_CONE):
		var apex: Vector3 = at + CONE_SIDE.normalized() * float((mode.get_script() as Script).get_script_constant_map()["CONE_ORIGIN_DISTANCE"])
		mode.call(&"fire_skill", "cone", apex, at)
		return
	if OS.get_cmdline_user_args().has(ARG_BUMERANGUE):
		mode.call(&"fire_skill", "bumerangue", at + LEQUE_FROM + BUMERANGUE_SIDE, at + BUMERANGUE_SIDE)
		return
	var from: Vector3 = at + LINE_OFFSET
	mode.call(&"fire_skill", "skillshot", from, from + LINE_SPAN)
	mode.call(&"fire_skill", "circle", at + CIRCLE_OFFSET, at + CIRCLE_OFFSET)
