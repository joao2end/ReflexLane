extends Node
## Temporary probe (D-158 phase 2 tuning): win rate of the typical bot per submode x level with
## the progression on (or drops only), plus the level curve. Args after "--":
##   mode=leveling|drops|loot subs=misto,range levels=facil,medio seeds=8
## D-158 phase 3 (mode=loot): lp_<field>=<value> overrides a number of the LootParams
## (lp_chest_base_price=25, lp_item_drop_chance=0.03, ...) and lpw=comum:0.5,incomum:1 the
## pressure_weight_by_rarity; prints items / gold / paid chests per 5 min too.

const LEVELS_MS: Dictionary = {"facil": 400.0, "medio": 300.0, "dificil": 200.0, "expert": 140.0}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var mode: String = "leveling"
	var subs: PackedStringArray = ["misto", "range", "melee"]
	var levels: PackedStringArray = ["facil", "medio", "dificil", "expert"]
	var seeds: int = 8
	var perfect: bool = false
	var up: bool = false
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
	var lp: LootParams = LootParams.get_default()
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
			"hpp":
				p.pressure_hp_per_power = float(kv[1])
			"hpmax":
				p.pressure_hp_max = float(kv[1])
			"lw":
				p.pressure_level_weight = float(kv[1])
			"sw":
				p.pressure_stack_weight = float(kv[1])
			"pm":
				for pair: String in kv[1].split(","):
					var q: PackedStringArray = pair.split(":")
					p.pressure_submode_mult[q[0]] = float(q[1])
			"dm":
				for pair: String in kv[1].split(","):
					var q: PackedStringArray = pair.split(":")
					p.pressure_level_mult[q[0]] = float(q[1])
			"bs":
				p.pressure_boss_share = float(kv[1])
			"lpc":
				for pair: String in kv[1].split(","):
					var q: PackedStringArray = pair.split(":")
					lp.stat_caps[q[0]] = float(q[1])
			"lpl":
				for pair: String in kv[1].split(","):
					var q: PackedStringArray = pair.split(":")
					lp.pressure_item_mult[q[0] if q.size() == 2 else q[0] + ":" + q[1]] = float(q[q.size() - 1])
			"lpw":
				for pair: String in kv[1].split(","):
					var q: PackedStringArray = pair.split(":")
					lp.pressure_weight_by_rarity[q[0]] = float(q[1])
			"perfect":
				perfect = kv[1] == "1"
			"up":
				up = kv[1] == "1"
			_:
				if kv[0].begins_with("lp_"):
					var f: String = kv[0].trim_prefix("lp_")
					var cur: Variant = lp.get(f)
					lp.set(f, int(kv[1]) if cur is int else float(kv[1]))
	var all_levels: PackedStringArray = ["facil", "medio", "dificil", "expert"]
	for sub: String in subs:
		for lv0: String in levels:
			# up=1: the bot of lv0 plays the level above (order check); perfect=1: perfect bot.
			var lv: String = lv0
			if up:
				var k: int = all_levels.find(lv0)
				if k < 0 or k + 1 >= all_levels.size():
					continue
				lv = all_levels[k + 1]
			var ms: float = 0.0 if perfect else float(LEVELS_MS[lv0])
			var acc: float = 1.0 if perfect else 0.9
			var won: int = 0
			var lvsum: float = 0.0
			var ups5: float = 0.0
			var first: float = 0.0
			var picks: Dictionary = {}
			var items5: float = 0.0
			var gold5: float = 0.0
			var chests5: float = 0.0
			var first_items: float = 0.0
			for s: int in seeds:
				var r: BalanceRunner = BalanceRunner.new()
				r.leveling = mode == "leveling"
				r.drops = mode == "drops"
				r.loot = mode == "loot"
				var res: Dictionary = r.run_kiting(self, lv, ms, acc, 1 + s, sub)
				if bool(res["won"]):
					won += 1
				if OS.get_cmdline_user_args().has("dump=1"):
					print("DUMP seed=%d won=%s phase=%d restarts=%d hits=%d s=%.0f items=%s" % [1 + s, res["won"], res["phase"],
						res["restarts"], res["hits"], res["seconds"], res["items"]])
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
				var mins: float = sec / 60.0
				items5 += float((res["items"] as Array).size()) / mins * 5.0
				gold5 += float(res["gold_total"]) / mins * 5.0
				chests5 += float(res["chests_opened"]) / mins * 5.0
				for t: Variant in res["item_times"] as Array:
					if float(t) < 60.0:
						first_items += 1.0
			print("PROBE %s %s %s%s win=%d%% level=%.1f ups5=%.1f first=%.1f" % [mode, sub, lv0, (" up" if up else "") + (" perfect" if perfect else ""),
				roundi(100.0 * won / seeds), lvsum / seeds, ups5 / seeds, first / seeds])
			print("PROBE picks ", picks)
			if mode == "loot":
				print("PROBE loot items5=%.1f gold5=%.0f chests5=%.1f first_items=%.1f" % [items5 / seeds, gold5 / seeds,
					chests5 / seeds, first_items / seeds])
	get_tree().quit(0)
