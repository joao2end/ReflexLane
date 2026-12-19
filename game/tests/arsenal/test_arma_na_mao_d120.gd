extends "res://tests/_support/arsenal.gd"
## D-120: a heroina segura na mao o modelo 3D da arma equipada (BoneAttachment3D no osso hand_r,
## no "ArmaNaMao" com meta "arma"), em pool, e o mapeamento arma -> modelo vive em dados.
## Creditos CC0 dos pacotes. Contrato: tests/CONTRATO_modelos_d120.md.
## Os testes nao leem art/vendor/<pacote> (os zips nao vao para o git); so o LEIA-ME de creditos.

const MODELS_DATA: String = "res://data/modelos_itens.tres"
const MODELS_SCRIPT: String = "res://src/core/item_models.gd"
const PICKUPS_DATA: String = "res://data/coletaveis_kiting.tres"
const SLOT_NODE: String = "ArmaNaMao"
const HAND_BONE: String = "hand_r"
const WEAPONS_DIR: String = "res://assets/armas/"
const ITEMS_DIR: String = "res://assets/itens/"
const BUFF_IDS: PackedStringArray = ["velocidade", "recarga", "ataque"]
const MAX_TRIS: int = 2500
const MAX_SURFACES: int = 4
const MAX_MATERIALS: int = 3
const MIN_SIDE: float = 0.15
const DEFAULT_MAX_SIDE: float = 1.6
const MAX_SIDE: Dictionary = {"lanca_geada": 2.2, "jato_agua": 2.2, "padrao": 2.2, "canhao_mare": 0.9,
	"disco_bumerangue": 0.8, "orbe_ricochete": 0.5}
const ITEM_MIN_SIDE: float = 0.3
const ITEM_MAX_SIDE: float = 1.4
const BOX_XZ: float = 2.0
const BOX_Y_MIN: float = -0.1
const BOX_Y_MAX: float = 2.7
const HAND_MAX_DIST: float = 1.2
## id -> palavras (qualquer uma, minusculas) que o caminho da cena contem.
const HINTS: Dictionary = {
	"jato_agua": ["staff", "wand", "cajado"],
	"arco_longo": ["bow_wooden"],
	"besta_rapida": ["bow"],
	"canhao_mare": ["cannon"],
	"disco_bumerangue": ["shield"],
	"orbe_ricochete": ["orb", "gem", "crystal", "sphere"],
	"lanca_geada": ["spear"],
	# D-163 (2026-12-19): as melhorias viram o objeto do efeito (bota/pena, lamina/pedra de amolar,
	# ampulheta) no lugar das pocoes; livro/pergaminho fica para os tomos. Antes: potion / hourglass,
	# scroll, book / potion. Mesmas palavras de tests/_support/drops_d163.gd (UPGRADE_HINTS).
	"velocidade": ["boot", "bota", "feather", "pena", "wing", "asa"],
	"recarga": ["hourglass", "ampulheta"],
	"ataque": ["whetstone", "amolar", "blade", "lamina", "sword", "espada", "dagger", "adaga"],
}
const LEIAME_REL: String = "../art/vendor/quaternius/LEIA-ME.md"
const CREDITS: String = "res://assets/CREDITOS.md"
const SHA_WEAPONS: String = "546d6e168d71cc3ea0c5d388a7834658619ac2ace8be960050e5fb1dbd344a2a"
const SHA_MEGAKIT: String = "8b6f7e806d222e585478f0e1bdc6b271bbc7bc6f84dd6af8ca703a7c64f0cb1e"


# === helpers ==========================================================================

func _models() -> Resource:
	need_script(MODELS_SCRIPT)
	if not ResourceLoader.exists(MODELS_DATA):
		fail_test("contrato D-120: falta o recurso %s" % MODELS_DATA)
		return null
	var r: Resource = load(MODELS_DATA)
	if r == null:
		fail_test("contrato D-120: %s nao carregou" % MODELS_DATA)
		return null
	for prop: String in ["hand_bone", "weapons", "items"]:
		if not need_prop(r, prop):
			return null
	for meth: String in ["get_weapon", "get_item"]:
		if not need_method(r, meth):
			return null
	return r


