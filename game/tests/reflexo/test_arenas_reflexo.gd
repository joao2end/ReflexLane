extends "res://tests/_support/contract_test.gd"
## D-061 + D-062: arenas futuristas do modo Reflexo montadas por um sistema modular de
## terreno. Uma biblioteca de modulos (res://data/terreno/modulos.tres; cenas-wrapper em
## res://assets/terreno/, feitas com kits CC0 da Kenney em art/vendor/kenney3d/) e
## layouts em grade (res://data/terreno/layouts/*.json) montados pelo TerrainBuilder
## (res://src/core/terrain_builder.gd), que agrupa modulos repetidos em
## MultiMeshInstance3D (D-002). O Reflexo usa >= 2 layouts futuristas, sorteados pela
## semente; o piso jogavel fica em y = 0, nada bloqueia jogador nem camera (D-003) na
## area de jogo e o aviso vermelho das habilidades continua legivel. A mesma biblioteca
## monta outros estilos (natureza/cartoon) a partir das tags.
## Contrato completo: tests/CONTRATO_arenas_reflexo.md.

const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const MODE_SCRIPT: String = "res://src/modes/reflexo/reflexo_mode.gd"
const ARENAS: String = "res://src/modes/reflexo/reflexo_arenas.gd"
const BUILDER: String = "res://src/core/terrain_builder.gd"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const LAYOUTS_DIR: String = "res://data/terreno/layouts"
const WRAPPERS_DIR: String = "res://assets/terreno/"
const VENDOR_DIR: String = "art/vendor/kenney3d"
const ARENA_NODE: String = "Arena3D"
const STYLE_REFLEXO: String = "futurista"
const MIN_VARIANTS: int = 2
const REQUIRED_TAGS: PackedStringArray = ["piso", "parede", "borda", "decoracao", "luz", "natureza"]
const ROTATIONS: Array[int] = [0, 90, 180, 270]
## Orcamento (D-002): triangulos por modulo e por arena, draw calls e luzes da arena.
const MAX_MODULE_TRIS: int = 3000
const MAX_ARENA_TRIS: int = 40000
const MAX_DRAWS: int = 40
const MAX_LIGHTS: int = 4
## Area de jogo do Reflexo: quadrado de 36 x 36 m centrado na origem (ARENA_SIZE do modo).
const PLAY_HALF: float = 18.0
## Nada acima disto dentro da area de jogo (linhas de neon do piso cabem).
const MAX_FLOOR_Y: float = 0.2
## O piso fica em y = 0 com esta tolerancia.
const FLOOR_TOL: float = 0.05
const POS_TOL: float = 0.05
## Grade de pontos amostrados na area de jogo (N x N), ate esta fracao da borda.
const GRID_N: int = 7
const GRID_EDGE: float = 0.95
## Celulas espacais (m) para achar triangulos sob um ponto.
const BIN: float = 4.0
## Camera isometrica fixa (D-003): mesmo angulo de Arena.ISO_PITCH_DEG / ISO_YAW_DEG.
const CAM_PITCH_DEG: float = -55.0
const CAM_YAW_DEG: float = 45.0
const RAY_LEN: float = 200.0
## Legibilidade (mesma regra de tests/guardrails/test_palette.gd): o vermelho do aviso
## fica pelo menos isto mais claro que a cor escura do piso...
const MIN_LUMA_GAP: float = 0.2
## ...e cor clara ou emissiva na area de jogo fica a >= 90 graus de matiz do vermelho.
const MIN_HUE_GAP: float = 0.25
const GRAY_SAT: float = 0.15
const SEEDS_TO_TRY: int = 64
## Layout pequeno de reuso (natureza/cartoon).
const SMALL_N: int = 4
const BATCH_N: int = 10


func before_each() -> void:
	super()
	Log.clear_buffer()


# --- helpers: biblioteca, builder, layouts --------------------------------------------

func _library() -> Resource:
	if not ResourceLoader.exists(LIBRARY):
		fail_test("contrato: falta a biblioteca de modulos %s (D-062)" % LIBRARY)
		return null
	var lib: Resource = load(LIBRARY)
	if lib == null:
		fail_test("contrato: %s nao carregou" % LIBRARY)
		return null
	if not need_prop(lib, "modules") or not need_prop(lib, "cell_size"):
		return null
	return lib


func _modules(lib: Resource) -> Array:
	return lib.get("modules") as Array if lib != null else []


func _builder() -> GDScript:
	var s: GDScript = need_script(BUILDER)
	if s == null or not need_method(s, "build") or not need_method(s, "load_layout"):
		return null
	return s


