extends Node
## D-156: agua NO JOGO RENDERIZADO. NAO e teste GUT (headless nao desenha pixels): roda renderizando
## de verdade, na area de trabalho invisivel (D-022), pelo shot.ps1:
##   .\scripts\shot.ps1 -Name d156_agua -Scene res://tests/visual/agua_d156.tscn -Frames 2400
## Partida real do Kiting com a heroina parada (invulneravel, sem inimigos) na margem de um vau: a
## primeira semente de SEEDS com agua rasa, funda e margem seca a <= VIEW_R m dela. O relogio do dia e
## noite (D-125) e levado a manha, meio-dia, noite e entrada da noite; em cada horario a tela e
## capturada e medida. Amostras do mundo (grade de 0,5 m a <= VIEW_R m da heroina) sao classificadas
## pelo espelho WaterSurface.sample (rasa, funda, margem seca, borda/aberta da agua), projetadas na
## tela pela camera e lidas na captura, fora do HUD e do disco da heroina. Escreve o relatorio JSON
## (--report=<arquivo>, padrao out/d156/agua.json), as capturas (out/d156/*.png), imprime
## "D156 AGUA OK" ou "D156 AGUA FAIL: ..." e sai com 0 (ok) ou 1 (falha).
## Contrato: tests/CONTRATO_agua_d156.md.

const Obs = preload("res://tests/_support/obstaculos.gd")

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SURFACE: String = "res://src/core/water_surface.gd"
const SEEDS: Array[int] = [1001, 7001, 7002, 7003, 7004]
const START_FRAMES: int = 60
const PLAY_FRAMES: int = 90
const MOTION_FRAMES: int = 20

## Amostras: raio em volta da heroina, passo, e o minimo de amostras de cada classe no mundo.
const VIEW_R: float = 11.0
const GRID: float = 0.5
const MIN_WORLD: int = 60
const MIN_PIXELS: int = 25
## Classes: rasa (profundidade em (0,02; 0,22]), funda (>= 0,45), margem (seco andavel a 1,5..6 m da
## agua), borda (agua a <= 0,6 m do seco) e aberta (agua a >= 2 m do seco).
const SHALLOW_DEPTH: Vector2 = Vector2(0.02, 0.22)
const DEEP_DEPTH: float = 0.45
const BANK_DIST: Vector2 = Vector2(1.5, 6.0)
const EDGE_DIST: float = 0.6
const OPEN_DIST: float = 2.0

## Area de jogo (fracoes da altura), disco central (heroina) e o raio excluido em volta dela.
const PLAY_TOP: float = 0.08
const PLAY_BOTTOM: float = 0.80
const CENTER_RADIUS: float = 0.2
const HERO_EXCLUDE: float = 0.08

## Limites (contrato).
const DAY_DEEP_DARKER: float = 0.03
const DAY_DEEP_BLUER_THAN_BANK: float = 0.02
const DAY_SHALLOW_LESS_BLUE: float = 0.01
const DAY_SHALLOW_DETAIL: float = 0.012
const DAY_WATER_OVER_BANK_MAX: float = 0.12
const DAY_BLOWN_MAX: float = 0.01
const DAY_BRIGHT_MAX: float = 0.04
const FOAM_GAIN: Vector2 = Vector2(0.02, 0.35)
const MOTION_MIN: float = 0.004
const MOTION_OVER_BANK: float = 2.0
const NIGHT_WATER_MIN: float = 0.02
const NIGHT_WATER_OVER_BANK_MAX: float = 0.04
const NIGHT_READABLE: float = 0.015
const NIGHT_CENTER_MIN: float = 0.15
const DARKEST_WATER_MIN: float = 0.012
const DARKEST_CENTER_MIN: float = 0.12
const DAY_OVER_NIGHT: float = 1.8

const STOPS: Array = [["manha", 1.0, "day"], ["meio_dia", 60.0, "day"], ["noite", 180.0, "night"],
	["entrada_noite", 151.0, "darkest"]]

var _out_dir: String = ProjectSettings.globalize_path("res://").path_join("../out/d156")
var _report: String = ""
var _mode: Node
var _player: Node3D
var _samples: Array = []
var _spot: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--report="):
			_report = a.trim_prefix("--report=")
	if _report == "":
		_report = _out_dir.path_join("agua.json")
	_out_dir = _report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()


