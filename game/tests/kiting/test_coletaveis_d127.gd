extends "res://tests/_support/contract_test.gd"
## D-127: menos itens no mapa (no maximo metade do que havia: 12 -> 6) com reaparecimento de 60 s
## ou mais; a arma no chao usa o mesmo modelo 3D que a heroina segura na mao (D-120); e as armas
## so caem no mapa quando ja foram liberadas pelas missoes (D-116). Mantem o espalhamento perto
## dela (D-115). Contrato: tests/CONTRATO_coletaveis_kiting.md (secao D-127).
## D-133 (secao D-133 do mesmo contrato): os itens nao ficam mais espalhados nem reaparecem por tempo; caem
## dos inimigos (test_drops_d133.gd, que tambem cobre "so caem armas liberadas" e o teto). Aqui ficam o
## modelo da arma no chao e a troca da arma da mao; as armas entram no chao por `drop_item(id, x, z)`.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/coletaveis_kiting.tres"
const MODELS_DATA: String = "res://data/modelos_itens.tres"
const META: String = "modelo"
const SLOT_NODE: String = "ArmaNaMao"
const MAP_SEED: int = 1001
const FRAME: float = 1.0 / 60.0
const EPS: float = 0.001
## D-127: antes eram 12 pontos; no maximo metade.
const OLD_SPAWNS: int = 12
const MAX_ALLOWED: int = OLD_SPAWNS / 2
const RESPAWN_MIN: float = 60.0
const DEFAULT_WEAPON: String = "jato_agua"
const BUFF_IDS: PackedStringArray = ["velocidade", "recarga", "ataque"]
const WEAPON_IDS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
## Todas liberadas (so o teste decide; o mapa nunca pode passar do teto).
const ALL_UNLOCKED: Array = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
## Tamanho (maior lado, m) do modelo da arma no chao: legivel, nem miudo nem gigante (a lanca da mao
## tem 2,2 m e pode ser reduzida no chao).
const FLOOR_MIN_SIDE: float = 0.3
const FLOOR_MAX_SIDE: float = 1.6
const PICK_SLACK: float = 0.6


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## `unlocked` ausente (null) = nao passa a chave: vale o save (isolado e vazio: so o padrao).
func _mode(unlocked: Variant = null, extra: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]],
		"enemies_passive": true, "map_seed": MAP_SEED, "pickup_lifetime_seconds": 9999.0}
	if unlocked != null:
		full["unlocked_weapons"] = unlocked
	full.merge(extra, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_pickups", "get_player", "get_fog", "is_walkable", "get_ground_height"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	return m


## D-133: solta cada arma de `ids` perto da heroina (6 m, direcoes distintas). Devolve os slots usados.
func _drop_weapons(pk: Node, ids: Variant) -> Array[int]:
	var out: Array[int] = []
	var k: int = 0
	for id: Variant in ids:
		var a: float = TAU * float(k) / 8.0 + 0.3
		k += 1
		var i: int = int(pk.call(&"drop_item", str(id), cos(a) * 7.0, sin(a) * 7.0))
		if i >= 0:
			out.append(i)
	return out


func _pickups(m: Node) -> Node:
	if m == null:
		return null
	var pk: Node = m.call(&"get_pickups") as Node
	if pk == null:
		fail_test("get_pickups() devolveu null")
		return null
	for meth: String in ["get_count", "get_item_id", "get_point", "get_visual", "is_available",
			"get_active_count", "drop_item"]:
		if not need_method(pk, meth):
			return null
	return pk


func _data() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("falta %s" % DATA)
		return null
	return load(DATA)


func _models() -> Resource:
	if not ResourceLoader.exists(MODELS_DATA):
		fail_test("falta %s" % MODELS_DATA)
		return null
	var r: Resource = load(MODELS_DATA)
	if r == null or not need_method(r, "get_weapon"):
		return null
	return r


func _ids(pk: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for i: int in int(pk.call(&"get_count")):
		out.append(str(pk.call(&"get_item_id", i)))
	return out


## Indices dos itens que sao armas.
func _weapon_indices(pk: Node) -> Array[int]:
	var out: Array[int] = []
	for i: int in int(pk.call(&"get_count")):
		if WEAPON_IDS.has(str(pk.call(&"get_item_id", i))):
			out.append(i)
	return out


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


## Maior lado (m) do modelo `mn`, no espaco dele, vezes a escala global do no.
static func _longest_side(mn: Node3D) -> float:
	var inv: Transform3D = mn.global_transform.affine_inverse()
	var box: AABB
	var first: bool = true
	for mi: MeshInstance3D in _meshes(mn):
		if mi.mesh == null:
			continue
		var b: AABB = inv * mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return 0.0
	var s: Vector3 = mn.global_transform.basis.get_scale()
	return maxf(box.size.x * s.x, maxf(box.size.y * s.y, box.size.z * s.z))


func _place(m: Node, p: Node3D, x: float, z: float) -> void:
	p.call(&"stop")
	p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	p.reset_physics_interpolation()


func _collect(m: Node, pk: Node, p: Node3D, i: int) -> bool:
	var q: Vector3 = pk.call(&"get_point", i) as Vector3
	_place(m, p, q.x, q.z)
	for k: int in 3:
		await get_tree().physics_frame
		if not bool(pk.call(&"is_available", i)):
			return true
	return false


static func _ground(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# === dados =====================================================================================

func test_dados_menos_itens() -> void:
	var d: Resource = _data()
	if d == null or not need_prop(d, "max_items"):
		return
	var cap: int = int(d.get("max_items"))
	assert_between(cap, 1, MAX_ALLOWED, "D-127: max_items (teto de itens ao mesmo tempo) em [1, %d]" % MAX_ALLOWED)
	# D-133: nao ha mais pontos fixos (spawns vazio) nem respawn_seconds (ver test_drops_d133.gd).
	var seen: Dictionary = {}
	for v: Variant in d.get("items") as Array:
		seen[str((v as Resource).get("id"))] = true
	for id: String in BUFF_IDS:
		assert_true(seen.has(id), "os aprimoramentos continuam entre os itens: %s" % id)


func test_dados_so_ha_armas_do_arsenal_nos_itens() -> void:
	var d: Resource = _data()
	if d == null:
		return
	for v: Variant in d.get("items") as Array:
		var id: String = str((v as Resource).get("id"))
		assert_true(BUFF_IDS.has(id) or WEAPON_IDS.has(id), "item so de aprimoramento ou arma do arsenal: %s" % id)


# === teto e armas liberadas ==============================================================================

# === reaparecimento ==========================================================================================

# === modelo da arma no chao = modelo da mao ====================================================================

func test_arma_no_chao_usa_o_modelo_da_mao() -> void:
	var models: Resource = _models()
	var m: Node = await _mode(ALL_UNLOCKED)
	var pk: Node = _pickups(m)
	if models == null or pk == null:
		return
	var weapons: Array[int] = _drop_weapons(pk, WEAPON_IDS.slice(1))
	await _step(2)
	assert_gt(weapons.size(), 0, "ha arma no mapa para conferir")
	var player: Node = m.call(&"get_player") as Node
	var slot: Node = player.find_child(SLOT_NODE, true, false)
	for i: int in weapons:
		var id: String = str(pk.call(&"get_item_id", i))
		var entry: Dictionary = models.call(&"get_weapon", id) as Dictionary
		var vis: Node3D = pk.call(&"get_visual", i) as Node3D
		var mn: Node3D = _model_node(vis)
		assert_not_null(mn, "%s: o visual tem um no com meta '%s'" % [id, META])
		if mn == null:
			continue
		assert_eq(str(mn.get_meta(META)), str(entry.get("scene", "")),
				"%s: o meta e o caminho da cena que a mao usa (modelos_itens.tres)" % id)
		assert_false(player.is_ancestor_of(mn), "%s: o modelo do chao e uma instancia propria, nao o da mao" % id)
		assert_ne(mn.name, &"Ring", "o modelo nao e o anel")
		assert_ne(mn.name, &"Halo", "o modelo nao e o brilho")
		var meshes: Array[MeshInstance3D] = _meshes(mn)
		assert_gt(meshes.size(), 0, "%s: o modelo tem malha" % id)
		for mi: MeshInstance3D in meshes:
			assert_false(mi.mesh is PrimitiveMesh, "%s: nada de forma primitiva no lugar da arma" % id)
		# A mesma malha importada que a heroina segura (cena carregada uma vez, recursos compartilhados).
		if slot != null:
			var hand: Node = null
			for c: Node in slot.get_children():
				if str(c.get_meta("arma", "")) == id:
					hand = c
			if hand == null:
				fail_test("%s: a mao nao tem o modelo desta arma" % id)
			else:
				var hand_meshes: Array[MeshInstance3D] = _meshes(hand)
				if hand_meshes.size() > 0 and meshes.size() > 0:
					assert_eq(meshes[0].mesh, hand_meshes[0].mesh, "%s: mesma malha da mao" % id)
		var side: float = _longest_side(mn)
		assert_between(side, FLOOR_MIN_SIDE, FLOOR_MAX_SIDE, "%s: tamanho no chao (maior lado %.2f m)" % [id, side])


func test_arma_no_chao_mantem_anel_e_brilho() -> void:
	var m: Node = await _mode(ALL_UNLOCKED)
	var pk: Node = _pickups(m)
	if pk == null:
		return
	_drop_weapons(pk, WEAPON_IDS.slice(1))
	await _step(2)
	for i: int in _weapon_indices(pk):
		var id: String = str(pk.call(&"get_item_id", i))
		var vis: Node3D = pk.call(&"get_visual", i) as Node3D
		var ring: MeshInstance3D = vis.find_child("Ring", true, false) as MeshInstance3D
		assert_not_null(ring, "%s: anel no chao" % id)
		if ring != null:
			assert_true(ring.mesh is TorusMesh, "%s: o anel e um toro" % id)
			var mat: BaseMaterial3D = ring.material_override as BaseMaterial3D
			assert_true(mat != null and mat.emission_enabled, "%s: o anel brilha" % id)
		assert_not_null(vis.find_child("Halo", true, false), "%s: brilho (Halo)" % id)


func test_arma_no_chao_em_pool_sem_nos_novos() -> void:
	var m: Node = await _mode(ALL_UNLOCKED)
	var pk: Node = _pickups(m)
	var p: Node3D = m.call(&"get_player") as Node3D if m != null else null
	if pk == null or p == null:
		return
	p.call(&"grant_invulnerability", 3600.0)
	var weapons: Array[int] = _drop_weapons(pk, ["arco_longo"])
	await _step(2)
	if weapons.is_empty():
		fail_test("nenhuma arma caiu com todas liberadas")
		return
	var i: int = weapons[0]
	var vis: Node3D = pk.call(&"get_visual", i) as Node3D
	var mn: Node3D = _model_node(vis)
	if mn == null:
		fail_test("sem no 'modelo' na arma %d" % i)
		return
	var model_id: int = mn.get_instance_id()
	var nodes_before: int = pk.find_children("*", "", true, false).size()
	assert_true(await _collect(m, pk, p, i), "coletou a arma")
	_place(m, p, 40.0, 40.0)
	var j: int = int(pk.call(&"drop_item", "arco_longo", 8.0, 8.0))
	assert_gte(j, 0, "a arma caiu de novo")
	await _step(5)
	assert_true(bool(pk.call(&"is_available", j)), "a arma esta no chao de novo")
	assert_eq(pk.find_children("*", "", true, false).size(), nodes_before, "coletar e soltar nao cria nem apaga nos")
	assert_eq(_model_node(pk.call(&"get_visual", j) as Node3D).get_instance_id(), model_id, "o mesmo no do modelo (pool)")


# === pegar a arma troca a da mao ===============================================================================

func test_pegar_arma_do_mapa_troca_a_arma_da_mao() -> void:
	var m: Node = await _mode(["jato_agua", "arco_longo"])
	var pk: Node = _pickups(m)
	var p: Node3D = m.call(&"get_player") as Node3D if m != null else null
	if pk == null or p == null or not need_method(p, "get_weapon_id"):
		return
	p.call(&"grant_invulnerability", 3600.0)
	assert_eq(int(pk.call(&"drop_item", "besta_rapida", 6.0, 6.0)), -1, "arma nao liberada nao cai (D-127)")
	var i: int = int(pk.call(&"drop_item", "arco_longo", 6.0, -6.0))
	if i < 0:
		fail_test("o Arco Longo esta liberado e devia cair")
		return
	assert_eq(str(p.call(&"get_weapon_id")), DEFAULT_WEAPON, "comeca com a arma padrao")
	assert_true(await _collect(m, pk, p, i), "coletou o Arco Longo")
	assert_eq(str(p.call(&"get_weapon_id")), "arco_longo", "pegar a arma do mapa troca a da mao")
	var ev: Array[Dictionary] = Log.find("pickup", "weapon_change")
	assert_eq(ev.size(), 1, "log pickup/weapon_change uma vez")
	if ev.size() > 0:
		assert_eq(str((ev[0]["data"] as Dictionary).get("to", "")), "arco_longo", "weapon_change.to")
	var slot: Node = p.find_child(SLOT_NODE, true, false)
	if slot != null:
		assert_eq(str(slot.get_meta("arma", "")), "arco_longo", "a mao mostra o modelo do Arco Longo")