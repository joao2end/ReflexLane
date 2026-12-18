extends "res://tests/_support/progress_test.gd"
## D-063: sol com sombras, ceu procedural iluminando a cena, desfoque de profundidade (DoF)
## leve sem borrar a area de jogo e motion blur (CompositorEffect proprio), cada um uma opcao
## grafica (padrao ligada) na tela de Opcoes, aplicada na hora em todos os modos e salva.
## Contrato: tests/CONTRATO_iluminacao_efeitos.md. Headless: so objetos (Compositor, efeito,
## CameraAttributes, Environment), nunca pixels. Nunca toca nos arquivos reais do jogador:
## graficos, controles e progresso vao para arquivos temporarios.

const SETTINGS: String = "res://src/core/graphics_settings.gd"
const MOTION_BLUR: String = "res://src/core/motion_blur_effect.gd"
const OPTIONS: String = "res://src/ui/opcoes.tscn"
const KEYS_SCRIPT: String = "res://src/core/key_bindings.gd"
const KEYS: Array[String] = ["sun_shadows", "sky", "dof", "motion_blur"]
const SECTION: String = "graficos"
const DEFAULT_FILE: String = "user://graficos.cfg"
const SETTINGS_METHODS: Array[String] = ["get_path", "reload", "save", "is_enabled", "set_enabled", "get_all"]
const OPTIONS_METHODS: Array[String] = ["get_toggle", "go_to_menu"]
## Cada modo com uma configuracao calma (D-114: so o Kiting).
const MODES: Dictionary = {
	"kiting": ["res://src/modes/kiting/kiting_mode.tscn", {"elo": "ouro"}],
}
## Texto (sem acento, minusculo) que cada CheckButton da tela de Opcoes precisa conter.
const TOGGLE_WORDS: Dictionary = {
	"sun_shadows": ["sombra"],
	"sky": ["ceu", "céu"],
	"dof": ["profundidade"],
	"motion_blur": ["motion", "movimento"],
}
## Area de jogo que precisa ficar nitida: disco no chao em volta do centro da vista + a heroina.
const PLAY_RADIUS: float = 4.0
const UNIT_HEIGHT: float = 2.0
## "DoF leve" (D-063).
const DOF_AMOUNT_MAX: float = 0.25

var _gfx_paths: Array[String] = []
var _keys_tmp: String = ""


# --- isolamento ---------------------------------------------------------------

func before_each() -> void:
	super.before_each()
	use_tmp_default()  # progresso (D-054) num arquivo temporario
	_keys_tmp = unique_user_path("test_controles_gfx", "cfg")
	if ResourceLoader.exists(KEYS_SCRIPT):
		(load(KEYS_SCRIPT) as GDScript).call(&"set_default_path", _keys_tmp)
	_set_gfx_default(gfx_path())  # graficos: arquivo temporario novo (padrao = tudo ligado)


func after_each() -> void:
	# Os modos podem viver mais um frame (autofree): o caminho continua temporario,
	# mas apontando para um arquivo que sera apagado.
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
	var p: String = unique_user_path("test_graficos", "cfg")
	_gfx_paths.append(p)
	return p


func _set_gfx_default(p: String) -> void:
	if ResourceLoader.exists(SETTINGS):
		var s: GDScript = load(SETTINGS) as GDScript
		if s != null and _has_static(s, "set_default_path"):
			s.call(&"set_default_path", p)


# --- apoio: GraphicsSettings -------------------------------------------------------

func settings_script() -> GDScript:
	return need_script(SETTINGS)


func new_settings(path: String) -> Object:
	var s: GDScript = settings_script()
	if s == null:
		return null
	var o: Object = s.new(path)
	for m: String in SETTINGS_METHODS:
		if not need_method(o, m):
			return null
	return o


## A instancia compartilhada (a que os modos e a tela de Opcoes usam).
func shared() -> Object:
	var s: GDScript = settings_script()
	if s == null or not need_static(s, "shared"):
		return null
	var o: Object = s.call(&"shared") as Object
	if o == null:
		fail_test("contrato: GraphicsSettings.shared() devolveu null")
		return null
	for m: String in SETTINGS_METHODS:
		if not need_method(o, m):
			return null
	if not o.has_signal(&"changed"):
		fail_test("contrato: GraphicsSettings nao tem o sinal changed(key, enabled)")
		return null
	return o


