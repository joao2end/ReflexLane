extends "res://tests/_support/progress_test.gd"
## D-143: feedback de impacto ao acertar um inimigo: flash branco curto no inimigo atingido,
## tremor de camera curto e leve, e hit-stop de 2 a 3 quadros. O hit-stop e so de apresentacao
## (nao muda a simulacao nem o balanceamento por robos); o tremor tem opcao para desligar nas
## Opcoes (chave "camera_shake" de GraphicsSettings, salva em [graficos]). Valores em dados
## (res://data/impacto.tres). D-002: nenhuma alocacao por quadro.
## Contrato: tests/CONTRATO_impacto_d143.md. Headless; nunca toca no user://graficos.cfg real.
## Parametros mexidos (ImpactParams e o cache compartilhado) sao restaurados no after_each.

const MODE_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PARAMS_SCRIPT: String = "res://src/core/impact_params.gd"
const PARAMS_DATA: String = "res://data/impacto.tres"
const FEEDBACK_SCRIPT: String = "res://src/core/impact_feedback.gd"
const CAMERA_SCRIPT: String = "res://src/core/camera_follow.gd"
const SETTINGS_SCRIPT: String = "res://src/core/graphics_settings.gd"
const OPTIONS_SCRIPT: String = "res://src/ui/opcoes.gd"
const OPTIONS_SCENE: String = "res://src/ui/opcoes.tscn"
const SHAKE_KEY: String = "camera_shake"
const SECTION: String = "graficos"

## Faixas dos dados (D-143: "curto", "leve", "2 a 3 quadros").
const FLASH_MIN: float = 0.03
const FLASH_MAX: float = 0.2
const SHAKE_SECONDS_MIN: float = 0.05
const SHAKE_SECONDS_MAX: float = 0.25
## Amplitude do tremor em metros da camera ortografica (leve: nunca mais que 0,3 m).
const SHAKE_AMP_MIN: float = 0.01
const SHAKE_AMP_MAX: float = 0.3
const SHAKE_HZ_MIN: float = 10.0
const SHAKE_HZ_MAX: float = 60.0
const STOP_FRAMES_MIN: int = 2
const STOP_FRAMES_MAX: int = 3
const WHITE_MIN: float = 0.9
const EPS: float = 0.0001
const TPS: float = 60.0
## Margens de relogio de parede para esperar um efeito acabar.
const WALL_MARGIN: float = 0.15
const SETTLE_PHYSICS_FRAMES: int = 90
const HIT_DAMAGE: float = 1.0
const BURST: int = 8
const SUSTAINED_FRAMES: int = 40
const NODE_WARMUP_HITS: int = 3
const NODE_MEASURE_HITS: int = 30
const BAL_REACTION_MS: float = 0.0
const BAL_ACCURACY: float = 1.0
const BAL_SEED: int = 1
const BAL_LEVEL: String = "expert"
const FEEDBACK_API: PackedStringArray = [
	"on_enemy_hit", "is_hit_stop_active", "get_hit_stop_frames_left"]
const CAMERA_API: PackedStringArray = ["shake", "is_shaking", "get_shake_offset", "cancel_shake"]
const UNIT_API: PackedStringArray = ["get_flash_amount", "get_flash_left"]
## Corpos de funcao que rodam todo quadro: proibido alocar objeto/recurso/tween nelas.
const FRAME_FORBIDDEN: PackedStringArray = [
	".new(", "duplicate(", "create_tween(", "instantiate(", "load(", "preload(", "Tween"]

var _saved_params: Dictionary = {}
var _paths: Array[String] = []


func after_each() -> void:
	_restore_params()
	for p: String in _paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_paths.clear()
	super.after_each()


# === ajudantes ==========================================================================

