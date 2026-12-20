extends Node
## D-167: poca de acido do Gosmento NO JOGO RENDERIZADO. NAO e teste GUT (o headless nao desenha
## pixels): renderiza de verdade, na area de trabalho invisivel (D-022), pelo shot.ps1, em 1080p:
##   .\scripts\shot.ps1 -Name d167_acido -Scene res://tests/visual/acido_d167.tscn -Resolution 1920x1080 -Frames 300
## Partida real do Kiting (semente 1001, meio-dia), heroina invulneravel na origem, sem inimigos. Lanca
## 4 gosmas em pontos secos e planos (a ~4-12 m dela), espera cairem e mede, na captura, os pixels
## DENTRO de cada poca (grade de 0,12 m ate 0,7 do raio, projetada pela camera):
##   1) matiz medio verde [0,18; 0,47]; 2) saturacao media moderada [0,12; 0,65] (nao neon) e <= 2% dos
##   pixels com saturacao > 0,85 e valor > 0,8; 3) valor medio <= 0,55 (escura); 4) variacao interna: desvio
##   de luma >= 0,012 (nao e cor chapada); 5) movimento: 20 quadros depois a luma muda >= 0,004 (ondulacao);
##   6) as pocas tem raios diferentes (max/min >= 1,15 se houver >= 4 pocas).
## Escreve out/d167/acido.json, a tela (out/d167/d167_acido.png) e um recorte por poca
## (out/d167/recorte_N.png), imprime "D167 ACIDO OK" ou "D167 ACIDO FAIL: ..." e sai com 0 ou 1.
## Contrato: tests/CONTRATO_acido_d167.md.

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"level": "facil", "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 0.0, "enemies": [], "enemies_passive": true, "pickups": false}
const WANT: int = 4
const GRID: float = 0.12
const INNER: float = 0.7
const SETTLE_FRAMES: int = 20
const MOTION_FRAMES: int = 20
const HUE: Vector2 = Vector2(0.18, 0.47)
const SAT: Vector2 = Vector2(0.12, 0.65)
const NEON_S: float = 0.85
const NEON_V: float = 0.8
const NEON_MAX: float = 0.02
const VAL_MAX: float = 0.55
const STD_MIN: float = 0.012
const MOTION_MIN: float = 0.004
const SIZE_RATIO_MIN: float = 1.15

