extends "res://tests/_support/contract_test.gd"
## D-152 (vegetacao realista do mundo aberto com os modelos e texturas do Poly Haven, CC0): pipeline,
## manifesto, licenca, orcamento por modelo, materiais fotograficos, alfa das cartas e dados do mundo.
## Contrato: tests/CONTRATO_vegetacao_d152.md. A cena (instancias no Arena3D/Decoracao3D, orcamento na
## tela, sombra) fica em tests/kiting/test_vegetacao_mundo_d152.gd.

const Veg = preload("res://tests/_support/vegetacao_d152.gd")
const Deco = preload("res://tests/_support/decoracao.gd")
const Obs = preload("res://tests/_support/obstaculos.gd")

const HEIGHT_TOL: float = 0.05
const TRIS_TOL: float = 0.02


func _manifest() -> Dictionary:
	var m: Dictionary = Veg.manifest()
	if m.is_empty():
		fail_test("contrato D-152: falta (ou e invalido) %s (pipeline %s)" % [Veg.MANIFEST, Veg.SCRIPT_PATH])
	return m


func _entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var m: Dictionary = _manifest()
	for v: Variant in m.get("models", []):
		if v is Dictionary:
			out.append(v as Dictionary)
	if out.is_empty() and not m.is_empty():
		fail_test("contrato D-152: manifesto sem modelos")
	return out


# === pipeline, manifesto e licenca ===============================================================

func test_pipeline_e_manifesto_com_origem_e_licenca() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var root: String = Deco.repo_path("")
	assert_true(FileAccess.file_exists(root.path_join(Veg.SCRIPT_PATH)), "assets sao codigo: falta %s" % Veg.SCRIPT_PATH)
	var script_text: String = FileAccess.get_file_as_string(root.path_join(Veg.SCRIPT_PATH))
	assert_eq(str(m.get("script", "")), Veg.SCRIPT_PATH, "manifesto: \"script\" = %s" % Veg.SCRIPT_PATH)
	assert_eq(str(m.get("look", "")), Veg.LOOK, "manifesto: \"look\": \"%s\" (D-152)" % Veg.LOOK)
	assert_eq(str(m.get("source_dir", "")), Veg.VENDOR, "manifesto: origem %s (ja baixado, nada de download novo)" % Veg.VENDOR)
	assert_string_contains(str(m.get("license", "")), "CC0", "manifesto: licenca CC0")
	assert_string_contains(str(m.get("license", "")).to_lower(), "poly haven", "manifesto: licenca cita o Poly Haven")
	var problems: PackedStringArray = []
	for e: Dictionary in _entries():
		var name: String = str(e.get("name", ""))
		if not name.begins_with("veg_"):
			problems.append("%s: id sem o prefixo veg_ (D-152)" % name)
		if str(e.get("file", "")) != name + ".glb" or not ResourceLoader.exists(Veg.DIR.path_join(name + ".glb")):
			problems.append("%s: falta %s/%s.glb importado" % [name, Veg.DIR, name])
		for key: String in ["kind", "technique", "sources", "authors", "source_tris", "tris", "surfaces", "height", "budget", "normal_baked"]:
			if not e.has(key):
				problems.append("%s: manifesto sem \"%s\"" % [name, key])
		var kind: String = str(e.get("kind", ""))
		if not Veg.KINDS.has(kind):
			problems.append("%s: kind '%s' fora de %s" % [name, kind, Veg.KINDS])
			continue
		if not (Veg.TECHNIQUE[kind] as Array).has(str(e.get("technique", ""))):
			problems.append("%s (%s): technique '%s' (esperado %s)" % [name, kind, e.get("technique", ""), Veg.TECHNIQUE[kind]])
		var srcs: Array = e.get("sources", []) if e.get("sources", []) is Array else []
		if srcs.is_empty():
			problems.append("%s: sem \"sources\" (pastas do Poly Haven de origem)" % name)
		for s: Variant in srcs:
			var sid: String = str(s)
			if not Veg.SOURCE_MODELS.has(sid) and not Veg.SOURCE_TEXTURES.has(sid):
				problems.append("%s: origem '%s' fora dos assets baixados para a D-152" % [name, sid])
				continue
			var dir: String = Veg.source_dir(sid, root)
			if dir == "":
				problems.append("%s: origem %s/[models/]%s sem LICENSE.txt" % [name, Veg.VENDOR, sid])
			elif not FileAccess.get_file_as_string(dir.path_join("LICENSE.txt")).contains("CC0"):
				problems.append("%s: origem %s sem CC0 no LICENSE.txt" % [name, sid])
			if not script_text.contains(sid):
				problems.append("%s: o pipeline %s nao cita a origem '%s' (assets sao codigo)" % [name, Veg.SCRIPT_PATH, sid])
		var budget: int = int(e.get("budget", 0))
		if budget <= 0 or budget > int(Veg.TRIS_MAX[kind]):
			problems.append("%s (%s): budget %d fora de (0, %d]" % [name, kind, budget, Veg.TRIS_MAX[kind]])
		if int(e.get("tris", 0)) > budget:
			problems.append("%s: %d triangulos > budget %d" % [name, int(e.get("tris", 0)), budget])
		if int(e.get("source_tris", 0)) < int(e.get("tris", 0)):
			problems.append("%s: source_tris %d < tris %d (deveria ser os triangulos do original)" % [name, int(e.get("source_tris", 0)), int(e.get("tris", 0))])
		# Reducao grande de malha: normal assada do original (cartas ja trazem a normal da foto/atlas).
		if str(e.get("technique", "")) == "malha_reduzida" and int(e.get("tris", 0)) * 2 < int(e.get("source_tris", 0)) \
				and not bool(e.get("normal_baked", false)):
			problems.append("%s: reduzido de %d para %d triangulos sem normal assada do original (normal_baked)" % [name, int(e.get("source_tris", 0)), int(e.get("tris", 0))])
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 20)))


