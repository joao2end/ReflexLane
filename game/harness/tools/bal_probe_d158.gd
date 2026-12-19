extends Node
## Temporary probe (D-158 phase 2 tuning): win rate of the typical bot per submode x level with
## the progression on (or drops only), plus the level curve. Args after "--":
##   mode=leveling|drops subs=misto,range levels=facil,medio seeds=8

const LEVELS_MS: Dictionary = {"facil": 400.0, "medio": 300.0, "dificil": 200.0, "expert": 140.0}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var mode: String = "leveling"
	var subs: PackedStringArray = ["misto", "range", "melee"]
	var levels: PackedStringArray = ["facil", "medio", "dificil", "expert"]
	var seeds: int = 8
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"mode":
				mode = kv[1]
			"subs":
				subs = kv[1].split(",")
			"levels":
				levels = kv[1].split(",")
			"seeds":
				seeds = int(kv[1])
	var p: LevelingParams = LevelingParams.get_default()
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"tw":
				p.card_weights["tomo"] = float(kv[1])
			"mw":
				p.card_weights["melhoria_arma"] = float(kv[1])
			"wl":
				for d: Dictionary in p.weapon_upgrades:
					d["max_level"] = int(kv[1])
			"per":
				for d: Dictionary in p.weapon_upgrades:
					d["per_level"] = float(kv[1])
			"step":
				p.xp_step = float(kv[1])
			"boss":
				p.xp_boss = float(kv[1])
	for sub: String in subs:
		for lv: String in levels:
			var won: int = 0
			var lvsum: float = 0.0
			var ups5: float = 0.0
			var first: float = 0.0
			var picks: Dictionary = {}
			for s: int in seeds:
				var r: BalanceRunner = BalanceRunner.new()
				r.leveling = mode == "leveling"
				r.drops = mode == "drops"
				var res: Dictionary = r.run_kiting(self, lv, float(LEVELS_MS[lv]), 0.9, 1 + s, sub)
				if bool(res["won"]):
					won += 1
				lvsum += float(res["level"])
				var sec: float = maxf(float(res["seconds"]), 1.0)
				var xp5: float = float(res["xp_total"]) / (sec / 60.0) * 5.0
				var left: float = xp5
				var u: int = 0
				while u < 200 and left + 1.0e-6 >= p.xp_to_next(u + 1):
					left -= p.xp_to_next(u + 1)
					u += 1
				ups5 += float(u)
				for t: Variant in res["level_times"] as Array:
					if float(t) < 60.0:
						first += 1.0
				for k: Variant in res["picks"] as Array:
					picks[k] = int(picks.get(k, 0)) + 1
			print("PROBE %s %s %s win=%d%% level=%.1f ups5=%.1f first=%.1f" % [mode, sub, lv,
				roundi(100.0 * won / seeds), lvsum / seeds, ups5 / seeds, first / seeds])
			print("PROBE picks ", picks)
	get_tree().quit(0)
