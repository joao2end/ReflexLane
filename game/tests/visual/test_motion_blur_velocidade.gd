extends "res://tests/_support/progress_test.gd"
## D-071 (refina D-063): com a opcao Motion blur ligada, a intensidade do blur acompanha a
## velocidade horizontal da heroina: 0 parada, a base de data/graficos.tres na velocidade
## normal (Player.move_speed), mais forte acima dela (W, Q, Flash, cartas) ate um teto, com
## transicao suave (variacao maxima por segundo). Desligada: nada roda (custo zero, D-002).
## Contrato: tests/CONTRATO_motion_blur_velocidade.md. Headless: sem RenderingDevice o efeito
## nao desenha, mas o valor da intensidade e calculado e conferido aqui.
## Nunca toca nos arquivos reais do jogador (graficos, controles e progresso temporarios).

const SETTINGS: String = "res://src/core/graphics_settings.gd"
const PARAMS: String = "res://src/core/graphics_params.gd"
const PARAMS_DATA: String = "res://data/graficos.tres"
const MOTION_BLUR: String = "res://src/core/motion_blur_effect.gd"
const DRIVER: String = "res://src/core/motion_blur_driver.gd"
const KEYS_SCRIPT: String = "res://src/core/key_bindings.gd"
const DRIVER_METHODS: Array[String] = [
	"set_target", "get_target", "step", "get_speed", "get_intensity", "get_effect",
]
## Mesmas configuracoes calmas do teste de iluminacao (sem waves nos primeiros segundos).
const MODES: Dictionary = {
	"kiting": ["res://src/modes/kiting/kiting_mode.tscn", {"elo": "ouro"}],
	"farm": ["res://src/modes/farm/farm_mode.tscn", {"elo": "ouro", "first_wave_delay": 60.0}],
	"combos": ["res://src/modes/combos/combos_mode.tscn", {"elo": "ouro"}],
	"reflexo": ["res://src/modes/reflexo/reflexo_mode.tscn", {"elo": "ouro"}],
	"wave": ["res://src/modes/wave/wave_mode.tscn", {"elo": "ouro", "objective": "recall", "first_wave_delay": 60.0}],
}
const DT: float = 1.0 / 60.0
const EPS: float = 0.0001
## Nenhum salto de intensidade maior que isto num frame a 60 fps (sem piscar, D-071).
const MAX_STEP_AT_60: float = 0.1
## Partindo de parada, a intensidade base chega em no maximo isto (resposta perceptivel).
const MAX_RISE_SECONDS: float = 0.5
## Velocidade normal usada nos testes com posicao controlada (m/s).
const NORMAL: float = 5.0

var _gfx_paths: Array[String] = []
var _keys_tmp: String = ""


# --- isolamento (igual ao test_iluminacao_efeitos.gd) ------------------------------------

func before_each() -> void:
	super.before_each()
	use_tmp_default()
	_keys_tmp = unique_user_path("test_controles_mbv", "cfg")
	if ResourceLoader.exists(KEYS_SCRIPT):
		(load(KEYS_SCRIPT) as GDScript).call(&"set_default_path", _keys_tmp)
	_set_gfx_default(gfx_path())  # arquivo novo = tudo ligado (motion blur ligado)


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
	var p: String = unique_user_path("test_graficos_mbv", "cfg")
	_gfx_paths.append(p)
	return p


func _set_gfx_default(p: String) -> void:
	if ResourceLoader.exists(SETTINGS):
		var s: GDScript = load(SETTINGS) as GDScript
		if s != null and _has_static(s, "set_default_path"):
			s.call(&"set_default_path", p)


func shared_settings() -> Object:
	var s: GDScript = need_script(SETTINGS)
	if s == null:
		return null
	return s.call(&"shared") as Object


func set_blur_option(on: bool) -> void:
	var o: Object = shared_settings()
	if o != null:
		o.call(&"set_enabled", "motion_blur", on)


# --- apoio: dados -------------------------------------------------------------------------

func params() -> Resource:
	if need_script(PARAMS) == null:
		return null
	var p: Resource = load(PARAMS_DATA) as Resource
	assert_not_null(p, "data/graficos.tres carrega")
	return p


