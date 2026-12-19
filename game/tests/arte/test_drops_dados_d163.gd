extends "res://tests/_support/contract_test.gd"
## D-163: o que cai dos monstros parece o que e. Dados e assets (headless, sem o modo):
## objetos das 3 melhorias (bota/pena, lamina/pedra de amolar, ampulheta), tomos como livros com cor e
## simbolo, os 20 itens da fase 3 com modelo e simbolo proprios, pedestal, simbolos legiveis, materiais
## realistas, silhuetas distintas e orcamento. Contrato: tests/CONTRATO_visual_drops_d163.md.

const D = preload("res://tests/_support/drops_d163.gd")
const I = preload("res://tests/_support/itens_d158.gd")

const SYMBOL_MIN_PX: int = 64
const SYMBOL_OPAQUE: Vector2 = Vector2(0.12, 0.70)
## Tamanho dos modelos dos itens da fase 3 (maior lado, m, ja com a escala do mapeamento).
const PASSIVE_SIDE: Vector2 = Vector2(0.3, 1.0)
const TOME_SIDE: Vector2 = Vector2(0.25, 0.9)


func _models(fields: PackedStringArray = ["weapons", "items"]) -> Resource:
	if not ResourceLoader.exists(D.MODELS_DATA):
		fail_test("contrato D-120/D-163: falta %s" % D.MODELS_DATA)
		return null
	var r: Resource = load(D.MODELS_DATA)
	if r == null:
		fail_test("contrato: %s nao carregou" % D.MODELS_DATA)
		return null
	for prop: String in fields:
		if not need_prop(r, prop):
			return null
	return r


func _entry(r: Resource, field: String, id: String) -> Dictionary:
	var d: Dictionary = r.get(field) as Dictionary
	if d == null or not d.has(id):
		fail_test("contrato D-163: %s sem a entrada '%s'" % [field, id])
		return {}
	return d[id] as Dictionary


func _color_of(e: Dictionary, what: String) -> Variant:
	var c: Variant = e.get("color", null)
	if not (c is Color):
		fail_test("%s: 'color' (Color) na entrada" % what)
		return null
	return c


func _symbol_image(e: Dictionary, what: String) -> Image:
	var p: String = str(e.get("symbol", ""))
	if not p.begins_with(D.SYMBOLS_DIR):
		fail_test("%s: 'symbol' e uma textura em %s (achou '%s')" % [what, D.SYMBOLS_DIR, p])
		return null
	if not ResourceLoader.exists(p):
		fail_test("%s: simbolo %s nao existe" % [what, p])
		return null
	var img: Image = D.image_of(load(p) as Texture2D)
	if img == null:
		fail_test("%s: simbolo %s nao e uma textura legivel" % [what, p])
	return img


## [malhas relativas, raiz] do modelo com a escala da entrada. Libera a raiz no fim do teste (autofree).
func _model(path: String, scale: float, what: String) -> Array:
	var root: Node = D.load_scene(path)
	if root == null:
		fail_test("%s: modelo %s nao existe/nao instancia" % [what, path])
		return []
	if root is Node3D:
		(root as Node3D).scale = Vector3.ONE * scale
	var holder: Node3D = Node3D.new()
	autofree(holder)
	holder.add_child(root)
	var rel: Array = D.meshes_rel(root, holder)
	if rel.is_empty():
		fail_test("%s: modelo sem malha" % what)
	return rel


func _budget(what: String, rel: Array, max_tris: int, max_surf: int) -> void:
	var mis: Array = []
	for e: Variant in rel:
		var mi: MeshInstance3D = (e as Array)[0]
		mis.append(mi)
		assert_false(mi.mesh is PrimitiveMesh, "%s: modelo importado, nao forma primitiva" % what)
	assert_lte(D.tris_of(mis), max_tris, "%s: triangulos" % what)
	assert_lte(D.surfaces_of(mis), max_surf, "%s: superficies (draws)" % what)


func _realism(what: String, rel: Array) -> void:
	var mis: Array = []
	for e: Variant in rel:
		mis.append((e as Array)[0])
	var probs: PackedStringArray = D.realism_problems(what, mis)
	assert_eq(probs.size(), 0, "materiais realistas:\n  %s" % "\n  ".join(probs))


