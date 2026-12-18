extends Node
## D-151: claridade do chao com os tipos de terreno e textura das rochas NO JOGO RENDERIZADO. NAO e
## teste GUT (headless nao desenha pixels): roda renderizando de verdade, na area de trabalho
## invisivel (D-022), pelo shot.ps1:
##   .\scripts\shot.ps1 -Name d151_1001 -Scene res://tests/visual/terrenos_d151.tscn -Frames 20000
##   .\scripts\shot.ps1 -Name d151_7001 -Scene res://tests/visual/terrenos_d151.tscn -Frames 20000 -ExtraArgs "--seed=7001"
## Uma semente por execucao (--seed=<n>, padrao 1001): o shot.ps1 corta em 300 s e cada semente leva
## ~4 min. As duas precisam passar. Para a semente:
## 1. Claridade: a mesma partida e as mesmas medidas da D-149 (tests/visual/chao_d149_claridade.gd:
##    manha, meio-dia, noite, entrada da noite; limites do CONTRATO_chao_d149.md), agora com as seis
##    camadas do chao. A D-151 nao pode tirar a cena da faixa da D-149.
## 2. Rochas: a heroina comeca num ponto andavel cercado de pedras/penhascos/ruinas (achado pelo
##    gerador da semente); ao meio-dia a arvore e pausada, as pedras (Arena3D) param de projetar
##    sombra, a tela e capturada com e sem o Arena3D e os pixels que mudam sao as pedras. Nelas:
##    fracao da tela >= ROCK_MIN_FRACTION, luma media em ROCK_LUMA (casando com o chao) e detalhe
##    (mediana do desvio em blocos de ROCK_BLOCK px dentro das pedras) >= ROCK_DETAIL_MIN (hoje as
##    pedras sao cinza liso: so o sombreado das faces).
## Escreve out/d151/terrenos_<semente>.json (--report=<arquivo>), as capturas out/d151/*.png, imprime
## "D151 TERRENOS OK" ou "D151 TERRENOS FAIL: ..." e sai com 0 (ok) ou 1 (falha).
## Contrato: tests/CONTRATO_terrenos_d151.md.

const D149 = preload("res://tests/visual/chao_d149_claridade.gd")

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const SEEDS: Array[int] = [1001, 7001]
const DEFAULT_SEED: int = 1001
const PLAY_FRAMES: int = 90
const START_FRAMES: int = 60

const ROCK_RULES: PackedStringArray = ["rocha", "borda_rocha", "ruina"]
const ROCK_SEARCH_M: float = 70.0
const ROCK_SEARCH_STEP: float = 3.0
const ROCK_NEAR_M: float = 9.0
const ROCK_TIME: float = 60.0
## Pixel e "pedra" se muda mais que isso (algum canal) entre a captura com e sem o Arena3D.
const MASK_DIFF: float = 0.04
const ROCK_MIN_FRACTION: float = 0.02
const ROCK_LUMA: Vector2 = Vector2(0.15, 0.45)
const ROCK_BLOCK: int = 8
const ROCK_MIN_BLOCKS: int = 6
const ROCK_DETAIL_MIN: float = 0.02