## Base, teto e variacao por segundo, lidos de data/graficos.tres. {} se faltar o contrato.
func blur_numbers() -> Dictionary:
	var p: Resource = params()
	if p == null:
		return {}
	for prop: String in ["motion_blur_intensity", "motion_blur_max", "motion_blur_change_per_second"]:
		if not need_prop(p, prop):
			return {}
	return {
		"base": float(p.get(&"motion_blur_intensity")),
		"max": float(p.get(&"motion_blur_max")),
		"rate": float(p.get(&"motion_blur_change_per_second")),
	}


func driver_script() -> GDScript:
	var s: GDScript = need_script(DRIVER)
	if s == null:
		return null
	for f: String in ["target_intensity", "smooth"]:
		if not need_static(s, f):
			return null
	return s


# --- apoio: cena dos modos -----------------------------------------------------------------

func spawn(mode: String) -> Node:
	var spec: Array = MODES[mode]
	var m: Node = spawn_mode(str(spec[0]), (spec[1] as Dictionary).duplicate())
	if m != null and "auto_navigate" in m:
		m.set("auto_navigate", false)
	return m


func _collect(n: Node, check: Callable, out: Array) -> void:
	if check.call(n):
		out.append(n)
	for c: Node in n.get_children():
		_collect(c, check, out)


func all_of(root: Node, check: Callable) -> Array:
	var out: Array = []
	_collect(root, check, out)
	return out


func _is_script(n: Object, path: String) -> bool:
	return n != null and n.get_script() != null and (n.get_script() as Script).resource_path == path


func camera(mode: String, m: Node) -> Camera3D:
	var cams: Array = all_of(m, func(n: Node) -> bool: return n is Camera3D and (n as Camera3D).current)
	assert_eq(cams.size(), 1, "%s: exatamente uma Camera3D atual" % mode)
	return cams[0] as Camera3D if not cams.is_empty() else null


## Os MotionBlurEffect do Compositor da camera atual.
func blur_effects(cam: Camera3D) -> Array:
	var out: Array = []
	if cam == null or cam.compositor == null:
		return out
	for fx: Variant in cam.compositor.compositor_effects:
		if _is_script(fx as Object, MOTION_BLUR):
			out.append(fx)
	return out


func active_blurs(cam: Camera3D) -> int:
	var n: int = 0
	for f: Variant in blur_effects(cam):
		if (f as CompositorEffect).enabled:
			n += 1
	return n


## O unico MotionBlurDriver do modo, com os metodos do contrato.
func driver(mode: String, m: Node) -> Node:
	if need_script(DRIVER) == null or m == null:
		return null
	var found: Array = all_of(m, func(n: Node) -> bool: return _is_script(n, DRIVER))
	assert_eq(found.size(), 1, "%s: exatamente um MotionBlurDriver (%s) na cena do modo" % [mode, DRIVER])
	if found.size() != 1:
		return null
	var d: Node = found[0] as Node
	for meth: String in DRIVER_METHODS:
		if not need_method(d, meth):
			return null
	return d


func player_of(m: Node) -> Node3D:
	if not need_method(m, "get_player"):
		return null
	return m.call(&"get_player") as Node3D


## Modo com o motion blur ligado, heroina parada na origem com velocidade normal NORMAL
## e o driver ja apontando para ela. [modo, driver, heroina] ou [] se faltar contrato.
func setup(mode: String) -> Array:
	var m: Node = spawn(mode)
	var d: Node = driver(mode, m)
	var hero: Node3D = player_of(m) if m != null else null
	if d == null or hero == null:
		return []
	if need_prop(hero, "move_speed"):
		hero.set(&"move_speed", NORMAL)
	hero.call(&"stop")
	hero.global_position = Vector3.ZERO
	d.call(&"set_target", hero)  # zera a medicao (sem salto da posicao inicial)
	return [m, d, hero]


## Anda `frames` passos de DT na direcao `dir` a `speed` m/s (posicao controlada), chamando
## o step do driver a cada um. Devolve a maior variacao de intensidade entre dois passos.
func walk(d: Node, hero: Node3D, dir: Vector3, speed: float, frames: int) -> float:
	var biggest: float = 0.0
	var v: Vector3 = dir.normalized() * speed * DT
	for i: int in frames:
		var before: float = float(d.call(&"get_intensity"))
		hero.global_position += v
		d.call(&"step", DT)
		biggest = maxf(biggest, absf(float(d.call(&"get_intensity")) - before))
	return biggest


# === Dados (data/graficos.tres) ==========================================================