func write_cfg(path: String, values: Dictionary) -> void:
	var cf: ConfigFile = ConfigFile.new()
	for k: String in values:
		cf.set_value(SECTION, k, values[k])
	assert_eq(cf.save(path), OK, "nao consegui gravar o arquivo de teste")


## Arquivo com `values` e caminho padrao apontando para ele (shared() passa a ler este arquivo).
func seed_default(values: Dictionary) -> String:
	var p: String = gfx_path()
	write_cfg(p, values)
	_set_gfx_default(p)
	return p


# --- apoio: cena dos modos -----------------------------------------------------

func spawn(mode: String) -> Node:
	var spec: Array = MODES[mode]
	var cfg: Dictionary = (spec[1] as Dictionary).duplicate()
	var m: Node = spawn_mode(str(spec[0]), cfg)
	if m != null and "auto_navigate" in m:
		m.set("auto_navigate", false)
	return m


func _collect(n: Node, type_check: Callable, out: Array) -> void:
	if type_check.call(n):
		out.append(n)
	for c: Node in n.get_children():
		_collect(c, type_check, out)


func all_of(root: Node, type_check: Callable) -> Array:
	var out: Array = []
	_collect(root, type_check, out)
	return out


func sun(mode: String, m: Node) -> DirectionalLight3D:
	var lights: Array = all_of(m, func(n: Node) -> bool: return n is DirectionalLight3D)
	assert_eq(lights.size(), 1, "%s: exatamente uma DirectionalLight3D (o sol)" % mode)
	for l: Variant in lights:
		if str((l as Node).name) == "Sol":
			return l as DirectionalLight3D
	fail_test("contrato: %s nao tem a DirectionalLight3D chamada \"Sol\"" % mode)
	return null


func world_env(mode: String, m: Node) -> Environment:
	var envs: Array = all_of(m, func(n: Node) -> bool: return n is WorldEnvironment)
	assert_eq(envs.size(), 1, "%s: exatamente um WorldEnvironment" % mode)
	if envs.is_empty():
		return null
	var e: Environment = (envs[0] as WorldEnvironment).environment
	assert_not_null(e, "%s: WorldEnvironment sem Environment" % mode)
	return e


func camera(mode: String, m: Node) -> Camera3D:
	var cams: Array = all_of(m, func(n: Node) -> bool: return n is Camera3D and (n as Camera3D).current)
	assert_eq(cams.size(), 1, "%s: exatamente uma Camera3D atual" % mode)
	return cams[0] as Camera3D if not cams.is_empty() else null


## CameraAttributes efetivos: os da camera; sem eles, os do WorldEnvironment.
func cam_attrs(m: Node, cam: Camera3D) -> CameraAttributes:
	if cam != null and cam.attributes != null:
		return cam.attributes
	var envs: Array = all_of(m, func(n: Node) -> bool: return n is WorldEnvironment)
	if envs.is_empty():
		return null
	return (envs[0] as WorldEnvironment).camera_attributes


## Efeitos de motion blur (script motion_blur_effect.gd) no Compositor da camera.
func blur_effects(cam: Camera3D) -> Array:
	var out: Array = []
	if cam == null or cam.compositor == null:
		return out
	for fx: Variant in cam.compositor.compositor_effects:
		var r: Resource = fx as Resource
		if r != null and r.get_script() != null and (r.get_script() as Script).resource_path == MOTION_BLUR:
			out.append(r)
	return out


# --- geometria do "play area nitido" (camera ortogonal isometrica, D-003) -----------

func _fwd(cam: Camera3D) -> Vector3:
	return -cam.global_transform.basis.z.normalized()


## Profundidade (distancia ao longo da direcao da camera), a que o DoF usa.
func depth(cam: Camera3D, p: Vector3) -> float:
	return (p - cam.global_position).dot(_fwd(cam))