func _arenas() -> GDScript:
	return need_script(ARENAS)


func _ids() -> PackedStringArray:
	var s: GDScript = _arenas()
	if s == null or not need_method(s, "ids"):
		return PackedStringArray()
	return PackedStringArray(s.call(&"ids"))


func _layout(id: String) -> Dictionary:
	var a: GDScript = _arenas()
	var b: GDScript = _builder()
	if a == null or b == null or not need_method(a, "layout_path"):
		return {}
	var d: Variant = b.call(&"load_layout", str(a.call(&"layout_path", id)))
	if not (d is Dictionary) or (d as Dictionary).is_empty():
		fail_test("contrato: layout %s nao carregou" % id)
		return {}
	return d


func _ids_with_tag(lib: Resource, tag: String) -> PackedStringArray:
	if lib == null or not need_method(lib, "ids_with_tag"):
		return PackedStringArray()
	return PackedStringArray(lib.call(&"ids_with_tag", tag))


func _cell(m: String, x: int, z: int, rot: int = 0) -> Dictionary:
	return {"m": m, "x": x, "z": z, "rot": rot}


## Monta `layout` num Node3D novo (autofree) e devolve a raiz criada pelo builder.
func _build(layout: Dictionary) -> Node3D:
	var b: GDScript = _builder()
	var lib: Resource = _library()
	if b == null or lib == null:
		return null
	var parent: Node3D = Node3D.new()
	add_child_autofree(parent)
	var root: Variant = b.call(&"build", parent, layout, lib)
	if not (root is Node3D):
		fail_test("contrato: TerrainBuilder.build() deveria devolver um Node3D")
		return null
	return root as Node3D


func _repo_path(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").path_join(rel).simplify_path()


# --- helpers: modo --------------------------------------------------------------------

func _mode(cfg: Dictionary) -> Node:
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_method(root, "scenario_setup") or not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	var full: Dictionary = {"spawn": "manual", "player_pos": [0, 0, 0], "augments": "off"}
	full.merge(cfg, true)
	root.call(&"scenario_setup", full)
	add_child_autofree(root)
	if not need_method(root, "get_arena_id"):
		return null
	await wait_physics_frames(2)
	return root


func _arena_node(mode: Node) -> Node3D:
	if mode == null:
		return null
	var n: Node = mode.get_node_or_null(ARENA_NODE)
	if n == null or not (n is Node3D):
		fail_test("contrato: o modo nao tem o filho Node3D %s" % ARENA_NODE)
		return null
	return n as Node3D


## Arena montada no modo com a arena forcada; null se faltar algo.
func _mode_arena(id: String) -> Node3D:
	var mode: Node = await _mode({"arena": id})
	return _arena_node(mode)


# --- helpers: geometria -----------------------------------------------------------------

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


## Triangulos visiveis em coordenadas globais (MeshInstance3D e cada instancia de
## MultiMeshInstance3D): [{a, b, c, mat, uv?, vc?}].
func _triangles(root: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null and mi.is_visible_in_tree():
			_append_mesh(out, mi.mesh, mi.global_transform, mi.material_override, mi)
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
			continue
		var mm: MultiMesh = mmi.multimesh
		var count: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i: int in count:
			var bf: PackedFloat32Array = mm.buffer
			var k: int = i * 12
			var ixf: Transform3D = Transform3D(Basis(Vector3(bf[k], bf[k + 4], bf[k + 8]), Vector3(bf[k + 1], bf[k + 5], bf[k + 9]), Vector3(bf[k + 2], bf[k + 6], bf[k + 10])), Vector3(bf[k + 3], bf[k + 7], bf[k + 11]))
			_append_mesh(out, mm.mesh, mmi.global_transform * ixf, mmi.material_override, null)
	return out


## Draw calls estimados: superficies de MeshInstance3D + de cada MultiMeshInstance3D.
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


## {Vector2i: Array[int]} com os triangulos cuja caixa XZ toca cada celula.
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


## Alturas (y) dos triangulos na vertical do ponto p.
func _heights_at(tris: Array[Dictionary], bins: Dictionary, p: Vector3) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in bins.get(_bin_key(p.x, p.z), []):
		var t: Dictionary = tris[i]
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(p.x, 1000.0, p.z), Vector3.DOWN, t["a"], t["b"], t["c"])
		if hit != null:
			out.append((hit as Vector3).y)
	return out


func _inside(p: Vector3) -> bool:
	return absf(p.x) <= PLAY_HALF and absf(p.z) <= PLAY_HALF


func _grid() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var lim: float = PLAY_HALF * GRID_EDGE
	for i: int in GRID_N:
		for j: int in GRID_N:
			out.append(Vector3(lerpf(-lim, lim, float(i) / float(GRID_N - 1)), 0.0,
				lerpf(-lim, lim, float(j) / float(GRID_N - 1))))
	return out


func _tall(tris: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in tris:
		if maxf(maxf((t["a"] as Vector3).y, (t["b"] as Vector3).y), (t["c"] as Vector3).y) > MAX_FLOOR_Y:
			out.append(t)
	return out


func _camera_dir() -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH_DEG), deg_to_rad(CAM_YAW_DEG), 0.0)).z.normalized()


