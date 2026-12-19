extends "res://tests/_support/armadura_vestida_d159.gd"
## D-159: a heroina veste a armadura equipada. Cada armadura do arsenal (D-116) tem um conjunto de
## pecas presas aos ossos dela (BoneAttachment3D ou malha skinned no mesmo esqueleto), montado uma
## vez (pool, como a arma da D-120); trocar a armadura so troca a visibilidade. As pecas seguem as
## animacoes, nao cobrem a arma nem a boca dela (D-120/D-126), ficam abaixo da barra de vida, tem
## silhueta e cor distintas entre as 4 armaduras e herdam o contorno/flash (D-104/D-143) e a
## invisibilidade com materiais pre-aquecidos (D-038). A montagem mostra a mesma roupa.
## Contrato: tests/CONTRATO_armadura_vestida_d159.md.


func _worn_mode(armor_id: String = DEFAULT_ARMOR, cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"armor": armor_id, "weapons": [DEFAULT_WEAPON]}
	full.merge(cfg, true)
	return await arsenal_mode(full)


## Confere as pecas visiveis da roupa `armor_id` na heroina `p` (osso, meta, dados).
func _check_worn(p: Node3D, o: Object, armor_id: String) -> void:
	var defs: Array = piece_defs(armor_id)
	var vis: Array[Node3D] = nodes(o.call(&"visible_pieces"))
	var mine: Array[Node3D] = nodes(o.call(&"pieces", armor_id))
	assert_eq(str(o.call(&"get_armor_id")), armor_id, "get_armor_id da roupa = armadura vestida")
	assert_eq(vis.size(), defs.size(), "%s: uma peca visivel por peca dos dados" % armor_id)
	assert_eq(mine.size(), defs.size(), "%s: pieces() tem as pecas dos dados" % armor_id)
	var skel: Skeleton3D = skeleton_of(p)
	assert_not_null(skel, "a heroina tem Skeleton3D")
	var want: Dictionary = {}
	for v: Variant in defs:
		var d: Resource = v as Resource
		want[str(d.get("slot"))] = d
	for pc: Node3D in vis:
		assert_true(pc.is_visible_in_tree(), "%s: peca visivel" % pc.name)
		assert_eq(str(pc.get_meta(META_ARMOR, "")), armor_id, "%s: meta armadura" % pc.name)
		var slot: String = str(pc.get_meta(META_SLOT, ""))
		var bone: String = str(pc.get_meta(META_BONE, ""))
		assert_true(want.has(slot), "%s: peca '%s' esta nos dados de %s" % [pc.name, slot, armor_id])
		if want.has(slot):
			assert_eq(bone, str((want[slot] as Resource).get("bone")), "%s: osso dos dados" % pc.name)
		assert_true(SLOT_BONES.has(slot) and (SLOT_BONES[slot] as Array).has(bone),
			"%s: peca '%s' no osso permitido (%s)" % [pc.name, slot, bone])
		assert_eq(skeleton_above(pc), skel, "%s: presa ao Skeleton3D da heroina" % pc.name)
		var skinned: bool = bool(pc.get_meta("skinned", false))
		if skinned:
			var mi: MeshInstance3D = pc as MeshInstance3D
			assert_not_null(mi, "%s: peca skinned e um MeshInstance3D" % pc.name)
			if mi != null:
				assert_not_null(mi.skin, "%s: peca skinned tem Skin" % pc.name)
				assert_eq(mi.get_node_or_null(mi.skeleton), skel, "%s: skinned no esqueleto da heroina" % pc.name)
		else:
			var att: BoneAttachment3D = attachment_above(pc)
			assert_not_null(att, "%s: sob um BoneAttachment3D" % pc.name)
			if att != null:
				assert_eq(str(att.bone_name), bone, "%s: BoneAttachment3D no osso da peca" % pc.name)
				assert_eq(att.get_parent(), skel, "%s: BoneAttachment3D filho do Skeleton3D" % pc.name)
	for other: String in ARMOR_IDS:
		if other == armor_id:
			continue
		for pc: Node3D in nodes(o.call(&"pieces", other)):
			assert_false(pc.is_visible_in_tree(), "%s: peca de %s escondida vestindo %s" % [pc.name, other, armor_id])


# === montagem nas pecas e nos ossos =====================================================

func test_cada_armadura_veste_suas_pecas_nos_ossos_certos() -> void:
	for id: String in ARMOR_IDS:
		var m: Node = await _worn_mode(id)
		var p: Node3D = hero(m)
		if p == null:
			return
		var o: Object = outfit_of(p)
		if o == null:
			return
		_check_worn(p, o, id)
		m.queue_free()
		await step(1)