func test_variedade_e_origens_por_tipo() -> void:
	var entries: Array[Dictionary] = _entries()
	if entries.is_empty():
		return
	var problems: PackedStringArray = []
	var per_kind: Dictionary = {}
	var srcs_kind: Dictionary = {}
	for e: Dictionary in entries:
		var k: String = str(e.get("kind", ""))
		per_kind[k] = int(per_kind.get(k, 0)) + 1
		if not srcs_kind.has(k):
			srcs_kind[k] = {}
		for s: Variant in (e.get("sources", []) if e.get("sources", []) is Array else []):
			(srcs_kind[k] as Dictionary)[str(s)] = true
		# Grama e juncos: cartas do atlas assado do grass_medium_02 (o original tem ~1 milhao de triangulos).
		var es: Array = e.get("sources", []) if e.get("sources", []) is Array else []
		if k in ["grama", "junco"] and not es.has("grass_medium_02"):
			problems.append("%s: grama/junco sem o atlas do grass_medium_02" % e.get("name", "?"))
	for k: String in Veg.MIN_PER_KIND:
		if int(per_kind.get(k, 0)) < int(Veg.MIN_PER_KIND[k]):
			problems.append("tipo %s: %d modelos (>= %d)" % [k, int(per_kind.get(k, 0)), Veg.MIN_PER_KIND[k]])
	var arv: Dictionary = srcs_kind.get("arvore", {})
	for s: String in ["pine_sapling_small", "fir_sapling"]:
		if not arv.has(s):
			problems.append("arvores: nenhuma com a copa assada do %s" % s)
	var bark: bool = false
	for s: String in Veg.BARKS:
		bark = bark or arv.has(s)
	if not bark:
		problems.append("arvores: tronco sem casca fotografica (%s)" % [Veg.BARKS])
	var arb: Dictionary = srcs_kind.get("arbusto", {})
	for s: String in ["shrub_03", "shrub_04"]:
		if not arb.has(s):
			problems.append("arbustos: nenhum do %s" % s)
	if not (srcs_kind.get("planta", {}) as Dictionary).has("fern_02"):
		problems.append("plantas: nenhuma samambaia (fern_02)")
	var stumps: int = 0
	for s: String in Veg.STUMPS:
		stumps += 1 if (srcs_kind.get("toco", {}) as Dictionary).has(s) else 0
	if stumps < 2:
		problems.append("tocos: %d origens de %s (>= 2)" % [stumps, Veg.STUMPS])
	var herb: bool = false
	for s: String in Veg.HERBS_FLOR:
		herb = herb or (srcs_kind.get("flor", {}) as Dictionary).has(s)
	if not herb:
		problems.append("flor (erva baixa de clareira): nenhuma de %s" % [Veg.HERBS_FLOR])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_creditos_da_vegetacao() -> void:
	var entries: Array[Dictionary] = _entries()
	if entries.is_empty():
		return
	var root: String = Deco.repo_path("")
	var path: String = Veg.DIR.path_join("CREDITOS.md")
	assert_true(FileAccess.file_exists(path), "falta %s" % path)
	var text: String = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	assert_string_contains(text, "CC0", "creditos: licenca CC0")
	var seen: Dictionary = {}
	for e: Dictionary in entries:
		for s: Variant in (e.get("sources", []) if e.get("sources", []) is Array else []):
			seen[str(s)] = true
	var problems: PackedStringArray = []
	for sid: String in seen:
		if not text.contains("polyhaven.com/a/%s" % sid):
			problems.append("creditos sem polyhaven.com/a/%s" % sid)
		var dir: String = Veg.source_dir(sid, root)
		if dir == "":
			continue
		var lic: String = FileAccess.get_file_as_string(dir.path_join("LICENSE.txt"))
		for line: String in lic.split("\n"):
			if line.begins_with("Autores:"):
				for a: String in line.trim_prefix("Autores:").split(","):
					if a.strip_edges() != "" and not text.contains(a.strip_edges()):
						problems.append("creditos de %s sem o autor %s" % [sid, a.strip_edges()])
	var top: String = FileAccess.get_file_as_string("res://assets/CREDITOS.md") if FileAccess.file_exists("res://assets/CREDITOS.md") else ""
	if not top.contains("vegetacao_realista"):
		problems.append("res://assets/CREDITOS.md sem a secao da vegetacao_realista")
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 20)))