func _has_hint(path: String, hints: Variant) -> bool:
	var low: String = path.to_lower().get_file()
	for h: Variant in hints:
		if low.contains(str(h)):
			return true
	return false


# === melhorias =======================================================================

func test_melhorias_viram_objetos_do_efeito() -> void:
	var r: Resource = _models()
	if r == null:
		return
	var seen: Dictionary = {}
	for id: String in D.UPGRADES:
		var e: Dictionary = _entry(r, "items", id)
		var p: String = str(e.get("scene", ""))
		assert_true(p.begins_with(D.ITEMS_DIR), "%s: modelo em %s (%s)" % [id, D.ITEMS_DIR, p])
		assert_true(_has_hint(p, D.UPGRADE_HINTS[id]),
				"D-163 %s: o objeto representa o efeito (o nome do arquivo contem um de %s; achou %s)" % [id, D.UPGRADE_HINTS[id], p.get_file()])
		assert_false(_has_hint(p, ["potion", "pocao"]), "%s: nao e mais uma pocao generica (%s)" % [id, p.get_file()])
		assert_false(_has_hint(p, D.TOME_HINTS), "%s: o livro e do tomo, a queda e o objeto do efeito (%s)" % [id, p.get_file()])
		assert_false(seen.has(p), "%s: cada melhoria tem o seu modelo" % id)
		seen[p] = true


func test_melhorias_tem_simbolo_e_cor_distintos_na_paleta() -> void:
	var r: Resource = _models()
	if r == null:
		return
	var cols: Dictionary = {}
	var masks: Dictionary = {}
	for id: String in D.UPGRADES:
		var e: Dictionary = _entry(r, "items", id)
		var c: Variant = _color_of(e, id)
		if c != null:
			var prob: String = D.palette_problem(c as Color)
			assert_eq(prob, "", "%s: cor do simbolo na paleta, sem neon" % id)
			cols[id] = c
		var img: Image = _symbol_image(e, id)
		if img == null:
			continue
		assert_true(img.get_width() >= SYMBOL_MIN_PX and img.get_height() >= SYMBOL_MIN_PX,
				"%s: simbolo com pelo menos %d px de lado (%dx%d)" % [id, SYMBOL_MIN_PX, img.get_width(), img.get_height()])
		var fr: float = D.opaque_fraction(img)
		assert_between(fr, SYMBOL_OPAQUE.x, SYMBOL_OPAQUE.y, "%s: simbolo com forma (fracao opaca %.2f)" % [id, fr])
		masks[id] = D.alpha_mask(img)
	for i: int in D.UPGRADES.size():
		for j: int in range(i + 1, D.UPGRADES.size()):
			var a: String = D.UPGRADES[i]
			var b: String = D.UPGRADES[j]
			if cols.has(a) and cols.has(b):
				assert_gte(D.rgb_dist(cols[a], cols[b]), D.MIN_DIST_UPGRADE, "cores de %s e %s distintas" % [a, b])
			if masks.has(a) and masks.has(b):
				assert_lte(D.iou(masks[a], masks[b]), D.MAX_IOU_SYMBOL_UPGRADE, "simbolos de %s e %s com formas distintas" % [a, b])


func test_modelos_das_melhorias_orcamento_material_e_silhueta() -> void:
	var r: Resource = _models()
	if r == null:
		return
	var sils: Dictionary = {}
	for id: String in D.UPGRADES:
		var e: Dictionary = _entry(r, "items", id)
		var rel: Array = _model(str(e.get("scene", "")), float(e.get("scale", 1.0)), id)
		if rel.is_empty():
			continue
		_budget(id, rel, D.MAX_TRIS_UPGRADE, D.MAX_SURF_MODEL)
		_realism(id, rel)
		var t2: PackedVector2Array = D.project_largest_axis(D.points_of(rel))
		sils[id] = [D.silhouette(t2), D.aspect(t2)]
	for i: int in D.UPGRADES.size():
		for j: int in range(i + 1, D.UPGRADES.size()):
			var a: String = D.UPGRADES[i]
			var b: String = D.UPGRADES[j]
			if sils.has(a) and sils.has(b):
				var sa: Array = sils[a]
				var sb: Array = sils[b]
				assert_false(D.same_shape(sa[0], sa[1], sb[0], sb[1], D.MAX_IOU_UPGRADE),
						"silhuetas de %s e %s distintas (IoU %.2f, proporcoes %.1f e %.1f)" % [a, b, D.iou(sa[0], sb[0]), sa[1], sb[1]])


