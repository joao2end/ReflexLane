extends "res://tests/_support/contract_test.gd"
## D-070 + D-074: o mapa do Kiting vira um terreno modular futurista (D-061/D-062), maior
## que a arena antiga (30 x 30 m) e exploravel: caminhos, clareiras, obstaculos e
## plataformas elevadas com rampas. A camera segue a heroina dentro dos limites do mapa;
## os inimigos contornam os obstaculos ate chegar nela; as paredes do terreno (borda e
## obstaculos, camada de fisica 2) continuam servindo para o E atordoar (D-031). Tudo e
## montado uma vez, a partir de dados (layout JSON + TerrainBuilder, MultiMesh), sem
## custo por frame (D-002). O chao continua legivel (D-019). A clareira central (o
## quadrado antigo de 30 x 30 m) continua plana e livre, para os testes e cenarios
## antigos do Kiting continuarem valendo. Nevoa de guerra (D-075) fica fora daqui.
## Contrato completo: tests/CONTRATO_mapa_kiting.md.
## D-107 (tests/CONTRATO_mapa_semantico.md): o chao andavel passa a ser desenhado pelo Chao3D (um
## material misturado por tipos de terreno), fora do Arena3D; as regras de piso, teto, bloqueio
## visivel e visibilidade medem o terreno visivel = Arena3D + Chao3D. O Arena3D continua sendo
## exatamente o layout (TerrainBuilder). As partidas fixam a semente do mapa ("map_seed").

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const MODE_SCRIPT: String = "res://src/modes/kiting/kiting_mode.gd"
const BUILDER: String = "res://src/core/terrain_builder.gd"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const LAYOUT: String = "res://data/terreno/layouts/kiting_futurista.json"
const LAYOUT_ID: String = "kiting_futurista"
const LAYOUT_STYLE: String = "futurista"
const ARENA_NODE: String = "Arena3D"
## D-107: chao misturado (fora do Arena3D) e semente fixa das partidas do teste.
const GROUND_NODE: String = "Chao3D"
const MAP_SEED: int = 1001
const TAG_RAMP: String = "rampa"
const ROTATIONS: Array[int] = [0, 90, 180, 270]
## Camada de fisica das paredes que param o E (Player.WALL_LAYER, valor 2).
const WALL_LAYER: int = 2
## API do modo exigida pelo contrato.
const MODE_API: PackedStringArray = ["get_map_bounds", "get_ground_height", "is_walkable",
	"get_player", "get_enemies"]

## Tamanho do mapa (D-074): cada lado >= 56 m (a arena antiga tinha 30), <= 128 m (perf).
const MIN_MAP_SIDE: float = 56.0
const MAX_MAP_SIDE: float = 128.0
## Clareira central: o quadrado antigo (|x|, |z| <= 15) continua plano, livre e em y = 0.
const OLD_HALF: float = 15.0
## Amostragem do mapa: um ponto por metro, no meio do metro (longe das emendas da grade).
const GRID_STEP: float = 1.0
const FLOOR_TOL: float = 0.1
## Nada acima disto (m) sobre o chao de um ponto andavel (sem teto, arco ou marquise).
const OVERHEAD: float = 0.2
## Plataforma elevada: chao andavel com altura >= isto.
const PLATFORM_MIN_H: float = 0.5
const MIN_PLATFORM_POINTS: int = 9
## Degrau maior que isto entre amostras de 0,1 m = penhasco (nao da para subir direto).
const CLIFF_JUMP: float = 0.3
const SEG_STEP: float = 0.1
## Por frame de fisica (60 Hz), a heroina nao sobe/desce mais que isto (rampa, nao teleporte).
const MAX_DY_FRAME: float = 0.12
const Y_TOL: float = 0.15
const ARRIVE_TOL: float = 0.5
## Ponto nao andavel dentro do mapa precisa ter algo visivel (obstaculo/penhasco) por perto.
const TALL_MIN_Y: float = 0.45
const NEAR_TALL: float = 0.75
## Decoracao (tags decoracao/luz) inteira fora do mapa jogavel.
const MIN_DECOR_OUTSIDE: int = 4
## Obstaculo de verdade: uma travessia reta entre dois pontos andaveis com >= isto bloqueado.
const MIN_OBSTACLE_CROSS: float = 3.0
const CROSS_DISTANCES: Array[float] = [2.5, 3.5, 4.5, 5.5]
## Construido uma vez (D-002).
const MAX_ARENA_NODES: int = 150
const MAX_MESH_INSTANCES: int = 10
const MAX_DRAWS: int = 48
const MAX_ARENA_TRIS: int = 120000
const MAX_LIGHTS: int = 6
const REBUILD_FRAMES: int = 60
## Camera (D-003 + D-074): segue a heroina; o foco fica no mapa.
const CAM_FOLLOW_TOL: float = 1.5
const CAM_CLAMP_MARGIN: float = 12.0
const CAM_MIN_DIST_FROM_CENTER: float = 16.0
const CAM_SETTLE_SECONDS: float = 1.5
const CAM_PITCH_DEG: float = -55.0
const CAM_YAW_DEG: float = 45.0
## Unidade visivel: do ponto a 1 m do chao, o raio ate a camera passa livre (<= 5% bloqueados).
const VIS_H: float = 1.0
const VIS_RAY: float = 8.0
const OCCLUDED_MAX_FRAC: float = 0.05
const VIS_SAMPLE_EVERY: int = 2
## Parede visivel onde a colisao esta (E): mesma distancia +- isto.
const WALL_VIS_TOL: float = 0.6
const WALL_PROBE: float = 4.0
const WALL_RAY_H: float = 0.5
## Legibilidade (mesma regra de tests/reflexo/test_arenas_reflexo.gd e test_palette.gd).
const MIN_LUMA_GAP: float = 0.2
const MIN_HUE_GAP: float = 0.25
const GRAY_SAT: float = 0.15
const FLOOR_NORMAL_Y: float = 0.7
const BIN: float = 4.0
const POS_TOL: float = 0.05


# === cache da geometria (um modo, extraido uma vez) ===========================================

## {bounds: Rect2, pts: Array[Dictionary{p: Vector3, w: bool, h: float}], tris (Arena3D + Chao3D),
##  arena_tris (so Arena3D), bins, ok}
static var _geo: Dictionary = {}


func before_each() -> void:
	super()
	Log.clear_buffer()


func _mode(cfg: Dictionary) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": MAP_SEED}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in MODE_API:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	return m


func _arena(m: Node) -> Node3D:
	if m == null:
		return null
	var n: Node = m.get_node_or_null(ARENA_NODE)
	if n == null or not (n is Node3D):
		fail_test("contrato: o modo Kiting nao tem o filho Node3D %s (terreno montado do layout)" % ARENA_NODE)
		return null
	return n as Node3D


func _bounds_of(m: Node) -> Rect2:
	var v: Variant = m.call(&"get_map_bounds")
	if not (v is Rect2):
		fail_test("contrato: get_map_bounds() deveria devolver Rect2 (x, z)")
		return Rect2()
	return v


