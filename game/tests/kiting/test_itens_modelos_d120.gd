extends "res://tests/_support/contract_test.gd"
## D-120: os aprimoramentos do mapa deixam de ser losangos brilhantes e viram modelos CC0
## (velocidade = pocao azul, recarga = ampulheta/pergaminho/livro, furia = pocao vermelha),
## mantendo o anel, o brilho e o giro/flutuar. Contrato: tests/CONTRATO_modelos_d120.md.
## D-133: nada existe no mapa no inicio (itens so caem de inimigos); o helper _mode solta os 3 aprimoramentos
## com KitingPickups.drop_item (vida longa) e so entao os testes conferem modelo, anel, brilho e giro.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const MODELS_DATA: String = "res://data/modelos_itens.tres"
const ITEMS_DIR: String = "res://assets/itens/"
const META: String = "modelo"
const MAP_SEED: int = 1001
const BUFF_IDS: PackedStringArray = ["velocidade", "recarga", "ataque"]
const MAX_TRIS: int = 2500
const MAX_SURFACES: int = 4


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _mode() -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]],
			"enemies_passive": true, "map_seed": MAP_SEED, "pickup_lifetime_seconds": 9999.0})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_pickups", "get_player", "get_fog", "is_walkable", "get_ground_height"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	# D-133: os itens so existem depois de cair; solta os 3 perto da heroina (7 m, 3 direcoes).
	var pk: Node = m.call(&"get_pickups") as Node
	if pk == null or not need_method(pk, "drop_item"):
		return null
	var k: int = 0
	for id: String in BUFF_IDS:
		var a: float = TAU * float(k) / 3.0 + 0.4
		k += 1
		if int(pk.call(&"drop_item", id, cos(a) * 7.0, sin(a) * 7.0)) < 0:
			fail_test("D-133: drop_item('%s') devolveu -1 com o chao vazio" % id)
			return null
	await _step(2)
	return m


func _pickups(m: Node) -> Node:
	if m == null:
		return null
	var pk: Node = m.call(&"get_pickups") as Node
	if pk == null:
		fail_test("get_pickups() devolveu null")
		return null
	for meth: String in ["get_count", "get_item_id", "get_point", "get_visual"]:
		if not need_method(pk, meth):
			return null
	return pk


func _index_of(pk: Node, id: String) -> int:
	for i: int in int(pk.call(&"get_count")):
		if str(pk.call(&"get_item_id", i)) == id:
			return i
	fail_test("nenhum item '%s' no mapa" % id)
	return -1


## O no com o meta "modelo" dentro do visual (ou null).
func _model_node(vis: Node) -> Node3D:
	if vis.has_meta(META):
		return vis as Node3D
	for n: Node in vis.find_children("*", "Node3D", true, false):
		if n.has_meta(META):
			return n as Node3D
	return null


static func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		out.append(c as MeshInstance3D)
	return out


func _models_data() -> Resource:
	if not ResourceLoader.exists(MODELS_DATA):
		fail_test("contrato D-120: falta %s" % MODELS_DATA)
		return null
	var r: Resource = load(MODELS_DATA)
	if r == null or not need_method(r, "get_item"):
		return null
	return r


func _stand_in_sight(m: Node, p: Node3D, q: Vector3) -> bool:
	var fog: Node = m.call(&"get_fog") as Node
	for dist: float in [3.0, 4.0, 5.0, 6.0]:
		for k: int in 16:
			var a: float = TAU * float(k) / 16.0
			var x: float = q.x + cos(a) * dist
			var z: float = q.z + sin(a) * dist
			if not bool(m.call(&"is_walkable", x, z)):
				continue
			p.call(&"stop")
			p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
			fog.call(&"refresh")
			if bool(fog.call(&"is_point_visible", q.x, q.z)):
				return true
	return false