func _params() -> Resource:
	if not ResourceLoader.exists(PARAMS_DATA):
		fail_test("contrato: falta o recurso de dados %s" % PARAMS_DATA)
		return null
	var r: Resource = load(PARAMS_DATA) as Resource
	if r == null:
		fail_test("contrato: %s nao carregou como Resource" % PARAMS_DATA)
		return null
	var sc: Script = r.get_script() as Script
	if sc == null or sc.resource_path != PARAMS_SCRIPT:
		fail_test("contrato: %s precisa usar o script %s (ImpactParams)" % [PARAMS_DATA, PARAMS_SCRIPT])
		return null
	return r


## Muda um campo dos dados (a mesma instancia que o jogo le); restaurado no after_each.
func _set_param(r: Resource, field: String, value: Variant) -> void:
	if not _saved_params.has(field):
		_saved_params[field] = r.get(field)
	r.set(field, value)


func _restore_params() -> void:
	if _saved_params.is_empty() or not ResourceLoader.exists(PARAMS_DATA):
		_saved_params.clear()
		return
	var r: Resource = load(PARAMS_DATA) as Resource
	if r != null:
		for k: String in _saved_params:
			r.set(k, _saved_params[k])
	_saved_params.clear()


func _seed_settings(values: Dictionary = {}) -> String:
	var p: String = unique_user_path("test_graficos_d143", "cfg")
	_paths.append(p)
	var cf: ConfigFile = ConfigFile.new()
	for k: String in values:
		cf.set_value(SECTION, k, values[k])
	cf.save(p)
	var s: GDScript = need_script(SETTINGS_SCRIPT)
	if s != null:
		s.call(&"set_default_path", p)
	return p


func _shared() -> Object:
	var s: GDScript = need_script(SETTINGS_SCRIPT)
	if s == null or not need_static(s, "shared"):
		return null
	return s.call(&"shared") as Object


## Modo Kiting com 2 inimigos passivos e a heroina parada. Devolve {} se o contrato falhar.
func _setup() -> Dictionary:
	var m: Node = spawn_mode(MODE_SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "pickups": false,
		"enemies": [[8, 0, 0], [-8, 0, 0]], "enemies_passive": true})
	if m == null:
		return {}
	for meth: String in ["get_enemies", "get_camera_controller", "get_run", "get_impact"]:
		if not need_method(m, meth):
			return {}
	for _i: int in SETTLE_PHYSICS_FRAMES:
		await wait_physics_frames(1)
		if (m.call(&"get_enemies") as Array).size() >= 2:
			break
	await wait_physics_frames(SETTLE_PHYSICS_FRAMES)
	var enemies: Array = m.call(&"get_enemies") as Array
	if enemies.size() < 2:
		fail_test("contrato: o cenario precisa de 2 inimigos (veio %d)" % enemies.size())
		return {}
	var fb: Object = m.call(&"get_impact") as Object
	var cam: Node = m.call(&"get_camera_controller") as Node
	if fb == null or cam == null:
		fail_test("contrato: get_impact() e get_camera_controller() nao podem ser nulos")
		return {}
	for meth: String in FEEDBACK_API:
		if not need_method(fb, meth):
			return {}
	for meth: String in CAMERA_API:
		if not need_method(cam, meth):
			return {}
	for meth: String in UNIT_API:
		if not need_method(enemies[0] as Object, meth):
			return {}
	return {"mode": m, "fb": fb, "cam": cam, "a": enemies[0], "b": enemies[1],
		"camera3d": m.get_viewport().get_camera_3d()}


## Um acerto da heroina (ou de outro: by_player=false) com a vida cheia, para nunca matar.
func _hit(e: Node, by_player: bool = true) -> void:
	e.set(&"hp", float(e.get(&"max_hp")))
	e.call(&"take_damage", HIT_DAMAGE, by_player)