func _walk(m: Node, x: float, z: float) -> bool:
	return bool(m.call(&"is_walkable", x, z))


func _h(m: Node, x: float, z: float) -> float:
	return float(m.call(&"get_ground_height", x, z))


## Extrai uma vez: limites, grade de pontos (andavel, altura) e triangulos do Arena3D.
func _ensure_geo() -> bool:
	if not _geo.is_empty():
		if not bool(_geo.get("ok", false)):
			fail_test("contrato: geometria do mapa indisponivel (ver o primeiro teste que falhou)")
		return bool(_geo.get("ok", false))
	_geo["ok"] = false
	var m: Node = await _mode({})
	var arena: Node3D = _arena(m)
	if arena == null:
		return false
	var b: Rect2 = _bounds_of(m)
	if b.size.x <= 0.0 or b.size.y <= 0.0:
		fail_test("contrato: get_map_bounds() vazio")
		return false
	var pts: Array[Dictionary] = []
	var nx: int = int(floor(b.size.x / GRID_STEP))
	var nz: int = int(floor(b.size.y / GRID_STEP))
	for i: int in nx:
		for j: int in nz:
			var x: float = b.position.x + (float(i) + 0.5) * GRID_STEP
			var z: float = b.position.y + (float(j) + 0.5) * GRID_STEP
			var w: bool = _walk(m, x, z)
			var h: float = _h(m, x, z) if w else 0.0
			pts.append({"p": Vector3(x, h, z), "w": w, "h": h})
	var arena_tris: Array[Dictionary] = _triangles(arena)
	var tris: Array[Dictionary] = arena_tris.duplicate()
	tris.append_array(_triangles(_ground(m)))
	_geo = {"ok": true, "bounds": b, "pts": pts, "tris": tris, "arena_tris": arena_tris, "bins": _bins(tris)}
	return true


## D-107: o chao misturado (Chao3D, fora do Arena3D), ou null se nao houver.
func _ground(m: Node) -> Node3D:
	return m.get_node_or_null(GROUND_NODE) as Node3D if m != null else null


func _walkable_pts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in _geo.get("pts", []):
		if bool(d["w"]):
			out.append(d)
	return out


func _flat(d: Dictionary) -> bool:
	return bool(d["w"]) and absf(float(d["h"])) <= FLOOR_TOL


## Ponto andavel e plano (y = 0) mais perto de `q` (XZ), ou null.
func _nearest_flat(q: Vector3) -> Variant:
	var best: Variant = null
	var bd: float = INF
	for d: Dictionary in _geo.get("pts", []):
		if not _flat(d):
			continue
		var p: Vector3 = d["p"]
		var dd: float = Vector2(p.x - q.x, p.z - q.z).length()
		if dd < bd:
			bd = dd
			best = p
	return best


# === helpers: layout / builder ==================================================================

func _library() -> Resource:
	if not ResourceLoader.exists(LIBRARY):
		fail_test("contrato: falta %s" % LIBRARY)
		return null
	return load(LIBRARY)


func _layout() -> Dictionary:
	var b: GDScript = need_script(BUILDER)
	if b == null or not need_method(b, "load_layout"):
		return {}
	if not FileAccess.file_exists(LAYOUT):
		fail_test("contrato: falta o layout do Kiting %s (D-070/D-074)" % LAYOUT)
		return {}
	var d: Variant = b.call(&"load_layout", LAYOUT)
	if not (d is Dictionary) or (d as Dictionary).is_empty():
		fail_test("contrato: layout %s nao carregou" % LAYOUT)
		return {}
	return d


## Retangulo XZ coberto por uma celula do layout.
func _cell_rect(c: Dictionary, lib: Resource) -> Rect2:
	var m: Resource = lib.call(&"get_module", str(c.get("m", ""))) as Resource
	var fp: Vector2i = m.get("footprint") if m != null else Vector2i.ONE
	var cs: float = float(lib.get("cell_size"))
	return Rect2(float(c.get("x", 0)) * cs, float(c.get("z", 0)) * cs, float(fp.x) * cs, float(fp.y) * cs)


# === helpers: geometria (mesmo formato de tests/reflexo/test_arenas_reflexo.gd) ==================

var _arrays_cache: Dictionary = {}


func _surface(mesh: Mesh, si: int) -> Array:
	var key: String = "%d:%d" % [mesh.get_instance_id(), si]
	if not _arrays_cache.has(key):
		_arrays_cache[key] = mesh.surface_get_arrays(si)
	return _arrays_cache[key]


func _append_mesh(out: Array[Dictionary], mesh: Mesh, xf: Transform3D, override: Material, mi: MeshInstance3D) -> void:
	for si: int in mesh.get_surface_count():
		var arrays: Array = _surface(mesh, si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var mat: Material = override
		if mat == null:
			mat = mi.get_active_material(si) if mi != null else mesh.surface_get_material(si)
		var count: int = idx.size() if idx.size() > 0 else verts.size()
		for t: int in range(0, count - 2, 3):
			var i0: int = idx[t] if idx.size() > 0 else t
			var i1: int = idx[t + 1] if idx.size() > 0 else t + 1
			var i2: int = idx[t + 2] if idx.size() > 0 else t + 2
			var tri: Dictionary = {"a": xf * verts[i0], "b": xf * verts[i1], "c": xf * verts[i2], "mat": mat}
			if uvs.size() > i2:
				tri["uv"] = (uvs[i0] + uvs[i1] + uvs[i2]) / 3.0
			if cols.size() > i2:
				tri["vc"] = (cols[i0] + cols[i1] + cols[i2]) / 3.0
			out.append(tri)


func _triangles(root: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if root == null:
		return out
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null and mi.is_visible_in_tree():
			_append_mesh(out, mi.mesh, mi.global_transform, mi.material_override, mi)
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
			continue
		var mm: MultiMesh = mmi.multimesh
		var bf: PackedFloat32Array = mm.buffer
		var count: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i: int in count:
			var k: int = i * 12
			var ixf: Transform3D = Transform3D(Basis(Vector3(bf[k], bf[k + 4], bf[k + 8]), Vector3(bf[k + 1], bf[k + 5], bf[k + 9]), Vector3(bf[k + 2], bf[k + 6], bf[k + 10])), Vector3(bf[k + 3], bf[k + 7], bf[k + 11]))
			_append_mesh(out, mm.mesh, mmi.global_transform * ixf, mmi.material_override, null)
	return out


func _draws(root: Node3D) -> int:
	var d: int = 0
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null and mi.is_visible_in_tree():
			d += mi.mesh.get_surface_count()
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh != null and mmi.multimesh.mesh != null and mmi.is_visible_in_tree():
			d += mmi.multimesh.mesh.get_surface_count()
	return d


func _bin_key(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / BIN), floori(z / BIN))


func _bins(tris: Array[Dictionary]) -> Dictionary:
	var bins: Dictionary = {}
	for i: int in tris.size():
		var a: Vector3 = tris[i]["a"]
		var b: Vector3 = tris[i]["b"]
		var c: Vector3 = tris[i]["c"]
		var lo: Vector2i = _bin_key(minf(minf(a.x, b.x), c.x), minf(minf(a.z, b.z), c.z))
		var hi: Vector2i = _bin_key(maxf(maxf(a.x, b.x), c.x), maxf(maxf(a.z, b.z), c.z))
		for bx: int in range(lo.x, hi.x + 1):
			for bz: int in range(lo.y, hi.y + 1):
				var k: Vector2i = Vector2i(bx, bz)
				if not bins.has(k):
					bins[k] = []
				(bins[k] as Array).append(i)
	return bins


## Indices dos triangulos cujas celulas tocam o retangulo XZ [lo, hi].
func _near(lo: Vector2, hi: Vector2) -> Array:
	var seen: Dictionary = {}
	var a: Vector2i = _bin_key(lo.x, lo.y)
	var b: Vector2i = _bin_key(hi.x, hi.y)
	var bins: Dictionary = _geo["bins"]
	for bx: int in range(a.x, b.x + 1):
		for bz: int in range(a.y, b.y + 1):
			for i: int in bins.get(Vector2i(bx, bz), []):
				seen[i] = true
	return seen.keys()


func _heights_at(p: Vector3) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var tris: Array[Dictionary] = _geo["tris"]
	for i: int in _geo["bins"].get(_bin_key(p.x, p.z), []):
		var t: Dictionary = tris[i]
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(p.x, 1000.0, p.z), Vector3.DOWN, t["a"], t["b"], t["c"])
		if hit != null:
			out.append((hit as Vector3).y)
	return out