func test_cada_aprimoramento_tem_modelo_dos_pacotes_cc0() -> void:
	var r: Resource = _models_data()
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	if r == null or pk == null:
		return
	var seen: Dictionary = {}
	for id: String in BUFF_IDS:
		var i: int = _index_of(pk, id)
		if i < 0:
			continue
		var vis: Node3D = pk.call(&"get_visual", i) as Node3D
		var mn: Node3D = _model_node(vis)
		assert_not_null(mn, "%s: o visual tem um no com meta '%s' (modelo 3D)" % [id, META])
		if mn == null:
			continue
		var path: String = str(mn.get_meta(META))
		assert_true(path.begins_with(ITEMS_DIR), "%s: modelo em %s (%s)" % [id, ITEMS_DIR, path])
		assert_true(ResourceLoader.exists(path), "%s: o modelo existe" % id)
		var e: Dictionary = r.call(&"get_item", id) as Dictionary
		assert_eq(path, str(e.get("scene", "")), "%s: o meta bate com o mapeamento em dados" % id)
		assert_false(seen.has(path), "%s: cada aprimoramento tem modelo proprio" % id)
		seen[path] = true
		assert_ne(mn.name, &"Ring", "o modelo nao e o anel")
		assert_ne(mn.name, &"Halo", "o modelo nao e o brilho")
		var meshes: Array[MeshInstance3D] = _meshes(mn)
		assert_gt(meshes.size(), 0, "%s: o modelo tem malha" % id)
		var tris: int = 0
		var surfaces: int = 0
		for mi: MeshInstance3D in meshes:
			assert_false(mi.mesh is PrimitiveMesh, "%s: nada de forma primitiva no lugar do modelo" % id)
			if mi.mesh != null:
				tris += mi.mesh.get_faces().size() / 3
				surfaces += mi.mesh.get_surface_count()
		assert_lte(tris, MAX_TRIS, "%s: triangulos" % id)
		assert_lte(surfaces, MAX_SURFACES, "%s: superficies" % id)
	assert_eq(seen.size(), 3, "3 modelos diferentes")


func test_visual_mantem_anel_e_brilho() -> void:
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	if pk == null:
		return
	for id: String in BUFF_IDS:
		var i: int = _index_of(pk, id)
		if i < 0:
			continue
		var vis: Node3D = pk.call(&"get_visual", i) as Node3D
		var ring: MeshInstance3D = vis.find_child("Ring", true, false) as MeshInstance3D
		assert_not_null(ring, "%s: anel no chao" % id)
		if ring != null:
			assert_true(ring.mesh is TorusMesh, "%s: o anel e um toro" % id)
			var mat: BaseMaterial3D = ring.material_override as BaseMaterial3D
			assert_true(mat != null and mat.emission_enabled, "%s: o anel brilha (emissivo)" % id)
		assert_not_null(vis.find_child("Halo", true, false), "%s: brilho (Halo)" % id)


func test_modelo_gira_ou_flutua_quando_visto() -> void:
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	var p: Node3D = m.call(&"get_player") as Node3D if m != null else null
	if pk == null or p == null:
		return
	for id: String in BUFF_IDS:
		var i: int = _index_of(pk, id)
		if i < 0:
			continue
		var vis: Node3D = pk.call(&"get_visual", i) as Node3D
		var mn: Node3D = _model_node(vis)
		if mn == null:
			fail_test("%s: sem no 'modelo'" % id)
			continue
		var q: Vector3 = pk.call(&"get_point", i) as Vector3
		if not _stand_in_sight(m, p, q):
			fail_test("%s: nao achou ponto de onde ver o item" % id)
			continue
		await _step(2)
		var t0: Transform3D = mn.global_transform
		await _step(20)
		var t1: Transform3D = mn.global_transform
		assert_true(t1.origin.distance_to(t0.origin) > 0.005 or not t1.basis.is_equal_approx(t0.basis),
				"%s: o modelo gira/flutua" % id)
		assert_true(vis.is_visible_in_tree(), "%s: aparece dentro da visao" % id)
