extends Node
## Screenshot helper (D-060): shot.ps1 -Scene res://harness/scenes/aprimoramentos_preview.tscn
## shows the Reflexo augment offer over the arena (Ouro, fixed seed). With the user
## arg --result it picks four augments (one stacked) and ends the match, so the
## result screen lists them.

const PREVIEW_PATH: String = "user://preview_progresso.json"
const ARG_RESULT: String = "--result"
const SEED: int = 7
const PICKS: PackedInt32Array = [0, 1, 0, 2, 0]


func _ready() -> void:
	ProgressStore.set_default_path(PREVIEW_PATH)  # never touch the real save
	var show_result: bool = OS.get_cmdline_user_args().has(ARG_RESULT)
	var mode: Node = Flow.build_mode("reflexo", "ouro", {
		"augments": "manual" if show_result else "auto", "seed": SEED, "spawn": "manual",
	})
	mode.set(&"auto_navigate", false)
	add_child(mode)
	if show_result:
		var first: String = ""
		for pick: int in PICKS:
			mode.call(&"open_augment_offer")
			var offer: Array = mode.call(&"get_augment_offer") as Array
			# Stack the first pick again when it comes back (shows "Nome x2").
			var index: int = offer.find(first) if first != "" and offer.has(first) else pick
			mode.call(&"choose_augment", index)
			if first == "":
				first = str(offer[index])
		var clock: MatchClock = mode.call(&"get_clock") as MatchClock
		clock.tick(Rules.MAX_MATCH_SECONDS)
		return
	# A couple of skills in flight behind the offer (frozen while it waits).
	mode.call(&"fire_skill", "skillshot", Vector3(-10, 0, 3), Vector3(10, 0, 3))
	mode.call(&"fire_skill", "circle", Vector3(6, 0, -4), Vector3(3, 0, -3))