func test_dados_teto_e_suavizacao() -> void:
	var b: Dictionary = blur_numbers()
	if b.is_empty():
		return
	assert_true(b.base > 0.0 and b.base <= 1.0, "base motion_blur_intensity em (0, 1] (veio %s)" % b.base)
	assert_gt(b.max, b.base, "teto motion_blur_max acima da base (mais forte que andando, D-071)")
	assert_true(b.max <= 1.0, "teto motion_blur_max <= 1 (veio %s)" % b.max)
	assert_gt(b.rate, 0.0, "motion_blur_change_per_second > 0")
	assert_true(b.rate * DT <= MAX_STEP_AT_60 + EPS,
		"suave: no maximo %.2f de intensidade por frame a 60 fps (rate %.2f/s)" % [MAX_STEP_AT_60, b.rate])
	assert_true(b.base / b.rate <= MAX_RISE_SECONDS + EPS,
		"responde: de parada ate a base em <= %.1f s (base %.2f, rate %.2f/s)" % [MAX_RISE_SECONDS, b.base, b.rate])


# === Funcoes puras do driver ==============================================================

func test_intensidade_alvo_pela_velocidade() -> void:
	var s: GDScript = driver_script()
	if s == null:
		return
	var base: float = 0.5
	var cap: float = 0.9
	var f: Callable = func(speed: float, normal: float) -> float:
		return float(s.call(&"target_intensity", speed, normal, base, cap))
	assert_almost_eq(f.call(0.0, 5.0), 0.0, EPS, "parada = 0")
	assert_almost_eq(f.call(2.5, 5.0), 0.25, EPS, "metade da velocidade normal = metade da base")
	assert_almost_eq(f.call(5.0, 5.0), base, EPS, "velocidade normal = base")
	assert_almost_eq(f.call(7.0, 5.0), 0.7, EPS, "+40% (W) = base x 1.4")
	assert_almost_eq(f.call(9.0, 5.0), cap, EPS, "acima do teto fica no teto")
	assert_almost_eq(f.call(500.0, 5.0), cap, EPS, "Flash/teleporte num frame: no maximo o teto")
	assert_almost_eq(f.call(7.0, 7.0), base, EPS, "a base vale para a velocidade normal de cada elo")
	assert_almost_eq(f.call(-3.0, 5.0), 0.0, EPS, "velocidade negativa (invalida) = 0")
	assert_almost_eq(f.call(5.0, 0.0), 0.0, EPS, "velocidade normal 0 (sem heroina) = 0, sem divisao por zero")
	var last: float = -1.0
	for i: int in 41:
		var k: float = f.call(float(i) * 0.25, 5.0)
		assert_true(k >= last - EPS, "nao diminui quando a velocidade aumenta (%.2f m/s)" % (float(i) * 0.25))
		assert_true(k >= 0.0 and k <= cap + EPS, "sempre em [0, teto]")
		last = k


func test_suavizacao_limita_a_variacao() -> void:
	var s: GDScript = driver_script()
	if s == null:
		return
	var g: Callable = func(cur: float, target: float, delta: float, rate: float) -> float:
		return float(s.call(&"smooth", cur, target, delta, rate))
	assert_almost_eq(g.call(0.0, 1.0, 0.1, 2.0), 0.2, EPS, "sobe no maximo rate x delta")
	assert_almost_eq(g.call(1.0, 0.0, 0.1, 2.0), 0.8, EPS, "desce no maximo rate x delta")
	assert_almost_eq(g.call(0.5, 0.55, 0.1, 2.0), 0.55, EPS, "perto do alvo: chega sem passar")
	assert_almost_eq(g.call(0.5, 0.45, 0.1, 2.0), 0.45, EPS, "perto do alvo (descendo): chega sem passar")
	assert_almost_eq(g.call(0.3, 0.3, 0.1, 2.0), 0.3, EPS, "no alvo fica")
	assert_almost_eq(g.call(0.3, 0.9, 0.0, 2.0), 0.3, EPS, "delta 0 nao muda")
	var k: float = 0.0
	for i: int in 30:
		var nxt: float = g.call(k, 0.9, DT, 3.0)
		assert_true(nxt - k <= 3.0 * DT + EPS, "nenhum salto maior que rate x delta")
		k = nxt
	assert_almost_eq(k, 0.9, EPS, "chega ao alvo em tempo finito (0.9 / 3 = 0.3 s)")


# === Driver em todos os modos com heroina ==================================================

