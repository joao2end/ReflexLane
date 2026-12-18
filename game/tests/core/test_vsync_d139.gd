extends "res://tests/_support/progress_test.gd"
## D-139: VSync mailbox + limite de quadros como opcao grafica ("vsync", ligada por padrao).
## Contrato: tests/CONTRATO_vsync_d139.md. Headless: o modo de VSync nao e consultavel, entao
## o teste confere Engine.max_fps (restaurado no after_each) e o modo so se houver tela real.
## Nunca toca no user://graficos.cfg real: usa arquivos temporarios.

const SETTINGS: String = "res://src/core/graphics_settings.gd"
const OPTIONS_SCRIPT: String = "res://src/ui/opcoes.gd"
const OPTIONS_SCENE: String = "res://src/ui/opcoes.tscn"
const PROJECT_FILE: String = "res://project.godot"
const KEY: String = "vsync"
const OVERRIDE_ARG: String = "--disable-vsync"
const OPTION_TITLE: String = "Sincronia vertical (VSync)"
## Tabela de frame_cap: [hz do monitor, limite esperado].
const CAP_CASES: Array = [
	[60.0, 120], [75.0, 150], [100.0, 200], [144.0, 288], [240.0, 480],
	[30.0, 120], [59.94, 120], [0.0, 120], [-1.0, 120], [NAN, 120], [INF, 120],
]
const SENTINEL_FPS: int = 77

var _saved_fps: int = 0
var _paths: Array[String] = []


func before_each() -> void:
	super.before_each()
	_saved_fps = Engine.max_fps
	Engine.max_fps = SENTINEL_FPS


func after_each() -> void:
	Engine.max_fps = _saved_fps
	for p: String in _paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_paths.clear()
	super.after_each()


func _gs() -> GDScript:
	return need_script(SETTINGS)


func _tmp_cfg(values: Dictionary) -> String:
	var p: String = unique_user_path("test_graficos_vsync", "cfg")
	_paths.append(p)
	var cf: ConfigFile = ConfigFile.new()
	for k: String in values:
		cf.set_value("graficos", k, values[k])
	cf.save(p)
	return p


## Aponta o caminho padrao (e a instancia shared()) para um arquivo temporario.
func _seed(values: Dictionary) -> String:
	var p: String = _tmp_cfg(values)
	var s: GDScript = _gs()
	if s != null:
		s.call(&"set_default_path", p)
	return p


# === opcao e padroes ===================================================================

func test_constante_e_chave() -> void:
	var s: GDScript = _gs()
	if s == null:
		return
	assert_eq(s.get(&"VSYNC"), KEY, "GraphicsSettings.VSYNC == \"vsync\"")
	var keys: Variant = s.get(&"KEYS")
	assert_true(keys is Array and (keys as Array).has(KEY), "KEYS inclui vsync (D-139)")
	if keys is Array:
		for k: String in ["sun_shadows", "sky", "dof", "motion_blur", "glow", "volumetric_fog"]:
			assert_true((keys as Array).has(k), "KEYS continua com %s" % k)
		assert_eq((keys as Array).size(), 8, "KEYS agora tem 8 chaves (D-143 acrescenta camera_shake)")


func test_padrao_ligado() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "defaults"):
		return
	var d: Dictionary = s.call(&"defaults") as Dictionary
	assert_eq(d.get(KEY, null), true, "vsync ligado por padrao")
	assert_eq(d.size(), 8, "defaults tem as 8 opcoes (D-143 acrescenta camera_shake)")
	var o: Object = s.new(_tmp_cfg({}))
	assert_true(bool(o.call(&"is_enabled", KEY)), "arquivo sem a chave = vsync ligado")


func test_salva_e_le_como_as_outras() -> void:
	var s: GDScript = _gs()
	if s == null:
		return
	var p: String = _tmp_cfg({})
	var o: Object = s.new(p)
	assert_true(bool(o.call(&"set_enabled", KEY, false)), "set_enabled(vsync) aceito")
	assert_true(bool(o.call(&"save")), "save ok")
	var cf: ConfigFile = ConfigFile.new()
	assert_eq(cf.load(p), OK)
	assert_eq(cf.get_value("graficos", KEY, "<ausente>"), false, "[graficos] vsync=false gravado")
	var again: Object = s.new(p)
	assert_false(bool(again.call(&"is_enabled", KEY)), "le vsync=false de volta")
	var bad: Object = s.new(_tmp_cfg({KEY: "talvez"}))
	assert_true(bool(bad.call(&"is_enabled", KEY)), "valor nao booleano = padrao (ligado)")