func _max_y(t: Dictionary) -> float:
	return maxf(maxf((t["a"] as Vector3).y, (t["b"] as Vector3).y), (t["c"] as Vector3).y)


## Distancia XZ da caixa do triangulo ate p.
func _xz_box_dist(t: Dictionary, p: Vector3) -> float:
	var a: Vector3 = t["a"]
	var b: Vector3 = t["b"]
	var c: Vector3 = t["c"]
	var dx: float = maxf(maxf(minf(minf(a.x, b.x), c.x) - p.x, 0.0), p.x - maxf(maxf(a.x, b.x), c.x))
	var dz: float = maxf(maxf(minf(minf(a.z, b.z), c.z) - p.z, 0.0), p.z - maxf(maxf(a.z, b.z), c.z))
	return Vector2(dx, dz).length()


## Primeira distancia (ao longo de dir, horizontal) em que o segmento na altura y bate num
## triangulo visivel que sobe acima de y; INF se nao bate.
func _visual_hit(from: Vector3, dir: Vector3, length: float) -> float:
	var to: Vector3 = from + dir * length
	var tris: Array[Dictionary] = _geo["tris"]
	var best: float = INF
	for i: Variant in _near(Vector2(minf(from.x, to.x), minf(from.z, to.z)), Vector2(maxf(from.x, to.x), maxf(from.z, to.z))):
		var t: Dictionary = tris[int(i)]
		if _max_y(t) < from.y:
			continue
		var hit: Variant = Geometry3D.segment_intersects_triangle(from, to, t["a"], t["b"], t["c"])
		if hit != null:
			best = minf(best, from.distance_to(hit as Vector3))
	return best


func _camera_dir() -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH_DEG), deg_to_rad(CAM_YAW_DEG), 0.0)).z.normalized()


func _hue_gap(a: Color, b: Color) -> float:
	var g: float = absf(a.h - b.h)
	return minf(g, 1.0 - g)


func _contrast_problem(c: Color, what: String, emissive: bool) -> String:
	var red: Color = Palette.TIME_INIMIGO
	if not emissive and red.get_luminance() - c.get_luminance() >= MIN_LUMA_GAP:
		return ""
	if c.s < GRAY_SAT:
		if emissive:
			return ""
		return "%s %s: claro demais (luminancia %.2f) para unidades e avisos" % [what, c.to_html(false), c.get_luminance()]
	if _hue_gap(c, red) < MIN_HUE_GAP:
		return "%s %s: matiz perto demais do vermelho inimigo" % [what, c.to_html(false)]
	return ""


var _image_cache: Dictionary = {}


func _effective_color(t: Dictionary) -> Color:
	var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
	var c: Color = mat.albedo_color
	if mat.vertex_color_use_as_albedo and t.has("vc"):
		c *= t["vc"] as Color
	var tex: Texture2D = mat.albedo_texture
	if tex != null and t.has("uv"):
		var key: int = tex.get_instance_id()
		if not _image_cache.has(key):
			var img: Image = tex.get_image()
			if img != null and img.is_compressed():
				img.decompress()
			_image_cache[key] = img
		var img: Image = _image_cache[key]
		if img != null and not img.is_empty():
			var uv: Vector2 = t["uv"]
			var px: Vector2i = Vector2i(
				clampi(int(fposmod(uv.x, 1.0) * img.get_width()), 0, img.get_width() - 1),
				clampi(int(fposmod(uv.y, 1.0) * img.get_height()), 0, img.get_height() - 1))
			c *= img.get_pixelv(px)
	return c


func _sum(tris: Array[Dictionary]) -> Vector3:
	var s: Vector3 = Vector3.ZERO
	for t: Dictionary in tris:
		s += (t["a"] as Vector3) + (t["b"] as Vector3) + (t["c"] as Vector3)
	return s


# === helpers: travessias de obstaculo e plataforma ===============================================

## Travessias retas A -> B (ambos andaveis em y = 0) passando por um obstaculo do mapa,
## da mais bloqueada para a menos: [{a, b, dir, blocked, wall}] (wall = 1o ponto bloqueado).
func _obstacle_crossings(m: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var b: Rect2 = _geo["bounds"]
	var inner: Rect2 = b.grow(-3.0)
	var dirs: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1).normalized(), Vector3(1, 0, -1).normalized()]
	var tried: Dictionary = {}
	for d: Dictionary in _geo["pts"]:
		if bool(d["w"]):
			continue
		var o: Vector3 = d["p"]
		if not inner.has_point(Vector2(o.x, o.z)):
			continue
		var key: Vector2i = Vector2i(floori(o.x / 2.0), floori(o.z / 2.0))
		if tried.has(key):
			continue
		tried[key] = true
		for dir: Vector3 in dirs:
			for dist: float in CROSS_DISTANCES:
				var a: Vector3 = Vector3(o.x, 0.0, o.z) - dir * dist
				var bb: Vector3 = Vector3(o.x, 0.0, o.z) + dir * dist
				if not (_walk(m, a.x, a.z) and _walk(m, bb.x, bb.z)):
					continue
				if absf(_h(m, a.x, a.z)) > FLOOR_TOL or absf(_h(m, bb.x, bb.z)) > FLOOR_TOL:
					continue
				var blocked: float = 0.0
				var wall: Variant = null
				var n: int = int(ceil(a.distance_to(bb) / SEG_STEP))
				for s: int in n + 1:
					var q: Vector3 = a.lerp(bb, float(s) / float(n))
					if not _walk(m, q.x, q.z):
						blocked += SEG_STEP
						if wall == null:
							wall = q
				if blocked > 0.0:
					out.append({"a": a, "b": bb, "dir": dir, "blocked": blocked, "wall": wall, "o": o})
				break
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["blocked"]) > float(y["blocked"]))
	return out