func test_um_driver_por_modo_seguindo_a_heroina() -> void:
	for mode: String in MODES:
		var m: Node = spawn(mode)
		var d: Node = driver(mode, m)
		if d == null:
			continue
		var hero: Node3D = player_of(m)
		assert_not_null(hero, "%s: get_player()" % mode)
		assert_eq(d.call(&"get_target"), hero, "%s: o driver segue a heroina do modo (get_player())" % mode)
		var cam: Camera3D = camera(mode, m)
		var fx: Array = blur_effects(cam)
		assert_eq(fx.size(), 1, "%s: um MotionBlurEffect na camera" % mode)
		if fx.size() == 1:
			assert_eq(d.call(&"get_effect"), fx[0], "%s: o driver controla o efeito do Compositor da camera" % mode)


func test_parada_zero_andando_base_correndo_mais_forte() -> void:
	var b: Dictionary = blur_numbers()
	if b.is_empty():
		return
	for mode: String in MODES:
		var ctx: Array = setup(mode)
		if ctx.is_empty():
			continue
		var d: Node = ctx[1]
		var hero: Node3D = ctx[2]
		var fx: Array = blur_effects(camera(mode, ctx[0]))
		var effect: Object = fx[0] as Object if fx.size() == 1 else null
		# Parada.
		walk(d, hero, Vector3.RIGHT, 0.0, 60)
		assert_almost_eq(float(d.call(&"get_speed")), 0.0, 0.01, "%s: parada = velocidade 0" % mode)
		assert_almost_eq(float(d.call(&"get_intensity")), 0.0, EPS, "%s: parada = intensidade 0" % mode)
		# Andando na velocidade normal (1 s: tempo de sobra para chegar na base).
		walk(d, hero, Vector3(1.0, 0.0, 1.0), NORMAL, 60)
		assert_almost_eq(float(d.call(&"get_speed")), NORMAL, 0.05, "%s: mede a velocidade horizontal (m/s)" % mode)
		assert_almost_eq(float(d.call(&"get_intensity")), b.base, 0.01,
			"%s: velocidade normal = intensidade base de graficos.tres" % mode)
		if effect != null:
			assert_almost_eq(float(effect.get(&"intensity")), float(d.call(&"get_intensity")), EPS,
				"%s: o efeito recebe a intensidade do driver" % mode)
			assert_true((effect as CompositorEffect).enabled, "%s: efeito ligado com a opcao ligada" % mode)
		# W (+40%): mais forte que a base.
		walk(d, hero, Vector3.LEFT, NORMAL * 1.4, 60)
		var w: float = float(d.call(&"get_intensity"))
		assert_almost_eq(w, minf(b.base * 1.4, b.max), 0.01, "%s: +40%% de velocidade = base x 1.4 (ate o teto)" % mode)
		assert_gt(w, b.base, "%s: acima da velocidade normal o blur fica mais forte" % mode)
		# Muito rapido por muito tempo (Q seguido, cartas): para no teto.
		walk(d, hero, Vector3.FORWARD, NORMAL * 10.0, 90)
		assert_almost_eq(float(d.call(&"get_intensity")), b.max, 0.01, "%s: o teto segura a intensidade" % mode)
		# Parou de novo: volta a 0.
		walk(d, hero, Vector3.RIGHT, 0.0, 90)
		assert_almost_eq(float(d.call(&"get_intensity")), 0.0, EPS, "%s: parou de novo = 0" % mode)
		if effect != null:
			assert_almost_eq(float(effect.get(&"intensity")), 0.0, EPS, "%s: efeito com intensidade 0 parada" % mode)


func test_transicao_suave_sem_saltos() -> void:
	var b: Dictionary = blur_numbers()
	if b.is_empty():
		return
	var ctx: Array = setup("kiting")
	if ctx.is_empty():
		return
	var d: Node = ctx[1]
	var hero: Node3D = ctx[2]
	var first: float = walk(d, hero, Vector3.RIGHT, NORMAL, 1)
	assert_true(first <= b.rate * DT + EPS, "comecar a andar nao salta para a base num frame (%.3f)" % first)
	assert_lt(float(d.call(&"get_intensity")), b.base, "um frame depois ainda abaixo da base")
	var biggest: float = walk(d, hero, Vector3.RIGHT, NORMAL, 59)
	biggest = maxf(biggest, walk(d, hero, Vector3.RIGHT, NORMAL * 20.0, 60))
	biggest = maxf(biggest, walk(d, hero, Vector3.RIGHT, 0.0, 60))
	assert_true(biggest <= b.rate * DT + EPS,
		"nenhum salto maior que motion_blur_change_per_second x delta (maior %.3f)" % biggest)