func _hue_gap(a: Color, b: Color) -> float:
	var g: float = absf(a.h - b.h)
	return minf(g, 1.0 - g)


## Mensagem se a cor `c` atrapalha a leitura do aviso vermelho, ou "".
func _contrast_problem(c: Color, what: String, emissive: bool) -> String:
	var red: Color = Palette.TIME_INIMIGO
	if not emissive and red.get_luminance() - c.get_luminance() >= MIN_LUMA_GAP:
		return ""
	if c.s < GRAY_SAT:
		if emissive:
			return ""
		return "%s %s: claro demais (luminancia %.2f) para o aviso vermelho" % [what, c.to_html(false), c.get_luminance()]
	if _hue_gap(c, red) < MIN_HUE_GAP:
		return "%s %s: matiz perto demais do vermelho do aviso" % [what, c.to_html(false)]
	return ""


var _image_cache: Dictionary = {}


## Cor efetiva do triangulo: albedo * cor de vertice * texel no UV do centro.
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


# === biblioteca de modulos =================================================================

func test_vendor_kenney_presente_com_licenca() -> void:
	var dir: String = _repo_path(VENDOR_DIR)
	assert_true(DirAccess.dir_exists_absolute(dir), "contrato: falta %s (kits CC0 da Kenney, D-062)" % dir)
	var found: bool = false
	for f: String in _all_files(dir):
		if f.get_file().to_lower().begins_with("license"):
			found = true
			break
	assert_true(found, "contrato: %s sem arquivo License (CC0)" % dir)


func _all_files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return out
	for f: String in d.get_files():
		out.append(dir.path_join(f))
	for sub: String in d.get_directories():
		out.append_array(_all_files(dir.path_join(sub)))
	return out


func test_biblioteca_tem_modulos_validos() -> void:
	var lib: Resource = _library()
	if lib == null:
		return
	assert_gt(float(lib.get("cell_size")), 0.0, "cell_size > 0")
	var mods: Array = _modules(lib)
	assert_gt(mods.size(), 0, "contrato: biblioteca sem modulos")
	var seen: Dictionary = {}
	for v: Variant in mods:
		var m: Resource = v as Resource
		if m == null:
			fail_test("contrato: modulo nulo na biblioteca")
			continue
		for prop: String in ["id", "scene", "footprint", "tags", "walkable"]:
			if not need_prop(m, prop):
				return
		var id: String = str(m.get("id"))
		assert_false(seen.has(id), "id de modulo repetido: %s" % id)
		seen[id] = true
		var scene: PackedScene = m.get("scene") as PackedScene
		assert_not_null(scene, "%s sem cena" % id)
		if scene != null:
			assert_true(scene.resource_path.begins_with(WRAPPERS_DIR),
				"%s: cena %s fora de %s (wrapper)" % [id, scene.resource_path, WRAPPERS_DIR])
		var fp: Vector2i = m.get("footprint")
		assert_true(fp.x >= 1 and fp.y >= 1, "%s: footprint %s" % [id, fp])
		assert_gt((m.get("tags") as PackedStringArray).size(), 0, "%s sem tags" % id)
		if (m.get("tags") as PackedStringArray).has("piso"):
			assert_true(bool(m.get("walkable")), "%s: piso deveria ser walkable" % id)
		if (m.get("tags") as PackedStringArray).has("parede"):
			assert_false(bool(m.get("walkable")), "%s: parede nao e walkable" % id)


