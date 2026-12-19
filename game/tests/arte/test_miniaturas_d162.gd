extends "res://tests/_support/imagens_d162.gd"
## D-162: as miniaturas das pecas (Loja e Montagem) sao PNGs quadrados pre-renderizados por script a
## partir do proprio modelo 3D (arma da D-120, armadura vestida da D-159, item da fase 3 da D-158) e
## icones simples para os espacos de arma e o Seletor, em res://assets/miniaturas/<id>.png, com .import
## e manifesto. Aqui so os arquivos e a classe Miniaturas; as telas ficam em tests/ui e tests/arsenal.
## Contrato: tests/CONTRATO_imagens_loja_d162.md, secoes "Arquivos" e "Miniaturas".


func _images(ids: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for id: String in ids:
		var img: Image = read_png(mini_path(id))
		if img == null:
			fail_test("D-162: falta a miniatura %s (PNG legivel)" % mini_path(id))
			continue
		out[id] = img
	return out


func _manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		fail_test("D-162: falta o manifesto %s" % MANIFEST)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not (parsed is Dictionary):
		fail_test("D-162: %s nao e um objeto JSON" % MANIFEST)
		return {}
	var m: Dictionary = parsed
	if not (m.get("pecas", null) is Dictionary):
		fail_test("D-162: o manifesto precisa da chave \"pecas\" (id -> origem)")
		return {}
	return m


func _check_content(id: String, img: Image) -> void:
	var st: Dictionary = stats(img)
	var icon: bool = is_icon(id)
	var cov_min: float = ICON_COVERAGE_MIN if icon else MODEL_COVERAGE_MIN
	var std_min: float = ICON_LUM_STD_MIN if icon else MODEL_LUM_STD_MIN
	var colors_min: int = ICON_COLORS_MIN if icon else MODEL_COLORS_MIN
	assert_between(float(st["coverage"]), cov_min, MODEL_COVERAGE_MAX,
		"D-162: %s ocupa a imagem (cobertura %.2f; nao vazia nem chapada)" % [id, st["coverage"]])
	assert_gte(float(st["lum_std"]), std_min,
		"D-162: %s tem volume/desenho (desvio de luz %.3f; nao e um bloco de uma cor)" % [id, st["lum_std"]])
	assert_gte(int(st["colors"]), colors_min,
		"D-162: %s %s (%d tons)" % [id, "e um icone desenhado" if icon else "e um render do modelo, com sombreado", st["colors"]])


# --- classe Miniaturas -------------------------------------------------------------------

func test_classe_miniaturas_carrega_por_id() -> void:
	var s: GDScript = miniaturas()
	if s == null:
		return
	for m: String in ["path_for", "texture_for"]:
		if not need_method(s, m):
			return
	assert_eq(str(s.call(&"path_for", "arco_longo")), mini_path("arco_longo"), "path_for = %s<id>.png" % MINI_DIR)
	assert_null(s.call(&"texture_for", "nao_existe_d162"), "id desconhecido: null (sem placeholder)")
	for id: String in all_image_ids():
		var tex: Variant = s.call(&"texture_for", id)
		assert_true(tex is Texture2D, "D-162: texture_for(%s) devolve a textura" % id)
		if not (tex is Texture2D):
			continue
		assert_eq((tex as Texture2D).resource_path, mini_path(id), "%s vem do PNG pre-renderizado" % id)
		assert_same(s.call(&"texture_for", id), tex, "%s: a mesma textura em cache (nada recriado)" % id)


# --- arquivos -------------------------------------------------------------------------------

func test_toda_peca_tem_png_quadrado_importado() -> void:
	for id: String in all_image_ids():
		var p: String = mini_path(id)
		assert_true(FileAccess.file_exists(p), "D-162: existe %s" % p)
		assert_true(FileAccess.file_exists(p + ".import"), "D-162: %s tem .import (importado pelo Godot)" % p)
		assert_true(ResourceLoader.exists(p), "D-162: %s carrega como recurso" % p)
		var img: Image = read_png(p)
		if img == null:
			fail_test("D-162: %s nao e um PNG legivel" % p)
			continue
		assert_eq(img.get_width(), img.get_height(), "D-162: %s e quadrada" % id)
		assert_between(img.get_width(), IMG_MIN, IMG_MAX, "D-162: %s com lado entre %d e %d px" % [id, IMG_MIN, IMG_MAX])


func test_miniaturas_nao_sao_vazias_nem_placeholder() -> void:
	var imgs: Dictionary = _images(all_image_ids())
	var ph: Image = read_png(PLACEHOLDER_ICON)
	for id: String in imgs:
		var img: Image = imgs[id]
		_check_content(id, img)
		var disc: Image = image_of(HudTheme.disc(img.get_width()))
		if disc != null:
			assert_gt(diff32(img, disc), DIFF_MIN, "D-162: %s nao e o disco de cor antigo do cartao" % id)
		if ph != null:
			assert_gt(diff32(img, ph), DIFF_MIN, "D-162: %s nao e o icone padrao do Godot" % id)


func test_imagens_diferentes_entre_pecas() -> void:
	var ids: PackedStringArray = all_image_ids()
	var imgs: Dictionary = _images(ids)
	var hashes: Dictionary = {}
	for id: String in imgs:
		var h: String = FileAccess.get_md5(mini_path(id))
		assert_false(hashes.has(h), "D-162: %s e %s sao o mesmo arquivo" % [id, hashes.get(h, "")])
		hashes[h] = id
	var keys: Array = imgs.keys()
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var d: float = diff32(imgs[keys[i]], imgs[keys[j]])
			assert_gt(d, DIFF_MIN, "D-162: %s e %s precisam ser distinguiveis (diferenca %.3f)" % [keys[i], keys[j], d])


func test_fundo_transparente_ou_na_paleta_e_sem_neon() -> void:
	var imgs: Dictionary = _images(all_image_ids())
	for id: String in imgs:
		var img: Image = imgs[id]
		for k: int in 4:
			var c: Color = corner_color(img, k)
			var ok: bool = c.a <= 0.1 or (c.a >= 0.9 and palette_dist(c) <= CORNER_TOL)
			assert_true(ok, "D-162: %s canto %d transparente ou na paleta da D-137 (veio %s)" % [id, k, c])
		var st: Dictionary = stats(img)
		assert_lte(float(st["neon"]), NEON_FRACTION_MAX,
			"D-162: %s sem neon (%.1f%% de pixels saturados e brilhantes)" % [id, float(st["neon"]) * 100.0])


# --- origem: o proprio modelo 3D -------------------------------------------------------

func test_manifesto_aponta_o_modelo_de_cada_peca() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	assert_eq(str(m.get("gerador", "")), GENERATOR, "D-162: o manifesto diz qual script gerou as imagens")
	var pecas: Dictionary = m["pecas"]
	var models: Resource = load(ITEM_MODELS)
	var outfits: Resource = load(OUTFITS)
	for id: String in all_image_ids():
		var e: Variant = pecas.get(id, null)
		if not (e is Dictionary):
			fail_test("D-162: o manifesto nao tem a peca %s" % id)
			continue
		var entry: Dictionary = e
		var tipo: String = str(entry.get("tipo", ""))
		if WEAPON_IDS.has(id):
			assert_eq(tipo, "arma", "%s: tipo arma" % id)
			var want: String = str((models.call(&"get_weapon", id) as Dictionary).get("scene", "")) if models != null else ""
			assert_ne(want, "", "apoio: modelo da arma %s nos dados da D-120" % id)
			assert_eq(str(entry.get("modelo", "")), want, "D-162: %s e o render do mesmo modelo da mao (D-120)" % id)
		elif ARMOR_IDS.has(id):
			assert_eq(tipo, "armadura", "%s: tipo armadura" % id)
			assert_true(bool(entry.get("vestida", false)), "D-162: %s renderizada vestida na heroina (D-159)" % id)
			var want_set: Array = []
			if outfits != null:
				for piece: Variant in (outfits.call(&"pieces_of", id) as Array):
					var sc: PackedScene = (piece as Resource).get("scene") as PackedScene
					if sc != null and not want_set.has(sc.resource_path):
						want_set.append(sc.resource_path)
			want_set.sort()
			var got: Array = (entry.get("modelos", []) as Array).duplicate()
			got.sort()
			assert_false(want_set.is_empty(), "apoio: pecas vestidas de %s nos dados da D-159" % id)
			assert_eq(got, want_set, "D-162: %s usa as pecas vestidas da D-159 (modelos)" % id)
		elif I.ids().has(id):
			assert_eq(tipo, "item", "%s: tipo item" % id)
			var mp: String = str(entry.get("modelo", ""))
			assert_true(mp != "" and ResourceLoader.exists(mp), "D-162: %s renderizado de um modelo 3D que existe (%s)" % [id, mp])
		else:
			assert_eq(tipo, "icone", "D-162: %s e um icone simples" % id)


func test_gerado_por_script() -> void:
	assert_true(ResourceLoader.exists(GENERATOR), "D-162: existe o gerador %s (assets sao codigo)" % GENERATOR)
	var repo: String = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	assert_true(FileAccess.file_exists(repo.path_join(GENERATOR_PS1)),
		"D-162: existe %s (roda o gerador com o renderizador numa area de trabalho invisivel, D-022)" % GENERATOR_PS1)


func test_itens_da_fase_3_tem_miniatura() -> void:
	if not has_phase3():
		pending("D-162: a fase 3 da D-158 (itens passivos) ainda nao existe; os 10 itens da Loja ganham imagem quando ela entrar")
		return
	var ids: PackedStringArray = phase3_shop_ids()
	var imgs: Dictionary = _images(ids)
	for id: String in imgs:
		_check_content(id, imgs[id])
	var keys: Array = imgs.keys()
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			assert_gt(diff32(imgs[keys[i]], imgs[keys[j]]), DIFF_MIN, "D-162: %s x %s distinguiveis" % [keys[i], keys[j]])
