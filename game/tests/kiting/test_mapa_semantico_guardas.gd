extends "res://tests/_support/contract_test.gd"
## D-107, guardas (verdes antes e depois da implementacao): o mapa semantico muda so como o
## Kiting e composto e mostrado. A geometria de jogo (andavel, alturas, celulas que bloqueiam a
## visao, colisao de parede da camada 2) fica identica ao instantaneo tirado do main antes da
## D-107 (tests/kiting/fixtures/mapa_kiting_pre_d107.json), para manter o treino e o
## balanceamento (D-055/D-064). O Reflexo continua sem natureza nem gerador semantico (D-103).
## Contrato: tests/CONTRATO_mapa_semantico.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO_SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const REFLEXO_DIR: String = "res://src/modes/reflexo"
const SNAPSHOT: String = "res://tests/kiting/fixtures/mapa_kiting_pre_d107.json"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const LAYOUT: String = "res://data/terreno/layouts/kiting_futurista.json"
const MAP_SCRIPT: String = "res://src/core/terrain_map.gd"
const LAYOUT_BUILDER: String = "res://src/core/terrain_builder.gd"
const WALL_LAYER: int = 2
const HEIGHT_TOL: float = 0.02
const MAP_SEED: int = 1001
const FORBIDDEN_IN_REFLEXO: PackedStringArray = ["Chao3D", "Decoracao3D"]


func _snapshot() -> Dictionary:
	if not FileAccess.file_exists(SNAPSHOT):
		fail_test("falta o instantaneo %s" % SNAPSHOT)
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SNAPSHOT))
	return d if d is Dictionary else {}


func _mode() -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": MAP_SEED})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_map_bounds", "is_walkable", "get_ground_height"]:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	return m


## Caixas (mundo) das CollisionShape3D com BoxShape3D de StaticBody3D na camada de parede.
func _wall_boxes(m: Node) -> Array[AABB]:
	var out: Array[AABB] = []
	for n: Node in m.find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = n as StaticBody3D
		if (body.collision_layer & WALL_LAYER) == 0:
			continue
		for c: Node in body.find_children("*", "CollisionShape3D", true, false):
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs.disabled or not (cs.shape is BoxShape3D):
				continue
			var s: Vector3 = (cs.shape as BoxShape3D).size
			var xf: Transform3D = cs.global_transform
			out.append(xf * AABB(-s * 0.5, s))
	return out


func test_andavel_alturas_e_colisao_iguais_a_antes_da_d107() -> void:
	var snap: Dictionary = _snapshot()
	if snap.is_empty():
		return
	var m: Node = await _mode()
	if m == null:
		return
	var sb: Array = snap["bounds"]
	var b: Rect2 = m.call(&"get_map_bounds")
	assert_eq(b, Rect2(float(sb[0]), float(sb[1]), float(sb[2]), float(sb[3])), "mesmos limites do mapa")
	var rr: Array = snap["rect"]
	var rect: Rect2 = Rect2(float(rr[0]), float(rr[1]), float(rr[2]), float(rr[3]))
	var step: float = float(snap["step"])
	var nx: int = int(snap["nx"])
	var nz: int = int(snap["nz"])
	var walk: String = snap["walk"]
	var heights: PackedStringArray = str(snap["heights_cm"]).split(",")
	var col_h: Array = snap["collision_heights"]
	var col: Array = snap["collision"]
	var boxes: Array[AABB] = _wall_boxes(m)
	var walk_diff: int = 0
	var h_diff: int = 0
	var col_diff: int = 0
	var ex_w: String = ""
	var ex_h: String = ""
	var ex_c: String = ""
	var hk: int = 0
	for j: int in nz:
		for i: int in nx:
			var k: int = j * nx + i
			var x: float = rect.position.x + (float(i) + 0.5) * step
			var z: float = rect.position.y + (float(j) + 0.5) * step
			var was: bool = walk[k] == "1"
			var now: bool = bool(m.call(&"is_walkable", x, z))
			if was != now:
				walk_diff += 1
				if ex_w == "":
					ex_w = "(%.2f, %.2f) antes %s, agora %s" % [x, z, was, now]
			if was:
				var h0: float = float(heights[hk]) / 100.0
				hk += 1
				if now and absf(float(m.call(&"get_ground_height", x, z)) - h0) > HEIGHT_TOL:
					h_diff += 1
					if ex_h == "":
						ex_h = "(%.2f, %.2f) antes %.2f, agora %.2f" % [x, z, h0, float(m.call(&"get_ground_height", x, z))]
			for c: int in col_h.size():
				var p: Vector3 = Vector3(x, float(col_h[c]), z)
				var inside: bool = false
				for bx: AABB in boxes:
					if bx.has_point(p):
						inside = true
						break
				if inside != (str(col[c])[k] == "1"):
					col_diff += 1
					if ex_c == "":
						ex_c = "%s antes %s, agora %s" % [p, str(col[c])[k] == "1", inside]
	assert_eq(walk_diff, 0, "D-107: geometria de jogo fixa: %d pontos mudaram de andavel (ex.: %s)" % [walk_diff, ex_w])
	assert_eq(h_diff, 0, "D-107: %d pontos mudaram de altura do chao (ex.: %s)" % [h_diff, ex_h])
	assert_eq(col_diff, 0, "D-107: colisao de parede (camada %d) mudou em %d pontos (ex.: %s)" % [WALL_LAYER, col_diff, ex_c])


func test_celulas_que_bloqueiam_a_visao_iguais_a_antes_da_d107() -> void:
	var snap: Dictionary = _snapshot()
	var tm: GDScript = need_script(MAP_SCRIPT)
	var tb: GDScript = need_script(LAYOUT_BUILDER)
	if snap.is_empty() or tm == null or tb == null or not ResourceLoader.exists(LIBRARY):
		return
	var map: RefCounted = tm.call(&"for_layout", tb.call(&"load_layout", LAYOUT), load(LIBRARY)) as RefCounted
	var o: Array = snap["cells_origin"]
	var n: Array = snap["cells_n"]
	var blocked: String = snap["blocked"]
	var diff: int = 0
	var example: String = ""
	for j: int in int(n[1]):
		for i: int in int(n[0]):
			var was: bool = blocked[j * int(n[0]) + i] == "1"
			var now: bool = bool(map.call(&"is_cell_blocked", int(o[0]) + i, int(o[1]) + j))
			if was != now:
				diff += 1
				if example == "":
					example = "celula (%d, %d) antes %s, agora %s" % [int(o[0]) + i, int(o[1]) + j, was, now]
	assert_eq(diff, 0, "D-107: %d celulas mudaram de bloqueio (nevoa/visao, D-075) (ex.: %s)" % [diff, example])


func test_reflexo_sem_chao_semantico_nem_decoracao() -> void:
	var m: Node = spawn_mode(REFLEXO_SCENE, {"elo": "bronze"})
	if m == null:
		return
	await wait_physics_frames(3)
	for name: String in FORBIDDEN_IN_REFLEXO:
		var found: Array[Node] = m.find_children(name, "", true, false)
		assert_eq(found.size(), 0, "D-103/D-107: o Reflexo nao tem %s" % name)
	var dir: DirAccess = DirAccess.open(REFLEXO_DIR)
	assert_not_null(dir, "pasta do Reflexo")
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.ends_with(".gd"):
			var text: String = FileAccess.get_file_as_string(REFLEXO_DIR.path_join(f))
			assert_false(text.contains("SemanticMapGenerator"), "D-107 e so no Kiting: %s nao usa o gerador semantico" % f)