func test_changed_emitido_para_vsync() -> void:
	var s: GDScript = _gs()
	if s == null:
		return
	var o: Object = s.new(_tmp_cfg({}))
	var got: Array = []
	o.connect(&"changed", func(k: String, on: bool) -> void: got.append([k, on]))
	o.call(&"set_enabled", KEY, true)
	assert_eq(got.size(), 0, "sem mudanca = sem sinal")
	o.call(&"set_enabled", KEY, false)
	assert_eq(got, [[KEY, false]], "changed(vsync, false)")


# === frame_cap (funcao pura) ===========================================================

func test_constantes_nomeadas_do_limite() -> void:
	var s: GDScript = _gs()
	if s == null:
		return
	assert_eq(s.get(&"FRAME_CAP_FACTOR"), 2, "FRAME_CAP_FACTOR == 2 (dobro da taxa do monitor)")
	assert_eq(s.get(&"FRAME_CAP_MIN"), 120, "FRAME_CAP_MIN == 120")


func test_frame_cap_tabela() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "frame_cap"):
		return
	for c: Array in CAP_CASES:
		var got: Variant = s.call(&"frame_cap", c[0])
		assert_typeof(got, TYPE_INT, "frame_cap(%s) devolve int" % c[0])
		assert_eq(got, c[1], "frame_cap(%s hz) = %d" % [c[0], c[1]])


# === apply_display =====================================================================

func test_apply_display_ligado() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_display"):
		return
	s.call(&"apply_display", true, 144.0)
	assert_eq(Engine.max_fps, 288, "ligado: max_fps = frame_cap(144) = 288")
	s.call(&"apply_display", true, 60.0)
	assert_eq(Engine.max_fps, 120, "ligado: max_fps = frame_cap(60) = 120")
	s.call(&"apply_display", true, 0.0)
	assert_eq(Engine.max_fps, 120, "ligado com taxa invalida: 120")
	if DisplayServer.get_name() != "headless":
		assert_eq(DisplayServer.window_get_vsync_mode(), DisplayServer.VSYNC_MAILBOX, "ligado: VSync mailbox")


func test_apply_display_desligado() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_display"):
		return
	s.call(&"apply_display", true, 60.0)
	s.call(&"apply_display", false, 60.0)
	assert_eq(Engine.max_fps, 0, "desligado: sem limite (max_fps 0)")
	if DisplayServer.get_name() != "headless":
		assert_eq(DisplayServer.window_get_vsync_mode(), DisplayServer.VSYNC_DISABLED, "desligado: VSync desligado")


# === linha de comando ==================================================================

func test_override_por_linha_de_comando() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "display_override_by_cmdline"):
		return
	assert_true(bool(s.call(&"display_override_by_cmdline", PackedStringArray([OVERRIDE_ARG]))), "--disable-vsync sozinho")
	assert_true(bool(s.call(&"display_override_by_cmdline",
		PackedStringArray(["--path", "game", OVERRIDE_ARG, "res://x.tscn", "--", "--seed", "3"]))), "no meio de outros argumentos")
	assert_false(bool(s.call(&"display_override_by_cmdline", PackedStringArray())), "sem argumentos")
	assert_false(bool(s.call(&"display_override_by_cmdline", PackedStringArray(["--path", "game", "--vsync"]))), "outros argumentos")
	assert_false(bool(s.call(&"display_override_by_cmdline", PackedStringArray(["--disable-vsync-x", "disable-vsync"]))),
		"so o argumento exato conta")


# === partida (apply_startup) e mudanca na hora ==========================================

func test_partida_aplica_valor_salvo_ligado() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_startup"):
		return
	_seed({KEY: true})
	var applied: Variant = s.call(&"apply_startup", PackedStringArray(), 144.0)
	assert_eq(applied, true, "apply_startup devolve true quando aplicou")
	assert_eq(Engine.max_fps, 288, "partida com vsync salvo ligado: limite 288 (144 Hz)")


func test_partida_aplica_valor_salvo_desligado() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_startup"):
		return
	_seed({KEY: false})
	assert_eq(s.call(&"apply_startup", PackedStringArray(), 60.0), true)
	assert_eq(Engine.max_fps, 0, "partida com vsync salvo desligado: sem limite")


func test_partida_sem_arquivo_usa_padrao_ligado() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_startup"):
		return
	_seed({})
	s.call(&"apply_startup", PackedStringArray(), 60.0)
	assert_eq(Engine.max_fps, 120, "sem opcao salva: padrao ligado, limite 120 (60 Hz)")