## Par (chao G em y = 0, plataforma P) separado por um penhasco: {g, p} ou {}.
func _cliff_pair(m: Node) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = INF
	var plats: Array[Vector3] = []
	var grounds: Array[Vector3] = []
	for d: Dictionary in _geo["pts"]:
		if not bool(d["w"]):
			continue
		if float(d["h"]) >= PLATFORM_MIN_H:
			plats.append(d["p"])
		elif absf(float(d["h"])) <= FLOOR_TOL:
			grounds.append(d["p"])
	for p: Vector3 in plats:
		for g: Vector3 in grounds:
			var dd: float = Vector2(p.x - g.x, p.z - g.z).length()
			if dd > 3.0 or dd >= bd:
				continue
			# Penhasco no caminho reto: degrau grande ou trecho nao andavel.
			var cliff: bool = false
			var n: int = int(ceil(dd / SEG_STEP))
			var prev: float = _h(m, g.x, g.z)
			for s: int in range(1, n + 1):
				var q: Vector3 = g.lerp(p, float(s) / float(n))
				if not _walk(m, q.x, q.z):
					cliff = true
					break
				var hq: float = _h(m, q.x, q.z)
				if absf(hq - prev) > CLIFF_JUMP:
					cliff = true
					break
				prev = hq
			if cliff:
				bd = dd
				best = {"g": Vector3(g.x, 0.0, g.z), "p": p}
	return best


## Segue a heroina ate `target` checando, a cada frame, que ela esta num ponto andavel, na
## altura do chao, sem saltos de altura. Devolve "" ou a descricao do problema.
func _follow_trip(m: Node, player: Node3D, target: Vector3, seconds: float) -> String:
	player.call(&"command_move", target)
	var frames: int = int(seconds * float(Engine.physics_ticks_per_second))
	var prev_y: float = player.global_position.y
	for f: int in frames:
		await wait_physics_frames(1)
		var p: Vector3 = player.global_position
		if not _walk(m, p.x, p.z):
			return "heroina entrou num ponto nao andavel %s (obstaculo/penhasco atravessado)" % p
		if absf(p.y - prev_y) > MAX_DY_FRAME:
			return "heroina pulou de altura %.2f -> %.2f em %s (subiu/desceu penhasco)" % [prev_y, p.y, p]
		if absf(p.y - _h(m, p.x, p.z)) > Y_TOL:
			return "heroina fora do chao em %s (chao em %.2f)" % [p, _h(m, p.x, p.z)]
		prev_y = p.y
		if Vector2(p.x - target.x, p.z - target.z).length() <= ARRIVE_TOL:
			return ""
	return "heroina nao chegou a %s em %.1f s (parou em %s)" % [target, seconds, player.global_position]


# === dados: layout e biblioteca ================================================================

func test_layout_do_kiting_existe_e_e_valido() -> void:
	var layout: Dictionary = _layout()
	var lib: Resource = _library()
	if layout.is_empty() or lib == null:
		return
	assert_eq(str(layout.get("id", "")), LAYOUT_ID, "campo id do layout")
	assert_eq(str(layout.get("style", "")), LAYOUT_STYLE, "estilo futurista (D-070)")
	var cells: Array = layout.get("cells", [])
	assert_gt(cells.size(), 0, "layout sem celulas")
	var raised: int = 0
	var ramps: int = 0
	for v: Variant in cells:
		var c: Dictionary = v
		var m: Resource = lib.call(&"get_module", str(c.get("m", ""))) as Resource
		assert_not_null(m, "modulo desconhecido %s" % c.get("m"))
		assert_has(ROTATIONS, int(c.get("rot", -1)), "rotacao %s" % c.get("rot"))
		var y: float = float(c.get("y", 0.0))
		assert_gte(y, 0.0, "y da celula >= 0")
		if y >= PLATFORM_MIN_H and m != null and bool(m.get("walkable")):
			raised += 1
		if m != null and (m.get("tags") as PackedStringArray).has(TAG_RAMP):
			ramps += 1
	assert_gt(raised, 0, "contrato: nenhuma celula andavel elevada (campo y >= %.1f) - plataformas (D-074)" % PLATFORM_MIN_H)
	assert_gt(ramps, 0, "contrato: nenhuma celula de rampa (modulo com a tag '%s') no layout (D-074)" % TAG_RAMP)


func test_biblioteca_tem_modulo_de_rampa_andavel() -> void:
	var lib: Resource = _library()
	if lib == null or not need_method(lib, "ids_with_tag"):
		return
	var ids: PackedStringArray = PackedStringArray(lib.call(&"ids_with_tag", TAG_RAMP))
	assert_gt(ids.size(), 0, "contrato: nenhum modulo com a tag '%s' em %s" % [TAG_RAMP, LIBRARY])
	for id: String in ids:
		var m: Resource = lib.call(&"get_module", id) as Resource
		assert_true(m != null and bool(m.get("walkable")), "rampa %s deveria ser walkable" % id)


func test_builder_respeita_a_altura_da_celula() -> void:
	# Campo opcional "y" da celula: o topo do piso fica em y (plataformas, D-074).
	var lib: Resource = _library()
	var b: GDScript = need_script(BUILDER)
	if lib == null or b == null:
		return
	var floors: PackedStringArray = PackedStringArray(lib.call(&"ids_with_tag", "piso"))
	if floors.is_empty():
		fail_test("sem modulo de piso")
		return
	var parent: Node3D = Node3D.new()
	add_child_autofree(parent)
	var root: Node3D = b.call(&"build", parent, {"id": "t", "style": "t",
		"cells": [{"m": floors[0], "x": 0, "z": 0, "rot": 0, "y": 1.5}]}, lib) as Node3D
	var top: float = -INF
	for t: Dictionary in _triangles(root):
		top = maxf(top, _max_y(t))
	assert_almost_eq(top, 1.5, OVERHEAD, "celula com y = 1,5: topo do piso em 1,5")


