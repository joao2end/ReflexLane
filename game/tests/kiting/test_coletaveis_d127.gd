extends "res://tests/_support/contract_test.gd"
## D-127: menos itens no mapa (no maximo metade do que havia: 12 -> 6) com reaparecimento de 60 s
## ou mais; a arma no chao usa o mesmo modelo 3D que a heroina segura na mao (D-120); e as armas
## so caem no mapa quando ja foram liberadas pelas missoes (D-116). Mantem o espalhamento perto
## dela (D-115). Contrato: tests/CONTRATO_coletaveis_kiting.md (secao D-127).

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
		"enemies_passive": true, "map_seed": MAP_SEED}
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


func _pickups(m: Node) -> Node:
	if m == null:
		return null
	var pk: Node = m.call(&"get_pickups") as Node
	if pk == null:
		fail_test("get_pickups() devolveu null")
		return null
	for meth: String in ["get_count", "get_item_id", "get_point", "get_visual", "is_available",
			"get_respawn_left"]:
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

func test_dados_menos_itens_e_reaparecimento_lento() -> void:
	var d: Resource = _data()
	if d == null or not need_prop(d, "max_items"):
		return
	var cap: int = int(d.get("max_items"))
	assert_between(cap, 1, MAX_ALLOWED, "D-127: max_items (teto de itens ao mesmo tempo) em [1, %d]" % MAX_ALLOWED)
	var spawns: Array = d.get("spawns") as Array
	assert_lte(spawns.size(), MAX_ALLOWED, "D-127: no maximo metade dos %d pontos de antes" % OLD_SPAWNS)
	assert_lte(spawns.size(), maxi(cap, 0), "os pontos dos dados cabem no teto max_items")
	assert_gte(float(d.get("respawn_seconds")), RESPAWN_MIN, "D-127: reaparece em 60 s ou mais")
	var seen: Dictionary = {}
	for v: Variant in spawns:
		seen[str((v as Dictionary).get("item", ""))] = true
	for id: String in BUFF_IDS:
		assert_true(seen.has(id), "os aprimoramentos continuam no mapa: %s" % id)


func test_dados_so_ha_armas_do_arsenal_nos_pontos() -> void:
	var d: Resource = _data()
	if d == null:
		return
	var ids: Dictionary = {}
	for v: Variant in d.get("items") as Array:
		ids[str((v as Resource).get("id"))] = true
	for v: Variant in d.get("spawns") as Array:
		var id: String = str((v as Dictionary).get("item", ""))
		assert_true(ids.has(id), "ponto com item que existe em items: %s" % id)
		assert_true(BUFF_IDS.has(id) or WEAPON_IDS.has(id), "ponto so de aprimoramento ou arma do arsenal: %s" % id)


# === teto e armas liberadas ==============================================================================

func test_save_novo_so_aprimoramentos_no_mapa() -> void:
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	if pk == null:
		return
	var ids: PackedStringArray = _ids(pk)
	for id: String in ids:
		assert_true(BUFF_IDS.has(id) or id == DEFAULT_WEAPON,
				"D-127/D-116: com o save novo so o padrao esta liberado; '%s' nao pode estar no mapa" % id)
	for id: String in BUFF_IDS:
		assert_true(ids.has(id), "o aprimoramento %s esta no mapa" % id)


func test_so_armas_liberadas_aparecem() -> void:
	var m: Node = await _mode(["jato_agua", "arco_longo", "canhao_mare"])
	var pk: Node = _pickups(m)
	if pk == null:
		return
	var ids: PackedStringArray = _ids(pk)
	var weapons: Array[int] = _weapon_indices(pk)
	for i: int in weapons:
		assert_true(["jato_agua", "arco_longo", "canhao_mare"].has(str(pk.call(&"get_item_id", i))),
				"arma no mapa tem de estar liberada (veio '%s')" % pk.call(&"get_item_id", i))
	assert_false(ids.has("besta_rapida"), "a Besta Rapida nao esta liberada: nao aparece")
	assert_false(ids.has("disco_bumerangue"), "o Disco nao esta liberado: nao aparece")
	assert_false(ids.has("orbe_ricochete"), "o Orbe nao esta liberado: nao aparece")
	assert_false(ids.has("lanca_geada"), "a Lanca nao esta liberada: nao aparece")
	var any_new: bool = ids.has("arco_longo") or ids.has("canhao_mare")
	assert_true(any_new, "com armas liberadas, ao menos uma delas cai no mapa (%s)" % ids)
	for id: String in BUFF_IDS:
		assert_true(ids.has(id), "as armas nao tiram os aprimoramentos do mapa: %s" % id)


func test_teto_de_itens_ao_mesmo_tempo() -> void:
	var d: Resource = _data()
	if d == null or not need_prop(d, "max_items"):
		return
	var cap: int = mini(int(d.get("max_items")), MAX_ALLOWED)
	for unlocked: Variant in [null, ALL_UNLOCKED]:
		var m: Node = await _mode(unlocked)
		var pk: Node = _pickups(m)
		if pk == null:
			return
		var n: int = int(pk.call(&"get_count"))
		assert_lte(n, cap, "D-127: no maximo %d itens no mapa (veio %d, liberadas=%s)" % [cap, n, unlocked])
		assert_gte(n, 3, "ao menos os 3 aprimoramentos")
		m.queue_free()
		await _step(2)