var _out_dir: String = ProjectSettings.globalize_path("res://").path_join("../out/d151")
var _report: String = ""
var _mode: Node
var _player: Node3D
var _tick: int = 0
## A heroina anda (attack-move) so nas medidas de claridade; nas rochas fica parada no ponto.
var _moving: bool = true
var _seed: int = DEFAULT_SEED


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--report="):
			_report = a.trim_prefix("--report=")
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	if _report == "":
		_report = _out_dir.path_join("terrenos_%d.json" % _seed)
	_out_dir = _report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var fails: PackedStringArray = []
	var rep: Dictionary = {}
	for seed: int in [_seed]:
		# 1. Claridade (setup da D-149 com a semente).
		var setup: Dictionary = D149.SETUP.duplicate(true)
		setup["map_seed"] = seed
		_start(setup)
		await _play(START_FRAMES)
		var dn: Node = _mode.call(&"get_day_night")
		var res: Dictionary = {}
		for stop: Array in D149.STOPS:
			dn.call(&"set_match_time", float(stop[1]) - float(PLAY_FRAMES) / 60.0)
			await _play(PLAY_FRAMES)
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png(_out_dir.path_join("d151_%d_%s.png" % [seed, stop[0]]))
			var m: Dictionary = D149.measure(img)
			m["kind"] = stop[2]
			res[str(stop[0])] = m
			print("D151 %d %s media=%.3f centro=%.3f claros=%.4f detalhe=%.4f" % [seed, stop[0], m["mean"], m["center"], m["bright"], m["detail"]])
		for f: String in D149.check(res):
			fails.append("semente %d: %s" % [seed, f])
		await _stop()
		# 2. Rochas.
		var rock: Dictionary = await _rock_pass(seed)
		res["rochas"] = rock
		for f: String in rock.get("failures", []):
			fails.append("semente %d: rochas: %s" % [seed, f])
		rep[str(seed)] = res
	var out: Dictionary = {"ok": fails.is_empty(), "failures": Array(fails), "seeds": rep}
	var fa: FileAccess = FileAccess.open(_report, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(out, "  "))
		fa.close()
	if fails.is_empty():
		print("D151 TERRENOS OK")
	else:
		print("D151 TERRENOS FAIL: " + " | ".join(fails))
	get_tree().paused = false
	get_tree().quit(0 if fails.is_empty() else 1)


func _start(setup: Dictionary) -> void:
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", setup)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D
	_player.call(&"grant_invulnerability", 3600.0)


func _stop() -> void:
	get_tree().paused = false
	if _mode != null:
		_mode.queue_free()
		_mode = null
	await get_tree().process_frame


func _play(n: int) -> void:
	var pts: Array[Vector3] = [Vector3(5, 0, 2), Vector3(-3, 0, 5), Vector3(2, 0, -4), Vector3(-4, 0, -2)]
	for i: int in n:
		if _moving and _tick % 45 == 0 and _mode != null:
			_player.call(&"command_attack_move", _player.global_position + pts[int(_tick / 45.0) % pts.size()] * 0.3)
		_tick += 1
		await get_tree().physics_frame


## Ponto andavel perto da origem com mais pedras (rocha, penhasco, ruina) a ate ROCK_NEAR_M.
static func rock_spot(seed: int) -> Vector2:
	var gen: GDScript = load(GENERATOR) as GDScript
	var w: Dictionary = gen.call(&"generate_world", load(RULES_DATA), load(LIBRARY), seed)
	var map: Object = w["map"]
	var rocks: Array[Vector2] = []
	for v: Variant in w.get("blockers", []):
		var it: Dictionary = v
		if ROCK_RULES.has(str(it.get("rule", ""))):
			rocks.append(Vector2(float(it.get("x", 0.0)), float(it.get("z", 0.0))))
	var best: Vector2 = Vector2.ZERO
	var best_n: int = -1
	var z: float = -ROCK_SEARCH_M
	while z <= ROCK_SEARCH_M:
		var x: float = -ROCK_SEARCH_M
		while x <= ROCK_SEARCH_M:
			if bool(map.call(&"is_walkable", x, z)):
				var n: int = 0
				for r: Vector2 in rocks:
					if r.distance_to(Vector2(x, z)) <= ROCK_NEAR_M:
						n += 1
				if n > best_n:
					best_n = n
					best = Vector2(x, z)
			x += ROCK_SEARCH_STEP
		z += ROCK_SEARCH_STEP
	return best