func test_decoracao_fica_fora_do_mapa_jogavel() -> void:
	var layout: Dictionary = _layout()
	var lib: Resource = _library()
	if layout.is_empty() or lib == null or not await _ensure_geo():
		return
	var b: Rect2 = _geo["bounds"]
	var outside: int = 0
	for v: Variant in layout.get("cells", []):
		var c: Dictionary = v
		var m: Resource = lib.call(&"get_module", str(c.get("m", ""))) as Resource
		if m == null:
			continue
		var tags: PackedStringArray = m.get("tags")
		var decor: bool = (tags.has("decoracao") or tags.has("luz")) and not tags.has("piso") and not tags.has(TAG_RAMP)
		if decor and not _cell_rect(c, lib).intersects(b):
			outside += 1
	assert_gte(outside, MIN_DECOR_OUTSIDE,
		"contrato: >= %d celulas de decoracao/luz inteiras fora do mapa jogavel %s (D-070)" % [MIN_DECOR_OUTSIDE, b])


# === tamanho do mapa e chao ======================================================================

func test_mapa_e_maior_que_a_arena_antiga() -> void:
	var m: Node = await _mode({})
	if m == null:
		return
	var b: Rect2 = _bounds_of(m)
	assert_gte(b.size.x, MIN_MAP_SIDE, "largura do mapa (D-074: maior que 30 m)")
	assert_gte(b.size.y, MIN_MAP_SIDE, "profundidade do mapa (D-074: maior que 30 m)")
	assert_lte(b.size.x, MAX_MAP_SIDE, "largura do mapa (perf, D-002)")
	assert_lte(b.size.y, MAX_MAP_SIDE, "profundidade do mapa (perf, D-002)")
	assert_true(b.encloses(Rect2(-OLD_HALF, -OLD_HALF, OLD_HALF * 2.0, OLD_HALF * 2.0)),
		"o mapa %s deveria conter a clareira central antiga (30 x 30 m)" % b)


func test_clareira_central_plana_e_livre() -> void:
	# Compatibilidade: os testes/cenarios antigos do Kiting usam |x|, |z| <= 15.
	if not await _ensure_geo():
		return
	var bad: int = 0
	var example: String = ""
	for d: Dictionary in _geo["pts"]:
		var p: Vector3 = d["p"]
		if absf(p.x) > OLD_HALF or absf(p.z) > OLD_HALF:
			continue
		if not _flat(d):
			bad += 1
			if example == "":
				example = str(p)
	assert_eq(bad, 0, "%d pontos da clareira central nao andaveis ou fora de y = 0 (ex.: %s)" % [bad, example])


func test_piso_visual_cobre_todo_ponto_andavel_na_altura_certa() -> void:
	if not await _ensure_geo():
		return
	var walk: Array[Dictionary] = _walkable_pts()
	assert_gt(walk.size(), 0, "nenhum ponto andavel no mapa")
	var missing: int = 0
	var example: String = ""
	for d: Dictionary in walk:
		var ok: bool = false
		for y: float in _heights_at(d["p"]):
			if absf(y - float(d["h"])) <= FLOOR_TOL:
				ok = true
				break
		if not ok:
			missing += 1
			if example == "":
				example = "%s (chao logico %.2f)" % [d["p"], d["h"]]
	assert_eq(missing, 0, "%d pontos andaveis sem piso visivel na altura do chao (ex.: %s)" % [missing, example])


func test_nada_por_cima_de_ponto_andavel() -> void:
	if not await _ensure_geo():
		return
	var bad: int = 0
	var example: String = ""
	for d: Dictionary in _walkable_pts():
		for y: float in _heights_at(d["p"]):
			if y > float(d["h"]) + OVERHEAD:
				bad += 1
				if example == "":
					example = str(d["p"])
				break
	assert_eq(bad, 0, "%d pontos andaveis cobertos por geometria (teto/arco/decoracao; ex.: %s)" % [bad, example])


func test_bloqueio_visivel_onde_nao_se_anda() -> void:
	# Nada invisivel bloqueia: todo ponto nao andavel do mapa tem obstaculo/penhasco por perto.
	if not await _ensure_geo():
		return
	var tris: Array[Dictionary] = _geo["tris"]
	var bad: int = 0
	var example: String = ""
	var blocked: int = 0
	for d: Dictionary in _geo["pts"]:
		if bool(d["w"]):
			continue
		blocked += 1
		var p: Vector3 = d["p"]
		var seen: bool = false
		for i: Variant in _near(Vector2(p.x - NEAR_TALL, p.z - NEAR_TALL), Vector2(p.x + NEAR_TALL, p.z + NEAR_TALL)):
			var t: Dictionary = tris[int(i)]
			if _max_y(t) >= TALL_MIN_Y and _xz_box_dist(t, p) <= NEAR_TALL:
				seen = true
				break
		if not seen:
			bad += 1
			if example == "":
				example = str(p)
	assert_gt(blocked, 0, "contrato: o mapa nao tem nenhum obstaculo (D-074)")
	assert_eq(bad, 0, "%d pontos nao andaveis sem nada visivel que bloqueie (ex.: %s)" % [bad, example])


# === plataformas, rampas e obstaculos ============================================================

func test_tem_plataforma_elevada() -> void:
	if not await _ensure_geo():
		return
	var n: int = 0
	for d: Dictionary in _walkable_pts():
		if float(d["h"]) >= PLATFORM_MIN_H:
			n += 1
	assert_gte(n, MIN_PLATFORM_POINTS, "contrato: plataforma elevada andavel (>= %d m2 com y >= %.1f, D-074)" % [MIN_PLATFORM_POINTS, PLATFORM_MIN_H])


func test_heroina_sobe_a_plataforma_pela_rampa_e_nao_pelo_penhasco() -> void:
	if not await _ensure_geo():
		return
	var probe: Node = await _mode({})
	if probe == null:
		return
	var pair: Dictionary = _cliff_pair(probe)
	if pair.is_empty():
		fail_test("contrato: nenhuma plataforma elevada com penhasco ao lado de chao em y = 0 (D-074)")
		return
	var g: Vector3 = pair["g"]
	var p: Vector3 = pair["p"]
	var m: Node = await _mode({"player_pos": [g.x, 0, g.z]})
	if m == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	if player == null or not need_method(player, "command_move") or not need_method(player, "current_move_speed"):
		return
	player.call(&"grant_invulnerability", 999.0)
	var b: Rect2 = _geo["bounds"]
	var seconds: float = (b.size.x + b.size.y) / maxf(float(player.call(&"current_move_speed")), 0.1) + 3.0
	var problem: String = await _follow_trip(m, player, p, seconds)
	assert_eq(problem, "", "chao %s -> plataforma %s: %s" % [g, p, problem])
	assert_almost_eq(player.global_position.y, float(p.y), Y_TOL, "em cima da plataforma, na altura dela")