func test_biblioteca_cobre_as_tags_obrigatorias() -> void:
	var lib: Resource = _library()
	if lib == null or not need_method(lib, "get_module"):
		return
	for tag: String in REQUIRED_TAGS:
		var ids: PackedStringArray = _ids_with_tag(lib, tag)
		assert_gt(ids.size(), 0, "contrato: nenhum modulo com a tag '%s'" % tag)
		for id: String in ids:
			var m: Resource = lib.call(&"get_module", id) as Resource
			assert_not_null(m, "get_module(%s)" % id)
			if m != null:
				assert_has(m.get("tags") as PackedStringArray, tag)
	assert_null(lib.call(&"get_module", "nao_existe"), "get_module de id desconhecido devolve null")


func test_cada_modulo_dentro_do_orcamento_de_triangulos() -> void:
	var lib: Resource = _library()
	if lib == null:
		return
	for v: Variant in _modules(lib):
		var m: Resource = v as Resource
		var scene: PackedScene = m.get("scene") as PackedScene if m != null else null
		if scene == null:
			continue
		var inst: Node3D = scene.instantiate() as Node3D
		assert_not_null(inst, "%s: cena nao e Node3D" % m.get("id"))
		if inst == null:
			continue
		add_child_autofree(inst)
		var tris: int = _triangles(inst).size()
		assert_gt(tris, 0, "%s sem geometria" % m.get("id"))
		assert_lte(tris, MAX_MODULE_TRIS, "%s: %d tris > %d (D-002)" % [m.get("id"), tris, MAX_MODULE_TRIS])
		for l: Node in inst.find_children("*", "Light3D", true, false):
			assert_false((l as Light3D).shadow_enabled, "%s: luz com sombra" % m.get("id"))


# === TerrainBuilder ==========================================================================

func test_builder_posiciona_celula_na_grade() -> void:
	# Celula (x, z) cobre [x*cs, (x+1)*cs] x [z*cs, (z+1)*cs]; piso com topo em y = 0.
	var lib: Resource = _library()
	var floors: PackedStringArray = _ids_with_tag(lib, "piso")
	if floors.is_empty():
		fail_test("contrato: sem modulo de piso")
		return
	var cs: float = float(lib.get("cell_size"))
	var fp: Vector2i = (lib.call(&"get_module", floors[0]) as Resource).get("footprint")
	var root: Node3D = _build({"id": "teste", "style": "teste", "cells": [_cell(floors[0], 2, -3)]})
	if root == null:
		return
	await wait_physics_frames(1)
	var tris: Array[Dictionary] = _triangles(root)
	assert_gt(tris.size(), 0, "layout de 1 celula sem geometria")
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	for t: Dictionary in tris:
		for k: String in ["a", "b", "c"]:
			lo = lo.min(t[k])
			hi = hi.max(t[k])
	assert_almost_eq(lo.x, 2.0 * cs, POS_TOL, "x min")
	assert_almost_eq(hi.x, (2.0 + fp.x) * cs, POS_TOL, "x max")
	assert_almost_eq(lo.z, -3.0 * cs, POS_TOL, "z min")
	assert_almost_eq(hi.z, (-3.0 + fp.y) * cs, POS_TOL, "z max")
	assert_almost_eq(hi.y, 0.0, MAX_FLOOR_Y, "topo do piso perto de y = 0")


func test_builder_agrupa_modulos_repetidos_em_multimesh() -> void:
	var lib: Resource = _library()
	var floors: PackedStringArray = _ids_with_tag(lib, "piso")
	if floors.is_empty():
		fail_test("contrato: sem modulo de piso")
		return
	var cells: Array = []
	for x: int in BATCH_N:
		for z: int in BATCH_N:
			cells.append(_cell(floors[0], x, z, ROTATIONS[(x + z) % ROTATIONS.size()]))
	var root: Node3D = _build({"id": "lote", "style": "teste", "cells": cells})
	if root == null:
		return
	var instances: int = 0
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm != null:
			instances += mm.instance_count
	assert_gte(instances, BATCH_N * BATCH_N, "contrato: %d pisos iguais deveriam virar instancias de MultiMesh" % (BATCH_N * BATCH_N))
	assert_lt(root.find_children("*", "MeshInstance3D", true, false).size(), BATCH_N,
		"pisos repetidos nao podem virar um MeshInstance3D cada")
	assert_lte(_draws(root), MAX_DRAWS, "draw calls de %d pisos" % (BATCH_N * BATCH_N))


