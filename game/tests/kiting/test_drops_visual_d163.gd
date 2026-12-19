extends "res://tests/_support/contract_test.gd"
## D-163: no jogo, cada coisa que cai dos monstros parece o que e, vista pela camera do Kiting.
## Armas: modelo legivel (maior lado >= 48 px em 1080p, em todo o giro) sobre um Suporte, silhuetas
## distintas. Melhorias e itens da fase 3: objeto do efeito/modelo do item sobre o Suporte, com um
## Simbolo no topo legivel de cima, na cor dos dados (itens: cor da raridade no suporte/anel).
## Orbes de experiencia e moedas: pequenos, sem suporte nem simbolo, cores distintas.
## Anel e brilho nao engolem o modelo. Orcamento de triangulos/draws e nada alocado por quadro.
## Contrato: tests/CONTRATO_visual_drops_d163.md.

const D = preload("res://tests/_support/drops_d163.gd")
const I = preload("res://tests/_support/itens_d158.gd")

const MAP_SEED: int = 1001
const LOOT_PARAMS: String = "res://data/itens_partida.tres"
## Amostras do giro (quadros entre amostras) para o tamanho minimo na tela.
const SPIN_SAMPLES: int = 6
const SPIN_STEP: int = 8
## Um item de cada raridade (fase 3).
const PASSIVE_SAMPLE: Array = [["concha_vital", "comum"], ["olho_de_coral", "incomum"],
	["seixo_saltitante", "raro"], ["tridente_partido", "lendario"]]