func test_heroina_contorna_obstaculo() -> void:
	if not await _ensure_geo():
		return
	var probe: Node = await _mode({})
	if probe == null:
		return
	var cross: Array[Dictionary] = _obstacle_crossings(probe)
	if cross.is_empty():
		fail_test("contrato: nenhum obstaculo atravessavel em linha reta entre dois pontos andaveis (D-074)")
		return
	assert_gte(float(cross[0]["blocked"]), MIN_OBSTACLE_CROSS,
		"contrato: o maior obstaculo bloqueia so %.1f m de uma travessia reta (>= %.1f)" % [cross[0]["blocked"], MIN_OBSTACLE_CROSS])
	var c: Dictionary = cross[0]
	var a: Vector3 = c["a"]
	var m: Node = await _mode({"player_pos": [a.x, 0, a.z]})
	if m == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	player.call(&"grant_invulnerability", 999.0)
	var seconds: float = (3.0 * a.distance_to(c["b"]) + 12.0) / maxf(float(player.call(&"current_move_speed")), 0.1) + 3.0
	var problem: String = await _follow_trip(m, player, c["b"], seconds)
	assert_eq(problem, "", "%s -> %s pelo obstaculo em %s: %s" % [a, c["b"], c["o"], problem])


func test_inimigo_contorna_obstaculo_e_alcanca_a_heroina() -> void:
	# Sem ficar preso: o inimigo nasce do outro lado de um obstaculo e chega na heroina parada.
	if not await _ensure_geo():
		return
	var probe: Node = await _mode({})
	if probe == null:
		return
	var cross: Array[Dictionary] = _obstacle_crossings(probe)
	if cross.is_empty():
		fail_test("contrato: nenhum obstaculo entre dois pontos andaveis (D-074)")
		return
	for k: int in mini(2, cross.size()):
		var c: Dictionary = cross[k]
		var a: Vector3 = c["a"]
		var bpos: Vector3 = c["b"]
		var m: Node = await _mode({"player_pos": [bpos.x, 0, bpos.z], "enemies": [[a.x, 0, a.z]],
			"enemies_passive": false})
		if m == null:
			return
		var player: Node3D = m.call(&"get_player") as Node3D
		var enemies: Array = m.call(&"get_enemies")
		if enemies.is_empty():
			fail_test("o inimigo do cenario nao nasceu")
			return
		var e: Node3D = enemies[0] as Node3D
		var speed: float = maxf(num(e, "move_speed"), 0.1)
		var hits: Array[int] = [0]
		player.connect(&"hit_taken", func(_amt: float, _kind: String) -> void: hits[0] += 1)
		var seconds: float = (3.0 * a.distance_to(bpos) + 12.0) / speed + 3.0
		var frames: int = int(seconds * float(Engine.physics_ticks_per_second))
		var reached: bool = false
		var problem: String = ""
		for f: int in frames:
			await wait_physics_frames(1)
			if hits[0] > 0:
				reached = true
				break
			if not is_instance_valid(e):
				break
			var ep: Vector3 = e.global_position
			if not _walk(m, ep.x, ep.z) and problem == "":
				problem = "inimigo dentro de obstaculo em %s" % ep
			if Vector2(ep.x - bpos.x, ep.z - bpos.z).length() <= KitingEnemy.ATTACK_RANGE + 0.3:
				reached = true
				break
		assert_eq(problem, "", "travessia %d: %s" % [k, problem])
		assert_true(reached, "travessia %d: inimigo em %s nao alcancou a heroina em %s em %.1f s (preso no obstaculo %s?)"
			% [k, a, bpos, seconds, c["o"]])


# === paredes do terreno e o E (D-031) ============================================================

func test_obstaculos_tem_colisao_de_parede() -> void:
	# Todo modulo nao andavel dentro do mapa e um obstaculo de verdade (camada 2): o E
	# atordoa nele e nada puramente decorativo bloqueia o caminho.
	var layout: Dictionary = _layout()
	var lib: Resource = _library()
	if layout.is_empty() or lib == null:
		return
	var m: Node = await _mode({})
	if m == null:
		return
	var b: Rect2 = _bounds_of(m)
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	var q: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	q.collision_mask = WALL_LAYER
	var checked: int = 0
	for v: Variant in layout.get("cells", []):
		var c: Dictionary = v
		var mod: Resource = lib.call(&"get_module", str(c.get("m", ""))) as Resource
		if mod == null or bool(mod.get("walkable")):
			continue
		var r: Rect2 = _cell_rect(c, lib)
		var center: Vector2 = r.get_center()
		if not b.has_point(center):
			continue
		checked += 1
		q.position = Vector3(center.x, float(c.get("y", 0.0)) + WALL_RAY_H, center.y)
		assert_gt(space.intersect_point(q).size(), 0,
			"obstaculo %s em %s sem colisao na camada %d" % [c.get("m"), center, WALL_LAYER])
	assert_gt(checked, 0, "contrato: nenhum obstaculo (modulo nao walkable) dentro do mapa (D-074)")


func test_paredes_nao_invadem_o_chao_andavel() -> void:
	if not await _ensure_geo():
		return
	var m: Node = await _mode({})
	if m == null:
		return
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	var q: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	q.collision_mask = WALL_LAYER
	var bad: int = 0
	var example: String = ""
	for d: Dictionary in _walkable_pts():
		var p: Vector3 = d["p"]
		q.position = Vector3(p.x, float(d["h"]) + WALL_RAY_H, p.z)
		if space.intersect_point(q).size() > 0:
			bad += 1
			if example == "":
				example = str(p)
	assert_eq(bad, 0, "%d pontos andaveis dentro de colisao de parede (ex.: %s)" % [bad, example])


## Ponto andavel plano perto da borda `n` do mapa, com espaco para a heroina atras: {w, n} ou {}.
func _border_spot(m: Node, n: Vector3) -> Dictionary:
	var b: Rect2 = _geo["bounds"]
	var c: Vector2 = b.get_center()
	var half: Vector2 = b.size * 0.5
	var tangent: Vector3 = Vector3(-n.z, 0.0, n.x)
	var reach: float = absf(n.x) * half.x + absf(n.z) * half.y
	var span: float = absf(tangent.x) * half.x + absf(tangent.z) * half.y
	var off: float = 0.0
	while off < span - 4.0:
		for sgn: float in [1.0, -1.0]:
			var edge: Vector3 = Vector3(c.x, 0.0, c.y) + n * reach + tangent * off * sgn
			var inward: float = 0.5
			while inward <= 3.0:
				var w: Vector3 = edge - n * inward
				if _walk(m, w.x, w.z) and absf(_h(m, w.x, w.z)) <= FLOOR_TOL:
					var pp: Vector3 = w - n * 2.5
					var mid: Vector3 = w - n * 1.25
					if _walk(m, pp.x, pp.z) and _walk(m, mid.x, mid.z) and absf(_h(m, pp.x, pp.z)) <= FLOOR_TOL:
						return {"w": w, "n": n}
					break
				inward += 0.5
		off += 2.0
	return {}