func test_builder_deterministico() -> void:
	var ids: PackedStringArray = _ids()
	if ids.is_empty():
		fail_test("contrato: sem layouts do Reflexo")
		return
	var layout: Dictionary = _layout(ids[0])
	if layout.is_empty():
		return
	var a: Array[Dictionary] = _triangles(_build(layout))
	var b: Array[Dictionary] = _triangles(_build(layout))
	assert_eq(a.size(), b.size(), "mesmo layout, mesma quantidade de triangulos")
	var sa: Vector3 = Vector3.ZERO
	var sb: Vector3 = Vector3.ZERO
	for t: Dictionary in a:
		sa += (t["a"] as Vector3) + (t["b"] as Vector3) + (t["c"] as Vector3)
	for t: Dictionary in b:
		sb += (t["a"] as Vector3) + (t["b"] as Vector3) + (t["c"] as Vector3)
	assert_almost_eq(sa.distance_to(sb), 0.0, POS_TOL, "mesmo layout, mesma geometria")


func test_builder_ignora_modulo_desconhecido_sem_quebrar() -> void:
	var lib: Resource = _library()
	var floors: PackedStringArray = _ids_with_tag(lib, "piso")
	if floors.is_empty():
		fail_test("contrato: sem modulo de piso")
		return
	var root: Node3D = _build({"id": "x", "style": "teste",
		"cells": [_cell("nao_existe", 0, 0), _cell(floors[0], 1, 0)]})
	if root == null:
		return
	assert_gt(_triangles(root).size(), 0, "o modulo valido continua montado")


func test_biblioteca_reusada_num_layout_natureza_por_tags() -> void:
	# Reuso (D-062): um layout pequeno de outro estilo, montado so a partir das tags.
	var lib: Resource = _library()
	var floors: PackedStringArray = _ids_with_tag(lib, "natureza")
	var walls: PackedStringArray = _ids_with_tag(lib, "parede")
	var decor: PackedStringArray = _ids_with_tag(lib, "decoracao")
	if floors.is_empty() or walls.is_empty() or decor.is_empty():
		fail_test("contrato: faltam modulos com as tags natureza/parede/decoracao")
		return
	var cells: Array = []
	for x: int in SMALL_N:
		for z: int in SMALL_N:
			cells.append(_cell(floors[(x + z) % floors.size()], x, z))
	cells.append(_cell(walls[0], -1, 0, 90))
	cells.append(_cell(decor[0], SMALL_N, SMALL_N, 180))
	var root: Node3D = _build({"id": "natureza_teste", "style": "cartoon", "cells": cells})
	if root == null:
		return
	var tris: Array[Dictionary] = _triangles(root)
	assert_gt(tris.size(), 0, "layout natureza sem geometria")
	assert_gt(_tall(tris).size(), 0, "parede/decoracao deveriam subir acima do piso")
	assert_lte(_draws(root), MAX_DRAWS)


# === layouts do Reflexo ======================================================================

func test_reflexo_tem_pelo_menos_dois_layouts_futuristas() -> void:
	var ids: PackedStringArray = _ids()
	assert_gte(ids.size(), MIN_VARIANTS, "contrato: ReflexoArenas.ids() com >= %d layouts (D-061)" % MIN_VARIANTS)
	var lib: Resource = _library()
	for id: String in ids:
		var a: GDScript = _arenas()
		var path: String = str(a.call(&"layout_path", id)) if need_method(a, "layout_path") else ""
		assert_true(path.begins_with(LAYOUTS_DIR), "layout_path(%s) = %s fora de %s" % [id, path, LAYOUTS_DIR])
		var layout: Dictionary = _layout(id)
		if layout.is_empty():
			continue
		assert_eq(str(layout.get("id", "")), id, "%s: campo id" % id)
		assert_eq(str(layout.get("style", "")), STYLE_REFLEXO, "%s: estilo" % id)
		var cells: Array = layout.get("cells", [])
		assert_gt(cells.size(), 0, "%s sem celulas" % id)
		for c: Variant in cells:
			var d: Dictionary = c
			assert_true(lib != null and lib.call(&"get_module", str(d.get("m", ""))) != null,
				"%s: modulo desconhecido %s" % [id, d.get("m")])
			assert_has(ROTATIONS, int(d.get("rot", -1)), "%s: rotacao %s" % [id, d.get("rot")])


func test_layouts_do_reflexo_sao_diferentes() -> void:
	var ids: PackedStringArray = _ids()
	if ids.size() < MIN_VARIANTS:
		fail_test("contrato: menos de %d layouts" % MIN_VARIANTS)
		return
	assert_ne(JSON.stringify(_layout(ids[0]).get("cells", [])), JSON.stringify(_layout(ids[1]).get("cells", [])),
		"as variacoes precisam ter celulas diferentes")