## D-117: altura do chao sob a heroina (o chao tem relevo; antes era sempre y = 0).
func floor_y(m: Node) -> float:
	if m != null and m.has_method(&"get_player"):
		var p: Node3D = m.call(&"get_player") as Node3D
		if p != null:
			return p.global_position.y
	return 0.0


## Ponto no plano do chao da heroina (altura `y`, D-117) visto na altura `up` da tela (0 = centro;
## size/2 = borda de cima).
func ground_at(cam: Camera3D, up: float, y: float = 0.0) -> Vector3:
	var o: Vector3 = cam.global_position + cam.global_transform.basis.y.normalized() * up
	var d: Vector3 = _fwd(cam)
	if absf(d.y) < 0.001:
		return o
	return o + d * ((y - o.y) / d.y)


## Altura do chao em (x, z) pelo modo (D-117), ou `fallback`.
func ground_y(m: Node, x: float, z: float, fallback: float) -> float:
	if m != null and m.has_method(&"get_ground_height"):
		return float(m.call(&"get_ground_height", x, z))
	return fallback


func play_points(cam: Camera3D, m: Node) -> Array[Vector3]:
	var c: Vector3 = ground_at(cam, 0.0, floor_y(m))
	var pts: Array[Vector3] = []
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var g: Vector3 = c + Vector3(cos(a), 0.0, sin(a)) * PLAY_RADIUS
		g.y = ground_y(m, g.x, g.z, c.y)
		pts.append(g)
		pts.append(g + Vector3.UP * UNIT_HEIGHT)
	pts.append(c)
	if m.has_method(&"get_player"):
		var p: Node3D = m.call(&"get_player") as Node3D
		if p != null:
			pts.append(p.global_position)
			pts.append(p.global_position + Vector3.UP * UNIT_HEIGHT)
	return pts


# --- checagens por efeito -----------------------------------------------------------

func check_sun(mode: String, m: Node, on: bool) -> void:
	var s: DirectionalLight3D = sun(mode, m)
	if s == null:
		return
	assert_eq(s.shadow_enabled, on, "%s: Sol.shadow_enabled == opcao sun_shadows (%s)" % [mode, on])
	assert_true(s.visible and s.light_energy > 0.0, "%s: o sol continua aceso com ou sem sombras" % mode)


func check_sky(mode: String, m: Node, on: bool) -> void:
	var e: Environment = world_env(mode, m)
	if e == null:
		return
	if on:
		assert_eq(e.background_mode, Environment.BG_SKY, "%s: ceu ligado = fundo de ceu" % mode)
		assert_not_null(e.sky, "%s: ceu ligado = Environment.sky" % mode)
		if e.sky != null:
			var mat: Material = e.sky.sky_material
			assert_true(mat is ProceduralSkyMaterial or mat is PhysicalSkyMaterial,
				"%s: ceu procedural (ProceduralSkyMaterial/PhysicalSkyMaterial), veio %s" % [mode, mat])
		assert_eq(e.ambient_light_source, Environment.AMBIENT_SOURCE_SKY, "%s: luz ambiente vem do ceu" % mode)
		assert_eq(e.reflected_light_source, Environment.REFLECTION_SOURCE_SKY, "%s: reflexo vem do ceu" % mode)
	else:
		assert_ne(e.background_mode, Environment.BG_SKY, "%s: ceu desligado = sem fundo de ceu" % mode)
		assert_ne(e.ambient_light_source, Environment.AMBIENT_SOURCE_SKY, "%s: ceu desligado = ambiente sem ceu" % mode)
		assert_ne(e.reflected_light_source, Environment.REFLECTION_SOURCE_SKY, "%s: ceu desligado = reflexo sem ceu" % mode)
		assert_true(e.ambient_light_source != Environment.AMBIENT_SOURCE_DISABLED and e.ambient_light_energy > 0.0,
			"%s: ceu desligado ainda tem luz ambiente (cena nao fica preta)" % mode)