func test_borda_do_mapa_tem_parede_visivel_onde_esta_a_colisao() -> void:
	if not await _ensure_geo():
		return
	var m: Node = await _mode({})
	if m == null:
		return
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	for n: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var spot: Dictionary = _border_spot(m, n)
		if spot.is_empty():
			fail_test("contrato: borda %s sem chao andavel encostado na parede" % n)
			continue
		var from: Vector3 = (spot["w"] as Vector3) + Vector3.UP * WALL_RAY_H
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + n * WALL_PROBE, WALL_LAYER)
		var hit: Dictionary = space.intersect_ray(rq)
		assert_false(hit.is_empty(), "borda %s: sem colisao de parede (camada %d) ate %.1f m de %s" % [n, WALL_LAYER, WALL_PROBE, spot["w"]])
		if hit.is_empty():
			continue
		var dc: float = from.distance_to(hit["position"])
		var dv: float = _visual_hit(from, n, WALL_PROBE)
		assert_lt(absf(dv - dc), WALL_VIS_TOL,
			"borda %s em %s: parede visivel a %.2f m, colisao a %.2f m (tem que coincidir)" % [n, spot["w"], dv, dc])


## D-105: o E do Kiting virou escudo; sairam test_e_atordoa_contra_a_parede_da_borda e
## test_e_atordoa_contra_obstaculo_do_mapa (as paredes continuam colidindo, testes acima).


# === camera ======================================================================================

func _camera(m: Node) -> Camera3D:
	var cams: Array[Node] = m.find_children("*", "Camera3D", true, false)
	if cams.is_empty():
		fail_test("modo sem Camera3D")
		return null
	for c: Node in cams:
		if (c as Camera3D).current:
			return c as Camera3D
	return cams[0] as Camera3D


func _focus(cam: Camera3D, y: float) -> Vector3:
	var fwd: Vector3 = -cam.global_transform.basis.z
	var hit: Variant = Plane(Vector3.UP, y).intersects_ray(cam.global_position, fwd)
	return hit if hit != null else Vector3(INF, INF, INF)


func test_camera_segue_a_heroina_pelo_mapa() -> void:
	if not await _ensure_geo():
		return
	var b: Rect2 = _geo["bounds"]
	var c: Vector2 = b.get_center()
	var lim: Vector2 = b.size * 0.5 - Vector2(CAM_CLAMP_MARGIN, CAM_CLAMP_MARGIN)
	var targets: Array[Vector3] = []
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var q: Variant = _nearest_flat(Vector3(c.x + s.x * lim.x, 0.0, c.y + s.y * lim.y))
		if q == null:
			continue
		var qq: Vector3 = q
		if Vector2(qq.x - c.x, qq.z - c.y).length() >= CAM_MIN_DIST_FROM_CENTER \
				and absf(qq.x - c.x) <= lim.x + 1.0 and absf(qq.z - c.y) <= lim.y + 1.0:
			targets.append(qq)
	assert_gt(targets.size(), 0, "contrato: sem chao plano longe do centro para a camera seguir (mapa maior, D-074)")
	var m: Node = await _mode({})
	if m == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	var cam: Camera3D = _camera(m)
	if cam == null:
		return
	player.call(&"grant_invulnerability", 999.0)
	for t: Vector3 in targets:
		player.call(&"reset_to", t)
		await wait_seconds(CAM_SETTLE_SECONDS)
		var pp: Vector3 = player.global_position
		var f: Vector3 = _focus(cam, pp.y)
		assert_lt(Vector2(f.x - pp.x, f.z - pp.z).length(), CAM_FOLLOW_TOL,
			"camera deveria seguir a heroina em %s (foco em %s, D-074)" % [pp, f])


func test_camera_nao_sai_do_mapa() -> void:
	if not await _ensure_geo():
		return
	var b: Rect2 = _geo["bounds"]
	var m: Node = await _mode({})
	if m == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	var cam: Camera3D = _camera(m)
	if cam == null:
		return
	player.call(&"grant_invulnerability", 999.0)
	for corner: Vector2 in [b.position, b.end, Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.position.y)]:
		var q: Variant = _nearest_flat(Vector3(corner.x, 0.0, corner.y))
		if q == null:
			continue
		player.call(&"reset_to", q)
		await wait_seconds(CAM_SETTLE_SECONDS)
		var f: Vector3 = _focus(cam, player.global_position.y)
		assert_true(b.has_point(Vector2(f.x, f.z)), "heroina no canto %s: foco da camera %s fora do mapa %s" % [q, f, b])


func test_unidades_visiveis_da_camera_no_mapa() -> void:
	# D-070: nada decorativo tapa a linha de visao; obstaculos altos so escondem uma faixa fina.
	if not await _ensure_geo():
		return
	var dir: Vector3 = _camera_dir()
	var tris: Array[Dictionary] = _geo["tris"]
	var total: int = 0
	var blocked: int = 0
	var example: String = ""
	var k: int = 0
	for d: Dictionary in _walkable_pts():
		k += 1
		if k % VIS_SAMPLE_EVERY != 0:
			continue
		total += 1
		var from: Vector3 = (d["p"] as Vector3) + Vector3.UP * VIS_H
		var to: Vector3 = from + dir * VIS_RAY
		for i: Variant in _near(Vector2(minf(from.x, to.x), minf(from.z, to.z)), Vector2(maxf(from.x, to.x), maxf(from.z, to.z))):
			var t: Dictionary = tris[int(i)]
			if _max_y(t) <= from.y:
				continue
			if Geometry3D.segment_intersects_triangle(from, to, t["a"], t["b"], t["c"]) != null:
				blocked += 1
				if example == "":
					example = str(d["p"])
				break
	assert_gt(total, 0)
	assert_lte(float(blocked) / float(maxi(total, 1)), OCCLUDED_MAX_FRAC,
		"%d de %d pontos andaveis escondidos da camera a %.1f m do chao (ex.: %s)" % [blocked, total, VIS_H, example])


# === legibilidade (D-019) ========================================================================

func test_chao_legivel_contra_unidades_e_avisos() -> void:
	if not await _ensure_geo():
		return
	var b: Rect2 = _geo["bounds"]
	var seen: Dictionary = {}
	var problems: PackedStringArray = PackedStringArray()
	for t: Dictionary in _geo["tris"]:
		var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
		if mat == null:
			continue
		var a: Vector3 = t["a"]
		var bb: Vector3 = t["b"]
		var c: Vector3 = t["c"]
		var center: Vector3 = (a + bb + c) / 3.0
		if not b.has_point(Vector2(center.x, center.z)):
			continue
		var nrm: Vector3 = (bb - a).cross(c - a)
		if nrm.length() < 0.000001 or absf(nrm.normalized().y) < FLOOR_NORMAL_Y:
			continue
		var col: Color = _effective_color(t)
		var key: String = col.to_html(false) + ("e" + mat.emission.to_html(false) if mat.emission_enabled else "")
		if seen.has(key):
			continue
		seen[key] = true
		var p: String = _contrast_problem(col, "chao", false)
		if p != "":
			problems.append(p)
		if mat.emission_enabled and mat.emission_energy_multiplier > 0.0:
			var pe: String = _contrast_problem(mat.emission, "neon do chao", true)
			if pe != "":
				problems.append(pe)
	# D-107: o chao misturado (Chao3D) pinta os tipos de terreno com as cores de type_colors.
	var m: Node = await _mode({})
	var ground: Node3D = _ground(m)
	if ground != null:
		for n: Node in ground.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si: int in mi.mesh.get_surface_count():
				var sm: ShaderMaterial = mi.get_active_material(si) as ShaderMaterial
				if sm == null:
					continue
				var cols: Variant = sm.get_shader_parameter(&"type_colors")
				if not (cols is Array or cols is PackedColorArray or cols is PackedVector3Array or cols is PackedVector4Array):
					continue
				for v: Variant in cols:
					var c: Color = v if v is Color else (Color((v as Vector3).x, (v as Vector3).y, (v as Vector3).z) if v is Vector3 						else Color((v as Vector4).x, (v as Vector4).y, (v as Vector4).z))
					var key: String = "tipo " + c.to_html(false)
					if seen.has(key):
						continue
					seen[key] = true
					var pt: String = _contrast_problem(c, "tipo de terreno do chao", false)
					if pt != "":
						problems.append(pt)
	assert_gt(seen.size(), 0, "nenhum material de chao no mapa")
	assert_eq(problems.size(), 0, "\n".join(problems))