func _finish(fails: PackedStringArray, res: Dictionary) -> void:
	var rep: Dictionary = {"ok": fails.is_empty(), "failures": Array(fails), "spot": _spot, "stops": res}
	var f: FileAccess = FileAccess.open(_report, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rep, "  "))
		f.close()
	if fails.is_empty():
		print("D156 AGUA OK")
	else:
		print("D156 AGUA FAIL: " + " | ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)


func _run() -> void:
	if not ResourceLoader.exists(SURFACE):
		_finish(PackedStringArray(["falta %s (WaterSurface, espelho da agua)" % SURFACE]), {})
		return
	var surf: GDScript = load(SURFACE) as GDScript
	if surf == null or not surf.has_method(&"sample"):
		_finish(PackedStringArray(["WaterSurface sem sample()"]), {})
		return
	_spot = _find_spot(surf)
	if _spot.is_empty():
		_finish(PackedStringArray(["nenhum vau com agua rasa, funda e margem a <= %.0f m nas sementes %s" % [VIEW_R, SEEDS]]), {})
		return
	var hero: Vector3 = _spot["hero"]
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", {"level": "facil", "phase": 1, "player_pos": [hero.x, 0, hero.z],
		"map_seed": int(_spot["seed"]), "day_night_start": 0.0, "enemies": [], "enemies_passive": true})
	_mode.set("auto_navigate", false)
	add_child(_mode)
	if _mode.find_child("Agua3D", true, false) == null:
		_finish(PackedStringArray(["o modo nao tem o no Agua3D (superficie de agua)"]), {})
		return
	_player = _mode.call(&"get_player") as Node3D
	_player.call(&"grant_invulnerability", 3600.0)
	await _play(START_FRAMES)
	var dn: Node = _mode.call(&"get_day_night")
	var res: Dictionary = {}
	for stop: Array in STOPS:
		var t: float = float(stop[1])
		dn.call(&"set_match_time", t - float(PLAY_FRAMES) / 60.0)
		await _play(PLAY_FRAMES)
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(_out_dir.path_join("d156_%s.png" % stop[0]))
		var m: Dictionary = measure(img)
		m["kind"] = stop[2]
		m["match_time"] = float(dn.call(&"get_match_time"))
		if str(stop[0]) == "meio_dia":
			# Movimento: mesma hora, 20 quadros depois (so o tempo do shader andou).
			var t_now: float = float(dn.call(&"get_match_time"))
			await _play(MOTION_FRAMES)
			dn.call(&"set_match_time", t_now)
			await _play(1)
			await RenderingServer.frame_post_draw
			var img2: Image = get_viewport().get_texture().get_image()
			var mv: Dictionary = motion(img, img2)
			m["motion_water"] = mv["water"]
			m["motion_bank"] = mv["bank"]
		res[str(stop[0])] = m
		print("D156 %s t=%.1f agua=%.3f rasa=%.3f funda=%.3f margem=%.3f azul(r/f/m)=%.3f/%.3f/%.3f borda=%.3f aberta=%.3f det_rasa=%.4f estour=%.4f claros=%.4f centro=%.3f n=%s" % [
			stop[0], m["match_time"], m["water"], m["shallow"], m["deep"], m["bank"], m["shallow_blue"], m["deep_blue"],
			m["bank_blue"], m["edge"], m["open"], m["shallow_detail"], m["blown"], m["bright"], m["center"], m["counts"]])
	_finish(check(res), res)