# === orcamento por modelo =========================================================================

func test_orcamento_por_modelo_na_malha_do_jogo() -> void:
	var entries: Array[Dictionary] = _entries()
	if entries.is_empty():
		return
	if need_script(Veg.BUILDER) == null:
		return
	var problems: PackedStringArray = []
	for e: Dictionary in entries:
		var name: String = str(e.get("name", ""))
		var kind: String = str(e.get("kind", ""))
		var mesh: ArrayMesh = Veg.baked(name)
		if mesh == null or mesh.get_surface_count() == 0:
			problems.append("%s: DecorationBuilder.model_mesh nao acha o modelo (MODEL_DIRS com %s)" % [name, Veg.DIR])
			continue
		var tris: int = Veg.mesh_tris(mesh)
		var cap: int = int(Veg.TRIS_MAX.get(kind, 0))
		if tris > cap:
			problems.append("%s (%s): %d triangulos na malha do jogo (> %d)" % [name, kind, tris, cap])
		if absf(float(tris - int(e.get("tris", 0)))) > maxf(2.0, TRIS_TOL * float(tris)):
			problems.append("%s: manifesto diz %d triangulos, a malha do jogo tem %d" % [name, int(e.get("tris", 0)), tris])
		var surf: int = mesh.get_surface_count()
		if surf > int(Veg.SURF_MAX.get(kind, 1)):
			problems.append("%s (%s): %d superficies (> %d; cada uma e um draw por MultiMesh)" % [name, kind, surf, Veg.SURF_MAX.get(kind, 1)])
		if surf != int(e.get("surfaces", -1)):
			problems.append("%s: manifesto diz %d superficies, a malha tem %d" % [name, int(e.get("surfaces", -1)), surf])
		var h: float = mesh.get_aabb().size.y
		if absf(h - float(e.get("height", 0.0))) > maxf(HEIGHT_TOL, 0.05 * h):
			problems.append("%s: altura %.2f m no manifesto, %.2f m na malha" % [name, float(e.get("height", 0.0)), h])
		if mesh.get_aabb().position.y < -0.1 or h <= 0.05:
			problems.append("%s: base fora do chao (y min %.2f) ou altura %.2f" % [name, mesh.get_aabb().position.y, h])
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 20)))


# === materiais ====================================================================================