const COIN_HUE: Vector2 = Vector2(25.0, 60.0)
const PICKUP_API: PackedStringArray = ["get_count", "get_item_id", "get_point", "get_visual", "drop_item"]


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-16, 0, -16]],
		"enemies_passive": true, "map_seed": MAP_SEED, "pickup_lifetime_seconds": 9999.0,
		"pickup_drop_chance": 0.0, "unlocked_weapons": Array(D.WEAPONS)}
	full.merge(cfg, true)
	var m: Node = spawn_mode(D.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_pickups", "get_player"]:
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
	for meth: String in PICKUP_API:
		if not need_method(pk, meth):
			return null
	return pk


func _cam(m: Node) -> Camera3D:
	var cam: Camera3D = D.camera_of(m)
	if cam == null or D.px_per_m(cam) <= 0.0:
		fail_test("pre-condicao: camera ortografica do Kiting nao achada")
		return null
	return cam


## Solta os ids em volta da heroina (raio r) e devolve {id: indice}.
func _drop_ring(pk: Node, ids: PackedStringArray, r: float) -> Dictionary:
	var out: Dictionary = {}
	for k: int in ids.size():
		var a: float = TAU * float(k) / float(ids.size()) + 0.3
		var i: int = int(pk.call(&"drop_item", ids[k], cos(a) * r, sin(a) * r))
		if i < 0:
			fail_test("pre-condicao: drop_item('%s') devolveu -1" % ids[k])
			continue
		out[ids[k]] = i
	await _step(12)
	return out


func _model_node(vis: Node) -> Node3D:
	if vis.has_meta(D.META_MODEL):
		return vis as Node3D
	for n: Node in vis.find_children("*", "Node3D", true, false):
		if n.has_meta(D.META_MODEL) and (n as Node3D).is_visible_in_tree():
			return n as Node3D
	return null


func _visible_child(vis: Node, nm: String) -> Node3D:
	for n: Node in vis.find_children(nm, "Node3D", true, false):
		if (n as Node3D).is_visible_in_tree():
			return n as Node3D
	return null


func _global_aabb(n: Node) -> AABB:
	return D.aabb_of(D.global_points(n))


## Menor maior-lado (px 1080p) do modelo ao longo do giro.
func _min_screen_side(mn: Node3D, cam: Camera3D) -> float:
	var best: float = INF
	for s: int in SPIN_SAMPLES:
		var ext: Vector2 = D.screen_extent(D.global_points(mn), cam)
		best = minf(best, maxf(ext.x, ext.y))
		await _step(SPIN_STEP)
	return best


func _check_meta(vis: Node, kind: String, id: String) -> void:
	assert_eq(str(vis.get_meta(D.META_KIND, "")), kind, "%s: meta '%s' = '%s' no raiz do visual" % [id, D.META_KIND, kind])
	assert_eq(str(vis.get_meta(D.META_ID, "")), id, "%s: meta '%s' = id" % [id, D.META_ID])


func _check_stand(vis: Node, mn: Node3D, what: String) -> Node3D:
	var st: Node3D = _visible_child(vis, D.NODE_STAND)
	assert_not_null(st, "%s: suporte/pedestal visivel (no '%s')" % [what, D.NODE_STAND])
	if st == null or mn == null:
		return st
	var sa: AABB = _global_aabb(st)
	var ma: AABB = _global_aabb(mn)
	assert_gt(sa.size.length(), 0.0, "%s: o suporte tem malha" % what)
	assert_lte(sa.end.y, ma.position.y + 0.15, "%s: o modelo fica sobre o suporte (topo do suporte %.2f, base do modelo %.2f)" % [what, sa.end.y, ma.position.y])
	var dc: float = Vector2(sa.get_center().x - ma.get_center().x, sa.get_center().z - ma.get_center().z).length()
	assert_lte(dc, 0.35, "%s: o suporte fica embaixo do modelo (%.2f m de desvio)" % [what, dc])
	for mi: MeshInstance3D in D.visible_meshes(st):
		for mat: Material in D.materials_of(mi):
			assert_lte(D.emission_strength(mat), D.MAX_MODEL_EMISSION, "%s: suporte sem brilho proprio" % what)
	return st


func _budget(vis: Node, what: String, max_tris: int, max_surf: int) -> void:
	var mis: Array[MeshInstance3D] = D.visible_meshes(vis)
	assert_lte(D.tris_of(mis), max_tris, "%s: triangulos visiveis do visual" % what)
	assert_lte(D.surfaces_of(mis), max_surf, "%s: superficies (draws) visiveis do visual" % what)


## Normal da face do simbolo (null = billboard, sempre de frente para a camera).
func _symbol_faces_camera(sym: Node3D, cam: Camera3D) -> bool:
	var axis: int = 2
	if sym is SpriteBase3D:
		var sp: SpriteBase3D = sym
		if sp.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			return true
		axis = int(sp.axis)
	elif sym is MeshInstance3D:
		var mi: MeshInstance3D = sym
		for mat: Material in D.materials_of(mi):
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
				return true
		if mi.mesh is PlaneMesh:
			axis = int((mi.mesh as PlaneMesh).orientation)
		elif mi.mesh is QuadMesh:
			axis = int((mi.mesh as QuadMesh).orientation)
	var n: Vector3 = sym.global_basis[axis].normalized()
	return absf(n.dot(cam.global_basis.z.normalized())) >= 0.5


func _symbol_px(sym: Node3D, cam: Camera3D) -> Vector2:
	var a: AABB = (sym as VisualInstance3D).get_aabb() if sym is VisualInstance3D else AABB()
	if sym is SpriteBase3D and (sym as SpriteBase3D).billboard != BaseMaterial3D.BILLBOARD_DISABLED:
		var sc: Vector3 = sym.global_basis.get_scale()
		var k: float = D.px_per_m(cam)
		var dims: Array[float] = [a.size.x * sc.x, a.size.y * sc.y, a.size.z * sc.z]
		dims.sort()
		return Vector2(dims[1], dims[2]) * k
	var pts: PackedVector3Array = PackedVector3Array()
	for c: int in 8:
		pts.append(sym.global_transform * a.get_endpoint(c))
	return D.screen_extent(pts, cam)


func _symbol_tint(sym: Node3D) -> Color:
	var t: Color = Color.WHITE
	if sym is SpriteBase3D:
		t = (sym as SpriteBase3D).modulate
	if sym is MeshInstance3D:
		for mat: Material in D.materials_of(sym as MeshInstance3D):
			if mat is BaseMaterial3D:
				var c: Color = (mat as BaseMaterial3D).albedo_color
				t = Color(t.r * c.r, t.g * c.g, t.b * c.b, t.a * c.a)
				break
	return t


func _symbol_texture(sym: Node3D) -> Texture2D:
	if sym is Sprite3D:
		return (sym as Sprite3D).texture
	if sym is MeshInstance3D:
		for mat: Material in D.materials_of(sym as MeshInstance3D):
			if mat is BaseMaterial3D:
				return (mat as BaseMaterial3D).albedo_texture
	return null


## Simbolo do topo: meta = textura dos dados, acima do modelo, de frente para a camera, legivel e na cor.
func _check_symbol(vis: Node, mn: Node3D, cam: Camera3D, entry: Dictionary, what: String) -> void:
	var sym: Node3D = _visible_child(vis, D.NODE_SYMBOL)
	assert_not_null(sym, "%s: simbolo visivel no topo (no '%s')" % [what, D.NODE_SYMBOL])
	if sym == null:
		return
	var path: String = str(entry.get("symbol", ""))
	assert_eq(str(sym.get_meta(D.META_SYMBOL, "")), path, "%s: meta '%s' = simbolo dos dados" % [what, D.META_SYMBOL])
	var tex: Texture2D = _symbol_texture(sym)
	assert_not_null(tex, "%s: o simbolo desenha uma textura" % what)
	if tex != null and path != "":
		assert_eq(tex.resource_path, path, "%s: textura do simbolo = a dos dados" % what)
	if mn != null:
		var top: float = _global_aabb(mn).end.y
		assert_gte(sym.global_position.y, top - 0.02, "%s: simbolo acima do modelo (%.2f vs topo %.2f)" % [what, sym.global_position.y, top])
	assert_true(_symbol_faces_camera(sym, cam), "%s: simbolo de frente para a camera de cima (billboard ou deitado virado para cima)" % what)
	var px: Vector2 = _symbol_px(sym, cam)
	assert_gte(minf(px.x, px.y), D.MIN_PX_SYMBOL, "%s: simbolo com >= %.0f px de lado em 1080p (%.1f x %.1f)" % [what, D.MIN_PX_SYMBOL, px.x, px.y])
	var want: Variant = entry.get("color", null)
	if want is Color:
		var tint: Color = _symbol_tint(sym)
		var ok: bool = D.rgb_dist(tint, want as Color) <= D.COLOR_TOL
		if not ok and tex != null:
			var img: Image = D.image_of(tex)
			if img != null:
				var mc: Color = D.mean_opaque(img)
				ok = D.rgb_dist(Color(mc.r * tint.r, mc.g * tint.g, mc.b * tint.b), want as Color) <= D.COLOR_TOL + 0.05
		assert_true(ok, "%s: simbolo na cor dos dados %s" % [what, D.hex(want as Color)])


func _models_data(props: PackedStringArray = ["items"]) -> Resource:
	if not ResourceLoader.exists(D.MODELS_DATA):
		fail_test("falta %s" % D.MODELS_DATA)
		return null
	var r: Resource = load(D.MODELS_DATA)
	for prop: String in props:
		if not need_prop(r, prop):
			return null
	return r


## Cor principal do visual (media das cores dos materiais das malhas visiveis; emissao se emissivo).
func _main_color(n: Node) -> Color:
	var s: Vector3 = Vector3.ZERO
	var k: int = 0
	for mi: MeshInstance3D in D.visible_meshes(n):
		for mat: Material in D.materials_of(mi):
			if not (mat is BaseMaterial3D):
				continue
			var b: BaseMaterial3D = mat
			var c: Color = b.emission if (b.emission_enabled and b.emission_energy_multiplier > 0.0) else b.albedo_color
			if b.albedo_texture != null and not b.emission_enabled:
				var img: Image = D.image_of(b.albedo_texture)
				if img != null:
					img.resize(8, 8)
					var mc: Color = D.mean_opaque(img)
					c = Color(c.r * mc.r, c.g * mc.g, c.b * mc.b)
			s += Vector3(c.r, c.g, c.b)
			k += 1
	if k == 0:
		return Color(0, 0, 0, 0)
	s /= float(k)
	return Color(s.x, s.y, s.z)


# === armas ===========================================================================

func test_armas_no_chao_legiveis_sobre_o_suporte_e_distintas() -> void:
	# As 6 armas que caem, em lotes do tamanho do chao (max_items), cada lote numa partida nova.
	var sils: Dictionary = {}
	var todo: Array = Array(D.DROP_WEAPONS)
	while not todo.is_empty():
		var m: Node = await _mode()
		var pk: Node = _pickups(m)
		var cam: Camera3D = _cam(m) if m != null else null
		if pk == null or cam == null:
			return
		var cap: int = int(pk.call(&"get_count"))
		if cap <= 0:
			fail_test("pre-condicao: pool de quedas vazio")
			return
		var batch: PackedStringArray = PackedStringArray(todo.slice(0, cap))
		todo = todo.slice(cap)
		var idx: Dictionary = await _drop_ring(pk, batch, 4.5)
		for id: String in idx:
			var vis: Node3D = pk.call(&"get_visual", idx[id]) as Node3D
			_check_meta(vis, "arma", id)
			var mn: Node3D = _model_node(vis)
			assert_not_null(mn, "%s: modelo da arma no chao" % id)
			if mn == null:
				continue
			_check_stand(vis, mn, id)
			var side: float = await _min_screen_side(mn, cam)
			assert_gte(side, D.MIN_PX_WEAPON, "D-163 %s: maior lado na tela >= %.0f px em 1080p em todo o giro (%.1f px)" % [id, D.MIN_PX_WEAPON, side])
			var t2: PackedVector2Array = D.project_cam(D.global_points(mn), cam)
			sils[id] = [D.silhouette(t2), D.aspect(t2)]
			_budget(vis, id, D.MAX_TRIS_VISUAL, D.MAX_SURF_VISUAL)
		m.process_mode = Node.PROCESS_MODE_DISABLED  # o lote seguinte roda sozinho (autofree no fim)
	var ids: Array = sils.keys()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var sa: Array = sils[ids[i]]
			var sb: Array = sils[ids[j]]
			assert_false(D.same_shape(sa[0], sa[1], sb[0], sb[1], D.MAX_IOU_WEAPON),
					"D-163: silhuetas de %s e %s distintas vistas de cima (IoU %.2f, proporcoes %.1f e %.1f)" % [ids[i], ids[j], D.iou(sa[0], sb[0]), sa[1], sb[1]])


# === melhorias =======================================================================

func test_melhorias_no_chao_com_objeto_do_efeito_e_simbolo_no_topo() -> void:
	var r: Resource = _models_data()
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	var cam: Camera3D = _cam(m) if m != null else null
	if r == null or pk == null or cam == null:
		return
	var idx: Dictionary = await _drop_ring(pk, D.UPGRADES, 4.0)
	var sils: Dictionary = {}
	for id: String in idx:
		var e: Dictionary = (r.get("items") as Dictionary).get(id, {}) as Dictionary
		var vis: Node3D = pk.call(&"get_visual", idx[id]) as Node3D
		_check_meta(vis, "melhoria", id)
		var mn: Node3D = _model_node(vis)
		assert_not_null(mn, "%s: modelo no chao" % id)
		if mn == null:
			continue
		assert_eq(str(mn.get_meta(D.META_MODEL)), str(e.get("scene", "")), "%s: modelo dos dados" % id)
		_check_stand(vis, mn, id)
		_check_symbol(vis, mn, cam, e, id)
		var side: float = await _min_screen_side(mn, cam)
		assert_gte(side, D.MIN_PX_UPGRADE, "D-163 %s: maior lado na tela >= %.0f px (%.1f px)" % [id, D.MIN_PX_UPGRADE, side])
		var t2: PackedVector2Array = D.project_cam(D.global_points(mn), cam)
		sils[id] = [D.silhouette(t2), D.aspect(t2)]
		_budget(vis, id, D.MAX_TRIS_VISUAL, D.MAX_SURF_VISUAL)
	var ids: Array = sils.keys()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var sa: Array = sils[ids[i]]
			var sb: Array = sils[ids[j]]
			assert_false(D.same_shape(sa[0], sa[1], sb[0], sb[1], D.MAX_IOU_UPGRADE),
					"silhuetas de %s e %s distintas vistas de cima (IoU %.2f, proporcoes %.1f e %.1f)" % [ids[i], ids[j], D.iou(sa[0], sb[0]), sa[1], sb[1]])


func test_anel_e_brilho_nao_engolem_o_modelo() -> void:
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	if pk == null:
		return
	var ids: PackedStringArray = PackedStringArray(Array(D.UPGRADES) + ["arco_longo", "orbe_ricochete"])
	var idx: Dictionary = await _drop_ring(pk, ids, 4.0)
	for id: String in idx:
		var vis: Node3D = pk.call(&"get_visual", idx[id]) as Node3D
		var mn: Node3D = _model_node(vis)
		if mn == null:
			fail_test("%s: sem modelo" % id)
			continue
		var ma: AABB = _global_aabb(mn)
		var ring: MeshInstance3D = vis.find_child("Ring", true, false) as MeshInstance3D
		if ring != null and ring.mesh is TorusMesh:
			var rr: float = (ring.mesh as TorusMesh).outer_radius * ring.global_basis.get_scale().x
			assert_lte(rr, D.MAX_RING_RADIUS, "%s: anel com raio <= %.2f m (%.2f)" % [id, D.MAX_RING_RADIUS, rr])
			assert_lte(_global_aabb(ring).end.y, ma.position.y + 0.05, "%s: anel no chao, abaixo do modelo" % id)
			var rm: BaseMaterial3D = ring.material_override as BaseMaterial3D
			if rm != null and rm.emission_enabled:
				assert_lte(rm.emission_energy_multiplier, D.MAX_RING_ENERGY, "%s: anel discreto (energia <= %.1f)" % [id, D.MAX_RING_ENERGY])
		var halo: MeshInstance3D = vis.find_child("Halo", true, false) as MeshInstance3D
		if halo != null and halo.is_visible_in_tree():
			var ha: AABB = _global_aabb(halo)
			if ha.end.y > ma.position.y + 0.05:
				var mat: BaseMaterial3D = halo.material_override as BaseMaterial3D
				var strength: float = 1.0
				if mat != null:
					strength = mat.albedo_color.a * (mat.emission_energy_multiplier if mat.emission_enabled else 1.0)
				assert_lte(strength, D.MAX_HALO_OVER_MODEL,
						"D-163 %s: o brilho cobre o modelo e e forte demais (alfa x energia %.2f > %.2f); deixe-o no chao ou bem fraco" % [id, strength, D.MAX_HALO_OVER_MODEL])


func test_pool_cheio_cabe_no_orcamento_de_draws() -> void:
	var m: Node = await _mode()
	var pk: Node = _pickups(m)
	if pk == null:
		return
	var ids: PackedStringArray = PackedStringArray(Array(D.UPGRADES) + ["arco_longo", "canhao_mare", "lanca_geada"])
	var cap: int = int(pk.call(&"get_count"))
	while ids.size() > cap:
		ids.remove_at(ids.size() - 1)
	await _drop_ring(pk, ids, 4.5)
	var mis: Array[MeshInstance3D] = D.visible_meshes(pk)
	assert_lte(D.surfaces_of(mis), D.MAX_SURF_PICKUPS_FULL, "chao cheio: draws visiveis das quedas")
	assert_lte(D.tris_of(mis), D.MAX_TRIS_VISUAL * cap, "chao cheio: triangulos visiveis das quedas")


# === orbes e moedas ==================================================================

## Orbe/moeda: sem suporte, sem simbolo, sem modelo de item, pequeno na tela e leve.
func _check_small(vis: Node3D, what: String, lim: Vector2, cam: Camera3D, item_px: float) -> void:
	assert_null(_visible_child(vis, D.NODE_STAND), "%s: sem suporte (so itens tem)" % what)
	assert_null(_visible_child(vis, D.NODE_SYMBOL), "%s: sem simbolo (so itens tem)" % what)
	assert_null(_model_node(vis), "%s: sem meta '%s' (nao e item)" % [what, D.META_MODEL])
	var ext: Vector2 = D.screen_extent(D.global_points(vis), cam)
	var side: float = maxf(ext.x, ext.y)
	assert_between(side, lim.x, lim.y, "%s: maior lado na tela em [%.0f, %.0f] px (%.1f)" % [what, lim.x, lim.y, side])
	if item_px < INF:
		assert_lte(side, D.SMALL_VS_ITEM * item_px, "%s: bem menor que um item (%.1f vs %.1f px)" % [what, side, item_px])
	_budget(vis, what, D.MAX_TRIS_SMALL, D.MAX_SURF_SMALL)


## Maior lado (px) de uma melhoria no chao, para comparar com orbe/moeda (INF se nao der).
func _upgrade_px(pk: Node, cam: Camera3D) -> float:
	var up: int = int(pk.call(&"drop_item", "velocidade", 0.0, 4.0))
	await _step(12)
	if up < 0:
		return INF
	var mn: Node3D = _model_node(pk.call(&"get_visual", up) as Node3D)
	if mn == null:
		return INF
	return await _min_screen_side(mn, cam)


func test_orbe_de_experiencia_pequeno_sem_suporte_e_na_paleta() -> void:
	var m: Node = await _mode({"leveling": true})
	var pk: Node = _pickups(m)
	var cam: Camera3D = _cam(m) if m != null else null
	if pk == null or cam == null or not need_method(m, "get_leveling"):
		return
	var lv: Node = m.call(&"get_leveling") as Node
	if lv == null:
		fail_test("pre-condicao: 'leveling' ligado (fase 2)")
		return
	for meth: String in ["drop_xp", "get_orbs", "get_orb_visual"]:
		if not need_method(lv, meth):
			return
	lv.call(&"drop_xp", 6.5, 0.0, 3.0)
	var item_px: float = await _upgrade_px(pk, cam)
	var orb: Node3D = lv.call(&"get_orb_visual", 0) as Node3D
	assert_not_null(orb, "get_orb_visual(0) devolve o visual do orbe")
	if orb == null:
		return
	_check_meta(orb, "xp", "xp")
	_check_small(orb, "orbe de experiencia", D.ORB_PX, cam, item_px)
	var oc: Color = _main_color(orb)
	assert_eq(D.palette_problem(oc), "", "orbe: cor na paleta, sem neon")
	assert_false(oc.h * 360.0 >= COIN_HUE.x and oc.h * 360.0 <= COIN_HUE.y and oc.s >= 0.35,
			"orbe nao e dourado (o dourado e da moeda): %s" % D.hex(oc))


func test_moeda_dourada_pequena_e_distinta_do_orbe() -> void:
	var m: Node = await _mode({"leveling": true, "loot": true, "chest_count": 0, "item_drop_chance": 0.0,
		"elite_chance": 0.0, "elite_chest_chance": 0.0, "unlocked_items": Array(I.ids())})
	var pk: Node = _pickups(m)
	var cam: Camera3D = _cam(m) if m != null else null
	if pk == null or cam == null:
		return
	for meth: String in ["get_leveling", "get_loot"]:
		if not need_method(m, meth):
			return
	var lv: Node = m.call(&"get_leveling") as Node
	var lt: Node = m.call(&"get_loot") as Node
	if lv == null or lt == null:
		fail_test("pre-condicao: 'leveling' e 'loot' ligados (fases 2 e 3)")
		return
	for meth: String in ["drop_gold", "get_coins", "get_coin_visual"]:
		if not need_method(lt, meth):
			return
	lt.call(&"drop_gold", -6.5, 0.0, 3.0)
	lv.call(&"drop_xp", 6.5, 0.0, 3.0)
	var item_px: float = await _upgrade_px(pk, cam)
	var coin: Node3D = lt.call(&"get_coin_visual", 0) as Node3D
	assert_not_null(coin, "get_coin_visual(0) devolve o visual da moeda")
	if coin == null:
		return
	_check_meta(coin, "ouro", "ouro")
	_check_small(coin, "moeda", D.COIN_PX, cam, item_px)
	var cc: Color = _main_color(coin)
	assert_eq(D.palette_problem(cc), "", "moeda: cor na paleta, sem neon")
	assert_between(cc.h * 360.0, COIN_HUE.x, COIN_HUE.y, "moeda dourada (matiz %.0f)" % (cc.h * 360.0))
	var orb: Node3D = lv.call(&"get_orb_visual", 0) as Node3D if lv.has_method("get_orb_visual") else null
	if orb != null:
		var oc: Color = _main_color(orb)
		assert_gte(D.rgb_dist(oc, cc), D.MIN_DIST_ORB_COIN, "orbe %s e moeda %s com cores distintas" % [D.hex(oc), D.hex(cc)])
	else:
		fail_test("contrato D-163: get_orb_visual(0) para comparar a cor do orbe com a da moeda")


# === itens da fase 3 =================================================================

func test_itens_da_fase_3_com_modelo_simbolo_e_cor_da_raridade() -> void:
	var r: Resource = _models_data(["passives"])
	var m: Node = await _mode({"loot": true, "chest_count": 0, "item_drop_chance": 0.0, "elite_chance": 0.0,
		"elite_chest_chance": 0.0, "unlocked_items": Array(I.ids())})
	var cam: Camera3D = _cam(m) if m != null else null
	if r == null or m == null or cam == null or not need_method(m, "get_loot"):
		return
	var lt: Node = m.call(&"get_loot") as Node
	if lt == null:
		fail_test("pre-condicao: 'loot' ligado (fase 3)")
		return
	for meth: String in ["drop_passive", "get_item_drops", "get_item_drop_visual"]:
		if not need_method(lt, meth):
			return
	var lp: Resource = load(LOOT_PARAMS) if ResourceLoader.exists(LOOT_PARAMS) else null
	for k: int in PASSIVE_SAMPLE.size():
		var a: float = TAU * float(k) / float(PASSIVE_SAMPLE.size()) + 0.3
		assert_true(bool(lt.call(&"drop_passive", cos(a) * 4.5, sin(a) * 4.5, str(PASSIVE_SAMPLE[k][0]))),
				"drop_passive(%s)" % PASSIVE_SAMPLE[k][0])
	await _step(12)
	var drops: Array = lt.call(&"get_item_drops") as Array
	for i: int in drops.size():
		var id: String = str((drops[i] as Dictionary).get("id", ""))
		var rar: String = ""
		for e: Array in PASSIVE_SAMPLE:
			if str(e[0]) == id:
				rar = str(e[1])
		var entry: Dictionary = (r.get("passives") as Dictionary).get(id, {}) as Dictionary
		var vis: Node3D = lt.call(&"get_item_drop_visual", i) as Node3D
		assert_not_null(vis, "get_item_drop_visual(%d) (%s)" % [i, id])
		if vis == null:
			continue
		_check_meta(vis, "item", id)
		var mn: Node3D = _model_node(vis)
		assert_not_null(mn, "item %s: modelo no chao" % id)
		if mn == null:
			continue
		assert_eq(str(mn.get_meta(D.META_MODEL)), str(entry.get("scene", "")), "item %s: modelo dos dados" % id)
		var st: Node3D = _check_stand(vis, mn, "item %s" % id)
		_check_symbol(vis, mn, cam, entry, "item %s" % id)
		var side: float = await _min_screen_side(mn, cam)
		assert_gte(side, D.MIN_PX_ITEM, "item %s: maior lado na tela >= %.0f px (%.1f)" % [id, D.MIN_PX_ITEM, side])
		_budget(vis, "item %s" % id, D.MAX_TRIS_VISUAL, D.MAX_SURF_VISUAL)
		if lp != null and lp.has_method("rarity_color") and rar != "":
			var want: Color = lp.call(&"rarity_color", rar) as Color
			var found: bool = false
			var parts: Array[Node] = []
			if st != null:
				parts.append(st)
			var ring: Node = vis.find_child("Ring", true, false)
			if ring != null:
				parts.append(ring)
			for p: Node in parts:
				for mi: MeshInstance3D in D.visible_meshes(p):
					for mat: Material in D.materials_of(mi):
						if mat is BaseMaterial3D:
							var b: BaseMaterial3D = mat
							if D.rgb_dist(b.albedo_color, want) <= D.COLOR_TOL or (b.emission_enabled and D.rgb_dist(b.emission, want) <= D.COLOR_TOL):
								found = true
			assert_true(found, "item %s: suporte ou anel na cor da raridade %s (%s)" % [id, rar, D.hex(want)])


# === sem alocacao por quadro =========================================================

func test_atualizacao_das_quedas_nao_aloca_por_quadro() -> void:
	var problems: PackedStringArray = PackedStringArray()
	var bad: RegEx = RegEx.create_from_string(D.FORBIDDEN)
	for path: String in [D.PICKUPS_SCRIPT, D.LEVELING_SCRIPT, D.LOOT_SCRIPT]:
		if not ResourceLoader.exists(path):
			fail_test("contrato: falta o script %s" % path)
			continue
		var funcs: Dictionary = D.functions((load(path) as GDScript).source_code)
		for fname: String in funcs:
			if not D.per_frame(fname):
				continue
			for hit: RegExMatch in bad.search_all(str(funcs[fname])):
				problems.append("%s %s(): '%s'" % [path.get_file(), fname, hit.get_string()])
	assert_eq(problems.size(), 0, "alocacao nas funcoes por quadro das quedas:\n  %s" % "\n  ".join(problems))
