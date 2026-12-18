extends "res://tests/_support/contract_test.gd"
## D-153: pontes, vaus e ruinas realistas. As pecas lisas do Kenney (bridge_*, path_stone*,
## stone_smallFlat*, statue_*) saem do mundo aberto do Kiting; entram modelos gerados por script
## (art/blender/estruturas.py -> res://assets/estruturas/<id>.glb + manifest.json) so com material ja
## baixado do Poly Haven (CC0): pontes de tabuas (Old Planks 02, Brown Planks 05) com vigas e
## guarda-corpo, pontes de pedra (Mossy Stone Wall) com mureta, vaus de pedras escaneadas (Stone 01,
## Namaqualand Stones 01, Rock 07, Rock 09) e ruinas de pedra lavrada (Defense Wall 02 / shader das
## rochas da D-151). Foscos, sem emissao, cores que casam com o chao fotografico (D-149/D-151), sem
## esticar a textura, ponte cobrindo a travessia e dentro do orcamento (D-119, D-129, D-002).
## Contrato: tests/CONTRATO_pontes_d153.md.

const Est = preload("res://tests/_support/estruturas_d153.gd")
const Obs = preload("res://tests/_support/obstaculos.gd")
const Tex = preload("res://tests/_support/texturas_d151.gd")
const Deco = preload("res://tests/_support/decoracao.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const BUILDER: String = "res://src/core/decoration_builder.gd"
const MODE_SEEDS: Array[int] = [1001, 7002]
const BUDGET_SEEDS: Array[int] = [1001, 7001, 7002]
const GEO_SEEDS: Array[int] = [7001, 7002, 7003, 7004]

# --- orcamento por modelo (triangulos) e superficies ------------------------------------------
const TRIS: Dictionary = {"ponte": Vector2i(150, 900), "vau": Vector2i(120, 400), "ruina": Vector2i(120, 360)}
const MAX_SURFACES: int = 3
## Triangulos das estruturas (pontes, vaus, ruinas do pacote) visiveis no Arena3D + Decoracao3D.
const MAX_VISIBLE_TRIS: int = 40000

# --- pecas de ponte (eixo local X = ao longo da travessia, Z = largura; encaixe do gerador) ----
const PIECE_LEN: Vector2 = Vector2(1.85, 2.3)
const PIECE_WIDTH: Vector2 = Vector2(5.8, 6.6)
const DECK_TOP: float = 0.4
const DECK_TOL: float = 0.05
## Faixa de passagem (|z| <= isto): nada acima do tabuleiro.
const WALK_BAND: float = 2.3
## Bordas (|z| >= isto): guarda-corpo de madeira / mureta de pedra.
const EDGE: float = 2.5
const WOOD_RAIL: Vector2 = Vector2(0.7, 0.95)
const STONE_PARAPET: Vector2 = Vector2(0.4, 0.95)
## Tabuas: pecas soltas atravessadas (>= 4 m ao longo de Z, <= 0,45 m ao longo de X) no topo.
const MIN_PLANKS: int = 5
const PLANK_MIN_Z: float = 4.0
const PLANK_MAX_X: float = 0.45
## Vigas: pecas ao longo de X (>= 1,6 m) abaixo do tabuleiro.
const MIN_BEAMS: int = 2
const BEAM_MIN_X: float = 1.6

# --- vaus ---------------------------------------------------------------------------------------
const FORD_HEIGHT: Vector2 = Vector2(0.12, 0.45)
const FORD_FOOT: Vector2 = Vector2(0.5, 1.8)
## Topo (60% de cima) com no maximo isto da area em plano horizontal: laje lisa ~1, pedra escaneada < 0,5.
const FORD_MAX_FLAT: float = 0.5
const MIN_SCANS: int = 3

# --- ruinas ------------------------------------------------------------------------------------
const COLUMN_MIN_H: float = 1.8
const RUIN_MAX_H: float = 3.2
const COLUMN_FLARE: float = 1.1
## Fratura nos 20% de cima: desvio da altura das faces viradas para cima >= isto e no maximo
## BROKEN_MAX_FLAT da area em plano horizontal (corte reto ou degraus ~1).
const BROKEN_TOP_RELIEF: float = 0.03
const BROKEN_MAX_FLAT: float = 0.5
const OBELISK_TAPER: float = 0.75
const WALL_MIN_BLOCKS: int = 6

# --- fotos e cores (albedo sRGB medio x tinta, antes da luz) ------------------------------------
const PHOTO_PX: int = 128
const PHOTO_DETAIL_MIN: float = 0.012
const WOOD_LUMA: Vector2 = Vector2(0.12, 0.42)
const WOOD_SAT_MAX: float = 0.5
const STONE_LUMA: Vector2 = Vector2(0.15, 0.45)
const STONE_SAT_MAX: float = 0.3
## Legibilidade (D-101/D-119): com saturacao >= isto, matiz a >= MIN_RED_GAP do vermelho do time
## inimigo e do dano.
const GRAY_SAT: float = 0.15
const MIN_RED_GAP: float = 0.1

# --- sem esticar --------------------------------------------------------------------------------
## Metros por repeticao da textura (mediana ponderada pela area) e anisotropia do UV.
const PLANK_TILE_M: Vector2 = Vector2(0.8, 4.0)
const WALL_TILE_M: Vector2 = Vector2(1.0, 6.0)
const MAX_ANISO: float = 2.0
const ANISO_AREA: float = 0.95
const SCAN_ANISO_AREA: float = 0.85

# --- travessia ----------------------------------------------------------------------------------
const CROSS_REACH: float = 1.5
const AXIS_COVER: float = 0.98
const SIDE_SLACK: float = 0.1

var _mesh_cache: Dictionary = {}


# === helpers ====================================================================================

func _manifest() -> Dictionary:
	var m: Dictionary = Est.manifest()
	if m.is_empty():
		fail_test("D-153: falta (ou e invalido) %s (pacote de pontes, vaus e ruinas gerado por %s)" % [Est.MANIFEST, Est.SCRIPT_PATH])
	return m


func _mesh(id: String) -> ArrayMesh:
	if _mesh_cache.has(id):
		return _mesh_cache[id]
	var mesh: ArrayMesh = null
	if ResourceLoader.exists(BUILDER) and ResourceLoader.exists(LIBRARY):
		var v: Variant = (load(BUILDER) as GDScript).call(&"model_mesh", id, load(LIBRARY))
		mesh = v as ArrayMesh
	_mesh_cache[id] = mesh
	return mesh


## Ids do pacote por tipo ("ponte" | "vau" | "ruina").
func _ids_of(kind: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var es: Dictionary = Est.entries()
	for id: String in es:
		if str((es[id] as Dictionary).get("kind", "")) == kind:
			out.append(id)
	out.sort()
	return out


## Camadas de textura de um modelo (manifesto `textures`).
func _layers(id: String) -> PackedStringArray:
	var e: Dictionary = Est.entries().get(id, {})
	return PackedStringArray(e.get("textures", []))


func _is_stone_bridge(id: String) -> bool:
	return _layers(id).has(Est.BRIDGE_STONE) and not (_layers(id).has(Est.PLANKS[0]) or _layers(id).has(Est.PLANKS[1]))


static func _hue_gap(a: float, b: float) -> float:
	var g: float = absf(a - b)
	return minf(g, 1.0 - g)


func _color_problem(what: String, c: Color, wood: bool) -> String:
	var l: float = Est.luma(c)
	var lr: Vector2 = WOOD_LUMA if wood else STONE_LUMA
	var smax: float = WOOD_SAT_MAX if wood else STONE_SAT_MAX
	if l < lr.x or l > lr.y:
		return "%s: luma media %.3f fora de [%.2f, %.2f] (casa com o chao fotografico, D-149/D-151)" % [what, l, lr.x, lr.y]
	if c.s > smax:
		return "%s: saturacao media %.2f > %.2f (escurecida e dessaturada para o estilo A)" % [what, c.s, smax]
	if c.s >= GRAY_SAT and (_hue_gap(c.h, Palette.TIME_INIMIGO.h) < MIN_RED_GAP or _hue_gap(c.h, Palette.DANO.h) < MIN_RED_GAP):
		return "%s: matiz %.3f perto do vermelho do time inimigo/dano (sat %.2f; legibilidade D-101/D-119)" % [what, c.h, c.s]
	return ""


## Materiais das MultiMesh das estruturas no modo: {id: [Material por superficie]} + {"_vis_tris": int}.
func _mode_materials(seed: int) -> Dictionary:
	var out: Dictionary = {}
	var m: Node = spawn_mode(SCENE, {"level": "facil", "player_pos": [0, 0, 0], "enemies_passive": true,
		"map_seed": seed, "enemies": []})
	if m == null:
		return out
	await wait_physics_frames(3)
	var es: Dictionary = Est.entries()
	var vis_tris: int = 0
	for root_name: String in ["Arena3D", "Decoracao3D"]:
		var root: Node = m.get_node_or_null(root_name)
		if root == null:
			fail_test("contrato: o modo tem o filho %s" % root_name)
			return {}
		for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
			var id: String = str(mmi.get_meta(&"modelo", ""))
			if not es.has(id) or mmi.multimesh == null or mmi.multimesh.mesh == null:
				continue
			var mesh: Mesh = mmi.multimesh.mesh
			if mmi.is_visible_in_tree():
				var mm: MultiMesh = mmi.multimesh
				vis_tris += Deco.mesh_tris(mesh) * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
			if out.has(id):
				continue
			var mats: Array = []
			for si: int in mesh.get_surface_count():
				mats.append(mmi.material_override if mmi.material_override != null else mesh.surface_get_material(si))
			out[id] = mats
	out["_vis_tris"] = vis_tris
	m.queue_free()
	await wait_physics_frames(1)
	return out


# === pacote, manifesto, licenca e orcamento =====================================================

func test_pacote_de_estruturas_com_manifesto_licenca_e_orcamento() -> void:
	assert_true(FileAccess.file_exists(Deco.repo_path(Est.SCRIPT_PATH)), "D-153: assets sao codigo: falta %s" % Est.SCRIPT_PATH)
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	assert_eq(str(m.get("script", "")), Est.SCRIPT_PATH, "manifesto: \"script\": \"%s\"" % Est.SCRIPT_PATH)
	assert_eq(str(m.get("look", "")), Obs.LOOK_A, "manifesto: \"look\": \"%s\" (estilo A, D-125)" % Obs.LOOK_A)
	assert_string_contains(str(m.get("license", "")), "CC0", "manifesto: licenca CC0")
	assert_string_contains(str(m.get("license", "")), "Poly Haven", "manifesto: licenca cita o Poly Haven")
	var problems: PackedStringArray = []
	var es: Dictionary = Est.entries()
	for id: String in es:
		var e: Dictionary = es[id]
		var kind: String = str(e.get("kind", ""))
		if not TRIS.has(kind):
			problems.append("%s: kind '%s' (esperado ponte, vau ou ruina)" % [id, kind])
			continue
		var re: String = Est.BRIDGE_RE if kind == "ponte" else (Est.FORD_RE if kind == "vau" else Est.RUIN_RE)
		if Est.re_match(re, id) == null:
			problems.append("%s: id fora do padrao %s" % [id, re])
		if str(e.get("file", "")) != id + ".glb" or not ResourceLoader.exists(Est.DIR.path_join(id + ".glb")):
			problems.append("%s: falta %s/%s.glb" % [id, Est.DIR, id])
		for key: String in ["tris", "height", "textures", "source"]:
			if not e.has(key):
				problems.append("%s: manifesto sem \"%s\"" % [id, key])
		if (e.get("textures", []) as Array).is_empty():
			problems.append("%s: \"textures\" vazio (toda superficie com foto do Poly Haven)" % id)
		if not Obs.vendor_exists(id, Deco.repo_path("")):
			problems.append("%s: \"source\" precisa listar arquivos existentes em %s (nada de download novo)" % [id, Est.VENDOR])
		var mesh: ArrayMesh = _mesh(id)
		if mesh == null or mesh.get_surface_count() == 0:
			problems.append("%s: DecorationBuilder.model_mesh nao acha o modelo (MODEL_DIRS com %s)" % [id, Est.DIR])
			continue
		var tris: int = Deco.mesh_tris(mesh)
		var lim: Vector2i = TRIS[kind]
		if tris < lim.x or tris > lim.y:
			problems.append("%s: %d triangulos fora de [%d, %d] (%s; mais detalhe que o Kenney, dentro do orcamento)" % [id, tris, lim.x, lim.y, kind])
		if mesh.get_surface_count() > MAX_SURFACES:
			problems.append("%s: %d superficies (> %d; menos draws)" % [id, mesh.get_surface_count(), MAX_SURFACES])
	for kind: String in ["ponte", "vau", "ruina"]:
		if _ids_of(kind).size() < 3:
			problems.append("pacote: so %d modelos de %s (>= 3)" % [_ids_of(kind).size(), kind])
	for rid: String in Est.RUIN_IDS:
		if not es.has(rid):
			problems.append("pacote sem a ruina '%s' (coluna, coluna quebrada, obelisco, muro e bloco)" % rid)
	assert_eq(problems.size(), 0, "D-153:\n" + "\n".join(problems.slice(0, 20)))


func test_texturas_copiadas_importadas_e_creditadas() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var used: Dictionary = {}
	var scans: Dictionary = {}
	for id: String in Est.entries():
		for l: String in _layers(id):
			used[l] = true
		var sc: String = Est.scan_of(Est.entries()[id])
		if sc != "":
			scans[sc] = true
	var problems: PackedStringArray = []
	for l: String in [Est.PLANKS[0], Est.PLANKS[1], Est.BRIDGE_STONE]:
		if not used.has(l):
			problems.append("nenhum modelo usa a textura %s (pontes de tabuas e de pedra)" % l)
	var credits: String = Tex.credit_text(Est.TEX_DIR)
	var all: String = FileAccess.get_file_as_string("res://assets/CREDITOS.md") if FileAccess.file_exists("res://assets/CREDITOS.md") else ""
	for l: String in Est.SURFACE_TEXTURES:
		if not used.has(l):
			continue
		var maps: Dictionary = Est.tex_maps(l)
		for kind: String in maps:
			problems.append_array(Tex.import_problems(str(maps[kind]), kind == "normal"))
		for word: String in [str(Est.SURFACE_NAMES[l]), str(Est.SURFACE_AUTHORS[l]), "polyhaven.com/a/" + l]:
			if not credits.contains(word):
				problems.append("%s/CREDITOS.md sem '%s'" % [Est.TEX_DIR, word])
		if not all.contains(str(Est.SURFACE_NAMES[l])):
			problems.append("assets/CREDITOS.md sem '%s'" % Est.SURFACE_NAMES[l])
	for sc: String in scans:
		var maps2: Dictionary = Est.scan_maps(sc)
		for kind: String in maps2:
			problems.append_array(Tex.import_problems(str(maps2[kind]), kind == "normal"))
		for word: String in [str(Est.SCAN_NAMES[sc]), str(Est.SCAN_AUTHORS[sc]), "polyhaven.com/a/" + sc]:
			if not credits.contains(word):
				problems.append("%s/CREDITOS.md sem '%s'" % [Est.TEX_DIR, word])
		if not all.contains(str(Est.SCAN_NAMES[sc])):
			problems.append("assets/CREDITOS.md sem '%s'" % Est.SCAN_NAMES[sc])
	if credits != "" and not credits.contains("CC0"):
		problems.append("%s/CREDITOS.md sem 'CC0'" % Est.TEX_DIR)
	assert_ne(credits, "", "D-153: %s/CREDITOS.md com origem, autor e licenca" % Est.TEX_DIR)
	assert_eq(problems.size(), 0, "D-153: texturas copiadas de %s com mipmaps, compressao na GPU, normal como normal map e credito:\n%s" % [Est.VENDOR, "\n".join(problems.slice(0, 20))])


# === dados do mundo usam os ids novos ===========================================================

func test_dados_do_mundo_usam_pontes_vaus_e_ruinas_novos() -> void:
	var r: Resource = Obs.rules()
	if r == null:
		fail_test("contrato: falta %s" % Obs.RULES_DATA)
		return
	for prop: String in ["bridge_models", "ford_models", "blocker_models", "world_rules", "assets"]:
		if not need_prop(r, prop):
			return
	var es: Dictionary = Est.entries()
	var problems: PackedStringArray = []
	# Pontes: familias completas (center + side), >= 2 de madeira (uma por textura de tabuas) e >= 1 de pedra.
	var fams: Dictionary = {}
	for id: String in PackedStringArray(r.get("bridge_models")):
		var fam: String = Est.bridge_family(id)
		if fam == "" or not es.has(id):
			problems.append("bridge_models: '%s' nao e peca ponte_center_/ponte_side_<familia> do pacote estruturas" % id)
			continue
		if not fams.has(fam):
			fams[fam] = {}
		(fams[fam] as Dictionary)[id.get_slice("_", 1)] = id
	var wood_planks: Dictionary = {}
	var stone_fams: int = 0
	for fam: String in fams:
		var parts: Dictionary = fams[fam]
		if not (parts.has("center") and parts.has("side")):
			problems.append("bridge_models: familia '%s' sem as duas pecas (center e side)" % fam)
			continue
		var ls: PackedStringArray = _layers(str(parts["center"]))
		for p: String in Est.PLANKS:
			if ls.has(p):
				wood_planks[p] = true
		if _is_stone_bridge(str(parts["center"])):
			stone_fams += 1
	for p: String in Est.PLANKS:
		if not wood_planks.has(p):
			problems.append("bridge_models: nenhuma familia de ponte de madeira com %s" % p)
	if stone_fams < 1:
		problems.append("bridge_models: nenhuma familia de ponte de pedra (%s)" % Est.BRIDGE_STONE)
	# Vaus: >= 3 pedras de >= 3 varreduras diferentes.
	var fords: PackedStringArray = PackedStringArray(r.get("ford_models"))
	var scans: Dictionary = {}
	for id: String in fords:
		if not es.has(id) or Est.re_match(Est.FORD_RE, id) == null:
			problems.append("ford_models: '%s' nao e pedra de vau (vau_*) do pacote estruturas" % id)
			continue
		var sc: String = Est.scan_of(es[id])
		if sc == "":
			problems.append("ford_models: '%s' sem varredura de origem (%s) no \"source\"" % [id, ", ".join(Est.SCANS)])
		else:
			scans[sc] = true
	if fords.size() < 3 or scans.size() < MIN_SCANS:
		problems.append("ford_models: %d pedras de %d varreduras (>= 3 pedras de >= %d varreduras)" % [fords.size(), scans.size(), MIN_SCANS])
	# Ruinas: blocos e a regra de decoracao "ruinas" com >= 3 ruinas lavradas, sem estatuas lisas.
	var ruin_lists: Dictionary = {"blocker_models['ruina']": PackedStringArray((r.get("blocker_models") as Dictionary).get("ruina", PackedStringArray()))}
	for ru: Resource in r.get("world_rules"):
		if ru != null and str(ru.get("id")) == "ruinas":
			ruin_lists["world_rules['ruinas']"] = PackedStringArray(ru.get("assets"))
	if not ruin_lists.has("world_rules['ruinas']"):
		problems.append("world_rules sem a regra 'ruinas'")
	for where: String in ruin_lists:
		var carved: Dictionary = {}
		for id: String in (ruin_lists[where] as PackedStringArray):
			if Est.re_match(Est.RUIN_RE, id) != null and es.has(id):
				carved[id] = true
			elif id.begins_with("statue_"):
				problems.append("%s: '%s' (estatua lisa do Kenney) sai; ruinas lavradas da D-153" % [where, id])
		if carved.size() < 3:
			problems.append("%s: %d ruinas lavradas do pacote (>= 3)" % [where, carved.size()])
	# Nada das pecas lisas do Kenney nas travessias.
	for id: String in PackedStringArray(r.get("bridge_models")) + fords:
		if Est.re_match(Est.OLD_RE, id) != null:
			problems.append("'%s' (peca lisa do Kenney) saiu das travessias" % id)
	# AssetModule: pontes e vaus com a etiqueta ponte; ruinas com a etiqueta ruina.
	var tags: Dictionary = {}
	for a: Resource in r.get("assets"):
		if a != null:
			tags[str(a.get("id"))] = PackedStringArray(a.get("tags"))
	for id: String in PackedStringArray(r.get("bridge_models")) + fords:
		if not (tags.has(id) and (tags[id] as PackedStringArray).has("ponte")):
			problems.append("'%s' sem AssetModule com a etiqueta ponte" % id)
	for id: String in (ruin_lists["blocker_models['ruina']"] as PackedStringArray):
		if Est.re_match(Est.RUIN_RE, id) != null and not (tags.has(id) and (tags[id] as PackedStringArray).has("ruina")):
			problems.append("'%s' sem AssetModule com a etiqueta ruina" % id)
	assert_eq(problems.size(), 0, "D-153: dados (%s):\n%s" % [Obs.RULES_DATA, "\n".join(problems.slice(0, 20))])


# === geometria: tabuas, vigas, guarda-corpo, mureta, pedras e ruinas ============================

func test_pecas_de_ponte_encaixam_no_gerador_com_tabuleiro_livre() -> void:
	var ids: PackedStringArray = _ids_of("ponte")
	assert_gte(ids.size(), 6, "D-153: >= 6 pecas de ponte (center + side de 3 familias)")
	var problems: PackedStringArray = []
	for id: String in ids:
		var mesh: ArrayMesh = _mesh(id)
		if mesh == null:
			problems.append("%s: sem malha" % id)
			continue
		var bb: AABB = mesh.get_aabb()
		if bb.size.x < PIECE_LEN.x or bb.size.x > PIECE_LEN.y:
			problems.append("%s: comprimento (X) %.2f m fora de [%.2f, %.2f] (peca de 2 m do gerador)" % [id, bb.size.x, PIECE_LEN.x, PIECE_LEN.y])
		if bb.size.z < PIECE_WIDTH.x or bb.size.z > PIECE_WIDTH.y:
			problems.append("%s: largura (Z) %.2f m fora de [%.2f, %.2f] (6 m do gerador)" % [id, bb.size.z, PIECE_WIDTH.x, PIECE_WIDTH.y])
		var deck: float = Est.max_y_in_band(mesh, WALK_BAND)
		if absf(deck - DECK_TOP) > DECK_TOL:
			problems.append("%s: topo na faixa de passagem (|z| <= %.1f) em %.2f m (tabuleiro a %.2f, nada acima dele)" % [id, WALK_BAND, deck, DECK_TOP])
		var stone: bool = _is_stone_bridge(id)
		var rail: Vector2 = STONE_PARAPET if stone else WOOD_RAIL
		var edge: float = Est.max_y_at_edges(mesh, EDGE) - DECK_TOP
		if edge < rail.x or edge > rail.y:
			problems.append("%s: %s a %.2f m acima do tabuleiro (esperado %.2f-%.2f; abaixo da visao da heroina)" % [id, "mureta" if stone else "guarda-corpo", edge, rail.x, rail.y])
		if bb.end.y > DECK_TOP + rail.y + 0.01:
			problems.append("%s: algo a %.2f m (acima de %.2f; nada tapa a heroina)" % [id, bb.end.y, DECK_TOP + rail.y])
		# Mureta/guarda-corpo dos dois lados.
		var sides: Dictionary = {}
		for c: AABB in Est.components(mesh):
			var cz: float = c.get_center().z
			if absf(cz) >= EDGE and c.end.y >= DECK_TOP + rail.x - 0.01:
				sides[signf(cz)] = true
		if sides.size() < 2:
			problems.append("%s: %s so de %d lado(s) (os dois)" % [id, "mureta" if stone else "guarda-corpo", sides.size()])
	assert_eq(problems.size(), 0, "D-153:\n" + "\n".join(problems.slice(0, 20)))


func test_pontes_de_madeira_com_tabuas_separadas_e_vigas() -> void:
	var problems: PackedStringArray = []
	var wood: int = 0
	for id: String in _ids_of("ponte"):
		if _is_stone_bridge(id):
			continue
		wood += 1
		var mesh: ArrayMesh = _mesh(id)
		if mesh == null:
			continue
		var planks: int = 0
		var beams: int = 0
		for c: AABB in Est.components(mesh):
			if c.size.z >= PLANK_MIN_Z and c.size.x <= PLANK_MAX_X and absf(c.end.y - DECK_TOP) <= DECK_TOL:
				planks += 1
			elif c.size.x >= BEAM_MIN_X and c.end.y <= DECK_TOP - 0.02:
				beams += 1
		if planks < MIN_PLANKS:
			problems.append("%s: %d tabuas separadas (>= %d pecas atravessadas de >= %.1f m e <= %.2f m de largura no topo)" % [id, planks, MIN_PLANKS, PLANK_MIN_Z, PLANK_MAX_X])
		if beams < MIN_BEAMS:
			problems.append("%s: %d vigas por baixo (>= %d pecas de >= %.1f m ao longo da travessia)" % [id, beams, MIN_BEAMS, BEAM_MIN_X])
	assert_gte(wood, 4, "D-153: >= 4 pecas de ponte de madeira (duas familias)")
	assert_eq(problems.size(), 0, "D-153:\n" + "\n".join(problems))


func test_vaus_com_pedras_escaneadas_baixas_e_com_relevo() -> void:
	var ids: PackedStringArray = _ids_of("vau")
	assert_gte(ids.size(), 3, "D-153: >= 3 pedras de vau")
	var problems: PackedStringArray = []
	var es: Dictionary = Est.entries()
	for id: String in ids:
		var e: Dictionary = es[id]
		var sc: String = Est.scan_of(e)
		if sc == "":
			problems.append("%s: origem nao e uma das pedras escaneadas (%s)" % [id, ", ".join(Est.SCANS)])
		elif not _layers(id).has(sc):
			problems.append("%s: \"textures\" sem a textura da propria varredura (%s)" % [id, sc])
		var mesh: ArrayMesh = _mesh(id)
		if mesh == null:
			continue
		var bb: AABB = mesh.get_aabb()
		if bb.end.y < FORD_HEIGHT.x or bb.end.y > FORD_HEIGHT.y:
			problems.append("%s: topo a %.2f m (esperado %.2f-%.2f: baixa para o passo, visivel na agua rasa)" % [id, bb.end.y, FORD_HEIGHT.x, FORD_HEIGHT.y])
		var foot_min: float = minf(bb.size.x, bb.size.z)
		var foot_max: float = maxf(bb.size.x, bb.size.z)
		if foot_min < FORD_FOOT.x or foot_max > FORD_FOOT.y:
			problems.append("%s: pegada %.2f x %.2f m (esperado lado menor >= %.2f e maior <= %.2f)" % [id, bb.size.x, bb.size.z, FORD_FOOT.x, FORD_FOOT.y])
		var flat: float = Est.flat_up_share(mesh, bb.end.y * 0.6)
		if flat > FORD_MAX_FLAT:
			problems.append("%s: %.0f%% do topo em plano horizontal (<= %.0f%%): pedra escaneada, nao laje lisa" % [id, flat * 100.0, FORD_MAX_FLAT * 100.0])
	assert_eq(problems.size(), 0, "D-153:\n" + "\n".join(problems))


func test_ruinas_lavradas_com_mais_detalhe() -> void:
	var problems: PackedStringArray = []
	for id: String in Est.RUIN_IDS:
		var mesh: ArrayMesh = _mesh(id)
		if mesh == null:
			problems.append("%s: sem malha (pacote estruturas)" % id)
			continue
		var bb: AABB = mesh.get_aabb()
		if bb.end.y > RUIN_MAX_H:
			problems.append("%s: %.2f m de altura (> %.1f)" % [id, bb.end.y, RUIN_MAX_H])
		for si: int in mesh.get_surface_count():
			var mat: Material = mesh.surface_get_material(si)
			if mat == null or not (Est.is_rock_shader(mat) or Obs.family(mat.resource_name) == "pedra"):
				problems.append("%s: superficie %d sem material de pedra (nome com 'stone' ou o shader das rochas, para a D-151)" % [id, si])
		var h: float = bb.end.y
		match id:
			"ruina_lavrada_coluna":
				if h < COLUMN_MIN_H:
					problems.append("%s: %.2f m (coluna >= %.1f m)" % [id, h, COLUMN_MIN_H])
				var base: float = Est.radius_between(mesh, 0.0, h * 0.08)
				var shaft: float = Est.radius_between(mesh, h * 0.4, h * 0.6)
				if base < shaft * COLUMN_FLARE:
					problems.append("%s: base (raio %.2f) nao se destaca do fuste (%.2f): coluna lavrada com base/capitel" % [id, base, shaft])
			"ruina_lavrada_coluna_quebrada":
				var spread: float = Est.top_relief(mesh, h * 0.8)
				var flat_top: float = Est.flat_up_share(mesh, h * 0.8)
				if spread < BROKEN_TOP_RELIEF or flat_top > BROKEN_MAX_FLAT:
					problems.append("%s: topo sem fratura (desvio %.3f m, >= %.2f; %.0f%% plano, <= %.0f%%): fratura irregular, nao corte reto" % [id, spread, BROKEN_TOP_RELIEF, flat_top * 100.0, BROKEN_MAX_FLAT * 100.0])
			"ruina_lavrada_obelisco":
				var low: float = Est.radius_between(mesh, 0.0, h * 0.15)
				var high: float = Est.radius_between(mesh, h * 0.75, h * 0.9)
				if high > low * OBELISK_TAPER:
					problems.append("%s: nao afina (raio %.2f no alto x %.2f na base)" % [id, high, low])
			"ruina_lavrada_muro":
				var blocks: int = Est.components(mesh).size()
				if blocks < WALL_MIN_BLOCKS:
					problems.append("%s: %d blocos soltos (>= %d: muro de blocos com juntas)" % [id, blocks, WALL_MIN_BLOCKS])
	assert_eq(problems.size(), 0, "D-153:\n" + "\n".join(problems))


# === materiais: foto com normal e rugosidade, fosco, sem emissao, sem cor lisa ==================

func test_materiais_no_mundo_com_textura_fotografica() -> void:
	var es: Dictionary = Est.entries()
	if es.is_empty():
		fail_test("D-153: falta %s" % Est.MANIFEST)
		return
	var seen: Dictionary = {}
	for s: int in MODE_SEEDS:
		var d: Dictionary = await _mode_materials(s)
		for id: Variant in d:
			if str(id) != "_vis_tris":
				seen[id] = d[id]
	var problems: PackedStringArray = []
	var kinds: Dictionary = {}
	var planks_bound: Dictionary = {}
	for id: String in seen:
		var kind: String = str((es[id] as Dictionary).get("kind", ""))
		kinds[kind] = true
		var all_paths: PackedStringArray = []
		var mats: Array = seen[id]
		for si: int in mats.size():
			var mat: Material = mats[si]
			var what: String = "%s/superficie %d" % [id, si]
			if mat == null:
				problems.append("%s: sem material" % what)
				continue
			if kind == "ruina" and Est.is_rock_shader(mat):
				problems.append_array(Est.matte_problems(what, mat))
				continue
			problems.append_array(Est.matte_problems(what, mat))
			var paths: PackedStringArray = Est.bound_paths(mat)
			all_paths.append_array(paths)
			if mat is BaseMaterial3D and ((mat as BaseMaterial3D).albedo_texture == null or (mat as BaseMaterial3D).albedo_texture.resource_path == ""):
				problems.append("%s: cor lisa (sem albedo_texture de foto)" % what)
		var want: Array = []
		match kind:
			"ponte":
				for l: String in _layers(id):
					if Est.SURFACE_TEXTURES.has(l):
						want.append(Est.tex_maps(l))
						if Est.PLANKS.has(l):
							planks_bound[l] = true
			"vau":
				var sc: String = Est.scan_of(es[id])
				if sc != "":
					want.append(Est.scan_maps(sc))
			"ruina":
				var defense_ok: bool = false
				for p: String in all_paths:
					if p.get_file() == Est.DEFENSE + "_diff_2k.jpg":
						defense_ok = true
				var rock: bool = false
				for mat2: Variant in mats:
					if Est.is_rock_shader(mat2 as Material):
						rock = true
				if not (rock or defense_ok):
					problems.append("%s: pedra lavrada (shader das rochas da D-151 ou %s ligada)" % [id, Est.DEFENSE])
		for maps: Variant in want:
			for k: String in (maps as Dictionary):
				if not all_paths.has(str((maps as Dictionary)[k])):
					problems.append("%s: falta ligar %s (%s)" % [id, str((maps as Dictionary)[k]).get_file(), k])
	for kind: String in ["ponte", "vau", "ruina"]:
		assert_true(kinds.has(kind), "D-153: modelos de %s do pacote desenhados no mundo (sementes %s)" % [kind, MODE_SEEDS])
	for p: String in Est.PLANKS:
		assert_true(planks_bound.has(p), "D-153: alguma ponte desenhada com %s" % p)
	var uniq: Dictionary = {}
	for p: String in problems:
		uniq[p] = true
	assert_eq(uniq.size(), 0, "D-153:\n" + "\n".join(PackedStringArray(uniq.keys()).slice(0, 20)))


func test_fotos_com_detalhe_e_cores_que_casam_com_o_chao() -> void:
	var es: Dictionary = Est.entries()
	if es.is_empty():
		fail_test("D-153: falta %s" % Est.MANIFEST)
		return
	var problems: PackedStringArray = []
	var checked: int = 0
	for id: String in es:
		var kind: String = str((es[id] as Dictionary).get("kind", ""))
		if kind == "ruina":
			continue  # pedra lavrada: cor e detalhe da D-151 (shader das rochas)
		var mesh: ArrayMesh = _mesh(id)
		if mesh == null:
			continue
		for si: int in mesh.get_surface_count():
			var mat: BaseMaterial3D = mesh.surface_get_material(si) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null:
				problems.append("%s/superficie %d: sem BaseMaterial3D com albedo_texture (foto)" % [id, si])
				continue
			var path: String = mat.albedo_texture.resource_path
			var img: Image = Est.photo(path, PHOTO_PX)
			if img == null:
				problems.append("%s/superficie %d: albedo '%s' nao e uma foto copiada (arquivo em %s)" % [id, si, path, Est.TEX_DIR])
				continue
			checked += 1
			var st: Dictionary = Est.photo_stats(img, mat.albedo_color)
			if float(st["detail"]) < PHOTO_DETAIL_MIN:
				problems.append("%s/%s: detalhe %.4f < %.3f (foto, nao cor lisa)" % [id, path.get_file(), float(st["detail"]), PHOTO_DETAIL_MIN])
			var wood: bool = path.get_file().contains("planks") or path.get_file().begins_with(Est.MOSS_WOOD)
			var p: String = _color_problem("%s/%s" % [id, path.get_file()], st["mean"], wood)
			if p != "":
				problems.append(p)
	assert_gt(checked, 0, "D-153: superficies de pontes e vaus com foto")
	assert_eq(problems.size(), 0, "D-153:\n" + "\n".join(problems.slice(0, 20)))


func test_texturas_das_pontes_e_vaus_sem_esticar() -> void:
	var es: Dictionary = Est.entries()
	if es.is_empty():
		fail_test("D-153: falta %s" % Est.MANIFEST)
		return
	var problems: PackedStringArray = []
	for id: String in es:
		var kind: String = str((es[id] as Dictionary).get("kind", ""))
		if kind == "ruina":
			continue  # triplanar da D-151
		var mesh: ArrayMesh = _mesh(id)
		if mesh == null:
			continue
		for si: int in mesh.get_surface_count():
			var mat: BaseMaterial3D = mesh.surface_get_material(si) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var file: String = mat.albedo_texture.resource_path.get_file()
			var tile: Vector2 = Vector2.ZERO
			if file.contains("planks") or file.begins_with(Est.MOSS_WOOD):
				tile = PLANK_TILE_M
			elif file.begins_with(Est.BRIDGE_STONE):
				tile = WALL_TILE_M
			var what: String = "%s/%s" % [id, file]
			if mat.uv1_triplanar:
				if not mat.uv1_world_triplanar:
					problems.append("%s: triplanar em espaco de mundo (uv1_world_triplanar)" % what)
				if tile != Vector2.ZERO:
					var m_rep: float = 1.0 / maxf(mat.uv1_scale.x, 1e-6)
					if m_rep < tile.x or m_rep > tile.y:
						problems.append("%s: triplanar com %.2f m por repeticao (esperado %.1f-%.1f)" % [what, m_rep, tile.x, tile.y])
				continue
			var rows: Array = Est.uv_stretch(mesh, si, Vector2(mat.uv1_scale.x, mat.uv1_scale.y))
			if rows.is_empty():
				problems.append("%s: sem UV (UV ou triplanar)" % what)
				continue
			var need: float = SCAN_ANISO_AREA if kind == "vau" else ANISO_AREA
			var a_q: float = Est.weighted_quantile(rows, "aniso", need)
			if a_q > MAX_ANISO:
				problems.append("%s: UV esticado (anisotropia %.2f no quantil %.0f%% da area; <= %.1f)" % [what, a_q, need * 100.0, MAX_ANISO])
			if tile != Vector2.ZERO:
				var med: float = Est.weighted_quantile(rows, "m", 0.5)
				if med < tile.x or med > tile.y:
					problems.append("%s: %.2f m por repeticao da textura (mediana; esperado %.1f-%.1f, na escala real)" % [what, med, tile.x, tile.y])
	assert_eq(problems.size(), 0, "D-153:\n" + "\n".join(problems.slice(0, 20)))


# === travessia coberta e orcamento =============================================================

func test_ponte_cobre_a_travessia_de_margem_a_margem() -> void:
	var problems: PackedStringArray = []
	var bridges: int = 0
	for s: int in GEO_SEEDS:
		var err: Array = []
		var w: Dictionary = Obs.world(s, err)
		if w.is_empty():
			fail_test("\n".join(PackedStringArray(err)))
			return
		var pieces: Array = Obs.by_category(w).get("ponte", [])
		for cv: Variant in w["crossings"]:
			var cr: Dictionary = cv
			if str(cr["kind"]) != "ponte":
				continue
			bridges += 1
			var a3: Vector3 = cr["a"]
			var b3: Vector3 = cr["b"]
			var a: Vector2 = Vector2(a3.x, a3.z)
			var length: float = a.distance_to(Vector2(b3.x, b3.z))
			var dir: Vector2 = (Vector2(b3.x, b3.z) - a) / maxf(length, 0.001)
			var side: Vector2 = Vector2(-dir.y, dir.x)
			var half_w: float = float(cr["width"]) * 0.5
			var spans: Array = []
			for iv: Variant in pieces:
				var it: Dictionary = iv
				var d: Vector2 = Vector2(float(it["x"]), float(it["z"])) - a
				var along: float = d.dot(dir)
				if along < -1.0 or along > length + 1.0 or absf(d.dot(side)) > half_w + CROSS_REACH:
					continue
				var id: String = str(it["m"])
				if Obs.source_of(id) != "estruturas":
					problems.append("semente %d: peca de ponte '%s' fora do pacote estruturas (D-153)" % [s, id])
					continue
				var bx: Dictionary = Obs.box(id)
				if not bool(bx["ok"]):
					continue
				var aabb: AABB = bx["aabb"]
				var basis: Basis = Obs.basis_of(it)
				var lo: Vector2 = Vector2(INF, INF)
				var hi: Vector2 = Vector2(-INF, -INF)
				for k: int in 8:
					var wp: Vector3 = basis * aabb.get_endpoint(k)
					var q: Vector2 = d + Vector2(wp.x, wp.z)
					lo = Vector2(minf(lo.x, q.dot(dir)), minf(lo.y, q.dot(side)))
					hi = Vector2(maxf(hi.x, q.dot(dir)), maxf(hi.y, q.dot(side)))
				spans.append(Vector2(lo.x, hi.x))
				if lo.y > -half_w + SIDE_SLACK or hi.y < half_w - SIDE_SLACK:
					problems.append("semente %d: peca '%s' cobre [%.2f, %.2f] m de lado (travessia de %.1f m)" % [s, id, lo.y, hi.y, half_w * 2.0])
			spans.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.x < y.x)
			var covered: float = 0.0
			var cur: float = 0.0
			for sp: Vector2 in spans:
				var x0: float = maxf(sp.x, cur)
				var x1: float = minf(sp.y, length)
				if x1 > x0:
					covered += x1 - x0
					cur = x1
			if covered < AXIS_COVER * length:
				problems.append("semente %d: ponte de %.1f m com %.1f m de tabuleiro (>= %.0f%% de margem a margem)" % [s, length, covered, AXIS_COVER * 100.0])
	assert_gt(bridges, 0, "pre-condicao: pontes nas sementes %s" % [GEO_SEEDS])
	var uniq: Dictionary = {}
	for p: String in problems:
		uniq[p] = true
	assert_eq(uniq.size(), 0, "D-153:\n" + "\n".join(PackedStringArray(uniq.keys()).slice(0, 16)))


func test_orcamento_das_estruturas_no_mundo() -> void:
	if Est.entries().is_empty():
		fail_test("D-153: falta %s" % Est.MANIFEST)
		return
	for s: int in BUDGET_SEEDS:
		var d: Dictionary = await _mode_materials(s)
		if d.is_empty():
			return
		assert_gt(d.size(), 1, "D-153: semente %d com estruturas do pacote desenhadas" % s)
		assert_lte(int(d.get("_vis_tris", 0)), MAX_VISIBLE_TRIS, "D-153/D-002: semente %d: triangulos das pontes, vaus e ruinas visiveis (<= %d; os limites travados da D-119 continuam)" % [s, MAX_VISIBLE_TRIS])