func test_materiais_com_texturas_fotograficas() -> void:
	var entries: Array[Dictionary] = _entries()
	if entries.is_empty():
		return
	var problems: PackedStringArray = []
	for e: Dictionary in entries:
		var name: String = str(e.get("name", ""))
		var mesh: ArrayMesh = Veg.baked(name)
		if mesh == null:
			problems.append("%s: sem malha" % name)
			continue
		for si: int in mesh.get_surface_count():
			var where: String = "%s/sup %d" % [name, si]
			var mat: BaseMaterial3D = mesh.surface_get_material(si) as BaseMaterial3D
			if mat == null:
				problems.append("%s: material nao e StandardMaterial3D/ORMMaterial3D" % where)
				continue
			if mat.metallic > Veg.MAX_METALLIC or mat.roughness < Veg.MIN_ROUGHNESS:
				problems.append("%s: metallic %.2f / roughness %.2f (fosco: <= %.2f / >= %.2f)" % [where, mat.metallic, mat.roughness, Veg.MAX_METALLIC, Veg.MIN_ROUGHNESS])
			if mat.emission_enabled:
				problems.append("%s: emissao ligada (nada brilha no cenario)" % where)
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				problems.append("%s: alfa por mistura (sem ordenacao/sombra; use scissor ou hash)" % where)
			if not mat.normal_enabled or mat.normal_texture == null:
				problems.append("%s: sem normal map (foto ou assada do original)" % where)
			if mat.albedo_color.v < Veg.MIN_TINT_V:
				problems.append("%s: albedo_color %s escuro: a cor vem da foto, a tinta so gradua" % [where, mat.albedo_color.to_html(false)])
			var st: Dictionary = Veg.albedo_stats(mat)
			if not bool(st.get("ok", false)):
				problems.append("%s: %s" % [where, st.get("why", "")])
				continue
			if not bool(st.get("mipmaps", false)):
				problems.append("%s: albedo sem mipmaps (cartas cintilam de longe; D-002)" % where)
			if float(st["std"]) < Veg.MIN_LUMA_STD or float(st["highpass"]) < Veg.MIN_HIGHPASS:
				problems.append("%s: albedo sem detalhe fotografico (desvio %.3f >= %.3f, passa-alta %.4f >= %.4f): cor lisa" % [where, float(st["std"]), Veg.MIN_LUMA_STD, float(st["highpass"]), Veg.MIN_HIGHPASS])
			var c: Color = st["mean"]
			var l: float = Veg.luma(c)
			if l < Veg.LUMA_RANGE.x or l > Veg.LUMA_RANGE.y:
				problems.append("%s: luma media %.3f fora de [%.2f, %.2f] (casar com o chao fotografico)" % [where, l, Veg.LUMA_RANGE.x, Veg.LUMA_RANGE.y])
			var cut: bool = Veg.is_cutout(mat)
			var max_sat: float = Veg.FOLIAGE_MAX_SAT if cut else Veg.MAX_SAT
			if c.s > max_sat:
				problems.append("%s: cor media %s saturada %.2f (> %.2f; sem verde de desenho)" % [where, c.to_html(false), c.s, max_sat])
			if cut and (c.h < Veg.FOLIAGE_HUE.x or c.h > Veg.FOLIAGE_HUE.y):
				problems.append("%s: folhagem com matiz %.2f fora de [%.2f, %.2f] (verde/oliva natural)" % [where, c.h, Veg.FOLIAGE_HUE.x, Veg.FOLIAGE_HUE.y])
			if Obs.vivid_cyan_or_violet(c):
				problems.append("%s: cor %s ciano/violeta saturada" % [where, c.to_html(false)])
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 24)))


func test_alfa_correto_nas_cartas() -> void:
	var entries: Array[Dictionary] = _entries()
	if entries.is_empty():
		return
	var problems: PackedStringArray = []
	for e: Dictionary in entries:
		var name: String = str(e.get("name", ""))
		var kind: String = str(e.get("kind", ""))
		var mesh: ArrayMesh = Veg.baked(name)
		if mesh == null:
			continue
		var cutouts: int = 0
		for si: int in mesh.get_surface_count():
			var where: String = "%s/sup %d" % [name, si]
			var mat: BaseMaterial3D = mesh.surface_get_material(si) as BaseMaterial3D
			if mat == null:
				continue
			if not Veg.is_cutout(mat):
				if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					problems.append("%s: transparencia %d (opaca = DISABLED; carta = scissor/hash)" % [where, mat.transparency])
				continue
			cutouts += 1
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR \
					and (mat.alpha_scissor_threshold < Veg.SCISSOR_RANGE.x or mat.alpha_scissor_threshold > Veg.SCISSOR_RANGE.y):
				problems.append("%s: alpha_scissor_threshold %.2f fora de [%.1f, %.1f]" % [where, mat.alpha_scissor_threshold, Veg.SCISSOR_RANGE.x, Veg.SCISSOR_RANGE.y])
			if mat.cull_mode != BaseMaterial3D.CULL_DISABLED:
				problems.append("%s: carta sem as duas faces (cull_mode %d; esperado CULL_DISABLED)" % [where, mat.cull_mode])
			var st: Dictionary = Veg.albedo_stats(mat)
			if not st.has("clear"):
				problems.append("%s: %s" % [where, st.get("why", "")])
				continue
			if not bool(st.get("has_alpha", false)):
				problems.append("%s: atlas sem canal alfa" % where)
			if float(st["clear"]) < Veg.MIN_CLEAR_FRAC or float(st["solid"]) < Veg.MIN_SOLID_FRAC:
				problems.append("%s: atlas com %.0f%% transparente e %.0f%% opaco (>= %.0f%% cada: recorte de verdade)" % [where, 100.0 * float(st["clear"]), 100.0 * float(st["solid"]), 100.0 * Veg.MIN_CLEAR_FRAC, 100.0 * Veg.MIN_SOLID_FRAC])
		if Veg.CARD_KINDS.has(kind) and cutouts == 0:
			problems.append("%s (%s): nenhuma superficie de carta recortada (scissor/hash)" % [name, kind])
		if kind == "arvore" and mesh.get_surface_count() == 2 and cutouts != 1:
			problems.append("%s: arvore com 2 superficies = tronco opaco + copa recortada (veio %d recortadas)" % [name, cutouts])
		if kind == "toco" and cutouts > 0:
			problems.append("%s: toco e malha opaca (sem carta)" % name)
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 20)))