func test_tudo_liberado_ainda_cai_arma_e_ficam_os_aprimoramentos() -> void:
	var m: Node = await _mode(ALL_UNLOCKED)
	var pk: Node = _pickups(m)
	if pk == null:
		return
	var ids: PackedStringArray = _ids(pk)
	assert_gt(_weapon_indices(pk).size(), 0, "com as armas liberadas ao menos uma cai no mapa (%s)" % ids)
	for id: String in BUFF_IDS:
		assert_true(ids.has(id), "o aprimoramento %s continua no mapa" % id)


# === reaparecimento ==========================================================================================

func test_item_coletado_demora_60_s_para_voltar() -> void:
	var d: Resource = _data()
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	var p: Node3D = m.call(&"get_player") as Node3D if m != null else null
	if d == null or pk == null or p == null:
		return
	p.call(&"grant_invulnerability", 3600.0)
	assert_true(await _collect(m, pk, p, 0), "coletou o item 0")
	var left: float = float(pk.call(&"get_respawn_left", 0))
	assert_gte(left, RESPAWN_MIN - 3.0 * FRAME, "D-127: o item so volta em 60 s ou mais (faltam %.2f)" % left)
	assert_almost_eq(left, float(d.get("respawn_seconds")), 3.0 * FRAME, "o tempo vem dos dados")


# === modelo da arma no chao = modelo da mao ====================================================================

func test_arma_no_chao_usa_o_modelo_da_mao() -> void:
	var models: Resource = _models()
	var m: Node = await _mode(ALL_UNLOCKED)
	var pk: Node = _pickups(m)
	if models == null or pk == null:
		return
	var weapons: Array[int] = _weapon_indices(pk)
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
	var m: Node = await _mode(ALL_UNLOCKED, {"pickup_respawn_seconds": 0.4})
	var pk: Node = _pickups(m)
	var p: Node3D = m.call(&"get_player") as Node3D if m != null else null
	if pk == null or p == null:
		return
	var weapons: Array[int] = _weapon_indices(pk)
	if weapons.is_empty():
		fail_test("nenhuma arma no mapa")
		return
	p.call(&"grant_invulnerability", 3600.0)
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
	await get_tree().create_timer(0.8, true, true).timeout
	assert_true(bool(pk.call(&"is_available", i)), "a arma reapareceu")
	assert_eq(pk.find_children("*", "", true, false).size(), nodes_before, "coletar e reaparecer nao cria nem apaga nos")
	assert_eq(_model_node(pk.call(&"get_visual", i) as Node3D).get_instance_id(), model_id, "o mesmo no do modelo (pool)")


# === pegar a arma troca a da mao ===============================================================================

func test_pegar_arma_do_mapa_troca_a_arma_da_mao() -> void:
	var m: Node = await _mode(["jato_agua", "arco_longo"], {"pickup_respawn_seconds": 600.0})
	var pk: Node = _pickups(m)
	var p: Node3D = m.call(&"get_player") as Node3D if m != null else null
	if pk == null or p == null or not need_method(p, "get_weapon_id"):
		return
	p.call(&"grant_invulnerability", 3600.0)
	var ids: PackedStringArray = _ids(pk)
	assert_false(ids.has("besta_rapida") or ids.has("canhao_mare"), "so as armas liberadas no mapa (%s)" % ids)
	var i: int = -1
	for k: int in int(pk.call(&"get_count")):
		if str(pk.call(&"get_item_id", k)) == "arco_longo":
			i = k
	if i < 0:
		fail_test("o Arco Longo esta liberado e devia cair no mapa (%s)" % ids)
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


# === espalhamento (D-115) continua ===================================================================================

func test_armas_no_mapa_seguem_o_espalhamento() -> void:
	var d: Resource = _data()
	var m: Node = await _mode(ALL_UNLOCKED)
	var pk: Node = _pickups(m)
	var p: Node3D = m.call(&"get_player") as Node3D if m != null else null
	if d == null or pk == null or p == null:
		return
	var sd: Vector2 = d.get("scatter_distance")
	var spacing: float = float(d.get("scatter_spacing"))
	var hero: Vector3 = p.global_position
	var n: int = int(pk.call(&"get_count"))
	for i: int in n:
		var q: Vector3 = pk.call(&"get_point", i) as Vector3
		var dist: float = _ground(q, hero)
		assert_between(dist, sd.x - PICK_SLACK, sd.y + PICK_SLACK, "item %d (%s) na faixa de espalhamento" % [i, pk.call(&"get_item_id", i)])
		assert_true(bool(m.call(&"is_walkable", q.x, q.z)), "item %d em chao andavel" % i)
		for j: int in range(i + 1, n):
			var r: Vector3 = pk.call(&"get_point", j) as Vector3
			assert_gte(_ground(q, r), spacing - 0.01, "itens %d e %d afastados" % [i, j])
