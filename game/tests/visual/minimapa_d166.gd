extends Node
## D-166: o minimapa NO JOGO RENDERIZADO. NAO e teste GUT (o headless nao desenha pixels): roda
## renderizando de verdade, na area de trabalho invisivel (D-022), pelo shot.ps1, em 1080p:
##   .\scripts\shot.ps1 -Name d166_minimapa -Scene res://tests/visual/minimapa_d166.tscn -Resolution 1920x1080 -Frames 300
## (cabe nos 60 quadros padrao do shot.ps1, mas -Frames 300 da folga.)
## Partida real do Kiting (semente 1001, manha, chaves do Flow.play_extra + minimap), heroina na
## origem, 2 inimigos a vista, um bau fechado a vista e eventos longe. Captura a tela e mede, na
## regiao do minimapa (get_global_rect do no "Minimapa"):
##   1) o minimapa esta no canto superior direito e e quadrado;
##   2) nao e uma imagem lisa (desvio de luminancia > MIN_STD: o relevo aparece);
##   3) a area nunca vista (um ponto a 70 m) e escura (luminancia <= DARK_LUM) e a area em volta da
##      heroina e mais clara que ela (+ MIN_SEEN_GAP);
##   4) o marcador da heroina aparece: perto de world_to_minimap(heroina) ha pixels da color_hero;
##   5) os marcadores de inimigo, evento e bau aparecem com as cores dos dados.
## Escreve out/d166/minimapa.png (tela), out/d166/minimapa_recorte.png (o minimapa ampliado 3x) e
## out/d166/minimapa.json, imprime "D166 MINIMAPA OK" ou "D166 MINIMAPA FAIL: ..." e sai com 0 ou 1.
## Contrato: tests/CONTRATO_minimapa_d166.md.

const MM := preload("res://tests/_support/minimapa_d166.gd")

