extends Node
## Screenshot helper (D-060/D-067/D-068): shot.ps1 -Scene res://harness/scenes/aprimoramentos_preview.tscn
## shows the Reflexo augment offer at the end of the 2nd round (Ouro, fixed seed).
## User args: --hud picks one card of each category (plus a second speed card) and
## leaves the match running in round 3, so the round label, the totals panel and the
## before -> after toast show; --result picks four cards and ends the match, so the
## result screen lists them.

const PREVIEW_PATH: String = "user://preview_progresso.json"
const ARG_RESULT: String = "--result"
const ARG_HUD: String = "--hud"
const SEED: int = 7
## Clock just before the first offer (D-068: end of round 2).
const BEFORE_OFFER_S: float = 59.9
## Clock in the middle of round 3 for the HUD shot.
const HUD_CLOCK_S: float = 73.0
const HUD_ORDER: PackedStringArray = ["vida", "recarga", "velocidade", "velocidade"]
const RESULT_PICKS: PackedInt32Array = [0, 1, 2, 0]


func _ready() -> void:
	ProgressStore.set_default_path(PREVIEW_PATH)  # never touch the real save
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var show_result: bool = args.has(ARG_RESULT)
	var show_hud: bool = args.has(ARG_HUD)
	var manual: bool = show_result or show_hud
	var mode: Node = Flow.build_mode("reflexo", "ouro", {
		"augments": "manual" if manual else "auto", "seed": SEED, "spawn": "manual",
	})
	mode.set(&"auto_navigate", false)
	add_child(mode)
	var clock: MatchClock = mode.call(&"get_clock") as MatchClock
	if show_result:
		for pick: int in RESULT_PICKS:
			mode.call(&"open_augment_offer")
			mode.call(&"choose_augment", pick)
		clock.tick(Rules.MAX_MATCH_SECONDS)
		return
	if show_hud:
		clock.tick(HUD_CLOCK_S)
		var data: AugmentSet = AugmentSet.load_default()
		for cat: String in HUD_ORDER:
			mode.call(&"open_augment_offer")
			var offer: Array = mode.call(&"get_augment_offer") as Array
			var index: int = 0
			for i: int in offer.size():
				if data.find(str(offer[i])).category == cat:
					index = i
					break
			mode.call(&"choose_augment", index)
		mode.call(&"fire_skill", "circle", Vector3(6, 0, -4), Vector3(3, 0, -3))
		return
	clock.tick(BEFORE_OFFER_S)
	# A couple of skills in flight behind the offer (frozen while it waits).
	mode.call(&"fire_skill", "skillshot", Vector3(-10, 0, 3), Vector3(10, 0, 3))
	mode.call(&"fire_skill", "circle", Vector3(6, 0, -4), Vector3(3, 0, -3))