var _out_dir: String = ProjectSettings.globalize_path("res://").path_join("../out/d167")
var _mode: Node
var _hero: Node3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _finish(fails: PackedStringArray, rep: Dictionary) -> void:
	rep["ok"] = fails.is_empty()
	rep["failures"] = Array(fails)
	var f: FileAccess = FileAccess.open(_out_dir.path_join("acido.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rep, "  "))
		f.close()
	if fails.is_empty():
		print("D167 ACIDO OK")
	else:
		print("D167 ACIDO FAIL: " + " | ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)


static func _wet(level: float) -> bool:
	return is_finite(level) and level > -1.0e20


func _dry_flat(x: float, z: float) -> bool:
	var tm: Object = _mode.call(&"get_terrain_map") as Object
	var h0: float = float(_mode.call(&"get_ground_height", x, z))
	for dx: float in [-2.6, 0.0, 2.6]:
		for dz: float in [-2.6, 0.0, 2.6]:
			if not bool(_mode.call(&"is_walkable", x + dx, z + dz)):
				return false
			if _wet(float(tm.call(&"get_water_level", x + dx, z + dz))):
				return false
			if absf(float(_mode.call(&"get_ground_height", x + dx, z + dz)) - h0) > 0.15:
				return false
	return true


func _spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cands: Array[Vector3] = []
	for zi: int in range(-6, 7):
		for xi: int in range(-12, 13):
			var p: Vector3 = Vector3(float(xi), 0.0, float(zi))
			if Vector2(p.x, p.z).length() >= 4.0:
				cands.append(p)
	cands.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
	for p: Vector3 in cands:
		var far: bool = true
		for q: Vector3 in out:
			if Vector2(p.x - q.x, p.z - q.z).length() < 6.5:
				far = false
		if far and _dry_flat(p.x, p.z):
			out.append(p)
			if out.size() == WANT:
				break
	return out


func _run() -> void:
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP.duplicate(true))
	_mode.set("auto_navigate", false)
	add_child(_mode)
	await _frames(5)
	_hero = _mode.call(&"get_player") as Node3D
	_hero.call(&"grant_invulnerability", 3600.0)
	var rep: Dictionary = {}
	var fails: PackedStringArray = PackedStringArray()
	if not _mode.has_method(&"fire_goo"):
		_finish(PackedStringArray(["sem fire_goo()"]), rep)
		return
	var spots: Array[Vector3] = _spots()
	if spots.size() < 3:
		_finish(PackedStringArray(["so %d pontos secos e planos para as pocas (>= 3)" % spots.size()]), rep)
		return
	_mode.call(&"get_day_night").call(&"set_match_time", 60.0)
	for s: Vector3 in spots:
		_mode.call(&"fire_goo", s + Vector3(9, 0, 0), s)
	var flight: float = float((_mode.call(&"get_params") as Object).get("goo_flight_seconds"))
	await _frames(int(round(flight * 60.0)) + SETTLE_FRAMES)
	var puddles: Array = _mode.call(&"get_puddles") as Array
	if puddles.size() < 3:
		_finish(PackedStringArray(["so %d pocas cairam (>= 3)" % puddles.size()]), rep)
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join("d167_acido.png"))
	var pts: Array = []
	for pd: Variant in puddles:
		pts.append(_samples(pd as Node3D))
	await _frames(MOTION_FRAMES)
	await RenderingServer.frame_post_draw
	var img2: Image = get_viewport().get_texture().get_image()
	var radii: Array[float] = []
	var list: Array = []
	for i: int in puddles.size():
		var pd: Node3D = puddles[i] as Node3D
		radii.append(float(pd.get("radius")))
		var m: Dictionary = _measure(img, img2, pts[i] as Array)
		m["radius"] = radii[i]
		_crop(img, pd, i)
		list.append(m)
		print("D167 poca %d raio=%.2f matiz=%.3f sat=%.3f valor=%.3f desvio=%.4f neon=%.3f mov=%.4f n=%d" % [
			i, radii[i], m["hue"], m["sat"], m["val"], m["std"], m["neon"], m["motion"], m["n"]])
		var tag: String = "poca %d (raio %.2f)" % [i, radii[i]]
		if int(m["n"]) < 30:
			fails.append("%s: so %d pixels medidos" % [tag, int(m["n"])])
			continue
		if float(m["hue"]) < HUE.x or float(m["hue"]) > HUE.y:
			fails.append("%s: matiz %.3f fora do verde [%.2f; %.2f]" % [tag, m["hue"], HUE.x, HUE.y])
		if float(m["sat"]) < SAT.x or float(m["sat"]) > SAT.y:
			fails.append("%s: saturacao %.3f fora de [%.2f; %.2f] (neon ou lavada)" % [tag, m["sat"], SAT.x, SAT.y])
		if float(m["neon"]) > NEON_MAX:
			fails.append("%s: %.1f %% dos pixels neon" % [tag, float(m["neon"]) * 100.0])
		if float(m["val"]) > VAL_MAX:
			fails.append("%s: valor %.3f > %.2f (clara demais)" % [tag, m["val"], VAL_MAX])
		if float(m["std"]) < STD_MIN:
			fails.append("%s: cor chapada (desvio %.4f < %.3f)" % [tag, m["std"], STD_MIN])
		if float(m["motion"]) < MOTION_MIN:
			fails.append("%s: parada (movimento %.4f < %.3f)" % [tag, m["motion"], MOTION_MIN])
	if radii.size() >= 4:
		var mn: float = radii.min()
		var mx: float = radii.max()
		if mx / mn < SIZE_RATIO_MIN:
			fails.append("pocas do mesmo tamanho (raios %.2f..%.2f, razao < %.2f)" % [mn, mx, SIZE_RATIO_MIN])
	rep["puddles"] = list
	_finish(fails, rep)


## Pixels de tela dentro da poca: [Vector2i].
func _samples(pd: Node3D) -> Array:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var out: Array = []
	if cam == null:
		return out
	var r: float = float(pd.get("radius")) * INNER
	var c: Vector3 = pd.global_position
	var n: int = int(r / GRID)
	for j: int in range(-n, n + 1):
		for i: int in range(-n, n + 1):
			var dx: float = float(i) * GRID
			var dz: float = float(j) * GRID
			if Vector2(dx, dz).length() > r:
				continue
			var p: Vector3 = Vector3(c.x + dx, c.y, c.z + dz)
			if cam.is_position_behind(p):
				continue
			var q: Vector2 = cam.unproject_position(p)
			out.append(Vector2i(roundi(q.x), roundi(q.y)))
	return out


func _measure(a: Image, b: Image, px: Array) -> Dictionary:
	var w: int = a.get_width()
	var h: int = a.get_height()
	var sr: float = 0.0
	var sg: float = 0.0
	var sb: float = 0.0
	var sv: float = 0.0
	var ss: float = 0.0
	var l: Array[float] = []
	var neon: int = 0
	var mot: float = 0.0
	var n: int = 0
	for v: Variant in px:
		var p: Vector2i = v
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var c: Color = a.get_pixelv(p)
		sr += c.r
		sg += c.g
		sb += c.b
		sv += c.v
		ss += c.s
		if c.s > NEON_S and c.v > NEON_V:
			neon += 1
		l.append(c.get_luminance())
		mot += absf(c.get_luminance() - b.get_pixelv(p).get_luminance())
		n += 1
	if n == 0:
		return {"n": 0, "hue": 0.0, "sat": 0.0, "val": 0.0, "std": 0.0, "neon": 0.0, "motion": 0.0}
	var fn: float = float(n)
	var mean: Color = Color(sr / fn, sg / fn, sb / fn)
	var lm: float = 0.0
	for x: float in l:
		lm += x
	lm /= fn
	var var_s: float = 0.0
	for x: float in l:
		var_s += (x - lm) * (x - lm)
	return {"n": n, "hue": mean.h, "sat": ss / fn, "val": sv / fn, "std": sqrt(var_s / fn),
		"neon": float(neon) / fn, "motion": mot / fn}


func _crop(img: Image, pd: Node3D, i: int) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var q: Vector2 = cam.unproject_position(pd.global_position)
	var half: int = int(float(pd.get("radius")) * 45.0 * 1.5) + 8
	var r: Rect2i = Rect2i(roundi(q.x) - half, roundi(q.y) - half, half * 2, half * 2).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		img.get_region(r).save_png(_out_dir.path_join("recorte_%d.png" % i))