const SETUP: Dictionary = {"level": "facil", "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 0.0, "enemies": [[4, 0, 3], [-4, 0, 3]], "enemies_passive": true,
	"leveling": true, "loot": true, "events": true, "full_moon": false, "chest_count": 0,
	"item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0, "minimap": true}
const SETTLE_FRAMES: int = 30
const MIN_STD: float = 0.03
const DARK_LUM: float = 0.14
const MIN_SEEN_GAP: float = 0.05
## Distancia RGB maxima de um pixel a cor do marcador e raio (px de tela, 1080p) da busca.
const MARK_DIST: float = 0.12
const SEARCH_PX: int = 8

var _out_dir: String = ProjectSettings.globalize_path("res://").path_join("../out/d166")
var _mode: Node
var _fails: PackedStringArray = PackedStringArray()
var _rep: Dictionary = {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _run() -> void:
	_mode = (load(MM.SCENE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP.duplicate(true))
	_mode.set("auto_navigate", false)
	add_child(_mode)
	await _frames(5)
	var hero: Node3D = _mode.call(&"get_player") as Node3D
	hero.call(&"grant_invulnerability", 3600.0)
	var mm: Control = _mode.call(&"get_minimap") as Control if _mode.has_method("get_minimap") else null
	if mm == null or not mm.has_method("world_to_minimap") or not mm.has_method("get_params"):
		_finish("sem get_minimap()/world_to_minimap/get_params (D-166 nao implementada)")
		return
	var loot: Object = _mode.call(&"get_loot") as Object
	if loot != null:
		loot.call(&"spawn_chest", 5.0, -4.0, false)
	await _frames(SETTLE_FRAMES)
	_mode.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.get_width() < 64:
		_finish("sem captura (rode pelo shot.ps1, nao headless)")
		return
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(_out_dir.path_join("minimapa.png"))
	var k: float = float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var r: Rect2 = mm.get_global_rect()
	var sr: Rect2i = Rect2i(Vector2i(r.position * k), Vector2i(r.size * k))
	_rep["rect"] = [sr.position.x, sr.position.y, sr.size.x, sr.size.y]
	_rep["screen"] = [img.get_width(), img.get_height()]
	# 1) canto superior direito, quadrado.
	if absi(sr.size.x - sr.size.y) > 2:
		_fails.append("nao e quadrado (%s)" % sr)
	if sr.position.y > img.get_height() * 0.1 or sr.end.x < img.get_width() * 0.9:
		_fails.append("fora do canto superior direito (%s)" % sr)
	var crop: Image = img.get_region(sr.intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	var big: Image = crop.duplicate() as Image
	big.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	big.save_png(_out_dir.path_join("minimapa_recorte.png"))
	# 2) nao e liso.
	var sum: float = 0.0
	var sum2: float = 0.0
	var n: int = 0
	for y: int in range(0, crop.get_height(), 2):
		for x: int in range(0, crop.get_width(), 2):
			var l: float = crop.get_pixel(x, y).get_luminance()
			sum += l
			sum2 += l * l
			n += 1
	var mean: float = sum / maxf(float(n), 1.0)
	var std: float = sqrt(maxf(sum2 / maxf(float(n), 1.0) - mean * mean, 0.0))
	_rep["std"] = std
	if std < MIN_STD:
		_fails.append("minimapa liso (desvio %.3f < %.3f)" % [std, MIN_STD])
	# 3) nunca visto escuro, visto mais claro.
	var hp: Vector3 = hero.global_position
	var far: Vector3 = _walkable_far(hp, 70.0)
	var lum_far: float = _lum_at(img, mm, far, k, 2)
	var lum_seen: float = _lum_at(img, mm, hp + Vector3(0.0, 0.0, -6.0), k, 2)
	_rep["lum_unexplored"] = lum_far
	_rep["lum_seen"] = lum_seen
	if lum_far > DARK_LUM:
		_fails.append("area nunca vista clara demais (%.3f > %.2f)" % [lum_far, DARK_LUM])
	if lum_seen < lum_far + MIN_SEEN_GAP:
		_fails.append("area vista nao e mais clara que a nunca vista (%.3f vs %.3f)" % [lum_seen, lum_far])
	# 4-5) marcadores com as cores dos dados.
	var p: Resource = mm.call(&"get_params") as Resource
	var found: Dictionary = {}
	var markers: Array = mm.call(&"get_markers") as Array if mm.has_method("get_markers") else []
	for kind: String in ["heroina", "inimigo", "evento", "bau"]:
		var field: String = {"heroina": "color_hero", "inimigo": "color_enemy", "evento": "color_event", "bau": "color_chest"}[kind]
		var col: Color = p.get(field) as Color
		var ok: bool = false
		for v: Variant in MM.of_kind(markers, kind):
			var w: Vector3 = (v as Dictionary)["world"] as Vector3
			if _has_color_near(img, mm, w, k, col):
				ok = true
				break
		found[kind] = ok
		if not ok:
			_fails.append("marcador '%s' sem pixels da cor %s na tela" % [kind, col.to_html(false)])
	_rep["markers_seen"] = found
	_finish("")


func _walkable_far(c: Vector3, d: float) -> Vector3:
	for i: int in 72:
		var a: float = TAU * float(i) / 72.0
		var x: float = c.x + cos(a) * d
		var z: float = c.z + sin(a) * d
		if bool(_mode.call(&"is_walkable", x, z)):
			return Vector3(x, 0.0, z)
	return c + Vector3(d, 0.0, 0.0)


func _screen_px(mm: Control, w: Vector3, k: float) -> Vector2i:
	var local: Vector2 = mm.call(&"world_to_minimap", w) as Vector2
	return Vector2i((mm.get_global_transform() * local) * k)


func _lum_at(img: Image, mm: Control, w: Vector3, k: float, rad: int) -> float:
	var c: Vector2i = _screen_px(mm, w, k)
	var s: float = 0.0
	var n: int = 0
	for dy: int in range(-rad, rad + 1):
		for dx: int in range(-rad, rad + 1):
			var q: Vector2i = c + Vector2i(dx, dy)
			if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
				s += img.get_pixelv(q).get_luminance()
				n += 1
	return s / maxf(float(n), 1.0)


func _has_color_near(img: Image, mm: Control, w: Vector3, k: float, col: Color) -> bool:
	var c: Vector2i = _screen_px(mm, w, k)
	for dy: int in range(-SEARCH_PX, SEARCH_PX + 1):
		for dx: int in range(-SEARCH_PX, SEARCH_PX + 1):
			var q: Vector2i = c + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= img.get_width() or q.y >= img.get_height():
				continue
			if MM.rgb_dist(img.get_pixelv(q), col) <= MARK_DIST:
				return true
	return false


func _finish(fatal: String) -> void:
	if fatal != "":
		_fails.append(fatal)
	_rep["ok"] = _fails.is_empty()
	_rep["failures"] = Array(_fails)
	var f: FileAccess = FileAccess.open(_out_dir.path_join("minimapa.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_rep, "  "))
		f.close()
	if _fails.is_empty():
		print("D166 MINIMAPA OK")
	else:
		print("D166 MINIMAPA FAIL: " + " | ".join(_fails))
	get_tree().quit(0 if _fails.is_empty() else 1)
