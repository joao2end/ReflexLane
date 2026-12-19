extends "res://tests/_support/progress_test.gd"
## D-076 (refina D-063): iluminacao cinematografica. Sol baixo com sombras suaves, rim light
## nas unidades (rim do material), neon emissivo no cenario com glow, nevoa volumetrica leve,
## tonemapping filmic/ACES e correcao de cor, todos com numeros de data/graficos.tres. Glow e
## nevoa volumetrica tem chave nas Opcoes (custo zero desligados), como as sombras do sol.
## Leitura do treino preservada: a correcao de cor nao reduz o contraste unidade x chao, o chao
## nao brilha (abaixo do limiar do glow) e a nevoa nao apaga a area de jogo.
## Contrato: tests/CONTRATO_iluminacao_cinematica.md. Headless: so objetos (Environment,
## DirectionalLight3D, materiais), nunca pixels. Perf (D-002) e passo do gerente (perf.ps1).
## Modos: Kiting (D-114).
## D-104: o rim das unidades pode vir de um overlay na cor do time (ShaderMaterial com rim_color e
## rim_strength); o "neon" do cenario passa a ser runas/cristais/flores, mas continua emissivo
## acima do limiar do glow (check_neon vale como antes).
## Nunca toca nos arquivos reais do jogador: graficos, controles e progresso temporarios.

const SETTINGS: String = "res://src/core/graphics_settings.gd"
const PARAMS: String = "res://src/core/graphics_params.gd"
const PARAMS_DATA: String = "res://data/graficos.tres"
const OPTIONS: String = "res://src/ui/opcoes.tscn"
const KEYS_SCRIPT: String = "res://src/core/key_bindings.gd"
const OLD_KEYS: Array[String] = ["sun_shadows", "sky", "dof", "motion_blur"]
## D-076: chaves novas das Opcoes (efeitos caros).
const NEW_KEYS: Array[String] = ["glow", "volumetric_fog"]
const ALL_KEYS: Array[String] = ["sun_shadows", "sky", "dof", "motion_blur", "glow", "volumetric_fog"]
const SECTION: String = "graficos"
## Texto (minusculo) que o CheckButton de cada chave nova precisa conter.
const TOGGLE_WORDS: Dictionary = {
	"glow": ["brilho", "glow", "bloom"],
	"volumetric_fog": ["névoa", "nevoa", "neblina"],
}
## D-114: so o Kiting (Wave, Farm, Combos e Reflexo foram removidos).
const MODES: Dictionary = {
	"kiting": ["res://src/modes/kiting/kiting_mode.tscn", {"elo": "ouro"}],
}

# --- faixas do contrato (D-076) -------------------------------------------------------
## Sol baixo: elevacao (graus acima do horizonte) da direcao da luz.
const SUN_ELEVATION_MIN: float = 15.0
const SUN_ELEVATION_MAX: float = 35.0
## Sombras suaves: DirectionalLight3D.shadow_blur.
const SHADOW_BLUR_MIN: float = 1.0
const SHADOW_BLUR_MAX: float = 3.0
## Rim nas unidades (BaseMaterial3D.rim / rim_tint).
const RIM_MAX: float = 1.0
## Glow: intensidade, bloom (pouco: so o que passa do limiar brilha) e limiar HDR.
const GLOW_INTENSITY_MAX: float = 1.5
const GLOW_BLOOM_MAX: float = 0.2
const GLOW_THRESHOLD_MIN: float = 0.8
const GLOW_THRESHOLD_MAX: float = 1.5
## Nevoa volumetrica leve.
const FOG_DENSITY_MAX: float = 0.02
## Da camera ao centro da area de jogo passa pelo menos isto da luz (exp(-densidade * prof.)).
const FOG_MIN_TRANSMITTANCE: float = 0.6
## Tonemapping e ajustes.
const EXPOSURE_MIN: float = 0.8
const EXPOSURE_MAX: float = 1.3
const WHITE_MIN: float = 1.0
const WHITE_MAX: float = 16.0
const BRIGHTNESS_MIN: float = 0.9
const BRIGHTNESS_MAX: float = 1.1
const CONTRAST_MIN: float = 1.0
const CONTRAST_MAX: float = 1.3
const SATURATION_MIN: float = 1.0
const SATURATION_MAX: float = 1.3
const EPS: float = 0.001