# === dados do mundo ===============================================================================

func test_dados_do_mundo_usam_a_vegetacao_realista() -> void:
	var r: Resource = Veg.rules()
	if r == null:
		fail_test("contrato: falta %s" % Veg.RULES_DATA)
		return
	var veg: Dictionary = Veg.models()
	var tags: Dictionary = Veg.asset_tags(r)
	var shadow: Dictionary = Veg.asset_shadow(r)
	var lists: Dictionary = Veg.world_lists(r)
	var problems: PackedStringArray = []
	var used_kinds: Dictionary = {}
	var trees: Dictionary = {}
	for key: String in lists:
		for id: String in (lists[key] as PackedStringArray):
			if Obs.is_library_module(id):
				continue  # procedural da biblioteca: o gerador do mundo ja descarta (D-119)
			if Veg.is_lowpoly_veg(id):
				problems.append("%s: '%s' e vegetacao low-poly (Quaternius/Kenney); D-152: so a vegetacao realista no mundo aberto" % [key, id])
				continue
			var t: PackedStringArray = tags.get(id, PackedStringArray())
			var is_veg_tag: bool = false
			for vt: String in Veg.VEG_TAGS:
				is_veg_tag = is_veg_tag or t.has(vt)
			if is_veg_tag and not veg.has(id):
				problems.append("%s: '%s' (etiquetas %s) e vegetacao fora do manifesto %s" % [key, id, t, Veg.MANIFEST])
			if veg.has(id):
				var kind: String = Veg.kind_of(id)
				used_kinds[kind] = true
				if kind == "arvore":
					trees[id] = true
				if not t.has(kind):
					problems.append("%s: '%s' sem a etiqueta '%s' (kind do manifesto) no AssetModule" % [key, id, kind])
	for k: String in Veg.KINDS:
		if not used_kinds.has(k):
			problems.append("nenhum modelo realista do tipo '%s' nos dados do mundo" % k)
	if trees.size() < 2:
		problems.append("arvores realistas usadas: %d (>= 2: pinheiro e abeto)" % trees.size())
	# Bosques e borda de floresta: so vegetacao realista; >= 3 modelos no bosque (D-119).
	var bm: Dictionary = r.get("blocker_models") if "blocker_models" in r else {}
	for key: String in ["bosque", "borda_floresta"]:
		var ids: PackedStringArray = PackedStringArray(bm.get(key, PackedStringArray()))
		var n: Dictionary = {}
		for id: String in ids:
			if not veg.has(id):
				problems.append("blocker_models.%s: '%s' nao e vegetacao realista" % [key, id])
			n[id] = true
		if n.size() < (3 if key == "bosque" else 2):
			problems.append("blocker_models.%s: %d modelos (>= %d)" % [key, n.size(), 3 if key == "bosque" else 2])
	var bed: int = 0
	for id: String in PackedStringArray(bm.get("canteiro", PackedStringArray())):
		bed += 1 if veg.has(id) else 0
	if bed < 2:
		problems.append("blocker_models.canteiro: %d modelos de vegetacao realista (>= 2; as pedras ficam com a D-154)" % bed)
	# Sombra so onde compensa: arvores (e tocos).
	for id: String in veg:
		if bool(shadow.get(id, false)) and not (Veg.kind_of(id) in ["arvore", "toco"]):
			problems.append("AssetModule '%s' (%s) com cast_shadow: sombra so nas arvores e tocos" % [id, Veg.kind_of(id)])
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 30)))