func check_dof(mode: String, m: Node, on: bool) -> void:
	var cam: Camera3D = camera(mode, m)
	if cam == null:
		return
	var a: CameraAttributes = cam_attrs(m, cam)
	if not on:
		var p: CameraAttributesPractical = a as CameraAttributesPractical
		assert_true(p == null or (not p.dof_blur_far_enabled and not p.dof_blur_near_enabled),
			"%s: DoF desligado = sem desfoque de profundidade" % mode)
		return
	var pr: CameraAttributesPractical = a as CameraAttributesPractical
	if pr == null:
		fail_test("contrato: %s com DoF ligado precisa de CameraAttributesPractical na camera (veio %s)" % [mode, a])
		return
	assert_true(pr.dof_blur_far_enabled, "%s: DoF ligado = dof_blur_far_enabled" % mode)
	assert_true(pr.dof_blur_amount > 0.0 and pr.dof_blur_amount <= DOF_AMOUNT_MAX,
		"%s: DoF leve: 0 < dof_blur_amount <= %.2f (veio %.3f)" % [mode, DOF_AMOUNT_MAX, pr.dof_blur_amount])
	assert_true(pr.dof_blur_far_transition >= 0.0, "%s: transicao do DoF nao negativa" % mode)
	# Area de jogo nitida: tudo nela fica antes do inicio do desfoque de longe.
	var pts: Array[Vector3] = play_points(cam, m)
	var dmax: float = -INF
	var dmin: float = INF
	for p: Vector3 in pts:
		dmax = maxf(dmax, depth(cam, p))
		dmin = minf(dmin, depth(cam, p))
	assert_gt(pr.dof_blur_far_distance, dmax,
		"%s: area de jogo nitida: dof_blur_far_distance (%.2f) alem da area de jogo e da heroina (%.2f)" % [mode, pr.dof_blur_far_distance, dmax])
	# O desfoque existe de verdade: comeca antes do chao na borda de cima da tela.
	var top: float = depth(cam, ground_at(cam, cam.size * 0.5, floor_y(m)))
	assert_lt(pr.dof_blur_far_distance, top,
		"%s: DoF nas bordas: o desfoque de longe comeca antes da borda de cima (%.2f < %.2f)" % [mode, pr.dof_blur_far_distance, top])
	if pr.dof_blur_near_enabled:
		assert_lt(pr.dof_blur_near_distance, dmin,
			"%s: desfoque de perto nao pode alcancar a area de jogo (%.2f < %.2f)" % [mode, pr.dof_blur_near_distance, dmin])


func check_motion_blur(mode: String, m: Node, on: bool) -> void:
	var cam: Camera3D = camera(mode, m)
	if cam == null:
		return
	var fx: Array = blur_effects(cam)
	if not on:
		var active: int = 0
		for f: Variant in fx:
			if (f as CompositorEffect).enabled:
				active += 1
		assert_eq(active, 0, "%s: motion blur desligado = nenhum efeito ativo no Compositor" % mode)
		return
	assert_not_null(cam.compositor, "%s: motion blur ligado = Compositor na camera" % mode)
	assert_eq(fx.size(), 1, "%s: exatamente um MotionBlurEffect (%s) no Compositor da camera" % [mode, MOTION_BLUR])
	if fx.size() != 1:
		return
	var e: CompositorEffect = fx[0] as CompositorEffect
	assert_not_null(e, "%s: o efeito e um CompositorEffect" % mode)
	if e == null:
		return
	assert_true(e.enabled, "%s: MotionBlurEffect.enabled" % mode)
	var k: float = num(e, "intensity")
	# D-071: a intensidade segue a velocidade da heroina; parada ela e 0 (efeito ligado).
	assert_true(k >= 0.0 and k <= 1.0, "%s: intensity em [0, 1] (veio %s)" % [mode, k])


func check_all(mode: String, m: Node, values: Dictionary) -> void:
	check_sun(mode, m, bool(values["sun_shadows"]))
	check_sky(mode, m, bool(values["sky"]))
	check_dof(mode, m, bool(values["dof"]))
	check_motion_blur(mode, m, bool(values["motion_blur"]))