func test_flash_nao_dispara_o_blur_ate_o_teto() -> void:
	var b: Dictionary = blur_numbers()
	if b.is_empty():
		return
	var ctx: Array = setup("kiting")
	if ctx.is_empty():
		return
	var d: Node = ctx[1]
	var hero: Node3D = ctx[2]
	walk(d, hero, Vector3.RIGHT, NORMAL, 60)  # andando na base
	var before: float = float(d.call(&"get_intensity"))
	if not need_method(hero, "cast_flash"):
		return
	var from: Vector3 = hero.global_position
	hero.call(&"cast_flash", from + Vector3(10.0, 0.0, 0.0))
	assert_gt(hero.global_position.distance_to(from), 1.0, "o Flash teleportou a heroina")
	d.call(&"step", DT)
	var after: float = float(d.call(&"get_intensity"))
	assert_true(after - before <= b.rate * DT + EPS,
		"Flash (teleporte de 1 frame) sobe no maximo rate x delta (%.3f -> %.3f), nao vai ao teto" % [before, after])
	walk(d, hero, Vector3.RIGHT, NORMAL, 30)
	assert_almost_eq(float(d.call(&"get_intensity")), b.base, 0.02, "depois do Flash volta a seguir a velocidade normal")


func test_so_velocidade_horizontal_conta() -> void:
	var ctx: Array = setup("reflexo")
	if ctx.is_empty():
		return
	var d: Node = ctx[1]
	var hero: Node3D = ctx[2]
	walk(d, hero, Vector3.UP, NORMAL * 3.0, 30)
	assert_almost_eq(float(d.call(&"get_speed")), 0.0, 0.01, "mover so na vertical (y) nao conta como velocidade")
	assert_almost_eq(float(d.call(&"get_intensity")), 0.0, EPS, "subir/descer nao gera blur")


func test_delta_zero_e_sem_heroina() -> void:
	var ctx: Array = setup("farm")
	if ctx.is_empty():
		return
	var d: Node = ctx[1]
	var hero: Node3D = ctx[2]
	walk(d, hero, Vector3.RIGHT, NORMAL, 20)
	var k: float = float(d.call(&"get_intensity"))
	hero.global_position += Vector3(3.0, 0.0, 0.0)
	d.call(&"step", 0.0)
	var k0: float = float(d.call(&"get_intensity"))
	assert_false(is_nan(k0) or is_inf(k0), "step(0) sem NaN/infinito")
	assert_almost_eq(k0, k, EPS, "step(0) nao muda a intensidade")
	d.call(&"set_target", null)
	for i: int in 120:
		d.call(&"step", DT)
	assert_almost_eq(float(d.call(&"get_intensity")), 0.0, EPS, "sem heroina a intensidade cai suave ate 0")
	assert_almost_eq(float(d.call(&"get_speed")), 0.0, EPS, "sem heroina = velocidade 0")


func test_set_target_zera_a_medicao() -> void:
	var b: Dictionary = blur_numbers()
	if b.is_empty():
		return
	var ctx: Array = setup("combos")
	if ctx.is_empty():
		return
	var d: Node = ctx[1]
	var hero: Node3D = ctx[2]
	hero.global_position = Vector3(40.0, 0.0, 40.0)  # reposicionada (ex.: reinicio de fase)
	d.call(&"set_target", hero)
	d.call(&"step", DT)
	assert_almost_eq(float(d.call(&"get_speed")), 0.0, 0.01, "set_target: o primeiro passo nao mede o salto de posicao")
	assert_almost_eq(float(d.call(&"get_intensity")), 0.0, EPS, "set_target: sem pico de blur")


# === Opcao desligada: custo zero =========================================================

func test_opcao_desligada_nada_roda() -> void:
	seed_off()
	for mode: String in MODES:
		var m: Node = spawn(mode)
		var d: Node = driver(mode, m)
		if d == null:
			continue
		var hero: Node3D = player_of(m)
		var cam: Camera3D = camera(mode, m)
		assert_false(d.is_physics_processing(), "%s: opcao desligada = driver sem _physics_process" % mode)
		assert_false(d.is_processing(), "%s: opcao desligada = driver sem _process" % mode)
		for i: int in 30:
			hero.global_position += Vector3(NORMAL * 3.0 * DT, 0.0, 0.0)
			d.call(&"step", DT)
		assert_eq(active_blurs(cam), 0, "%s: desligado: nenhum efeito ativo, qualquer velocidade" % mode)
		assert_almost_eq(float(d.call(&"get_intensity")), 0.0, EPS, "%s: desligado: intensidade fica 0" % mode)