func _rock_pass(seed: int) -> Dictionary:
	var spot: Vector2 = rock_spot(seed)
	_moving = false
	_start({"level": "facil", "player_pos": [spot.x, 0, spot.y], "map_seed": seed, "day_night_start": 0.0,
		"enemies": [], "enemies_passive": true})
	await _play(START_FRAMES)
	var dn: Node = _mode.call(&"get_day_night")
	dn.call(&"set_match_time", ROCK_TIME)
	await _play(30)
	var arena: Node3D = _mode.get_node_or_null("Arena3D") as Node3D
	var out: Dictionary = {"spot": [spot.x, spot.y], "failures": []}
	if arena == null:
		(out["failures"] as Array).append("modo sem Arena3D")
		await _stop()
		_moving = true
		return out
	for g: Node in arena.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var with_rocks: Image = get_viewport().get_texture().get_image()
	arena.visible = false
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var without: Image = get_viewport().get_texture().get_image()
	arena.visible = true
	with_rocks.save_png(_out_dir.path_join("d151_%d_rochas.png" % seed))
	var m: Dictionary = measure_rocks(with_rocks, without)
	out.merge(m)
	print("D151 %d rochas fracao=%.4f luma=%.3f detalhe=%.4f blocos=%d" % [seed, m["fraction"], m["luma"], m["detail"], m["blocks"]])
	if float(m["fraction"]) < ROCK_MIN_FRACTION:
		(out["failures"] as Array).append("so %.2f%% da tela com pedra (>= %.0f%%; ponto %s)" % [float(m["fraction"]) * 100.0, ROCK_MIN_FRACTION * 100.0, spot])
	else:
		if float(m["luma"]) < ROCK_LUMA.x or float(m["luma"]) > ROCK_LUMA.y:
			(out["failures"] as Array).append("luma media das pedras %.3f fora de [%.2f, %.2f]" % [m["luma"], ROCK_LUMA.x, ROCK_LUMA.y])
		if int(m["blocks"]) < ROCK_MIN_BLOCKS:
			(out["failures"] as Array).append("%d blocos de %d px dentro das pedras (>= %d)" % [m["blocks"], ROCK_BLOCK, ROCK_MIN_BLOCKS])
		elif float(m["detail"]) < ROCK_DETAIL_MIN:
			(out["failures"] as Array).append("detalhe das pedras %.4f < %.3f (sem textura de rocha)" % [m["detail"], ROCK_DETAIL_MIN])
	await _stop()
	_moving = true
	return out


## {fraction, luma, detail, blocks}: pixels que mudam entre `a` (com pedras) e `b` (sem) na area de
## jogo; luma media deles em `a`; mediana do desvio de luma em blocos ROCK_BLOCK x ROCK_BLOCK todos
## dentro da mascara.
static func measure_rocks(a: Image, b: Image) -> Dictionary:
	var w: int = a.get_width()
	var h: int = a.get_height()
	var y0: int = int(h * D149.PLAY_TOP)
	var y1: int = int(h * D149.PLAY_BOTTOM)
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(w * h)
	var n: int = 0
	var total: int = 0
	var lsum: float = 0.0
	for y: int in range(y0, y1):
		for x: int in w:
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			total += 1
			if maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))) > MASK_DIFF:
				mask[y * w + x] = 1
				n += 1
				lsum += D149.luma(ca)
	var stds: Array[float] = []
	var by: int = y0
	while by + ROCK_BLOCK <= y1:
		var bx: int = 0
		while bx + ROCK_BLOCK <= w:
			var full: bool = true
			var s: float = 0.0
			var s2: float = 0.0
			for y: int in range(by, by + ROCK_BLOCK):
				for x: int in range(bx, bx + ROCK_BLOCK):
					if mask[y * w + x] == 0:
						full = false
						break
					var l: float = D149.luma(a.get_pixel(x, y))
					s += l
					s2 += l * l
				if not full:
					break
			if full:
				var k: float = float(ROCK_BLOCK * ROCK_BLOCK)
				stds.append(sqrt(maxf(s2 / k - (s / k) * (s / k), 0.0)))
			bx += ROCK_BLOCK
		by += ROCK_BLOCK
	stds.sort()
	return {"fraction": float(n) / float(maxi(total, 1)), "luma": lsum / float(maxi(n, 1)),
		"detail": stds[stds.size() / 2] if not stds.is_empty() else 0.0, "blocks": stds.size()}