# === armas ===========================================================================

func test_armas_silhuetas_distintas_e_materiais_realistas() -> void:
	var r: Resource = _models()
	if r == null:
		return
	var sils: Dictionary = {}
	for id: String in D.WEAPONS:
		var e: Dictionary = _entry(r, "weapons", id)
		var rel: Array = _model(str(e.get("scene", "")), float(e.get("scale", 1.0)), id)
		if rel.is_empty():
			continue
		_budget(id, rel, D.MAX_TRIS_WEAPON, D.MAX_SURF_MODEL)
		_realism(id, rel)
		var t2: PackedVector2Array = D.project_largest_axis(D.points_of(rel))
		sils[id] = [D.silhouette(t2), D.aspect(t2)]
	for i: int in D.WEAPONS.size():
		for j: int in range(i + 1, D.WEAPONS.size()):
			var a: String = D.WEAPONS[i]
			var b: String = D.WEAPONS[j]
			if sils.has(a) and sils.has(b):
				var sa: Array = sils[a]
				var sb: Array = sils[b]
				assert_false(D.same_shape(sa[0], sa[1], sb[0], sb[1], D.MAX_IOU_WEAPON),
						"D-163: silhuetas de %s e %s distintas de perto (IoU %.2f, proporcoes %.1f e %.1f)" % [a, b, D.iou(sa[0], sb[0]), sa[1], sb[1]])


# === tomos ===========================================================================

func test_tomos_sao_livros_com_cor_e_simbolo() -> void:
	var r: Resource = _models(["items", "tomes"])
	if r == null:
		return
	var cols: Dictionary = {}
	var syms: Dictionary = {}
	for id: String in D.TOMES:
		var e: Dictionary = _entry(r, "tomes", id)
		if e.is_empty():
			continue
		var p: String = str(e.get("scene", ""))
		assert_true(p.begins_with(D.ITEMS_DIR) and _has_hint(p, D.TOME_HINTS),
				"tomo %s: modelo de livro em %s (%s)" % [id, D.ITEMS_DIR, p])
		var c: Variant = _color_of(e, "tomo %s" % id)
		if c != null:
			assert_eq(D.palette_problem(c as Color), "", "tomo %s: cor da capa na paleta" % id)
			cols[id] = c
		var s: String = str(e.get("symbol", ""))
		assert_false(syms.has(s), "tomo %s: simbolo proprio (%s)" % [id, s])
		syms[s] = id
		_symbol_image(e, "tomo %s" % id)
		var rel: Array = _model(p, float(e.get("scale", 1.0)), "tomo %s" % id)
		if not rel.is_empty():
			_budget("tomo %s" % id, rel, D.MAX_TRIS_TOME, D.MAX_SURF_MODEL)
			_realism("tomo %s" % id, rel)
			var side: float = D.aabb_of(D.points_of(rel)).get_longest_axis_size()
			assert_between(side, TOME_SIDE.x, TOME_SIDE.y, "tomo %s: tamanho (maior lado %.2f m)" % [id, side])
	var ids: Array = cols.keys()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			assert_gte(D.rgb_dist(cols[ids[i]], cols[ids[j]]), D.MIN_DIST_TOME,
					"capas dos tomos %s e %s com cores distintas" % [ids[i], ids[j]])
	# Os tomos de velocidade, ataque e recarga sao a mesma pilha das quedas (D-158 f2): mesmo simbolo.
	for id: String in D.UPGRADES:
		var t: Dictionary = (r.get("tomes") as Dictionary).get(id, {}) as Dictionary
		var u: Dictionary = (r.get("items") as Dictionary).get(id, {}) as Dictionary
		assert_eq(str(t.get("symbol", "?")), str(u.get("symbol", "!")), "tomo %s usa o simbolo da melhoria %s" % [id, id])


# === itens da fase 3 =================================================================