func test_ligar_e_desligar_em_jogo() -> void:
	var b: Dictionary = blur_numbers()
	if b.is_empty():
		return
	var ctx: Array = setup("kiting")
	if ctx.is_empty():
		return
	var m: Node = ctx[0]
	var d: Node = ctx[1]
	var hero: Node3D = ctx[2]
	var cam: Camera3D = camera("kiting", m)
	assert_true(d.is_physics_processing(), "ligado: o driver roda no _physics_process")
	walk(d, hero, Vector3.RIGHT, NORMAL, 60)
	set_blur_option(false)
	assert_false(d.is_physics_processing(), "desligar em jogo para o driver na hora")
	assert_eq(active_blurs(cam), 0, "desligar em jogo desliga o efeito na hora")
	assert_almost_eq(float(d.call(&"get_intensity")), 0.0, EPS, "desligar zera a intensidade")
	hero.global_position += Vector3(30.0, 0.0, 0.0)  # andou muito com a opcao desligada
	d.call(&"step", DT)
	assert_eq(active_blurs(cam), 0, "step com a opcao desligada nao religa o efeito")
	set_blur_option(true)
	assert_true(d.is_physics_processing(), "religar em jogo volta a rodar o driver")
	assert_eq(active_blurs(cam), 1, "religar em jogo liga o efeito")
	d.call(&"step", DT)
	assert_true(float(d.call(&"get_intensity")) <= b.rate * DT + EPS,
		"religar: o que andou desligado nao vira pico de blur (comeca de 0, sem salto)")
	assert_lt(float(d.call(&"get_speed")), NORMAL, "religar zera a medicao de posicao")


func seed_off() -> void:
	var p: String = gfx_path()
	var cf: ConfigFile = ConfigFile.new()
	for k: String in ["sun_shadows", "sky", "dof", "motion_blur"]:
		cf.set_value("graficos", k, k != "motion_blur")
	assert_eq(cf.save(p), OK, "nao consegui gravar o arquivo de teste")
	_set_gfx_default(p)


# === Performance (D-002) ===================================================================

func test_sem_alocacao_por_frame() -> void:
	var ctx: Array = setup("kiting")
	if ctx.is_empty():
		return
	var d: Node = ctx[1]
	var hero: Node3D = ctx[2]
	walk(d, hero, Vector3.RIGHT, NORMAL, 10)
	var objs: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var res: float = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	walk(d, hero, Vector3.RIGHT, NORMAL * 2.0, 300)
	walk(d, hero, Vector3.LEFT, 0.0, 100)
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), objs, "step nao cria objetos por frame")
	assert_eq(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), res, "step nao cria recursos por frame")


# === Movimento real (headless) =============================================================

func test_heroina_andando_de_verdade_no_kiting() -> void:
	var b: Dictionary = blur_numbers()
	if b.is_empty():
		return
	var m: Node = spawn("kiting")
	var d: Node = driver("kiting", m)
	var hero: Node3D = player_of(m)
	if d == null or hero == null or not need_method(hero, "command_move"):
		return
	await wait_physics_frames(5)
	assert_almost_eq(float(d.call(&"get_intensity")), 0.0, 0.02, "comeco da partida parada: sem blur")
	var normal: float = float(hero.get(&"move_speed"))
	assert_gt(normal, 0.0, "heroina com velocidade normal do elo")
	hero.call(&"command_move", hero.global_position + Vector3(normal * 3.0, 0.0, 0.0))
	await wait_physics_frames(40)
	assert_almost_eq(float(d.call(&"get_speed")), normal, normal * 0.15,
		"o driver mede a velocidade real pelo _physics_process (sem step manual)")
	assert_almost_eq(float(d.call(&"get_intensity")), b.base, 0.05, "andando de verdade = intensidade base")
	hero.call(&"stop")
	await wait_physics_frames(60)
	assert_almost_eq(float(d.call(&"get_intensity")), 0.0, 0.02, "parou de verdade = blur some")