func _play(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Semente e margem de vau com as tres classes perto: {seed, hero (Vector3), counts}.
func _find_spot(surf: GDScript) -> Dictionary:
	var best: Dictionary = {}
	var best_min: int = -1
	for seed: int in SEEDS:
		var err: Array = []
		var w: Dictionary = Obs.world(seed, err)
		if w.is_empty():
			continue
		var map: Object = w["map"]
		for cv: Variant in w.get("crossings", []):
			var cr: Dictionary = cv
			if str(cr.get("kind", "")) != "vau":
				continue
			var a: Vector3 = cr["a"]
			var b: Vector3 = cr["b"]
			for pair: Array in [[a, b], [b, a]]:
				var p: Vector3 = pair[0]
				var away: Vector3 = (pair[0] - pair[1]) as Vector3
				away.y = 0.0
				var hero: Vector3 = p + away.normalized() * 2.0
				if not bool(map.call(&"is_walkable", hero.x, hero.z)):
					continue
				var smp: Array = _classify(surf, w, map, hero)
				var c: Dictionary = {"shallow": 0, "deep": 0, "bank": 0}
				for s: Variant in smp:
					for k: String in (s as Dictionary)["cls"]:
						if c.has(k):
							c[k] = int(c[k]) + 1
				var mn: int = mini(int(c["shallow"]), mini(int(c["deep"]), int(c["bank"])))
				if mn > best_min:
					best_min = mn
					best = {"seed": seed, "hero": hero, "counts": c}
					_samples = smp
				if mn >= MIN_WORLD:
					return best
	return best if best_min >= MIN_WORLD else {}


## Amostras a <= VIEW_R m de `hero`: [{p: Vector3 (na superficie da agua ou no chao), cls: [classes]}].
func _classify(surf: GDScript, w: Dictionary, map: Object, hero: Vector3) -> Array:
	var out: Array = []
	var n: int = int(VIEW_R / GRID)
	for j: int in range(-n, n + 1):
		for i: int in range(-n, n + 1):
			var x: float = hero.x + float(i) * GRID
			var z: float = hero.z + float(j) * GRID
			if Vector2(x - hero.x, z - hero.z).length() > VIEW_R:
				continue
			var s: Dictionary = surf.call(&"sample", w, x, z)
			var kind: String = str(s.get("kind", ""))
			var cls: Array = []
			if kind != "":
				var depth: float = float(s.get("depth", 0.0))
				cls.append("water")
				if depth > SHALLOW_DEPTH.x and depth <= SHALLOW_DEPTH.y:
					cls.append("shallow")
				elif depth >= DEEP_DEPTH:
					cls.append("deep")
				var dd: float = _dry_dist(map, x, z, OPEN_DIST + 0.5)
				if dd <= EDGE_DIST:
					cls.append("edge")
				elif dd >= OPEN_DIST:
					cls.append("open")
				out.append({"p": Vector3(x, float(s.get("level", 0.0)), z), "cls": cls})
			elif bool(map.call(&"is_walkable", x, z)):
				var wd: float = _water_dist(map, x, z, BANK_DIST.y + 0.5)
				if wd >= BANK_DIST.x and wd <= BANK_DIST.y:
					out.append({"p": Vector3(x, float(map.call(&"get_ground_height", x, z)), z), "cls": ["bank"]})
	return out


static func _wet(level: float) -> bool:
	return is_finite(level) and level > -1.0e20


static func _dry_dist(map: Object, x: float, z: float, max_r: float) -> float:
	var r: float = 0.25
	while r <= max_r + 1e-4:
		for i: int in 12:
			var a: float = TAU * float(i) / 12.0
			if not _wet(float(map.call(&"get_water_level", x + cos(a) * r, z + sin(a) * r))):
				return r
		r += 0.25
	return INF


static func _water_dist(map: Object, x: float, z: float, max_r: float) -> float:
	var r: float = 0.5
	while r <= max_r + 1e-4:
		for i: int in 12:
			var a: float = TAU * float(i) / 12.0
			if _wet(float(map.call(&"get_water_level", x + cos(a) * r, z + sin(a) * r))):
				return r
		r += 0.5
	return INF


static func luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


static func blue(c: Color) -> float:
	return c.b / maxf(c.r + c.g + c.b, 0.0001)


static func _median(v: Array) -> float:
	if v.is_empty():
		return NAN
	var s: Array = v.duplicate()
	s.sort()
	return float(s[s.size() / 2])


## Pixels das amostras na tela: {classe: [Vector2i]} (dentro da area de jogo, fora do disco da heroina).
func _pixels(img: Image) -> Dictionary:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var out: Dictionary = {}
	if cam == null:
		return out
	var w: int = img.get_width()
	var h: int = img.get_height()
	var hero_px: Vector2 = cam.unproject_position(_player.global_position + Vector3(0, 0.9, 0))
	var excl: float = HERO_EXCLUDE * float(h)
	for s: Variant in _samples:
		var d: Dictionary = s
		var p: Vector3 = d["p"]
		if cam.is_position_behind(p):
			continue
		var q: Vector2 = cam.unproject_position(p)
		var x: int = roundi(q.x)
		var y: int = roundi(q.y)
		if x < 2 or x >= w - 2 or y < int(h * PLAY_TOP) or y >= int(h * PLAY_BOTTOM) or q.distance_to(hero_px) < excl:
			continue
		for k: String in d["cls"]:
			if not out.has(k):
				out[k] = []
			(out[k] as Array).append(Vector2i(x, y))
	return out


## Medianas de luma e azul por classe, detalhe da rasa, estourados/claros na agua e o disco central.
func measure(img: Image) -> Dictionary:
	var px: Dictionary = _pixels(img)
	var m: Dictionary = {"counts": {}}
	for k: String in ["water", "shallow", "deep", "bank", "edge", "open"]:
		var ls: Array = []
		var bs: Array = []
		for v: Variant in px.get(k, []):
			var c: Color = img.get_pixelv(v)
			ls.append(luma(c))
			bs.append(blue(c))
		(m["counts"] as Dictionary)[k] = ls.size()
		m[k] = _median(ls)
		m[k + "_blue"] = _median(bs)
		if k == "water":
			var blown: int = 0
			var bright: int = 0
			for l: Variant in ls:
				if float(l) >= 0.9:
					blown += 1
				if float(l) >= 0.7:
					bright += 1
			m["blown"] = float(blown) / float(maxi(ls.size(), 1))
			m["bright"] = float(bright) / float(maxi(ls.size(), 1))
	var det: Array = []
	for v: Variant in px.get("shallow", []):
		var p: Vector2i = v
		var s: float = 0.0
		var s2: float = 0.0
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				var l: float = luma(img.get_pixel(clampi(p.x + dx, 0, img.get_width() - 1), clampi(p.y + dy, 0, img.get_height() - 1)))
				s += l
				s2 += l * l
		det.append(sqrt(maxf(s2 / 25.0 - (s / 25.0) * (s / 25.0), 0.0)))
	m["shallow_detail"] = _median(det)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var r2: float = pow(h * CENTER_RADIUS, 2.0)
	var cs: float = 0.0
	var cn: int = 0
	for y: int in range(int(h * PLAY_TOP), int(h * PLAY_BOTTOM), 2):
		for x: int in range(0, w, 2):
			if pow(x - w * 0.5, 2.0) + pow(y - h * 0.5, 2.0) <= r2:
				cs += luma(img.get_pixel(x, y))
				cn += 1
	m["center"] = cs / float(maxi(cn, 1))
	return m


## Diferenca media de luma entre duas capturas na agua e na margem.
func motion(a: Image, b: Image) -> Dictionary:
	var px: Dictionary = _pixels(a)
	var out: Dictionary = {}
	for k: String in ["water", "bank"]:
		var s: float = 0.0
		var n: int = 0
		for v: Variant in px.get(k, []):
			s += absf(luma(a.get_pixelv(v)) - luma(b.get_pixelv(v)))
			n += 1
		out[k] = s / float(maxi(n, 1))
	return out


## Falhas das medidas `res` (por horario) contra os limites do contrato.
static func check(res: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var day_water: Array[float] = []
	var night_water: float = -1.0
	for name: String in res:
		var m: Dictionary = res[name]
		var cnt: Dictionary = m["counts"]
		var need: Array = ["water", "bank"]
		if str(m["kind"]) == "day":
			need = ["water", "bank", "shallow", "deep", "edge", "open"]
		var missing: bool = false
		for k: String in need:
			if int(cnt.get(k, 0)) < MIN_PIXELS:
				out.append("%s: so %d pixels de '%s' na tela (>= %d)" % [name, int(cnt.get(k, 0)), k, MIN_PIXELS])
				missing = true
		if missing:
			continue
		var water: float = float(m["water"])
		var bank: float = float(m["bank"])
		match str(m["kind"]):
			"day":
				day_water.append(water)
				if float(m["deep"]) > float(m["shallow"]) - DAY_DEEP_DARKER:
					out.append("%s: funda %.3f nao e >= %.2f mais escura que a rasa %.3f" % [name, m["deep"], DAY_DEEP_DARKER, m["shallow"]])
				if float(m["deep_blue"]) < float(m["bank_blue"]) + DAY_DEEP_BLUER_THAN_BANK:
					out.append("%s: funda (azul %.3f) nao parece agua contra a margem (azul %.3f)" % [name, m["deep_blue"], m["bank_blue"]])
				if float(m["shallow_blue"]) > float(m["deep_blue"]) - DAY_SHALLOW_LESS_BLUE:
					out.append("%s: rasa (azul %.3f) sem o leito aparecendo (funda %.3f)" % [name, m["shallow_blue"], m["deep_blue"]])
				if float(m["shallow_detail"]) < DAY_SHALLOW_DETAIL:
					out.append("%s: detalhe do leito na rasa %.4f < %.3f" % [name, m["shallow_detail"], DAY_SHALLOW_DETAIL])
				if water > bank + DAY_WATER_OVER_BANK_MAX:
					out.append("%s: agua %.3f muito mais clara que a margem %.3f (reflexo estourado)" % [name, water, bank])
				if float(m["blown"]) > DAY_BLOWN_MAX:
					out.append("%s: %.1f %% da agua estourada (luma >= 0,9; <= %.0f %%)" % [name, float(m["blown"]) * 100.0, DAY_BLOWN_MAX * 100.0])
				if float(m["bright"]) > DAY_BRIGHT_MAX:
					out.append("%s: %.1f %% da agua com luma >= 0,7 (<= %.0f %%)" % [name, float(m["bright"]) * 100.0, DAY_BRIGHT_MAX * 100.0])
				var gain: float = float(m["edge"]) - float(m["open"])
				if gain < FOAM_GAIN.x or gain > FOAM_GAIN.y:
					out.append("%s: borda %.3f - aberta %.3f = %.3f fora de [%.2f; %.2f] (espuma suave na margem)" % [name, m["edge"], m["open"], gain, FOAM_GAIN.x, FOAM_GAIN.y])
				if m.has("motion_water"):
					var mw: float = float(m["motion_water"])
					var mb: float = float(m["motion_bank"])
					if mw < MOTION_MIN or mw < MOTION_OVER_BANK * mb:
						out.append("%s: movimento da agua %.4f (>= %.3f e >= %.0fx a margem %.4f)" % [name, mw, MOTION_MIN, MOTION_OVER_BANK, mb])
			"night":
				night_water = water
				if water < NIGHT_WATER_MIN:
					out.append("%s: agua %.3f < %.2f (preta)" % [name, water, NIGHT_WATER_MIN])
				if water > bank + NIGHT_WATER_OVER_BANK_MAX:
					out.append("%s: agua %.3f brilha de noite (margem %.3f)" % [name, water, bank])
				if absf(float(m["water_blue"]) - float(m["bank_blue"])) < NIGHT_READABLE and absf(water - bank) < NIGHT_READABLE:
					out.append("%s: agua ilegivel contra a margem (luma %.3f x %.3f, azul %.3f x %.3f)" % [name, water, bank, m["water_blue"], m["bank_blue"]])
				if float(m["center"]) < NIGHT_CENTER_MIN:
					out.append("%s: disco da heroina %.3f < %.2f" % [name, m["center"], NIGHT_CENTER_MIN])
			"darkest":
				if water < DARKEST_WATER_MIN:
					out.append("%s: agua %.3f < %.3f (preta)" % [name, water, DARKEST_WATER_MIN])
				if float(m["center"]) < DARKEST_CENTER_MIN:
					out.append("%s: disco da heroina %.3f < %.2f" % [name, m["center"], DARKEST_CENTER_MIN])
	if night_water > 0.0:
		for dw: float in day_water:
			if dw < DAY_OVER_NIGHT * night_water:
				out.append("agua de dia %.3f nao e >= %.1fx a da noite %.3f (reflexo do ceu do horario)" % [dw, DAY_OVER_NIGHT, night_water])
	return out