## So as 4 opcoes do D-063 (D-076 acrescenta outras; elas tem teste proprio).
func pick(d: Variant) -> Dictionary:
	var out: Dictionary = {}
	if d is Dictionary:
		for k: String in KEYS:
			if (d as Dictionary).has(k):
				out[k] = (d as Dictionary)[k]
	return out


func _settings_keys() -> Array:
	var s: GDScript = settings_script()
	var k: Variant = s.get(&"KEYS") if s != null else null
	return k as Array if k is Array else KEYS


func all_on() -> Dictionary:
	return {"sun_shadows": true, "sky": true, "dof": true, "motion_blur": true}


func all_off() -> Dictionary:
	return {"sun_shadows": false, "sky": false, "dof": false, "motion_blur": false}


# === GraphicsSettings ==================================================================

func test_padroes_tudo_ligado() -> void:
	var s: GDScript = settings_script()
	if s == null or not need_static(s, "defaults"):
		return
	var d: Dictionary = s.call(&"defaults") as Dictionary
	assert_true(d.size() >= KEYS.size(), "as 4 opcoes graficas do D-063 (D-076 acrescenta glow e volumetric_fog)")
	for k: String in KEYS:
		assert_eq(d.get(k, null), true, "%s ligado por padrao (D-063)" % k)
	assert_eq(str(s.get(&"DEFAULT_PATH")), DEFAULT_FILE, "DEFAULT_PATH")


func test_caminho_padrao_trocavel() -> void:
	var s: GDScript = settings_script()
	if s == null or not need_static(s, "set_default_path") or not need_static(s, "get_default_path"):
		return
	var p: String = gfx_path()
	s.call(&"set_default_path", p)
	assert_eq(str(s.call(&"get_default_path")), p)
	s.call(&"set_default_path", "")
	assert_eq(str(s.call(&"get_default_path")), DEFAULT_FILE, "\"\" volta ao DEFAULT_PATH")
	s.call(&"set_default_path", p)
	var o: Object = new_settings("")
	if o != null:
		assert_eq(str(o.call(&"get_path")), p, "new() sem caminho usa o caminho padrao")


func test_sem_arquivo_tudo_ligado() -> void:
	var o: Object = new_settings(gfx_path())
	if o == null:
		return
	for k: String in KEYS:
		assert_true(bool(o.call(&"is_enabled", k)), "%s ligado sem arquivo" % k)
	assert_eq(pick(o.call(&"get_all")), all_on(), "get_all() tem as 4 opcoes do D-063")


func test_set_enabled_e_save_persistem() -> void:
	var p: String = gfx_path()
	var o: Object = new_settings(p)
	if o == null:
		return
	assert_true(bool(o.call(&"set_enabled", "dof", false)), "set_enabled de opcao valida = true")
	assert_true(bool(o.call(&"set_enabled", "motion_blur", false)))
	assert_false(bool(o.call(&"is_enabled", "dof")))
	assert_false(bool(o.call(&"set_enabled", "bloom", false)), "opcao desconhecida = false")
	assert_false(bool(o.call(&"is_enabled", "bloom")), "opcao desconhecida = desligada")
	assert_true(bool(o.call(&"save")), "save() = true")
	var cf: ConfigFile = ConfigFile.new()
	assert_eq(cf.load(p), OK, "arquivo ConfigFile gravado")
	assert_eq(cf.get_value(SECTION, "dof", null), false, "secao [graficos], dof=false")
	var again: Object = new_settings(p)
	if again == null:
		return
	assert_eq(pick(again.call(&"get_all")),
		{"sun_shadows": true, "sky": true, "dof": false, "motion_blur": false}, "outra sessao le o que foi salvo")
	write_cfg(p, all_off())
	again.call(&"reload")
	assert_eq(pick(again.call(&"get_all")), all_off(), "reload() rele o arquivo")


func test_arquivo_corrompido_ou_invalido() -> void:
	var p: String = gfx_path()
	write_raw(p, "isto nao e um ConfigFile [[[")
	var o: Object = new_settings(p)
	if o == null:
		return
	assert_eq(pick(o.call(&"get_all")), all_on(), "arquivo corrompido = padrao")
	write_cfg(p, {"sky": "talvez", "dof": 3, "bloom": false, "sun_shadows": false})
	o.call(&"reload")
	assert_eq(pick(o.call(&"get_all")), {"sun_shadows": false, "sky": true, "dof": true, "motion_blur": true},
		"valores nao booleanos e chaves desconhecidas sao ignorados")