func test_sem_montagem_veste_o_traje_da_mare() -> void:
	var m: Node = await arsenal_mode({})
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Object = outfit_of(p)
	if o == null:
		return
	_check_worn(p, o, DEFAULT_ARMOR)


func test_troca_de_armadura_troca_as_pecas_sem_criar_nos() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Object = outfit_of(p)
	if o == null:
		return
	var pool: Dictionary = {}
	for id: String in ARMOR_IDS:
		var ps: Array[Node3D] = nodes(o.call(&"pieces", id))
		assert_gt(ps.size(), 0, "%s: pecas no pool desde o inicio" % id)
		for pc: Node3D in ps:
			pool[pc.get_instance_id()] = id
	var count: int = p.find_children("*", "", true, false).size()
	for id: String in ["armadura_pedra", "armadura_vento", "armadura_relampago", DEFAULT_ARMOR, "armadura_pedra"]:
		wear(p, id)
		await step(1)
		_check_worn(p, o, id)
		assert_eq(p.find_children("*", "", true, false).size(), count, "trocar para %s nao cria nem apaga nos" % id)
		for pc: Node3D in nodes(o.call(&"visible_pieces")):
			assert_eq(str(pool.get(pc.get_instance_id(), "")), id, "%s: as pecas visiveis sao as do pool" % id)
		assert_armor_detail(p, armor(id).get("color") as Color)


# === pecas seguem as animacoes ============================================================