func test_partida_com_disable_vsync_nao_aplica_nada() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_startup"):
		return
	_seed({KEY: true})
	var applied: Variant = s.call(&"apply_startup", PackedStringArray([OVERRIDE_ARG]), 60.0)
	assert_eq(applied, false, "com --disable-vsync devolve false")
	assert_eq(Engine.max_fps, SENTINEL_FPS, "com --disable-vsync nao mexe no limite")
	var g: Object = s.call(&"shared") as Object
	g.call(&"set_enabled", KEY, false)
	g.call(&"set_enabled", KEY, true)
	assert_eq(Engine.max_fps, SENTINEL_FPS, "com --disable-vsync mudar a opcao tambem nao aplica nada")


func test_mudar_a_opcao_aplica_na_hora() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_startup"):
		return
	_seed({KEY: true})
	s.call(&"apply_startup", PackedStringArray(), 60.0)
	assert_eq(Engine.max_fps, 120)
	var g: Object = s.call(&"shared") as Object
	g.call(&"set_enabled", KEY, false)
	assert_eq(Engine.max_fps, 0, "desligar na hora: sem limite")
	g.call(&"set_enabled", KEY, true)
	assert_eq(Engine.max_fps, 120, "religar na hora: limite 120")
	Engine.max_fps = SENTINEL_FPS
	g.call(&"set_enabled", "glow", false)
	assert_eq(Engine.max_fps, SENTINEL_FPS, "mudar outra opcao nao mexe no limite")


func test_apply_startup_chamado_duas_vezes_nao_duplica() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_startup"):
		return
	_seed({KEY: true})
	s.call(&"apply_startup", PackedStringArray(), 60.0)
	s.call(&"apply_startup", PackedStringArray(), 60.0)
	var g: Object = s.call(&"shared") as Object
	var conns: int = 0
	for c: Dictionary in g.get_signal_connection_list(&"changed"):
		if (c["callable"] as Callable).get_method() != &"":
			conns += 1
	assert_true(conns <= 1, "no maximo uma conexao de display no changed (veio %d)" % conns)


# === project.godot =====================================================================

func test_project_godot_vsync_mailbox() -> void:
	var text: String = FileAccess.get_file_as_string(PROJECT_FILE)
	assert_true(text.contains("window/vsync/vsync_mode=3"), "project.godot: window/vsync/vsync_mode=3 (mailbox)")
	assert_false(text.contains("window/vsync/vsync_mode=0"), "project.godot nao fica mais com vsync_mode=0")


# === tela de Opcoes ====================================================================

func test_opcoes_rotulo_e_descricao() -> void:
	var sc: GDScript = need_script(OPTIONS_SCRIPT)
	if sc == null:
		return
	var consts: Dictionary = sc.get_script_constant_map()
	var names: Dictionary = consts.get("OPTION_NAMES", {})
	var hints: Dictionary = consts.get("OPTION_HINTS", {})
	assert_eq(names.get(KEY, ""), OPTION_TITLE, "OPTION_NAMES[vsync]")
	assert_true(str(hints.get(KEY, "")).strip_edges() != "", "OPTION_HINTS[vsync] com descricao curta")
	assert_true(str(hints.get(KEY, "")).length() <= 80, "descricao curta (<= 80 caracteres)")


func test_opcoes_botao_vsync() -> void:
	_seed({KEY: false})
	var o: Node = spawn_nav(OPTIONS_SCENE)
	if o == null or not need_method(o, "get_toggle"):
		return
	var b: CheckButton = o.call(&"get_toggle", KEY) as CheckButton
	if b == null:
		fail_test("contrato: get_toggle(\"vsync\") precisa devolver um CheckButton")
		return
	assert_eq(b.text, OPTION_TITLE, "texto do botao")
	assert_false(b.button_pressed, "estado inicial = salvo (desligado)")
	assert_true(b.is_visible_in_tree() and not b.disabled, "visivel e habilitado")


func test_opcoes_alternar_grava_e_aplica() -> void:
	var s: GDScript = _gs()
	if s == null or not need_static(s, "apply_startup"):
		return
	var p: String = _seed({KEY: true})
	s.call(&"apply_startup", PackedStringArray(), 60.0)
	var o: Node = spawn_nav(OPTIONS_SCENE)
	if o == null or not need_method(o, "get_toggle"):
		return
	var b: CheckButton = o.call(&"get_toggle", KEY) as CheckButton
	if b == null:
		fail_test("contrato: get_toggle(\"vsync\") precisa devolver um CheckButton")
		return
	assert_true(b.button_pressed, "estado inicial ligado")
	b.button_pressed = false
	assert_eq(Engine.max_fps, 0, "desligar na tela: sem limite na hora")
	var cf: ConfigFile = ConfigFile.new()
	cf.load(p)
	assert_eq(cf.get_value("graficos", KEY, "<ausente>"), false, "desligar na tela grava no arquivo")
	b.button_pressed = true
	assert_eq(Engine.max_fps, 120, "religar na tela: limite 120 na hora")