func test_celulas_na_area_de_jogo_so_tem_modulos_walkable() -> void:
	var lib: Resource = _library()
	if lib == null:
		return
	var cs: float = float(lib.get("cell_size"))
	for id: String in _ids():
		for c: Variant in _layout(id).get("cells", []):
			var d: Dictionary = c
			var m: Resource = lib.call(&"get_module", str(d.get("m", ""))) as Resource
			if m == null:
				continue
			var fp: Vector2i = m.get("footprint")
			var center: Vector3 = Vector3((int(d["x"]) + fp.x * 0.5) * cs, 0.0, (int(d["z"]) + fp.y * 0.5) * cs)
			if _inside(center):
				assert_true(bool(m.get("walkable")), "%s: modulo %s nao-walkable dentro da area de jogo em %s" % [id, d["m"], center])


# === sorteio por partida (ReflexoArenas) ======================================================

func test_pick_deterministico_pela_semente_e_cobre_todas() -> void:
	var s: GDScript = _arenas()
	if s == null or not need_method(s, "pick"):
		return
	var ids: PackedStringArray = _ids()
	var seen: Dictionary = {}
	for seed_value: int in SEEDS_TO_TRY:
		var a: String = str(s.call(&"pick", seed_value))
		assert_eq(a, str(s.call(&"pick", seed_value)), "pick(%d) nao e deterministico" % seed_value)
		assert_has(ids, a, "pick(%d) = %s fora de ids()" % [seed_value, a])
		seen[a] = true
	assert_eq(seen.size(), ids.size(), "pick() com %d sementes nao sorteou todas as arenas" % SEEDS_TO_TRY)


func test_from_args_le_arena_da_linha_de_comando() -> void:
	var s: GDScript = _arenas()
	if s == null or not need_method(s, "from_args"):
		return
	var ids: PackedStringArray = _ids()
	if ids.is_empty():
		fail_test("contrato: sem layouts")
		return
	var want: String = ids[ids.size() - 1]
	assert_eq(str(s.call(&"from_args", PackedStringArray(["--foo=1", "--arena=" + want]))), want)
	assert_eq(str(s.call(&"from_args", PackedStringArray(["--stress=25"]))), "", "sem --arena= devolve \"\"")


# === o modo monta a arena ======================================================================

func test_modo_respeita_arena_forcada_no_cenario() -> void:
	for id: String in _ids():
		var mode: Node = await _mode({"arena": id})
		if mode == null:
			return
		assert_eq(str(mode.call(&"get_arena_id")), id, "scenario_setup {arena: %s}" % id)
		var arena: Node3D = _arena_node(mode)
		if arena == null:
			return
		assert_gt(_triangles(arena).size(), 0, "%s: %s vazio" % [id, ARENA_NODE])
		assert_eq(mode.get_children().filter(func(c: Node) -> bool: return str(c.name).begins_with(ARENA_NODE)).size(), 1,
			"uma arena so por partida")


func test_modo_sorteia_pela_semente_de_forma_deterministica() -> void:
	var s: GDScript = _arenas()
	if s == null or not need_method(s, "pick"):
		return
	for seed_value: int in [0, 1, 2, 3, 7, 42]:
		var mode: Node = await _mode({"seed": seed_value})
		if mode == null:
			return
		assert_eq(str(mode.call(&"get_arena_id")), str(s.call(&"pick", seed_value)), "seed %d" % seed_value)


func test_arena_forcada_vence_a_semente_e_id_invalido_cai_num_valido() -> void:
	var ids: PackedStringArray = _ids()
	if ids.size() < MIN_VARIANTS:
		fail_test("contrato: menos de %d arenas" % MIN_VARIANTS)
		return
	var s: GDScript = _arenas()
	var other: String = ids[0] if str(s.call(&"pick", 5)) != ids[0] else ids[1]
	var mode: Node = await _mode({"seed": 5, "arena": other})
	if mode == null:
		return
	assert_eq(str(mode.call(&"get_arena_id")), other, "arena forcada vence a semente")
	var bad: Node = await _mode({"arena": "nao_existe"})
	if bad == null:
		return
	assert_has(ids, str(bad.call(&"get_arena_id")), "arena desconhecida cai numa valida")
	assert_not_null(_arena_node(bad))


func test_sem_semente_nem_arena_usa_uma_valida() -> void:
	var mode: Node = await _mode({})
	if mode == null:
		return
	assert_has(_ids(), str(mode.call(&"get_arena_id")))
	assert_not_null(_arena_node(mode))