var _gfx_paths: Array[String] = []
var _keys_tmp: String = ""


# --- isolamento (igual ao test_iluminacao_efeitos.gd) ------------------------------------

func before_each() -> void:
	super.before_each()
	use_tmp_default()
	_keys_tmp = unique_user_path("test_controles_cine", "cfg")
	if ResourceLoader.exists(KEYS_SCRIPT):
		(load(KEYS_SCRIPT) as GDScript).call(&"set_default_path", _keys_tmp)
	_set_gfx_default(gfx_path())  # arquivo novo = padrao (tudo ligado)


func after_each() -> void:
	_set_gfx_default(_iso_graphics_file)
	if ResourceLoader.exists(KEYS_SCRIPT):
		(load(KEYS_SCRIPT) as GDScript).call(&"set_default_path", _iso_keys_file)
	for p: String in _gfx_paths + [_keys_tmp]:
		if p != "" and FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_gfx_paths.clear()
	super.after_each()
	if ResourceLoader.exists(STORE):
		(load(STORE) as GDScript).call(&"set_default_path", _iso_progress_file)


func gfx_path() -> String:
	var p: String = unique_user_path("test_graficos_cine", "cfg")
	_gfx_paths.append(p)
	return p


func _set_gfx_default(p: String) -> void:
	if ResourceLoader.exists(SETTINGS):
		var s: GDScript = load(SETTINGS) as GDScript
		if s != null and _has_static(s, "set_default_path"):
			s.call(&"set_default_path", p)


func seed_default(values: Dictionary) -> String:
	var p: String = gfx_path()
	var cf: ConfigFile = ConfigFile.new()
	for k: String in values:
		cf.set_value(SECTION, k, values[k])
	assert_eq(cf.save(p), OK, "nao consegui gravar o arquivo de teste")
	_set_gfx_default(p)
	return p


func shared() -> Object:
	var s: GDScript = need_script(SETTINGS)
	if s == null or not need_static(s, "shared"):
		return null
	return s.call(&"shared") as Object


func all_with(on: bool) -> Dictionary:
	var d: Dictionary = {}
	for k: String in ALL_KEYS:
		d[k] = on
	return d


# --- dados (GraphicsParams / data/graficos.tres) --------------------------------------------

## A instancia de dados do jogo (GraphicsParams.get_params()).
func params() -> Object:
	var s: GDScript = need_script(PARAMS)
	if s == null or not need_static(s, "get_params"):
		return null
	return s.call(&"get_params") as Object


## Valor de dado, falhando com "contrato:" se a propriedade nao existir.
func pv(p: Object, prop: String) -> Variant:
	if p == null or not need_prop(p, prop):
		return null
	return p.get(prop)


func pf(p: Object, prop: String) -> float:
	var v: Variant = pv(p, prop)
	return float(v) if v != null else NAN


func in_range(v: float, lo: float, hi: float) -> bool:
	return not is_nan(v) and v >= lo - EPS and v <= hi + EPS


# --- cena dos modos -------------------------------------------------------------------------

func spawn(mode: String) -> Node:
	var spec: Array = MODES[mode]
	var m: Node = spawn_mode(str(spec[0]), (spec[1] as Dictionary).duplicate())
	if m != null and "auto_navigate" in m:
		m.set("auto_navigate", false)
	return m


func _collect(n: Node, check: Callable, out: Array, skip: Callable) -> void:
	if skip.is_valid() and skip.call(n):
		return
	if check.call(n):
		out.append(n)
	for c: Node in n.get_children():
		_collect(c, check, out, skip)


func all_of(root: Node, check: Callable, skip: Callable = Callable()) -> Array:
	var out: Array = []
	_collect(root, check, out, skip)
	return out