func test_shared_unico_e_sinal_changed() -> void:
	var g: Object = shared()
	if g == null:
		return
	var s: GDScript = settings_script()
	assert_same(s.call(&"shared"), g, "shared() devolve sempre a mesma instancia")
	var got: Array = []
	g.connect(&"changed", func(k: String, v: bool) -> void: got.append([k, v]))
	g.call(&"set_enabled", "sky", false)
	assert_eq(got, [["sky", false]], "changed(key, enabled) ao mudar")
	g.call(&"set_enabled", "sky", false)
	assert_eq(got.size(), 1, "sem mudanca = sem sinal")
	g.call(&"set_enabled", "sky", true)
	assert_eq(got.size(), 2)


func test_shared_segue_o_caminho_padrao() -> void:
	seed_default({"sky": false})
	var g: Object = shared()
	if g == null:
		return
	assert_false(bool(g.call(&"is_enabled", "sky")), "shared() le o arquivo do caminho padrao")
	_set_gfx_default(gfx_path())
	var g2: Object = shared()
	if g2 == null:
		return
	assert_true(bool(g2.call(&"is_enabled", "sky")), "trocar o caminho padrao descarta a instancia antiga")


# === Motion blur (CompositorEffect proprio) =============================================

func test_motion_blur_e_compositor_effect() -> void:
	var s: GDScript = need_script(MOTION_BLUR)
	if s == null:
		return
	var e: Object = s.new()
	assert_true(e is CompositorEffect, "motion_blur_effect.gd estende CompositorEffect")
	if not (e is CompositorEffect):
		return
	var k: float = num(e, "intensity")
	assert_true(k > 0.0 and k <= 1.0, "intensity padrao em (0, 1] (veio %s)" % k)


# === Todos os modos ========================================================================

func test_modos_com_tudo_ligado() -> void:
	for mode: String in MODES:
		var m: Node = spawn(mode)
		if m == null:
			continue
		await wait_physics_frames(2)
		check_all(mode, m, all_on())
		m.queue_free()
		await wait_physics_frames(1)


func test_modos_com_tudo_desligado_no_arquivo() -> void:
	seed_default(all_off())
	for mode: String in MODES:
		var m: Node = spawn(mode)
		if m == null:
			continue
		await wait_physics_frames(2)
		check_all(mode, m, all_off())
		m.queue_free()
		await wait_physics_frames(1)


func test_cada_opcao_sozinha() -> void:
	for k: String in KEYS:
		var values: Dictionary = all_on()
		values[k] = false
		seed_default(values)
		var m: Node = spawn("kiting")
		if m == null:
			return
		await wait_physics_frames(2)
		check_all("kiting sem %s" % k, m, values)
		m.queue_free()
		await wait_physics_frames(1)


func test_mudar_em_jogo_aplica_na_hora_em_todos_os_modos() -> void:
	for mode: String in MODES:
		var m: Node = spawn(mode)
		if m == null:
			continue
		await wait_physics_frames(2)
		var g: Object = shared()
		if g == null:
			return
		for k: String in KEYS:
			g.call(&"set_enabled", k, false)
		# sem esperar frame: o sinal changed aplica na hora
		check_all("%s (desligado em jogo)" % mode, m, all_off())
		for k: String in KEYS:
			g.call(&"set_enabled", k, true)
		check_all("%s (religado em jogo)" % mode, m, all_on())
		m.queue_free()
		await wait_physics_frames(1)


# === Tela de Opcoes ==========================================================================

func options() -> Node:
	var o: Node = spawn_nav(OPTIONS)
	if o == null:
		return null
	for meth: String in OPTIONS_METHODS:
		if not need_method(o, meth):
			return null
	return o