# === construido uma vez, a partir dos dados (D-002) ==============================================

func test_arena_vem_do_layout_pelo_terrain_builder() -> void:
	var layout: Dictionary = _layout()
	var lib: Resource = _library()
	var b: GDScript = need_script(BUILDER)
	if layout.is_empty() or lib == null or b == null or not await _ensure_geo():
		return
	var parent: Node3D = Node3D.new()
	add_child_autofree(parent)
	var ref: Array[Dictionary] = _triangles(b.call(&"build", parent, layout, lib) as Node3D)
	var mine: Array[Dictionary] = _geo["arena_tris"]
	assert_eq(mine.size(), ref.size(), "Arena3D deveria ter exatamente a geometria do layout %s" % LAYOUT)
	assert_almost_eq(_sum(mine).distance_to(_sum(ref)), 0.0, 1.0, "mesma geometria do layout (posicoes)")


func test_mapa_deterministico() -> void:
	if not await _ensure_geo():
		return
	var m: Node = await _mode({})
	if m == null:
		return
	var tris: Array[Dictionary] = _triangles(_arena(m))
	tris.append_array(_triangles(_ground(m)))
	assert_eq(tris.size(), (_geo["tris"] as Array).size(), "mesma quantidade de triangulos em duas partidas (mesma semente)")
	assert_almost_eq(_sum(tris).distance_to(_sum(_geo["tris"])), 0.0, 1.0, "mesma geometria em duas partidas (mesma semente)")
	var diff: int = 0
	for d: Dictionary in _geo["pts"]:
		var p: Vector3 = d["p"]
		var w: bool = _walk(m, p.x, p.z)
		if w != bool(d["w"]) or (w and absf(_h(m, p.x, p.z) - float(d["h"])) > POS_TOL):
			diff += 1
	assert_eq(diff, 0, "%d pontos com andavel/altura diferentes entre duas partidas" % diff)


func test_arena_dentro_do_orcamento() -> void:
	var m: Node = await _mode({})
	var arena: Node3D = _arena(m)
	if arena == null:
		return
	var nodes: int = arena.find_children("*", "", true, false).size()
	assert_lte(nodes, MAX_ARENA_NODES, "Arena3D com %d nos (> %d): monte com MultiMesh/instancias" % [nodes, MAX_ARENA_NODES])
	assert_lt(arena.find_children("*", "MeshInstance3D", true, false).size(), MAX_MESH_INSTANCES,
		"modulos repetidos viram MultiMeshInstance3D, nao um MeshInstance3D cada")
	assert_gt(arena.find_children("*", "MultiMeshInstance3D", true, false).size(), 0, "sem MultiMeshInstance3D")
	var draws: int = _draws(arena)
	assert_lte(draws, MAX_DRAWS, "%d draw calls estimados > %d" % [draws, MAX_DRAWS])
	var tris: int = _triangles(arena).size()
	assert_lte(tris, MAX_ARENA_TRIS, "%d triangulos > %d" % [tris, MAX_ARENA_TRIS])
	var lights: Array[Node] = arena.find_children("*", "Light3D", true, false)
	assert_lte(lights.size(), MAX_LIGHTS, "%d luzes > %d" % [lights.size(), MAX_LIGHTS])
	for l: Node in lights:
		assert_false((l as Light3D).shadow_enabled, "luz %s com sombra (so o sol faz sombra)" % l.name)


func test_arena_nao_e_remontada_durante_a_partida() -> void:
	var m: Node = await _mode({})
	var arena: Node3D = _arena(m)
	if arena == null:
		return
	var before: Dictionary = {}
	for n: Node in arena.find_children("*", "", true, false):
		before[n.get_instance_id()] = true
	var buffers: Array = []
	for n: Node in arena.find_children("*", "MultiMeshInstance3D", true, false):
		buffers.append((n as MultiMeshInstance3D).multimesh.buffer)
	var arena_id: int = arena.get_instance_id()
	var player: Node3D = m.call(&"get_player") as Node3D
	player.call(&"command_move", Vector3(6, 0, 4))
	await wait_physics_frames(REBUILD_FRAMES / 2)
	player.call(&"take_hit", 1.0, "teste")  # reinicia a fase (D-023)
	await wait_physics_frames(REBUILD_FRAMES / 2)
	var now: Node = m.get_node_or_null(ARENA_NODE)
	assert_true(now != null and now.get_instance_id() == arena_id, "Arena3D foi recriada")
	if now == null:
		return
	var after: Array[Node] = arena.find_children("*", "", true, false)
	assert_eq(after.size(), before.size(), "nos do terreno mudaram durante a partida")
	for n: Node in after:
		assert_true(before.has(n.get_instance_id()), "no novo no terreno durante a partida: %s" % n.name)
		assert_false(n.is_processing() or n.is_physics_processing(), "%s processa por frame (terreno e estatico)" % n.name)
	var i: int = 0
	for n: Node in arena.find_children("*", "MultiMeshInstance3D", true, false):
		if i < buffers.size():
			assert_eq((n as MultiMeshInstance3D).multimesh.buffer, buffers[i], "MultiMesh %s reescrito durante a partida" % n.name)
		i += 1
	assert_false(arena.is_processing() or arena.is_physics_processing(), "Arena3D processa por frame")


func test_cenario_de_perf_do_mapa_existe() -> void:
	# Guarda de perf (D-002): o gerente roda
	#   .\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15
	# (5 inimigos perseguindo, heroina atravessando o mapa com a camera seguindo).
	assert_true(ResourceLoader.exists("res://tests/perf/perf_kiting_mapa.tscn"), "falta o cenario de perf do mapa")
	assert_true(FileAccess.get_file_as_string(MODE_SCRIPT).contains("kiting_futurista"),
		"contrato: o modo Kiting nao referencia o layout kiting_futurista")