## Unidade = no com os filhos "Model" e "TeamRing" (UnitModel.attach: heroina, inimigos, minions).
func is_unit(n: Node) -> bool:
	return n.get_node_or_null(^"Model") != null and n.get_node_or_null(^"TeamRing") != null


func sun(mode: String, m: Node) -> DirectionalLight3D:
	for l: Variant in all_of(m, func(n: Node) -> bool: return n is DirectionalLight3D):
		if str((l as Node).name) == "Sol":
			return l as DirectionalLight3D
	fail_test("contrato: %s nao tem a DirectionalLight3D \"Sol\"" % mode)
	return null


func env(mode: String, m: Node) -> Environment:
	var envs: Array = all_of(m, func(n: Node) -> bool: return n is WorldEnvironment)
	if envs.size() != 1 or (envs[0] as WorldEnvironment).environment == null:
		fail_test("contrato: %s precisa de exatamente um WorldEnvironment com Environment" % mode)
		return null
	return (envs[0] as WorldEnvironment).environment


func camera(m: Node) -> Camera3D:
	var cams: Array = all_of(m, func(n: Node) -> bool: return n is Camera3D and (n as Camera3D).current)
	return cams[0] as Camera3D if cams.size() == 1 else null


## Elevacao (graus acima do horizonte) da luz do sol: a luz viaja em -Z do no.
func sun_elevation(s: DirectionalLight3D) -> float:
	var t: Transform3D = s.global_transform if s.is_inside_tree() else s.transform
	var dir: Vector3 = (-t.basis.z).normalized()
	return rad_to_deg(asin(clampf(-dir.y, -1.0, 1.0)))