func _wait_wall(seconds: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < seconds:
		await wait_process_frames(1)


## Corpo de uma funcao do script (da linha `func nome` ate a proxima `func` ou fim).
func _body(src: String, fn: String) -> String:
	var at: int = src.find("func %s(" % fn)
	if at < 0:
		return ""
	var nxt: int = src.find("\nfunc ", at + 1)
	return src.substr(at, nxt - at) if nxt >= 0 else src.substr(at)


# === dados ==============================================================================

func test_dados_impacto_nas_faixas() -> void:
	var r: Resource = _params()
	if r == null:
		return
	for f: String in ["flash_seconds", "flash_color", "flash_strength", "shake_seconds",
			"shake_amplitude", "shake_frequency_hz", "hit_stop_frames", "hit_stop_cooldown_frames",
			"hit_stop_max_frames"]:
		if not need_prop(r, f):
			return
	assert_between(float(r.get("flash_seconds")), FLASH_MIN, FLASH_MAX, "flash curto (s)")
	var c: Color = r.get("flash_color") as Color
	assert_true(c.r >= WHITE_MIN and c.g >= WHITE_MIN and c.b >= WHITE_MIN, "flash branco, veio %s" % c)
	assert_between(float(r.get("flash_strength")), 0.5, 1.0, "forca do flash")
	assert_between(float(r.get("shake_seconds")), SHAKE_SECONDS_MIN, SHAKE_SECONDS_MAX, "tremor curto (s)")
	assert_between(float(r.get("shake_amplitude")), SHAKE_AMP_MIN, SHAKE_AMP_MAX, "tremor leve (m)")
	assert_between(float(r.get("shake_frequency_hz")), SHAKE_HZ_MIN, SHAKE_HZ_MAX, "frequencia do tremor")
	var stop: int = int(r.get("hit_stop_frames"))
	assert_between(stop, STOP_FRAMES_MIN, STOP_FRAMES_MAX, "hit-stop de 2 a 3 quadros (D-143)")
	assert_between(int(r.get("hit_stop_max_frames")), stop, STOP_FRAMES_MAX,
		"teto de quadros parados seguidos: do hit-stop ate 3")
	assert_gte(int(r.get("hit_stop_cooldown_frames")), stop * 2,
		"recarga >= 2x o hit-stop: multi-acertos nao viram congelamento longo (<= 50% dos quadros)")


func test_script_dos_dados_e_estatico_get_params() -> void:
	var s: GDScript = need_script(PARAMS_SCRIPT)
	if s == null or not need_static(s, "get_params"):
		return
	var a: Variant = s.call(&"get_params")
	var b: Variant = s.call(&"get_params")
	assert_not_null(a, "get_params() devolve os dados")
	assert_same(a, b, "get_params() devolve sempre a mesma instancia (sem alocar por chamada)")
	assert_same(a, load(PARAMS_DATA), "e a mesma instancia de res://data/impacto.tres")


# === opcao de desligar o tremor ===========================================================

func test_opcao_camera_shake_padrao_ligada_e_salva() -> void:
	var s: GDScript = need_script(SETTINGS_SCRIPT)
	if s == null or not need_static(s, "defaults"):
		return
	assert_eq(s.get(&"CAMERA_SHAKE"), SHAKE_KEY, "GraphicsSettings.CAMERA_SHAKE == \"camera_shake\"")
	var keys: Variant = s.get(&"KEYS")
	assert_true(keys is Array and (keys as Array).has(SHAKE_KEY), "KEYS inclui camera_shake")
	var d: Dictionary = s.call(&"defaults") as Dictionary
	assert_eq(d.get(SHAKE_KEY, null), true, "tremor ligado por padrao")
	var p: String = unique_user_path("test_graficos_d143", "cfg")
	_paths.append(p)
	var o: Object = s.new(p)
	assert_true(bool(o.call(&"is_enabled", SHAKE_KEY)), "arquivo ausente = ligado")
	var got: Array = []
	o.connect(&"changed", func(k: String, on: bool) -> void: got.append([k, on]))
	assert_true(bool(o.call(&"set_enabled", SHAKE_KEY, false)), "set_enabled aceita a chave")
	assert_eq(got, [[SHAKE_KEY, false]], "changed(camera_shake, false)")
	assert_true(bool(o.call(&"save")), "save ok")
	var cf: ConfigFile = ConfigFile.new()
	assert_eq(cf.load(p), OK)
	assert_eq(cf.get_value(SECTION, SHAKE_KEY, "<ausente>"), false, "[graficos] camera_shake=false gravado")
	var again: Object = s.new(p)
	assert_false(bool(again.call(&"is_enabled", SHAKE_KEY)), "le camera_shake=false de volta (persistido)")


func test_opcoes_tem_botao_de_tremor_de_camera() -> void:
	var sc: GDScript = need_script(OPTIONS_SCRIPT)
	if sc == null:
		return
	var consts: Dictionary = sc.get_script_constant_map()
	var names: Dictionary = consts.get("OPTION_NAMES", {})
	var hints: Dictionary = consts.get("OPTION_HINTS", {})
	assert_true(str(names.get(SHAKE_KEY, "")).to_lower().contains("tremor"),
		"OPTION_NAMES[camera_shake] em portugues, contendo \"tremor\"")
	var h: String = str(hints.get(SHAKE_KEY, "")).strip_edges()
	assert_true(h != "" and h.length() <= 80, "OPTION_HINTS[camera_shake] curta (<= 80)")
	var p: String = _seed_settings({SHAKE_KEY: true})
	var o: Node = spawn_nav(OPTIONS_SCENE)
	if o == null or not need_method(o, "get_toggle"):
		return
	var b: CheckButton = o.call(&"get_toggle", SHAKE_KEY) as CheckButton
	if b == null:
		fail_test("contrato: get_toggle(\"camera_shake\") precisa devolver um CheckButton")
		return
	assert_true(b.is_visible_in_tree() and not b.disabled, "visivel e habilitado")
	assert_true(b.button_pressed, "estado inicial = salvo (ligado)")
	b.button_pressed = false
	var cf: ConfigFile = ConfigFile.new()
	assert_eq(cf.load(p), OK)
	assert_eq(cf.get_value(SECTION, SHAKE_KEY, null), false, "desligar na tela grava no arquivo")
	var sh: Object = _shared()
	if sh != null:
		assert_false(bool(sh.call(&"is_enabled", SHAKE_KEY)), "e vale na hora em shared()")


# === flash ================================================================================

func test_flash_so_no_inimigo_atingido_pela_heroina() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var a: Node = w["a"]
	var b: Node = w["b"]
	assert_eq(float(a.call(&"get_flash_amount")), 0.0, "sem acerto = sem flash")
	_hit(a, false)
	await wait_process_frames(1)
	assert_eq(float(a.call(&"get_flash_amount")), 0.0, "dano que nao e da heroina nao faz flash")
	_hit(a)
	assert_gte(float(a.call(&"get_flash_amount")), 0.99, "acerto da heroina: flash cheio na hora")
	assert_lte(float(a.call(&"get_flash_amount")), 1.0, "flash nunca passa de 1")
	assert_gt(float(a.call(&"get_flash_left")), 0.0, "get_flash_left() > 0 durante o flash")
	assert_lte(float(a.call(&"get_flash_left")), float(r.get("flash_seconds")) + EPS,
		"o flash dura no maximo flash_seconds")
	assert_eq(float(b.call(&"get_flash_amount")), 0.0, "o outro inimigo nao pisca")
	await _wait_wall(float(r.get("flash_seconds")) * 0.5)
	var mid: float = float(a.call(&"get_flash_amount"))
	assert_gt(mid, 0.0, "no meio do tempo ainda ha flash")
	assert_lt(mid, 1.0, "e ele ja esmaeceu")
	await _wait_wall(float(r.get("flash_seconds")) + WALL_MARGIN)
	assert_eq(float(a.call(&"get_flash_amount")), 0.0, "o flash acaba (curto)")
	assert_eq(float(a.call(&"get_flash_left")), 0.0, "get_flash_left() volta a 0")


func test_flash_reinicia_sem_acumular() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var a: Node = w["a"]
	for _i: int in BURST:
		_hit(a)
	assert_lte(float(a.call(&"get_flash_amount")), 1.0, "varios acertos no mesmo quadro: flash <= 1")
	assert_lte(float(a.call(&"get_flash_left")), float(r.get("flash_seconds")) + EPS,
		"o tempo de flash nao soma entre acertos")
	await _wait_wall(float(r.get("flash_seconds")) + WALL_MARGIN)
	assert_eq(float(a.call(&"get_flash_amount")), 0.0, "e acaba no prazo normal")


func test_flash_acontece_com_o_tremor_desligado() -> void:
	_seed_settings({SHAKE_KEY: false})
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	_hit(w["a"])
	assert_gte(float((w["a"] as Node).call(&"get_flash_amount")), 0.99, "a opcao so desliga o tremor, nao o flash")
	assert_true(bool((w["fb"] as Object).call(&"is_hit_stop_active")), "nem o hit-stop")


# === tremor de camera =====================================================================

func test_tremor_curto_leve_e_nao_mexe_na_camera_da_simulacao() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var cam: Node = w["cam"]
	var c3: Camera3D = w["camera3d"]
	var amp: float = float(r.get("shake_amplitude"))
	assert_false(bool(cam.call(&"is_shaking")), "parada: sem tremor")
	assert_eq(cam.call(&"get_shake_offset"), Vector2.ZERO, "parada: deslocamento zero")
	var rest_pos: Vector3 = c3.global_position
	_hit(w["a"])
	assert_true(bool(cam.call(&"is_shaking")), "acerto da heroina: a camera treme")
	var max_len: float = 0.0
	var moved_pos: float = 0.0
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < float(r.get("shake_seconds")) * 0.9:
		await wait_process_frames(1)
		var off: Vector2 = cam.call(&"get_shake_offset") as Vector2
		max_len = maxf(max_len, off.length())
		assert_lte(off.length(), amp + EPS, "o tremor nunca passa da amplitude dos dados")
		assert_almost_eq(c3.h_offset, off.x, EPS, "o tremor vai no h_offset da Camera3D (nao na posicao)")
		assert_almost_eq(c3.v_offset, off.y, EPS, "o tremor vai no v_offset da Camera3D")
		moved_pos = maxf(moved_pos, c3.global_position.distance_to(rest_pos))
	assert_gt(max_len, 0.0, "houve deslocamento de verdade durante o tremor")
	assert_lt(moved_pos, 0.05, "a posicao da camera (seguimento/foco) nao muda por causa do tremor")
	await _wait_wall(float(r.get("shake_seconds")) + WALL_MARGIN)
	assert_false(bool(cam.call(&"is_shaking")), "o tremor acaba (curto)")
	assert_eq(cam.call(&"get_shake_offset"), Vector2.ZERO, "deslocamento volta a zero")
	assert_eq(c3.h_offset, 0.0, "h_offset volta a 0")
	assert_eq(c3.v_offset, 0.0, "v_offset volta a 0")


func test_tremor_nao_acumula_em_multiplos_acertos() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var cam: Node = w["cam"]
	var amp: float = float(r.get("shake_amplitude"))
	var t0: int = Time.get_ticks_msec()
	var frames: int = 0
	while float(Time.get_ticks_msec() - t0) / 1000.0 < float(r.get("shake_seconds")) * 2.0:
		_hit(w["a"] if frames % 2 == 0 else w["b"])
		await wait_process_frames(1)
		frames += 1
		assert_lte((cam.call(&"get_shake_offset") as Vector2).length(), amp + EPS,
			"acertos seguidos nao somam amplitude (<= amplitude dos dados)")
	var last_hit: int = Time.get_ticks_msec()
	await _wait_wall(float(r.get("shake_seconds")) + WALL_MARGIN)
	assert_lt(float(Time.get_ticks_msec() - last_hit) / 1000.0, float(r.get("shake_seconds")) + 3.0 * WALL_MARGIN,
		"sanidade do relogio")
	assert_false(bool(cam.call(&"is_shaking")), "no maximo shake_seconds depois do ultimo acerto: parou")


func test_tremor_desligado_nas_opcoes_nao_mexe_a_camera() -> void:
	_seed_settings({SHAKE_KEY: false})
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var cam: Node = w["cam"]
	var c3: Camera3D = w["camera3d"]
	for i: int in BURST:
		_hit(w["a"])
		await wait_process_frames(1)
		assert_false(bool(cam.call(&"is_shaking")), "opcao desligada: nunca treme (quadro %d)" % i)
		assert_eq(cam.call(&"get_shake_offset"), Vector2.ZERO, "deslocamento sempre zero")
		assert_eq(c3.h_offset, 0.0)
		assert_eq(c3.v_offset, 0.0)
	cam.call(&"shake", 0.2, 0.2, 30.0)
	assert_false(bool(cam.call(&"is_shaking")), "nem pela chamada direta shake()")


func test_desligar_no_meio_do_tremor_zera_na_hora() -> void:
	_seed_settings({SHAKE_KEY: true})
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var sh: Object = _shared()
	if sh == null:
		return
	var cam: Node = w["cam"]
	_hit(w["a"])
	await wait_process_frames(1)
	assert_true(bool(cam.call(&"is_shaking")), "treme com a opcao ligada")
	sh.call(&"set_enabled", SHAKE_KEY, false)
	assert_false(bool(cam.call(&"is_shaking")), "desligar a opcao para o tremor na mesma chamada")
	assert_eq(cam.call(&"get_shake_offset"), Vector2.ZERO, "deslocamento zero na hora")
	assert_eq((w["camera3d"] as Camera3D).h_offset, 0.0, "h_offset zero na hora")
	sh.call(&"set_enabled", SHAKE_KEY, true)
	_hit(w["b"])
	assert_true(bool(cam.call(&"is_shaking")), "religada: volta a tremer no proximo acerto")


func test_cancel_shake_zera() -> void:
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var cam: Node = w["cam"]
	_hit(w["a"])
	cam.call(&"cancel_shake")
	assert_false(bool(cam.call(&"is_shaking")), "cancel_shake() para o tremor")
	assert_eq(cam.call(&"get_shake_offset"), Vector2.ZERO)


# === hit-stop =============================================================================

func test_hit_stop_dura_o_numero_de_quadros_dos_dados() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var fb: Object = w["fb"]
	var n: int = int(r.get("hit_stop_frames"))
	assert_false(bool(fb.call(&"is_hit_stop_active")), "sem acerto: sem hit-stop")
	assert_eq(int(fb.call(&"get_hit_stop_frames_left")), 0)
	_hit(w["a"])
	assert_true(bool(fb.call(&"is_hit_stop_active")), "acerto da heroina: hit-stop ativo na hora")
	assert_eq(int(fb.call(&"get_hit_stop_frames_left")), n, "comeca com hit_stop_frames quadros")
	await wait_process_frames(n - 1)
	assert_true(bool(fb.call(&"is_hit_stop_active")), "ainda ativo ate quase o fim")
	await wait_process_frames(2)
	assert_false(bool(fb.call(&"is_hit_stop_active")), "acaba depois de %d quadros (curto)" % n)
	assert_eq(int(fb.call(&"get_hit_stop_frames_left")), 0)


func test_hit_stop_so_para_acerto_da_heroina() -> void:
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var fb: Object = w["fb"]
	_hit(w["a"], false)
	assert_false(bool(fb.call(&"is_hit_stop_active")), "dano de outra origem nao faz hit-stop")
	assert_false(bool((w["cam"] as Node).call(&"is_shaking")), "nem tremor")
	fb.call(&"on_enemy_hit", w["a"], 0.0, true)
	assert_false(bool(fb.call(&"is_hit_stop_active")), "dano 0 nao e acerto")


func test_multi_acertos_nao_estendem_nem_empilham_o_hit_stop() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var fb: Object = w["fb"]
	var n: int = int(r.get("hit_stop_frames"))
	var cap: int = int(r.get("hit_stop_max_frames"))
	# Varios acertos no mesmo quadro (em varios inimigos): um unico hit-stop.
	for i: int in BURST:
		_hit(w["a"] if i % 2 == 0 else w["b"])
	assert_eq(int(fb.call(&"get_hit_stop_frames_left")), n, "%d acertos no mesmo quadro = 1 hit-stop de %d quadros" % [BURST, n])
	await wait_process_frames(n + 1)
	# Um acerto por quadro durante muitos quadros: nunca um congelamento longo.
	var run: int = 0
	var longest: int = 0
	var frozen: int = 0
	for _f: int in SUSTAINED_FRAMES:
		_hit(w["a"])
		await wait_process_frames(1)
		if bool(fb.call(&"is_hit_stop_active")):
			run += 1
			frozen += 1
			longest = maxi(longest, run)
		else:
			run = 0
		assert_lte(int(fb.call(&"get_hit_stop_frames_left")), cap, "nunca mais que o teto de quadros restantes")
	assert_lte(longest, cap, "no maximo %d quadros parados seguidos, veio %d" % [cap, longest])
	assert_lte(frozen, SUSTAINED_FRAMES / 2, "no maximo metade dos quadros parados (%d de %d)" % [frozen, SUSTAINED_FRAMES])
	assert_gt(frozen, 0, "mas o hit-stop acontece")


func test_hit_stop_e_so_apresentacao_a_simulacao_segue() -> void:
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var m: Node = w["mode"]
	var run: Object = m.call(&"get_run") as Object
	var clock: Object = run.get(&"clock") as Object
	var t0: float = float(clock.get(&"elapsed"))
	var f0: int = Engine.get_physics_frames()
	_hit(w["a"])
	assert_true(bool((w["fb"] as Object).call(&"is_hit_stop_active")), "hit-stop ativo")
	assert_eq(Engine.time_scale, 1.0, "Engine.time_scale continua 1 (nada de camera lenta global)")
	assert_false(get_tree().paused, "a arvore nao pausa")
	assert_eq(Engine.physics_ticks_per_second, int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")),
		"taxa de fisica intacta")
	await wait_physics_frames(2)
	var df: int = Engine.get_physics_frames() - f0
	var dt: float = float(clock.get(&"elapsed")) - t0
	assert_gte(df, 2, "a fisica continuou rodando durante o hit-stop")
	assert_almost_eq(dt, float(df) / TPS, 0.5 / TPS,
		"o relogio da partida andou exatamente os passos de fisica (%d quadros), nao congelou" % df)
	assert_eq(Engine.time_scale, 1.0, "time_scale ainda 1")


func test_hit_stop_congela_so_a_animacao_do_inimigo_atingido() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var model: Object = (w["a"] as Node).call(&"get_model") as Object
	if model == null or not (&"player" in model) or model.get(&"player") == null:
		fail_test("contrato: o inimigo precisa de get_model().player (AnimationPlayer)")
		return
	var player: AnimationPlayer = model.get(&"player") as AnimationPlayer
	var before: float = player.speed_scale
	assert_gt(before, 0.0, "animacao rodando antes do acerto")
	_hit(w["a"])
	assert_eq(player.speed_scale, 0.0, "durante o hit-stop a animacao do atingido para (apresentacao)")
	await wait_process_frames(int(r.get("hit_stop_frames")) + 2)
	assert_eq(player.speed_scale, before, "e volta exatamente a velocidade de antes")


func test_hit_stop_nao_muda_o_resultado_do_balanceamento() -> void:
	var r: Resource = _params()
	if r == null:
		return
	if need_script(FEEDBACK_SCRIPT) == null:
		return
	var runner: BalanceRunner = BalanceRunner.new()
	var with_fx: Dictionary = runner.run_kiting(self, BAL_LEVEL, BAL_REACTION_MS, BAL_ACCURACY, BAL_SEED)
	_set_param(r, "hit_stop_frames", 0)
	_set_param(r, "hit_stop_cooldown_frames", 0)
	_set_param(r, "hit_stop_max_frames", 0)
	_set_param(r, "flash_seconds", 0.0)
	_set_param(r, "shake_amplitude", 0.0)
	_set_param(r, "shake_seconds", 0.0)
	var without_fx: Dictionary = runner.run_kiting(self, BAL_LEVEL, BAL_REACTION_MS, BAL_ACCURACY, BAL_SEED)
	assert_eq(with_fx, without_fx,
		"D-143: com e sem o feedback de impacto a partida simulada e identica (posicoes/tempos/resultado)")
	assert_gt(int(with_fx.get("kills", 0)), 0, "sanidade: a partida simulada teve acertos")


func test_tremor_ligado_ou_desligado_nao_muda_o_resultado_do_balanceamento() -> void:
	if _params() == null or need_script(FEEDBACK_SCRIPT) == null:
		return
	var sh: Object = null
	_seed_settings({SHAKE_KEY: true})
	sh = _shared()
	if sh == null:
		return
	var runner: BalanceRunner = BalanceRunner.new()
	var on: Dictionary = runner.run_kiting(self, BAL_LEVEL, BAL_REACTION_MS, BAL_ACCURACY, BAL_SEED)
	sh.call(&"set_enabled", SHAKE_KEY, false)
	var off: Dictionary = runner.run_kiting(self, BAL_LEVEL, BAL_REACTION_MS, BAL_ACCURACY, BAL_SEED)
	assert_eq(on, off, "D-143: tremor ligado/desligado = mesma simulacao")


# === sem alocacao por quadro (D-002) ======================================================

func test_codigo_por_quadro_nao_aloca() -> void:
	var fs: GDScript = need_script(FEEDBACK_SCRIPT)
	var cs: GDScript = need_script(CAMERA_SCRIPT)
	if fs == null or cs == null:
		return
	var fsrc: String = fs.source_code
	var csrc: String = cs.source_code
	for fn: String in ["_process", "on_enemy_hit"]:
		var body: String = _body(fsrc, fn)
		assert_true(body != "", "ImpactFeedback tem func %s()" % fn)
		for bad: String in FRAME_FORBIDDEN:
			assert_false(body.contains(bad), "ImpactFeedback.%s nao aloca (achou '%s')" % [fn, bad])
	for fn: String in ["_process", "shake"]:
		var cbody: String = _body(csrc, fn)
		assert_true(cbody != "", "CameraFollow tem func %s()" % fn)
		for bad: String in FRAME_FORBIDDEN:
			assert_false(cbody.contains(bad), "CameraFollow.%s nao aloca (achou '%s')" % [fn, bad])


func test_acertos_repetidos_nao_criam_nos() -> void:
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	for _i: int in NODE_WARMUP_HITS:
		_hit(w["a"])
		await wait_process_frames(8)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for _i: int in NODE_MEASURE_HITS:
		_hit(w["a"] if _i % 2 == 0 else w["b"])
		await wait_process_frames(8)
	var after: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	assert_lte(after, before, "%d acertos nao criam nos (flash/tremor/hit-stop reaproveitam o que ja existe)" % NODE_MEASURE_HITS)