func test_os_20_itens_da_fase_3_tem_modelo_e_simbolo_proprios() -> void:
	var r: Resource = _models(["passives"])
	if r == null:
		return
	var scenes: Dictionary = {}
	var syms: Dictionary = {}
	var masks: Dictionary = {}
	for id: String in I.ids():
		var e: Dictionary = _entry(r, "passives", id)
		if e.is_empty():
			continue
		var p: String = str(e.get("scene", ""))
		assert_true(p.begins_with(D.PASSIVES_DIR), "item %s: modelo em %s (%s)" % [id, D.PASSIVES_DIR, p])
		assert_false(scenes.has(p), "item %s: modelo proprio (ja usado por %s)" % [id, scenes.get(p, "")])
		scenes[p] = id
		var s: String = str(e.get("symbol", ""))
		assert_false(syms.has(s), "item %s: simbolo proprio (ja usado por %s)" % [id, syms.get(s, "")])
		syms[s] = id
		var img: Image = _symbol_image(e, "item %s" % id)
		if img != null:
			var fr: float = D.opaque_fraction(img)
			assert_between(fr, SYMBOL_OPAQUE.x, SYMBOL_OPAQUE.y, "item %s: simbolo com forma (fracao opaca %.2f)" % [id, fr])
			masks[id] = D.alpha_mask(img)
		var rel: Array = _model(p, float(e.get("scale", 1.0)), "item %s" % id)
		if rel.is_empty():
			continue
		_budget("item %s" % id, rel, D.MAX_TRIS_PASSIVE, D.MAX_SURF_PASSIVE)
		_realism("item %s" % id, rel)
		var side: float = D.aabb_of(D.points_of(rel)).get_longest_axis_size()
		assert_between(side, PASSIVE_SIDE.x, PASSIVE_SIDE.y, "item %s: tamanho (maior lado %.2f m)" % [id, side])
	assert_eq(scenes.size(), 20, "20 modelos de item")
	var ids: Array = masks.keys()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			assert_lte(D.iou(masks[ids[i]], masks[ids[j]]), D.MAX_IOU_SYMBOL_ITEM,
					"simbolos dos itens %s e %s distintos" % [ids[i], ids[j]])


# === pedestal e creditos =============================================================

func test_pedestal_em_dados_leve_e_realista() -> void:
	var r: Resource = _models(["pedestal"])
	if r == null:
		return
	var p: String = str(r.get("pedestal"))
	assert_true(p.begins_with(D.ITEMS_DIR) and _has_hint(p, D.STAND_HINTS),
			"pedestal/suporte das quedas em %s (%s)" % [D.ITEMS_DIR, p])
	var rel: Array = _model(p, 1.0, "pedestal")
	if rel.is_empty():
		return
	_budget("pedestal", rel, D.MAX_TRIS_STAND, D.MAX_SURF_STAND)
	_realism("pedestal", rel)
	var a: AABB = D.aabb_of(D.points_of(rel))
	assert_lte(maxf(a.size.x, a.size.z), 1.4, "pedestal: pegada de no maximo 1,4 m")
	assert_lte(a.size.y, 0.6, "pedestal: baixo (<= 0,6 m), o modelo fica em cima")


func test_creditos_citam_os_modelos_novos() -> void:
	var r: Resource = _models(["items", "tomes", "passives", "pedestal"])
	if r == null:
		return
	if not FileAccess.file_exists(D.CREDITS):
		fail_test("falta %s" % D.CREDITS)
		return
	var txt: String = FileAccess.get_file_as_string(D.CREDITS)
	var paths: Array[String] = [str(r.get("pedestal"))]
	for field: String in ["items", "tomes", "passives"]:
		for id: Variant in (r.get(field) as Dictionary):
			paths.append(str(((r.get(field) as Dictionary)[id] as Dictionary).get("scene", "")))
	var missing: PackedStringArray = PackedStringArray()
	for p: String in paths:
		if p != "" and not txt.contains(p.get_file()):
			if not missing.has(p.get_file()):
				missing.append(p.get_file())
	assert_eq(missing.size(), 0, "CREDITOS.md cita cada modelo novo (origem e licenca): faltam %s" % ", ".join(missing))