## Materiais visiveis de uma GeometryInstance3D (override, overrides por superficie, malha).
func materials_of(g: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if g.material_override != null:
		out.append(g.material_override)
		return out
	if g is MeshInstance3D:
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi.mesh != null:
			for si: int in mi.mesh.get_surface_count():
				var mat: Material = mi.get_active_material(si)
				if mat != null:
					out.append(mat)
	elif g is MultiMeshInstance3D:
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			for si: int in mm.mesh.get_surface_count():
				var mat2: Material = mm.mesh.surface_get_material(si)
				if mat2 != null:
					out.append(mat2)
	return out


## Brilho HDR da emissao de um material (0 se nao emite).
func emission_level(mat: Material) -> float:
	var b: BaseMaterial3D = mat as BaseMaterial3D
	if b == null or not b.emission_enabled:
		return 0.0
	var c: Color = b.emission
	return maxf(c.r, maxf(c.g, c.b)) * b.emission_energy_multiplier


# === Opcoes: chaves novas ==================================================================

func test_chaves_novas_glow_e_nevoa_ligadas_por_padrao() -> void:
	var s: GDScript = need_script(SETTINGS)
	if s == null or not need_static(s, "defaults"):
		return
	var d: Dictionary = s.call(&"defaults") as Dictionary
	assert_eq(d.size(), ALL_KEYS.size() + 2,
		"D-076 + D-139 + D-143: 8 opcoes graficas (as 4 do D-063 + glow + volumetric_fog + vsync + camera_shake), vieram %s" % [d.keys()])
	for k: String in ALL_KEYS:
		assert_eq(d.get(k, null), true, "%s ligado por padrao (o padrao cabe no orcamento, D-076)" % k)
	var keys: Variant = s.get(&"KEYS")
	assert_true(keys is Array and (keys as Array).has("glow") and (keys as Array).has("volumetric_fog"),
		"GraphicsSettings.KEYS inclui \"glow\" e \"volumetric_fog\" (veio %s)" % [keys])


func test_chaves_novas_persistem_no_arquivo() -> void:
	var p: String = gfx_path()
	var s: GDScript = need_script(SETTINGS)
	if s == null:
		return
	var o: Object = s.new(p)
	for k: String in NEW_KEYS:
		assert_true(bool(o.call(&"set_enabled", k, false)), "set_enabled(\"%s\") e uma opcao valida" % k)
	assert_true(bool(o.call(&"save")))
	var again: Object = s.new(p)
	for k: String in NEW_KEYS:
		assert_false(bool(again.call(&"is_enabled", k)), "%s=false salvo e relido" % k)
	for k: String in OLD_KEYS:
		assert_true(bool(again.call(&"is_enabled", k)), "%s continua no padrao" % k)


func test_tela_de_opcoes_tem_as_chaves_novas() -> void:
	seed_default({"glow": false})
	var o: Node = spawn_nav(OPTIONS)
	if o == null or not need_method(o, "get_toggle"):
		return
	var all: Array = all_of(o, func(n: Node) -> bool: return n is CheckButton)
	assert_eq(all.size(), ALL_KEYS.size() + 2, "um CheckButton por opcao (8: as 6 de D-063/D-076 + vsync da D-139 + camera_shake da D-143)")
	for k: String in NEW_KEYS:
		var b: CheckButton = o.call(&"get_toggle", k) as CheckButton
		if b == null:
			fail_test("contrato: get_toggle(\"%s\") precisa devolver um CheckButton" % k)
			continue
		assert_true(b.is_visible_in_tree() and not b.disabled, "%s: CheckButton visivel e habilitado" % k)
		assert_eq(b.button_pressed, k != "glow", "%s: estado inicial = opcao salva" % k)
		var t: String = b.text.to_lower()
		var ok: bool = false
		for w: String in TOGGLE_WORDS[k]:
			ok = ok or t.contains(w)
		assert_true(ok, "%s: texto em portugues contendo %s, veio \"%s\"" % [k, TOGGLE_WORDS[k], b.text])


func test_alternar_na_tela_aplica_glow_e_nevoa_na_hora() -> void:
	var p: String = seed_default({})
	var m: Node = spawn("kiting")
	var o: Node = spawn_nav(OPTIONS)
	if m == null or o == null or not need_method(o, "get_toggle"):
		return
	await wait_physics_frames(2)
	var e: Environment = env("kiting", m)
	if e == null:
		return
	for k: String in NEW_KEYS:
		var b: CheckButton = o.call(&"get_toggle", k) as CheckButton
		if b == null:
			fail_test("contrato: get_toggle(\"%s\") precisa devolver um CheckButton" % k)
			return
		b.button_pressed = false
		var cf: ConfigFile = ConfigFile.new()
		assert_eq(cf.load(p), OK)
		assert_eq(cf.get_value(SECTION, k, null), false, "%s: desligar na tela grava no arquivo" % k)
	assert_false(e.glow_enabled, "glow desligado na tela = Environment.glow_enabled false na hora")
	assert_false(e.volumetric_fog_enabled, "nevoa desligada na tela = volumetric_fog_enabled false na hora")
	for k: String in NEW_KEYS:
		(o.call(&"get_toggle", k) as CheckButton).button_pressed = true
	assert_true(e.glow_enabled, "glow religado na tela = glow_enabled na hora")
	assert_true(e.volumetric_fog_enabled, "nevoa religada na tela = volumetric_fog_enabled na hora")


# === Dados (graficos.tres) =================================================================

func test_dados_cinematicos_nas_faixas() -> void:
	var p: Object = params()
	if p == null:
		return
	# Sol baixo (elevacao pelo rotation_degrees de dados, mesma conta do no Sol).
	var rot: Variant = pv(p, "sun_rotation_deg")
	if rot is Vector3:
		var probe: Node3D = Node3D.new()
		probe.rotation_degrees = rot as Vector3
		var dir: Vector3 = (-probe.transform.basis.z).normalized()
		var elev: float = rad_to_deg(asin(clampf(-dir.y, -1.0, 1.0)))
		probe.free()
		assert_true(in_range(elev, SUN_ELEVATION_MIN, SUN_ELEVATION_MAX),
			"sol baixo: elevacao de sun_rotation_deg em [%.0f, %.0f] graus (veio %.1f)" % [SUN_ELEVATION_MIN, SUN_ELEVATION_MAX, elev])
	var blur: float = pf(p, "shadow_blur")
	assert_true(in_range(blur, SHADOW_BLUR_MIN, SHADOW_BLUR_MAX),
		"sombras suaves: shadow_blur em [%.1f, %.1f] (veio %s)" % [SHADOW_BLUR_MIN, SHADOW_BLUR_MAX, blur])
	var rim: float = pf(p, "rim_amount")
	assert_true(not is_nan(rim) and rim > 0.0 and rim <= RIM_MAX, "rim_amount em (0, 1] (veio %s)" % rim)
	var tint: float = pf(p, "rim_tint")
	assert_true(in_range(tint, 0.0, 1.0), "rim_tint em [0, 1] (veio %s)" % tint)
	var gi: float = pf(p, "glow_intensity")
	assert_true(not is_nan(gi) and gi > 0.0 and gi <= GLOW_INTENSITY_MAX, "glow_intensity em (0, %.1f] (veio %s)" % [GLOW_INTENSITY_MAX, gi])
	var gb: float = pf(p, "glow_bloom")
	assert_true(in_range(gb, 0.0, GLOW_BLOOM_MAX), "glow_bloom em [0, %.2f] (veio %s)" % [GLOW_BLOOM_MAX, gb])
	var gt: float = pf(p, "glow_hdr_threshold")
	assert_true(in_range(gt, GLOW_THRESHOLD_MIN, GLOW_THRESHOLD_MAX),
		"glow_hdr_threshold em [%.1f, %.1f] (veio %s)" % [GLOW_THRESHOLD_MIN, GLOW_THRESHOLD_MAX, gt])
	var fd: float = pf(p, "volumetric_fog_density")
	assert_true(not is_nan(fd) and fd > 0.0 and fd <= FOG_DENSITY_MAX,
		"nevoa leve: volumetric_fog_density em (0, %.3f] (veio %s)" % [FOG_DENSITY_MAX, fd])
	var tm: Variant = pv(p, "tonemap_mode")
	assert_true(tm != null and int(tm) in [Environment.TONE_MAPPER_FILMIC, Environment.TONE_MAPPER_ACES],
		"tonemap_mode = FILMIC (%d) ou ACES (%d) (veio %s)" % [Environment.TONE_MAPPER_FILMIC, Environment.TONE_MAPPER_ACES, tm])
	var ex: float = pf(p, "tonemap_exposure")
	assert_true(in_range(ex, EXPOSURE_MIN, EXPOSURE_MAX), "tonemap_exposure em [%.1f, %.1f] (veio %s)" % [EXPOSURE_MIN, EXPOSURE_MAX, ex])
	var wh: float = pf(p, "tonemap_white")
	assert_true(in_range(wh, WHITE_MIN, WHITE_MAX), "tonemap_white em [%.0f, %.0f] (veio %s)" % [WHITE_MIN, WHITE_MAX, wh])
	var br: float = pf(p, "adjustment_brightness")
	assert_true(in_range(br, BRIGHTNESS_MIN, BRIGHTNESS_MAX), "adjustment_brightness em [%.1f, %.1f] (veio %s)" % [BRIGHTNESS_MIN, BRIGHTNESS_MAX, br])
	var co: float = pf(p, "adjustment_contrast")
	assert_true(in_range(co, CONTRAST_MIN, CONTRAST_MAX), "adjustment_contrast em [%.1f, %.1f] (veio %s)" % [CONTRAST_MIN, CONTRAST_MAX, co])
	var sa: float = pf(p, "adjustment_saturation")
	assert_true(in_range(sa, SATURATION_MIN, SATURATION_MAX), "adjustment_saturation em [%.1f, %.1f] (veio %s)" % [SATURATION_MIN, SATURATION_MAX, sa])
	# Leitura: brilho x contraste nao encolhe a diferenca de luminancia unidade x chao.
	if not is_nan(br) and not is_nan(co):
		assert_true(br * co >= 1.0 - EPS,
			"leitura: adjustment_brightness * adjustment_contrast >= 1 (contraste unidade x chao nao cai), veio %.3f" % (br * co))


func test_arquivo_de_dados_tem_os_campos_novos() -> void:
	# Os numeros vivem em data/graficos.tres (nao so no padrao do script), como os do D-063.
	if not ResourceLoader.exists(PARAMS_DATA):
		fail_test("contrato: falta %s" % PARAMS_DATA)
		return
	var text: String = FileAccess.get_file_as_string(PARAMS_DATA)
	for f: String in ["rim_amount", "glow_intensity", "glow_hdr_threshold", "volumetric_fog_density",
			"tonemap_mode", "adjustment_contrast", "adjustment_saturation"]:
		assert_true(text.contains("\n%s = " % f), "%s definido em %s" % [f, PARAMS_DATA])


# === Cena de cada modo =========================================================================

func check_sun(mode: String, m: Node, p: Object, shadows_on: bool) -> void:
	var s: DirectionalLight3D = sun(mode, m)
	if s == null:
		return
	var elev: float = sun_elevation(s)
	assert_true(in_range(elev, SUN_ELEVATION_MIN, SUN_ELEVATION_MAX),
		"%s: sol baixo, elevacao em [%.0f, %.0f] graus (veio %.1f)" % [mode, SUN_ELEVATION_MIN, SUN_ELEVATION_MAX, elev])
	assert_eq(s.shadow_enabled, shadows_on, "%s: sombra = opcao sun_shadows" % mode)
	assert_true(in_range(s.shadow_blur, SHADOW_BLUR_MIN, SHADOW_BLUR_MAX),
		"%s: sombras suaves, shadow_blur em [%.1f, %.1f] (veio %.2f)" % [mode, SHADOW_BLUR_MIN, SHADOW_BLUR_MAX, s.shadow_blur])
	assert_almost_eq(s.shadow_blur, pf(p, "shadow_blur"), EPS, "%s: shadow_blur vem dos dados" % mode)


func check_env(mode: String, m: Node, p: Object, glow_on: bool, fog_on: bool) -> void:
	var e: Environment = env(mode, m)
	if e == null:
		return
	# Tonemapping e correcao de cor: sempre ligados (baratos), dos dados.
	assert_true(e.tonemap_mode in [Environment.TONE_MAPPER_FILMIC, Environment.TONE_MAPPER_ACES],
		"%s: tonemap filmic/ACES (veio %d)" % [mode, e.tonemap_mode])
	var tm: float = pf(p, "tonemap_mode")
	if not is_nan(tm):
		assert_eq(e.tonemap_mode, int(tm), "%s: tonemap_mode vem dos dados" % mode)
	assert_almost_eq(e.tonemap_exposure, pf(p, "tonemap_exposure"), EPS, "%s: tonemap_exposure dos dados" % mode)
	assert_almost_eq(e.tonemap_white, pf(p, "tonemap_white"), EPS, "%s: tonemap_white dos dados" % mode)
	assert_true(e.adjustment_enabled, "%s: correcao de cor ligada (adjustment_enabled)" % mode)
	assert_almost_eq(e.adjustment_brightness, pf(p, "adjustment_brightness"), EPS, "%s: brilho dos dados" % mode)
	assert_almost_eq(e.adjustment_contrast, pf(p, "adjustment_contrast"), EPS, "%s: contraste dos dados" % mode)
	assert_almost_eq(e.adjustment_saturation, pf(p, "adjustment_saturation"), EPS, "%s: saturacao dos dados" % mode)
	# Glow (chave "glow").
	assert_eq(e.glow_enabled, glow_on, "%s: Environment.glow_enabled = opcao glow (%s)" % [mode, glow_on])
	if glow_on:
		assert_almost_eq(e.glow_intensity, pf(p, "glow_intensity"), EPS, "%s: glow_intensity dos dados" % mode)
		assert_almost_eq(e.glow_bloom, pf(p, "glow_bloom"), EPS, "%s: glow_bloom dos dados" % mode)
		assert_almost_eq(e.glow_hdr_threshold, pf(p, "glow_hdr_threshold"), EPS, "%s: glow_hdr_threshold dos dados" % mode)
	# Nevoa volumetrica (chave "volumetric_fog").
	assert_eq(e.volumetric_fog_enabled, fog_on, "%s: volumetric_fog_enabled = opcao volumetric_fog (%s)" % [mode, fog_on])
	if fog_on:
		assert_almost_eq(e.volumetric_fog_density, pf(p, "volumetric_fog_density"), EPS, "%s: densidade da nevoa dos dados" % mode)
		assert_true(e.volumetric_fog_density > 0.0 and e.volumetric_fog_density <= FOG_DENSITY_MAX,
			"%s: nevoa leve (densidade %.4f)" % [mode, e.volumetric_fog_density])
		var cam: Camera3D = camera(m)
		if cam != null:
			var fwd: Vector3 = -cam.global_transform.basis.z.normalized()
			var o: Vector3 = cam.global_position
			# D-117: ate o chao da heroina (relevo), nao ate y = 0.
			var floor_h: float = 0.0
			if m.has_method(&"get_player") and m.call(&"get_player") != null:
				floor_h = (m.call(&"get_player") as Node3D).global_position.y
			var d: float = ((floor_h - o.y) / fwd.y) if absf(fwd.y) > 0.001 else 0.0
			var tr: float = exp(-e.volumetric_fog_density * d)
			assert_true(tr >= FOG_MIN_TRANSMITTANCE,
				"%s: a nevoa nao apaga a area de jogo: transmissao ate o chao %.2f >= %.2f" % [mode, tr, FOG_MIN_TRANSMITTANCE])


func check_rim(mode: String, m: Node, p: Object) -> void:
	var rim: float = pf(p, "rim_amount")
	var units: Array = all_of(m, is_unit)
	assert_gt(units.size(), 0, "%s: ha unidades (heroina) em cena" % mode)
	for u: Variant in units:
		var model: Node = (u as Node).get_node(^"Model")
		var geos: Array = all_of(model, func(n: Node) -> bool: return n is GeometryInstance3D)
		for g: Variant in geos:
			var gi: GeometryInstance3D = g as GeometryInstance3D
			var overlay: BaseMaterial3D = gi.material_overlay as BaseMaterial3D
			if overlay != null and overlay.rim_enabled and overlay.rim > 0.0:
				continue
			# D-104: rim leve na cor do time por um ShaderMaterial em material_overlay (uniforms
			# rim_color e rim_strength > 0); o BaseMaterial3D.rim so faz rim branco/da cor do albedo.
			var sm: ShaderMaterial = gi.material_overlay as ShaderMaterial
			if sm != null and sm.shader != null and _rim_strength(sm) > 0.0:
				continue
			for mat: Material in materials_of(gi):
				var b: BaseMaterial3D = mat as BaseMaterial3D
				var ok: bool = b != null and b.rim_enabled and absf(b.rim - rim) <= EPS
				assert_true(ok, "%s: %s/%s tem rim light (BaseMaterial3D.rim_enabled, rim = rim_amount %.2f), veio %s" % [
					mode, (u as Node).name, gi.name, rim, mat])
				if not ok:
					return  # uma falha por modo basta


## rim_strength de um overlay de rim (D-104); 0 se o shader nao tem rim_color/rim_strength.
## Le os uniforms pelo codigo do shader (o render "dummy" do headless nao lista uniforms).
func _rim_strength(sm: ShaderMaterial) -> float:
	var Estilo: GDScript = load("res://tests/_support/estilo_d104.gd")
	if Estilo.call(&"shader_param", sm, &"rim_color") == null:
		return 0.0
	var v: Variant = Estilo.call(&"shader_param", sm, &"rim_strength")
	return float(v) if v != null else 0.0


func check_neon(mode: String, m: Node, p: Object) -> void:
	# D-133: nao ha itens no mapa no inicio (so caem dos inimigos); solta os aprimoramentos
	# com drop_item (vida longa) para medir o brilho dos coletaveis acima do limiar do glow.
	if m.has_method(&"get_pickups"):
		var pk: Object = m.call(&"get_pickups") as Object
		if pk != null:
			var i: int = 0
			for id: String in ["velocidade", "ataque", "recarga"]:
				var a: float = TAU * float(i) / 3.0
				pk.call(&"drop_item", id, cos(a) * 3.0, sin(a) * 3.0)
				i += 1
			await wait_physics_frames(2)
	var threshold: float = pf(p, "glow_hdr_threshold")
	if is_nan(threshold):
		threshold = GLOW_THRESHOLD_MIN
	var geos: Array = all_of(m, func(n: Node) -> bool: return n is GeometryInstance3D and (n as Node3D).is_visible_in_tree(), is_unit)
	var best: float = 0.0
	for g: Variant in geos:
		for mat: Material in materials_of(g as GeometryInstance3D):
			best = maxf(best, emission_level(mat))
	assert_gt(best, threshold,
		"%s: neon emissivo no cenario (fora das unidades) acima do limiar do glow (%.2f): maior emissao %.2f" % [mode, threshold, best])


func check_floor_readable(mode: String, m: Node, p: Object) -> void:
	var ground: GeometryInstance3D = m.get_node_or_null(^"Ground") as GeometryInstance3D
	if ground == null:
		return
	var threshold: float = pf(p, "glow_hdr_threshold")
	if is_nan(threshold):
		threshold = GLOW_THRESHOLD_MIN
	for mat: Material in materials_of(ground):
		assert_lt(emission_level(mat), threshold, "%s: o chao nao brilha (emissao abaixo do limiar do glow)" % mode)
		var b: BaseMaterial3D = mat as BaseMaterial3D
		if b != null:
			var c: Color = b.albedo_color
			assert_lt(maxf(c.r, maxf(c.g, c.b)), threshold, "%s: albedo do chao abaixo do limiar do glow (sem bloom no chao)" % mode)


func test_modos_com_tudo_ligado() -> void:
	var p: Object = params()
	if p == null:
		return
	for mode: String in MODES:
		var m: Node = spawn(mode)
		if m == null:
			continue
		await wait_physics_frames(2)
		check_sun(mode, m, p, true)
		check_env(mode, m, p, true, true)
		check_rim(mode, m, p)
		await check_neon(mode, m, p)
		check_floor_readable(mode, m, p)
		m.queue_free()
		await wait_physics_frames(1)


func test_glow_e_nevoa_desligados_no_arquivo_custo_zero() -> void:
	var p: Object = params()
	if p == null:
		return
	seed_default({"glow": false, "volumetric_fog": false, "sun_shadows": false})
	for mode: String in MODES:
		var m: Node = spawn(mode)
		if m == null:
			continue
		await wait_physics_frames(2)
		check_sun(mode, m, p, false)
		check_env(mode, m, p, false, false)
		m.queue_free()
		await wait_physics_frames(1)


func test_mudar_em_jogo_aplica_na_hora() -> void:
	var p: Object = params()
	var m: Node = spawn("kiting")
	if p == null or m == null:
		return
	await wait_physics_frames(2)
	var g: Object = shared()
	if g == null:
		return
	for k: String in NEW_KEYS:
		g.call(&"set_enabled", k, false)
	check_env("kiting (desligado em jogo)", m, p, false, false)
	g.call(&"set_enabled", "glow", true)
	check_env("kiting (glow religado)", m, p, true, false)
	g.call(&"set_enabled", "volumetric_fog", true)
	check_env("kiting (tudo religado)", m, p, true, true)


func test_cada_chave_nova_sozinha() -> void:
	var p: Object = params()
	if p == null:
		return
	for k: String in NEW_KEYS:
		var values: Dictionary = all_with(true)
		values[k] = false
		seed_default(values)
		var m: Node = spawn("kiting")
		if m == null:
			return
		await wait_physics_frames(2)
		check_env("kiting sem %s" % k, m, p, k != "glow", k != "volumetric_fog")
		m.queue_free()
		await wait_physics_frames(1)