func test_pecas_seguem_o_osso_andando_e_atacando() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR, {"enemies": [[4, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Object = outfit_of(p)
	var skel: Skeleton3D = skeleton_of(p)
	if o == null or skel == null:
		return
	for id: String in ARMOR_IDS:
		wear(p, id)
		place(p, 0.0, 0.0)
		await step(2)
		p.call(&"command_move", p.global_position + Vector3(0, 0, 8))
		await step(8)
		var a: Dictionary = _follow_sample(o, skel)
		await step(9)
		var b: Dictionary = _follow_sample(o, skel)
		_follow_cmp(id, "andando", a, b)
		place(p, 0.0, 0.0)
		var e: Node3D = enemy(m, 0)
		if e != null and p.has_method(&"command_attack"):
			p.call(&"command_attack", e)
		await step(4)
		var c: Dictionary = _follow_sample(o, skel)
		await step(7)
		var d: Dictionary = _follow_sample(o, skel)
		_follow_cmp(id, "atacando", c, d)


## Por peca visivel nao skinned: [transform relativo ao osso, pose do osso no esqueleto].
func _follow_sample(o: Object, skel: Skeleton3D) -> Dictionary:
	var out: Dictionary = {}
	for pc: Node3D in nodes(o.call(&"visible_pieces")):
		if bool(pc.get_meta("skinned", false)):
			continue
		var bone: String = str(pc.get_meta(META_BONE, ""))
		var i: int = skel.find_bone(bone)
		if i < 0:
			continue
		var rel: Transform3D = bone_global(skel, bone).affine_inverse() * pc.global_transform
		out[pc.get_instance_id()] = [rel, skel.get_bone_global_pose(i), pc.name]
	return out


func _follow_cmp(id: String, what: String, a: Dictionary, b: Dictionary) -> void:
	assert_gt(a.size(), 0, "%s %s: ha pecas presas a ossos para medir" % [id, what])
	var moved: int = 0
	for k: Variant in a:
		if not b.has(k):
			continue
		var ra: Transform3D = (a[k] as Array)[0]
		var rb: Transform3D = (b[k] as Array)[0]
		var pa: Transform3D = (a[k] as Array)[1]
		var pb: Transform3D = (b[k] as Array)[1]
		var nm: String = str((a[k] as Array)[2])
		assert_lt(ra.origin.distance_to(rb.origin), FOLLOW_POS_EPS,
			"%s %s: %s fica no mesmo lugar em relacao ao osso" % [id, what, nm])
		var db: float = (ra.basis.x - rb.basis.x).length() + (ra.basis.y - rb.basis.y).length() + (ra.basis.z - rb.basis.z).length()
		assert_lt(db, FOLLOW_BASIS_EPS, "%s %s: %s gira junto com o osso" % [id, what, nm])
		if pa.origin.distance_to(pb.origin) >= BONE_MOVED_MIN or (pa.basis.x - pb.basis.x).length() >= BONE_MOVED_MIN:
			moved += 1
	assert_gt(moved, 0, "%s %s: a animacao mexeu os ossos das pecas (a medida vale)" % [id, what])


# === forma: perto do osso, tamanho, abaixo da barra, sem cobrir a arma ===================

func test_pecas_perto_do_osso_e_do_tamanho_certo() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Object = outfit_of(p)
	var skel: Skeleton3D = skeleton_of(p)
	if o == null or skel == null:
		return
	for id: String in ARMOR_IDS:
		wear(p, id)
		await step(2)
		var vis: Array[Node3D] = nodes(o.call(&"visible_pieces"))
		for pc: Node3D in vis:
			var slot: String = str(pc.get_meta(META_SLOT, ""))
			var box: AABB = world_aabb(pc)
			var bone_at: Vector3 = bone_global(skel, str(pc.get_meta(META_BONE, ""))).origin
			var lim: float = float(BONE_DIST.get(slot, DEFAULT_BONE_DIST))
			assert_lt(box.get_center().distance_to(bone_at), lim,
				"%s/%s: a peca fica no osso dela (centro a <= %.2f m)" % [id, slot, lim])
			var side: float = float(MAX_SIDE.get(slot, DEFAULT_MAX_SIDE))
			assert_lt(box.get_longest_axis_size(), side, "%s/%s: maior lado < %.2f m" % [id, slot, side])
			assert_gt(box.get_longest_axis_size(), MIN_SIDE, "%s/%s: a peca tem tamanho visivel" % [id, slot])
		var all: AABB = skeleton_space_aabb(skel, vis)
		var world_all: AABB = world_aabb_of(vis)
		assert_lt(world_all.end.y - p.global_position.y, MAX_TOP, "%s: a roupa fica abaixo da barra de vida" % id)
		assert_lt(maxf(all.size.x, all.size.z), MAX_FOOTPRINT, "%s: largura vista de cima < %.1f m" % [id, MAX_FOOTPRINT])


func world_aabb_of(pieces: Array[Node3D]) -> AABB:
	var have: bool = false
	var box: AABB = AABB()
	for pc: Node3D in pieces:
		var b: AABB = world_aabb(pc)
		box = b if not have else box.merge(b)
		have = true
	return box


func test_pecas_nao_cobrem_a_arma_nem_a_boca() -> void:
	for weapon_id: String in [DEFAULT_WEAPON, "arco_longo"]:
		var m: Node = await arsenal_mode({"armor": DEFAULT_ARMOR, "weapons": [weapon_id], "enemies": [[4, 0, 0]]})
		var p: Node3D = hero(m)
		if p == null:
			return
		var o: Object = outfit_of(p)
		if o == null:
			return
		for id: String in ARMOR_IDS:
			wear(p, id)
			place(p, 0.0, 0.0)
			await step(2)
			for pc: Node3D in nodes(o.call(&"visible_pieces")):
				var bone: String = str(pc.get_meta(META_BONE, ""))
				assert_false(bone.begins_with("hand_") or bone.contains("index") or bone.contains("thumb")
					or bone.contains("middle") or bone.contains("ring_") or bone.contains("pinky"),
					"%s: nenhuma peca na mao (%s)" % [id, pc.name])
				var att: BoneAttachment3D = attachment_above(pc)
				assert_true(att == null or att.find_child(WEAPON_SLOT_NODE, true, false) == null,
					"%s: peca fora do encaixe da arma" % id)
			var e: Node3D = enemy(m, 0)
			if e != null and p.has_method(&"command_attack"):
				p.call(&"command_attack", e)
			var covered: int = 0
			for f: int in 40:
				await step(1)
				var boca: Node3D = muzzle_of(p)
				if boca == null:
					fail_test("%s/%s: arma sem Boca (D-126)" % [weapon_id, id])
					break
				for pc: Node3D in nodes(o.call(&"visible_pieces")):
					if world_aabb(pc).grow(MUZZLE_MARGIN).has_point(boca.global_position):
						covered += 1
			assert_eq(covered, 0, "%s com %s: a boca da arma nunca fica dentro de uma peca (parada e atacando)" % [weapon_id, id])
		m.queue_free()
		await step(1)


# === silhueta e cor distintas =============================================================

func test_silhuetas_distintas_vistas_de_cima() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Object = outfit_of(p)
	var skel: Skeleton3D = skeleton_of(p)
	if o == null or skel == null:
		return
	var boxes: Dictionary = {}
	var slots: Dictionary = {}
	for id: String in ARMOR_IDS:
		wear(p, id)
		await step(2)
		var vis: Array[Node3D] = nodes(o.call(&"visible_pieces"))
		boxes[id] = skeleton_space_aabb(skel, vis)
		slots[id] = slots_of(vis)
		var top_ok: bool = false
		for s: String in (slots[id] as PackedStringArray):
			if TOP_SLOTS.has(s):
				top_ok = true
		assert_true(top_ok, "%s: tem peca que aparece de cima (cabeca, ombro ou capa)" % id)
	for i: int in ARMOR_IDS.size():
		for j: int in range(i + 1, ARMOR_IDS.size()):
			var a: String = ARMOR_IDS[i]
			var b: String = ARMOR_IDS[j]
			var ba: AABB = boxes[a]
			var bb: AABB = boxes[b]
			var dw: float = absf(ba.size.x - bb.size.x)
			var dd: float = absf(ba.size.z - bb.size.z)
			var dt: float = absf(ba.end.y - bb.end.y)
			var ds: int = slot_diff(slots[a], slots[b])
			assert_true(ds >= SLOT_MIN_DIFF or maxf(dw, maxf(dd, dt)) >= SIL_MIN_DIFF,
				"%s x %s: silhuetas distintas (pecas diferentes %d; largura %.3f, profundidade %.3f, topo %.3f m)" % [a, b, ds, dw, dd, dt])


func test_cores_distintas_e_sem_neon() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Object = outfit_of(p)
	if o == null:
		return
	var means: Dictionary = {}
	for id: String in ARMOR_IDS:
		var c: Color = outfit_mean(nodes(o.call(&"pieces", id)))
		means[id] = c
		assert_lt(c.s, MAX_SATURATION, "%s: cor media sem neon (saturacao %.2f)" % [id, c.s])
		assert_lt(c.v, MAX_VALUE, "%s: cor media nao estoura (valor %.2f)" % [id, c.v])
	for i: int in ARMOR_IDS.size():
		for j: int in range(i + 1, ARMOR_IDS.size()):
			var a: String = ARMOR_IDS[i]
			var b: String = ARMOR_IDS[j]
			assert_gt(rgb_dist(means[a], means[b]), COLOR_MIN_DIST,
				"%s x %s: cores medias distintas (%s x %s)" % [a, b, means[a], means[b]])


# === anel antigo, contorno, invisibilidade e orcamento =====================================

func test_anel_antigo_sai_e_armor_detail_vira_emblema_do_cinto() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR)
	var p: Node3D = hero(m)
	if p == null:
		return
	var skel: Skeleton3D = skeleton_of(p)
	assert_not_null(skel, "a heroina tem Skeleton3D")
	if skel == null:
		return
	# So o que esta no corpo (o anel do time e o de alcance no chao continuam).
	for mi: MeshInstance3D in meshes(skel):
		assert_false(mi.mesh is TorusMesh, "D-159: o anel da cintura sai (%s)" % mi.name)
	var dets: Array[Node] = p.find_children(DETAIL_NODE, "", true, false)
	assert_eq(dets.size(), 1, "um unico ArmorDetail (emblema do cinto)")
	if dets.size() != 1 or skel == null:
		return
	var det: Node3D = dets[0] as Node3D
	assert_true(det.is_visible_in_tree(), "o emblema aparece")
	var box: AABB = world_aabb(det)
	assert_lt(box.get_longest_axis_size(), DETAIL_MAX_SIDE, "emblema pequeno")
	var near: float = 9.0
	for b: String in DETAIL_BONES:
		near = minf(near, box.get_center().distance_to(bone_global(skel, b).origin))
	assert_lt(near, DETAIL_BONE_DIST, "emblema na cintura (pelvis/spine_01)")
	assert_armor_detail(p, armor(DEFAULT_ARMOR).get("color") as Color)


func test_pecas_tem_o_contorno_do_corpo() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Object = outfit_of(p)
	var skel: Skeleton3D = skeleton_of(p)
	if o == null or skel == null:
		return
	var body: GeometryInstance3D = null
	for c: Node in skel.get_children():
		if c is MeshInstance3D:
			body = c as GeometryInstance3D
			break
	assert_not_null(body, "o corpo da heroina e filho do Skeleton3D")
	if body == null:
		return
	assert_not_null(body.material_overlay, "o corpo tem o contorno (D-104/D-143)")
	for id: String in ARMOR_IDS:
		for pc: Node3D in nodes(o.call(&"pieces", id)):
			for mi: MeshInstance3D in meshes(pc):
				assert_eq(mi.material_overlay, body.material_overlay, "%s/%s: mesmo contorno/flash do corpo" % [id, mi.name])
				assert_eq(mi.transparency, 0.0, "%s/%s: sem GeometryInstance3D.transparency" % [id, mi.name])


func test_invisibilidade_cobre_as_pecas_com_materiais_preaquecidos() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR)
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "get_prewarmed_materials"):
		return
	var o: Object = outfit_of(p)
	if o == null:
		return
	var pre: Array = p.call(&"get_prewarmed_materials") as Array
	await press_key(KEY_R)
	await step(2)
	p.call(&"cast_q", p.global_position + Vector3(-3, 0, 0))
	await step(2)
	assert_true(bool(p.call(&"is_stealthed")), "Q durante o R deixa invisivel")
	for pc: Node3D in nodes(o.call(&"visible_pieces")):
		for mi: MeshInstance3D in meshes(pc):
			assert_eq(mi.transparency, 0.0, "%s: sem GeometryInstance3D.transparency" % mi.name)
			for s: int in mi.mesh.get_surface_count():
				var mat: Material = mi.get_surface_override_material(s)
				assert_true(mat != null and pre.has(mat), "%s: invisivel com material pre-aquecido" % mi.name)