func toggle(o: Node, key: String) -> CheckButton:
	var b: CheckButton = o.call(&"get_toggle", key) as CheckButton
	if b == null:
		fail_test("contrato: get_toggle(\"%s\") precisa devolver um CheckButton" % key)
	return b


func test_menu_tem_botao_opcoes() -> void:
	var m: Node = spawn_nav(MENU)
	if m == null:
		return
	var got: Array[Node] = capture(m)
	var btn: Button = need_button(m, ["opções", "opcoes"])
	if btn == null:
		return
	assert_true(is_active(btn), "botao Opcoes visivel e habilitado")
	btn.pressed.emit()
	assert_eq(got.size(), 1, "Opcoes emite scene_requested")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, OPTIONS)
	adopt(got)
	if need_method(m, "open_options"):
		var got2: Array[Node] = capture(m)
		var ret: Node = m.call(&"open_options") as Node
		assert_eq(got2.size(), 1)
		if got2.size() >= 1:
			assert_eq(ret, got2[0], "open_options() devolve o mesmo no do sinal")
		adopt(got2)


func test_tela_tem_quatro_checkbuttons_com_o_estado_salvo() -> void:
	seed_default({"dof": false, "sky": true})
	var o: Node = options()
	if o == null:
		return
	var all: Array = all_of(o, func(n: Node) -> bool: return n is CheckButton)
	assert_eq(all.size(), _settings_keys().size(), "um CheckButton por opcao de GraphicsSettings.KEYS")
	for k: String in KEYS:
		var b: CheckButton = toggle(o, k)
		if b == null:
			continue
		assert_true(b.is_visible_in_tree() and not b.disabled, "%s: CheckButton visivel e habilitado" % k)
		assert_eq(b.button_pressed, k != "dof", "%s: estado inicial = opcao salva" % k)
		var t: String = b.text.to_lower()
		var ok: bool = false
		for w: String in TOGGLE_WORDS[k]:
			ok = ok or t.contains(w)
		assert_true(ok, "%s: texto do CheckButton em portugues (%s), veio \"%s\"" % [k, TOGGLE_WORDS[k], b.text])


func test_alternar_na_tela_salva_e_aplica_no_modo() -> void:
	var p: String = seed_default({})
	var m: Node = spawn("kiting")
	var o: Node = options()
	if m == null or o == null:
		return
	await wait_physics_frames(2)
	var values: Dictionary = all_on()
	for k: String in KEYS:
		var b: CheckButton = toggle(o, k)
		if b == null:
			return
		b.button_pressed = false  # emite toggled, como o clique
		values[k] = false
		var fresh: Object = new_settings(p)
		if fresh == null:
			return
		assert_false(bool(fresh.call(&"is_enabled", k)), "%s: desligar na tela grava no arquivo" % k)
		var g: Object = shared()
		if g != null:
			assert_false(bool(g.call(&"is_enabled", k)), "%s: desligar na tela muda shared()" % k)
		check_all("kiting (tela: sem %s)" % k, m, values)
	for k: String in KEYS:
		var b: CheckButton = toggle(o, k)
		if b == null:
			return
		b.button_pressed = true
		values[k] = true
	var last: Object = new_settings(p)
	if last != null:
		assert_eq(pick(last.call(&"get_all")), all_on(), "religar tudo na tela tambem grava")
	check_all("kiting (tela: tudo religado)", m, all_on())


func test_voltar_vai_ao_menu() -> void:
	var o: Node = options()
	if o == null:
		return
	var got: Array[Node] = capture(o)
	var btn: Button = need_button(o, ["voltar"])
	if btn == null:
		return
	btn.pressed.emit()
	assert_eq(got.size(), 1, "Voltar emite scene_requested")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, MENU)
	adopt(got)


func test_esc_na_tela_volta_ao_menu() -> void:
	var o: Node = options()
	if o == null:
		return
	await wait_physics_frames(2)
	var got: Array[Node] = capture(o)
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_ESCAPE
		ev.keycode = KEY_ESCAPE
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)
	assert_eq(got.size(), 1, "Esc na tela de Opcoes volta ao menu (como nas outras telas, D-047)")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, MENU)
	adopt(got)