func _entry(r: Resource, id: String) -> Dictionary:
	if WEAPON_IDS.has(id) or id == "padrao":
		return r.call(&"get_weapon", id) as Dictionary
	return r.call(&"get_item", id) as Dictionary


## Arma como item para equip_weapon: arsenal (D-116) se existir, senao os coletaveis de hoje.
func _weapon_item(id: String) -> Resource:
	if ResourceLoader.exists(ARSENAL):
		var a: Resource = load(ARSENAL)
		if a != null and a.has_method("get_weapon"):
			return a.call(&"get_weapon", id) as Resource
	var d: Resource = load(PICKUPS_DATA)
	if d != null:
		for v: Variant in d.get("items") as Array:
			var it: Resource = v as Resource
			if it != null and str(it.get("id")) == id:
				return it
	fail_test("nao achei o item da arma '%s'" % id)
	return null


func _kiting(cfg: Dictionary = {}) -> Node:
	var m: Node = await arsenal_mode(cfg)
	if m == null or not need_method(m, "get_player"):
		return null
	return m


func _slot(p: Node) -> Node3D:
	var s: Node3D = p.find_child(SLOT_NODE, true, false) as Node3D
	if s == null:
		fail_test("contrato D-120: a heroina nao tem o no '%s'" % SLOT_NODE)
	return s


static func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		out.append(c as MeshInstance3D)
	return out


static func _tris(n: Node) -> int:
	var t: int = 0
	for mi: MeshInstance3D in _meshes(n):
		if mi.mesh != null:
			t += mi.mesh.get_faces().size() / 3
	return t


static func _surfaces(n: Node) -> int:
	var s: int = 0
	for mi: MeshInstance3D in _meshes(n):
		if mi.mesh != null:
			s += mi.mesh.get_surface_count()
	return s


static func _material_count(n: Node) -> int:
	var seen: Dictionary = {}
	for mi: MeshInstance3D in _meshes(n):
		if mi.mesh == null:
			continue
		for k: int in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(k)
			seen[mat.get_instance_id() if mat != null else 0] = true
	return seen.size()


static func _has_primitive(n: Node) -> bool:
	for mi: MeshInstance3D in _meshes(n):
		if mi.mesh is PrimitiveMesh:
			return true
	return false