func test_chao_provisorio_nao_briga_com_o_piso_da_arena() -> void:
	var ids: PackedStringArray = _ids()
	if ids.is_empty():
		fail_test("contrato: sem layouts")
		return
	var mode: Node = await _mode({"arena": ids[0]})
	if mode == null:
		return
	var ground: Node = mode.get_node_or_null("Ground")
	if ground is Node3D:
		var g: Node3D = ground as Node3D
		assert_true(not g.is_visible_in_tree() or g.global_position.y < -0.01,
			"Ground provisorio visivel em y = 0 junto com o piso da arena (z-fighting)")


# === geometria da arena no modo: piso, jogador e camera =========================================

func test_area_de_jogo_tem_piso_plano_em_y_zero() -> void:
	for id: String in _ids():
		var arena: Node3D = await _mode_arena(id)
		if arena == null:
			return
		var tris: Array[Dictionary] = _triangles(arena)
		var bins: Dictionary = _bins(tris)
		var missing: int = 0
		for p: Vector3 in _grid():
			var ok: bool = false
			for y: float in _heights_at(tris, bins, p):
				if absf(y) <= FLOOR_TOL:
					ok = true
					break
			if not ok:
				missing += 1
		assert_eq(missing, 0, "%s: %d pontos da area de jogo sem piso em y = 0 (+-%.2f)" % [id, missing, FLOOR_TOL])


func test_nada_acima_do_piso_dentro_da_area_de_jogo() -> void:
	for id: String in _ids():
		var arena: Node3D = await _mode_arena(id)
		if arena == null:
			return
		var tall: Array[Dictionary] = _tall(_triangles(arena))
		var bad: int = 0
		var example: String = ""
		for t: Dictionary in tall:
			var a: Vector3 = t["a"]
			var b: Vector3 = t["b"]
			var c: Vector3 = t["c"]
			for v: Vector3 in [a, b, c, (a + b + c) / 3.0]:
				if _inside(v) and v.y > MAX_FLOOR_Y:
					bad += 1
					if example == "":
						example = str(v)
					break
		assert_eq(bad, 0, "%s: %d triangulos acima de y = %.2f na area de jogo (ex.: %s)" % [id, bad, MAX_FLOOR_Y, example])
		# Tetos/arcos que cobrem a area sem vertice dentro dela.
		var bins: Dictionary = _bins(tall)
		var covered: int = 0
		for p: Vector3 in _grid():
			for y: float in _heights_at(tall, bins, p):
				if y > MAX_FLOOR_Y:
					covered += 1
					break
		assert_eq(covered, 0, "%s: %d pontos da area de jogo cobertos por geometria" % [id, covered])


func test_camera_isometrica_ve_toda_a_area_de_jogo() -> void:
	# Camera ortografica fixa (D-003): de cada ponto da area, o raio na direcao da
	# camera nao bate em parede/pilar/decoracao da arena.
	var dir: Vector3 = _camera_dir()
	assert_gt(dir.y, 0.5, "direcao da camera deveria subir")
	for id: String in _ids():
		var arena: Node3D = await _mode_arena(id)
		if arena == null:
			return
		var tall: Array[Dictionary] = _tall(_triangles(arena))
		var blocked: int = 0
		var example: String = ""
		for p: Vector3 in _grid():
			var origin: Vector3 = p + Vector3.UP * MAX_FLOOR_Y
			for t: Dictionary in tall:
				if Geometry3D.segment_intersects_triangle(origin, origin + dir * RAY_LEN, t["a"], t["b"], t["c"]) != null:
					blocked += 1
					if example == "":
						example = str(p)
					break
		assert_eq(blocked, 0, "%s: %d pontos da area de jogo escondidos da camera (ex.: %s)" % [id, blocked, example])


func test_nenhuma_colisao_bloqueia_o_jogador_na_area_de_jogo() -> void:
	var play: AABB = AABB(Vector3(-PLAY_HALF, FLOOR_TOL, -PLAY_HALF), Vector3(PLAY_HALF * 2.0, 3.0, PLAY_HALF * 2.0))
	for id: String in _ids():
		var arena: Node3D = await _mode_arena(id)
		if arena == null:
			return
		for n: Node in arena.find_children("*", "CollisionShape3D", true, false):
			var cs: CollisionShape3D = n as CollisionShape3D
			if cs.shape == null or cs.disabled:
				continue
			var world: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
			assert_false(world.intersects(play), "%s: colisao %s dentro da area de jogo (%s)" % [id, cs.get_path(), world])