func test_orcamento_da_heroina_vestida() -> void:
	var m: Node = await _worn_mode(DEFAULT_ARMOR)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Object = outfit_of(p)
	var skel: Skeleton3D = skeleton_of(p)
	if o == null or skel == null:
		return
	for id: String in ARMOR_IDS:
		wear(p, id)
		await step(1)
		var t: int = 0
		for mi: MeshInstance3D in meshes(skel):
			if mi.is_visible_in_tree() and mi.mesh != null:
				t += mi.mesh.get_faces().size() / 3
		assert_lt(t, MAX_HERO_TRIS + 1, "%s: heroina vestida (corpo + arma + roupa) <= %d triangulos visiveis" % [id, MAX_HERO_TRIS])
		var surf: int = 0
		for pc: Node3D in nodes(o.call(&"visible_pieces")):
			surf += surfaces(pc)
		var det: Node = p.find_child(DETAIL_NODE, true, false)
		if det != null:
			surf += surfaces(det)
		assert_lt(surf, MAX_ARMOR_SURFACES_VISIBLE + 1, "%s: armadura visivel <= %d superficies" % [id, MAX_ARMOR_SURFACES_VISIBLE])


# === montagem mostra a roupa ==============================================================

func test_montagem_mostra_a_roupa_e_troca_com_a_armadura() -> void:
	var st: Object = arsenal_store(tmp_save)
	if st == null:
		return
	st.call(&"add_mission_stats", {"near_misses": 40.0, "survivor_seconds": 180.0})
	# D-158 fase 1: a missao so "libera" a armadura; ela fica desbloqueada ao comprar com Perolas.
	if not need_method(st, "add_pearls") or not need_method(st, "buy"):
		return
	st.call(&"add_pearls", 100000)
	for armor_id: String in ["armadura_vento", "armadura_pedra"]:
		assert_true(bool(st.call(&"buy", armor_id)), "D-158: %s comprada com Perolas no teste" % armor_id)
	var s: Node = spawn_nav(LOADOUT_SCENE, null, {"level": "medio", "submode": "misto", "duration_s": 300.0})
	if s == null:
		return
	await step(3)
	var o: Object = outfit_of(s)
	if o == null:
		return
	var first: Array[Node3D] = nodes(o.call(&"visible_pieces"))
	assert_gt(first.size(), 0, "a heroina da montagem veste a armadura salva")
	if first.is_empty():
		return
	var skel: Skeleton3D = skeleton_above(first[0])
	assert_not_null(skel, "pecas presas ao esqueleto da heroina da montagem")
	assert_eq(str(o.call(&"get_armor_id")), str(s.call(&"get_armor")), "roupa = armadura escolhida")
	for id: String in ["armadura_vento", "armadura_pedra", DEFAULT_ARMOR]:
		assert_true(bool(s.call(&"select_armor", id)), "%s liberada no teste" % id)
		await step(1)
		assert_eq(str(o.call(&"get_armor_id")), id, "montagem: escolher %s veste %s" % [id, id])
		var vis: Array[Node3D] = nodes(o.call(&"visible_pieces"))
		assert_eq(vis.size(), piece_defs(id).size(), "montagem: pecas de %s visiveis" % id)
		for pc: Node3D in vis:
			assert_eq(str(pc.get_meta(META_ARMOR, "")), id, "montagem: so pecas de %s" % id)
			assert_true(pc.is_visible_in_tree(), "montagem: %s visivel" % pc.name)
	if skel != null:
		for mi: MeshInstance3D in meshes(skel):
			assert_false(mi.mesh is TorusMesh, "montagem: sem o anel antigo da cintura")