## AABB em coordenadas do proprio modelo (sem a transformacao da raiz).
static func _local_aabb(root: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for mi: MeshInstance3D in _meshes(root):
		if mi.mesh == null:
			continue
		var t: Transform3D = Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != root:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b: AABB = t * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static func _global_aabb(root: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for mi: MeshInstance3D in _meshes(root):
		if mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _longest_side(scene_path: String, scale: float) -> float:
	var ps: PackedScene = load(scene_path) as PackedScene
	if ps == null:
		return -1.0
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return -1.0
	var size: Vector3 = _local_aabb(inst).size
	inst.free()
	return maxf(size.x, maxf(size.y, size.z)) * scale


## Os filhos do slot com meta "arma" que estao visiveis.
func _visible_models(slot: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c: Node in slot.get_children():
		var n: Node3D = c as Node3D
		if n != null and n.visible and n.has_meta("arma"):
			out.append(n)
	return out


func _count_nodes(root: Node) -> Dictionary:
	var ids: Dictionary = {}
	ids[root.get_instance_id()] = true
	for n: Node in root.find_children("*", "", true, false):
		ids[n.get_instance_id()] = true
	return ids


func _has_hint(id: String, path: String) -> bool:
	var low: String = path.to_lower()
	for w: String in HINTS[id]:
		if low.contains(w):
			return true
	return false


# === dados =============================================================================

func test_mapeamento_das_7_armas_em_dados() -> void:
	var r: Resource = _models()
	if r == null:
		return
	assert_eq(str(r.get("hand_bone")), HAND_BONE, "osso da mao direita")
	var seen: Dictionary = {}
	for id: String in WEAPON_IDS:
		var e: Dictionary = _entry(r, id)
		assert_false(e.is_empty(), "%s: tem entrada no mapeamento" % id)
		if e.is_empty():
			continue
		var path: String = str(e.get("scene", ""))
		assert_true(path.begins_with(WEAPONS_DIR), "%s: cena em %s (%s)" % [id, WEAPONS_DIR, path])
		assert_true(ResourceLoader.exists(path), "%s: a cena existe" % id)
		assert_true(load(path) is PackedScene, "%s: a cena carrega" % id)
		var sc: float = float(e.get("scale", 0.0))
		assert_true(sc > 0.0 and sc <= 3.0, "%s: scale em (0, 3]" % id)
		assert_true(_has_hint(id, path), "%s: o caminho lembra o modelo (%s)" % [id, path])
		assert_false(seen.has(path), "%s: caminho repetido %s" % [id, path])
		seen[path] = true
	var padrao: Dictionary = _entry(r, "padrao")
	if not padrao.is_empty():
		assert_eq(str(padrao.get("scene", "")), str(_entry(r, "jato_agua").get("scene", "")), "padrao = jato_agua (cajado)")


func test_mapeamento_dos_3_aprimoramentos_em_dados() -> void:
	var r: Resource = _models()
	if r == null:
		return
	var seen: Dictionary = {}
	for id: String in BUFF_IDS:
		var e: Dictionary = _entry(r, id)
		assert_false(e.is_empty(), "%s: tem entrada" % id)
		if e.is_empty():
			continue
		var path: String = str(e.get("scene", ""))
		assert_true(path.begins_with(ITEMS_DIR), "%s: cena em %s (%s)" % [id, ITEMS_DIR, path])
		assert_true(ResourceLoader.exists(path) and load(path) is PackedScene, "%s: a cena existe e carrega" % id)
		assert_true(_has_hint(id, path), "%s: o caminho lembra o modelo (%s)" % [id, path])
		assert_false(seen.has(path), "%s: modelo repetido %s" % [id, path])
		seen[path] = true


func test_modelos_dentro_do_orcamento_estatico() -> void:
	var r: Resource = _models()
	if r == null:
		return
	var ids: PackedStringArray = PackedStringArray(WEAPON_IDS)
	ids.append_array(BUFF_IDS)
	for id: String in ids:
		var e: Dictionary = _entry(r, id)
		if e.is_empty():
			fail_test("%s: sem entrada no mapeamento" % id)
			continue
		var path: String = str(e.get("scene", ""))
		var ps: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
		if ps == null:
			fail_test("%s: cena %s nao carrega" % [id, path])
			continue
		var inst: Node3D = ps.instantiate() as Node3D
		var tris: int = _tris(inst)
		var surfaces: int = _surfaces(inst)
		var mats: int = _material_count(inst)
		var prim: bool = _has_primitive(inst)
		inst.free()
		assert_true(tris > 0, "%s: tem malha" % id)
		assert_lte(tris, MAX_TRIS, "%s: triangulos" % id)
		assert_lte(surfaces, MAX_SURFACES, "%s: superficies (draw calls)" % id)
		assert_lte(mats, MAX_MATERIALS, "%s: materiais" % id)
		assert_false(prim, "%s: sem forma primitiva do Godot (so modelos CC0 importados)" % id)
		var side: float = _longest_side(path, float(e.get("scale", 1.0)))
		if BUFF_IDS.has(id):
			assert_between(side, ITEM_MIN_SIDE, ITEM_MAX_SIDE, "%s: maior lado (m)" % id)
		else:
			assert_between(side, MIN_SIDE, float(MAX_SIDE.get(id, DEFAULT_MAX_SIDE)), "%s: maior lado (m)" % id)


# === arma na mao ======================================================================

func test_heroina_tem_arma_na_mao_presa_ao_osso_da_mao() -> void:
	var m: Node = await _kiting()
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var slot: Node3D = _slot(p)
	if slot == null:
		return
	var att: BoneAttachment3D = null
	var n: Node = slot.get_parent()
	while n != null and n != p:
		if n is BoneAttachment3D:
			att = n as BoneAttachment3D
			break
		n = n.get_parent()
	assert_not_null(att, "ArmaNaMao fica sob um BoneAttachment3D")
	if att == null:
		return
	assert_eq(str(att.bone_name), HAND_BONE, "o osso e a mao direita")
	assert_true(att.get_parent() is Skeleton3D, "o BoneAttachment3D e filho do Skeleton3D da heroina")
	assert_eq(p.find_children(SLOT_NODE, "", true, false).size(), 1, "um unico ArmaNaMao")
	assert_eq(str(slot.get_meta("arma", "")), str(p.call(&"get_weapon_id")), "meta arma = arma equipada (padrao no inicio)")
	var r: Resource = _models()
	if r != null:
		assert_false(_entry(r, str(p.call(&"get_weapon_id"))).is_empty(), "a arma inicial tem modelo no mapeamento")
	var vis: Array[Node3D] = _visible_models(slot)
	assert_eq(vis.size(), 1, "exatamente 1 modelo de arma visivel")
	if vis.size() == 1:
		assert_eq(str(vis[0].get_meta("arma")), str(p.call(&"get_weapon_id")), "o modelo visivel e o da arma equipada")


func test_trocar_com_equip_weapon_troca_o_modelo() -> void:
	var m: Node = await _kiting()
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var slot: Node3D = _slot(p)
	if slot == null:
		return
	var seen: Dictionary = {}
	for id: String in ["arco_longo", "besta_rapida", "canhao_mare"]:
		var it: Resource = _weapon_item(id)
		if it == null:
			return
		p.call(&"equip_weapon", it)
		assert_eq(str(slot.get_meta("arma", "")), id, "%s: meta arma" % id)
		var vis: Array[Node3D] = _visible_models(slot)
		assert_eq(vis.size(), 1, "%s: so 1 modelo visivel" % id)
		if vis.size() == 1:
			assert_eq(str(vis[0].get_meta("arma")), id, "%s: o modelo visivel e o dela" % id)
			assert_true(vis[0].is_visible_in_tree(), "%s: visivel na arvore" % id)
			seen[vis[0].get_instance_id()] = true
	assert_eq(seen.size(), 3, "cada arma tem o proprio modelo")
	p.call(&"equip_weapon", null)
	assert_eq(str(slot.get_meta("arma", "")), str(p.call(&"get_weapon_id")), "arma padrao de volta: meta acompanha")
	assert_ne(str(slot.get_meta("arma", "")), "canhao_mare", "o canhao saiu da mao")
	assert_eq(_visible_models(slot).size(), 1, "de volta ao padrao: 1 modelo visivel")


func test_trocar_com_select_weapon_da_d116_troca_o_modelo() -> void:
	var m: Node = await _kiting({"weapons": ["arco_longo", "besta_rapida"]})
	if m == null:
		return
	var p: Node3D = hero(m)
	if p == null:
		return
	var slot: Node3D = _slot(p)
	if slot == null:
		return
	assert_eq(str(slot.get_meta("arma", "")), "arco_longo", "arma 1 na mao")
	p.call(&"select_weapon", 1)
	assert_eq(str(slot.get_meta("arma", "")), "besta_rapida", "select_weapon(1): modelo da arma 2")
	await press_key(KEY_1)
	assert_eq(str(slot.get_meta("arma", "")), "arco_longo", "tecla 1: modelo da arma 1")
	var vis: Array[Node3D] = _visible_models(slot)
	assert_eq(vis.size(), 1)
	if vis.size() == 1:
		assert_eq(str(vis[0].get_meta("arma")), "arco_longo")


func test_pool_trocar_nao_cria_nos() -> void:
	var m: Node = await _kiting()
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var slot: Node3D = _slot(p)
	if slot == null:
		return
	var before: Dictionary = _count_nodes(p)
	var pool: int = slot.get_child_count()
	assert_gte(pool, 3, "o pool ja tem os modelos das armas antes de qualquer troca")
	for rep: int in 3:
		for id: String in ["arco_longo", "besta_rapida", "canhao_mare"]:
			var it: Resource = _weapon_item(id)
			if it == null:
				return
			p.call(&"equip_weapon", it)
			await get_tree().physics_frame
	p.call(&"equip_weapon", null)
	await get_tree().physics_frame
	var after: Dictionary = _count_nodes(p)
	assert_eq(after.size(), before.size(), "trocar nao cria nem apaga nos")
	for id: int in before:
		assert_true(after.has(id), "os mesmos nos de antes (pool)")
	assert_eq(slot.get_child_count(), pool, "o pool nao muda de tamanho")


func test_arma_na_mao_cabe_no_orcamento_e_fica_perto_da_mao() -> void:
	var m: Node = await _kiting()
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var slot: Node3D = _slot(p)
	if slot == null:
		return
	var skel: Skeleton3D = p.find_child("Skeleton3D", true, false) as Skeleton3D
	assert_not_null(skel, "a heroina tem Skeleton3D")
	if skel == null:
		return
	var bone: int = skel.find_bone(HAND_BONE)
	assert_true(bone >= 0, "osso %s existe" % HAND_BONE)
	for id: String in ["arco_longo", "besta_rapida", "canhao_mare"]:
		var it: Resource = _weapon_item(id)
		if it == null:
			return
		p.call(&"equip_weapon", it)
		await step(2)
		var vis: Array[Node3D] = _visible_models(slot)
		if vis.size() != 1:
			fail_test("%s: esperava 1 modelo visivel" % id)
			continue
		var box: AABB = _global_aabb(vis[0])
		assert_gt(box.size.length(), 0.0, "%s: o modelo tem geometria" % id)
		var rel_min: Vector3 = box.position - p.global_position
		var rel_max: Vector3 = box.end - p.global_position
		assert_true(rel_min.x >= -BOX_XZ and rel_max.x <= BOX_XZ and rel_min.z >= -BOX_XZ and rel_max.z <= BOX_XZ,
				"%s: cabe em x/z da caixa em volta da heroina (%s..%s)" % [id, rel_min, rel_max])
		assert_true(rel_min.y >= BOX_Y_MIN and rel_max.y <= BOX_Y_MAX,
				"%s: cabe na altura (%s..%s)" % [id, rel_min.y, rel_max.y])
		if bone >= 0:
			var hand: Vector3 = skel.global_transform * skel.get_bone_global_pose(bone).origin
			assert_lte(box.get_center().distance_to(hand), HAND_MAX_DIST, "%s: o modelo esta perto da mao" % id)
		assert_lte(_tris(vis[0]), MAX_TRIS, "%s: triangulos do modelo na mao" % id)
		assert_false(_has_primitive(vis[0]), "%s: sem primitivas" % id)


# === creditos =========================================================================

func test_creditos_dos_pacotes_cc0_com_sha256() -> void:
	var leia: String = ProjectSettings.globalize_path("res://").path_join(LEIAME_REL).simplify_path()
	assert_true(FileAccess.file_exists(leia), "existe art/vendor/quaternius/LEIA-ME.md")
	if FileAccess.file_exists(leia):
		var found: Dictionary = {}
		for l: String in FileAccess.get_file_as_string(leia).split("\n"):
			if l.contains("Medieval Weapons"):
				found["w"] = l
			if l.contains("Fantasy Props MegaKit"):
				found["m"] = l
		assert_true(found.has("w"), "LEIA-ME cita Medieval Weapons")
		assert_true(found.has("m"), "LEIA-ME cita Fantasy Props MegaKit")
		if found.has("w"):
			assert_true(str(found["w"]).contains("CC0") and str(found["w"]).contains(SHA_WEAPONS), "Medieval Weapons: CC0 + sha256")
		if found.has("m"):
			assert_true(str(found["m"]).contains("CC0") and str(found["m"]).contains(SHA_MEGAKIT), "MegaKit: CC0 + sha256")
	assert_true(FileAccess.file_exists(CREDITS), "existe %s" % CREDITS)
	if not FileAccess.file_exists(CREDITS):
		return
	var cred: String = FileAccess.get_file_as_string(CREDITS)
	assert_true(cred.contains("CC0"), "creditos dizem CC0")
	assert_true(cred.contains(SHA_WEAPONS) and cred.contains(SHA_MEGAKIT), "creditos trazem os dois sha256")
	for dir: String in [WEAPONS_DIR, ITEMS_DIR]:
		var d: DirAccess = DirAccess.open(dir)
		if d == null:
			fail_test("falta a pasta %s" % dir)
			continue
		var count: int = 0
		for f: String in d.get_files():
			if f.ends_with(".glb"):
				count += 1
				var line: String = ""
				for l: String in cred.split("\n"):
					if l.contains(f):
						line = l
				assert_ne(line, "", "%s: citado nos creditos" % f)
				assert_true(line.contains("CC0") and (line.contains("Medieval Weapons") or line.contains("Fantasy Props MegaKit")
						or line.contains("Kenney Tower Defense Kit")), "%s: pacote de origem + CC0" % f)
		assert_gt(count, 0, "%s tem .glb" % dir)