func test_jogador_atravessa_a_area_de_jogo() -> void:
	for id: String in _ids():
		var mode: Node = await _mode({"arena": id, "player_pos": [-12, 0, -12]})
		if mode == null or not need_method(mode, "get_player"):
			return
		var player: Node3D = mode.call(&"get_player") as Node3D
		if player == null or not need_method(player, "command_move"):
			return
		var target: Vector3 = Vector3(12.0, 0.0, 12.0)
		player.call(&"command_move", target)
		var seconds: float = player.global_position.distance_to(target) / maxf(num(player, "move_speed"), 0.1) + 1.0
		await wait_physics_frames(int(seconds * float(Engine.physics_ticks_per_second)))
		assert_lt(player.global_position.distance_to(target), 0.5, "%s: jogador nao chegou (%s)" % [id, player.global_position])


# === legibilidade dos avisos =====================================================================

func test_aviso_vermelho_se_destaca_do_piso() -> void:
	# Cor efetiva (albedo x cor de vertice x textura no UV) de cada triangulo da area de
	# jogo: escura >= 0.2 de luminancia abaixo do vermelho do aviso, ou clara/emissiva a
	# >= 90 graus de matiz dele.
	for id: String in _ids():
		var arena: Node3D = await _mode_arena(id)
		if arena == null:
			return
		var seen: Dictionary = {}
		var problems: PackedStringArray = PackedStringArray()
		for t: Dictionary in _triangles(arena):
			var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
			if mat == null or not (_inside(t["a"]) or _inside(t["b"]) or _inside(t["c"])):
				continue
			var c: Color = _effective_color(t)
			var key: String = c.to_html(false)
			if seen.has(key):
				continue
			seen[key] = true
			var p: String = _contrast_problem(c, "%s cor" % id, false)
			if p != "":
				problems.append(p)
			if mat.emission_enabled and mat.emission_energy_multiplier > 0.0:
				var pe: String = _contrast_problem(mat.emission, "%s emissao" % id, true)
				if pe != "":
					problems.append(pe)
		assert_gt(seen.size(), 0, "%s: nenhum material na area de jogo" % id)
		assert_eq(problems.size(), 0, "\n".join(problems))


# === performance (D-002) ===========================================================================

func test_arena_dentro_do_orcamento_de_tris_draws_e_luzes() -> void:
	for id: String in _ids():
		var arena: Node3D = await _mode_arena(id)
		if arena == null:
			return
		var tris: int = _triangles(arena).size()
		assert_lte(tris, MAX_ARENA_TRIS, "%s: %d tris > %d" % [id, tris, MAX_ARENA_TRIS])
		var draws: int = _draws(arena)
		assert_lte(draws, MAX_DRAWS, "%s: %d draw calls > %d" % [id, draws, MAX_DRAWS])
		var lights: Array[Node] = arena.find_children("*", "Light3D", true, false)
		assert_lte(lights.size(), MAX_LIGHTS, "%s: %d luzes > %d" % [id, lights.size(), MAX_LIGHTS])
		for l: Node in lights:
			assert_false((l as Light3D).shadow_enabled, "%s: luz %s com sombra (so o sol faz sombra)" % [id, l.name])


func test_perf_ps1_aceita_arena() -> void:
	# Cenario de perf (contrato):
	#   .\scripts\perf.ps1 -Name reflexo_<id> -Scene res://src/modes/reflexo/reflexo_mode.tscn -Arena <id>
	# perf.ps1 repassa --arena=<id>; o modo usa ReflexoArenas.from_args(OS.get_cmdline_user_args()).
	var path: String = _repo_path("scripts/perf.ps1")
	assert_true(FileAccess.file_exists(path), "falta %s" % path)
	var text: String = FileAccess.get_file_as_string(path)
	assert_true(text.contains("$Arena"), "contrato: perf.ps1 sem o parametro -Arena")
	assert_true(text.contains("--arena="), "contrato: perf.ps1 nao repassa --arena=<id> ao jogo")
	var budget: Variant = JSON.parse_string(FileAccess.get_file_as_string(_repo_path("scripts/perf-budget.json")))
	assert_true(budget is Dictionary and (budget as Dictionary).has("draw_calls_max") and (budget as Dictionary).has("frame_ms_p99_max"),
		"perf-budget.json com draw_calls_max e frame_ms_p99_max")
	assert_true(FileAccess.get_file_as_string(MODE_SCRIPT).contains("from_args"),
		"contrato: o modo Reflexo nao le --arena= da linha de comando (ReflexoArenas.from_args)")
