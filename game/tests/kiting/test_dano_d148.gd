extends "res://tests/_support/progress_test.gd"
## D-148 (emenda a D-143): o tremor de camera sai do acerto da heroina e passa a acontecer
## so quando ELA recebe dano (corpo a corpo, projetil, chefe), com intensidade que cresce com
## o dano ate um teto; junto, uma vinheta vermelha nas bordas da tela aparece e some rapido
## (mais forte com dano maior, com teto), centro transparente, por baixo do HUD. A opcao
## "Tremor de camera" desliga so o tremor; a vinheta continua. Flash e hit-stop da D-143 seguem
## ao acertar. So apresentacao (nao muda a simulacao). Valores em res://data/impacto.tres.
## Contrato: tests/CONTRATO_dano_d148.md. Headless; nunca toca no user://graficos.cfg real.
## Parametros mexidos (ImpactParams, cache compartilhado) sao restaurados no after_each.

const MODE_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PARAMS_SCRIPT: String = "res://src/core/impact_params.gd"
const PARAMS_DATA: String = "res://data/impacto.tres"
const SETTINGS_SCRIPT: String = "res://src/core/graphics_settings.gd"
const SHAKE_KEY: String = "camera_shake"
const SECTION: String = "graficos"
const SOURCE: String = "teste_d148"

## Faixas dos dados (D-148: "curto", "some rapido", "vermelho", "com teto").
const AMP_MAX_RATIO_MIN: float = 1.5
const AMP_MAX_CAP: float = 0.4
const FULL_FRACTION_MIN: float = 0.05
const FULL_FRACTION_MAX: float = 0.5
const VIGNETTE_SECONDS_MIN: float = 0.15
const VIGNETTE_SECONDS_MAX: float = 0.6
const RED_MIN: float = 0.6
const GREEN_BLUE_MAX: float = 0.3
const ALPHA_MIN_LOW: float = 0.2
const ALPHA_MIN_HIGH: float = 0.6
const ALPHA_GAP: float = 0.1
const ALPHA_MAX_HIGH: float = 0.9
## Area central (uv) que fica sempre transparente: a vinheta e so nas bordas.
const CENTER_LO: float = 0.3
const CENTER_HI: float = 0.7
const EDGE_IN: float = 0.02
const GRID: int = 11
const EPS: float = 0.0001
const ALPHA_TOL: float = 0.03
const PIXEL_TOL: float = 1.5
const WALL_MARGIN: float = 0.15
const SETTLE_PHYSICS_FRAMES: int = 30
const HIT_WAIT_S: float = 8.0
const BURST: int = 8
const NODE_WARMUP_HITS: int = 3
const NODE_MEASURE_HITS: int = 30
const ATTACK_WAIT_S: float = 4.0
const BAL_REACTION_MS: float = 0.0
const BAL_ACCURACY: float = 1.0
const BAL_SEED: int = 1
const BAL_LEVEL: String = "expert"
const MODE_API: PackedStringArray = [
	"get_player", "get_enemies", "get_run", "get_camera_controller", "get_impact", "get_hud",
	"get_damage_vignette"]
const CAMERA_API: PackedStringArray = ["shake", "is_shaking", "get_shake_offset", "cancel_shake"]
const VIGNETTE_API: PackedStringArray = ["get_alpha", "alpha_at"]
const NEW_FIELDS: PackedStringArray = [
	"shake_amplitude_max", "damage_full_fraction", "vignette_seconds", "vignette_color",
	"vignette_alpha_min", "vignette_alpha_max"]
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
	if r == null or r.get_script() == null or (r.get_script() as Script).resource_path != PARAMS_SCRIPT:
		fail_test("contrato: %s precisa usar o script %s (ImpactParams)" % [PARAMS_DATA, PARAMS_SCRIPT])
		return null
	for f: String in NEW_FIELDS:
		if not need_prop(r, f):
			return null
	return r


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
	var p: String = unique_user_path("test_graficos_d148", "cfg")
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


## Modo Kiting real (cena do jogo). Devolve {} se o contrato falhar.
## Padrao: Survivor (golpe nao reinicia a fase nem da invulnerabilidade), inimigos passivos.
func _setup(cfg: Dictionary = {}) -> Dictionary:
	var full: Dictionary = {"elo": "bronze", "submode": "survivor", "player_pos": [0, 0, 0],
		"pickups": false, "enemies": [], "enemies_passive": true}
	full.merge(cfg, true)
	Log.clear_buffer()
	var m: Node = spawn_mode(MODE_SCENE, full)
	if m == null:
		return {}
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in MODE_API:
		if not need_method(m, meth):
			return {}
	await wait_physics_frames(SETTLE_PHYSICS_FRAMES)
	var cam: Node = m.call(&"get_camera_controller") as Node
	var v: Node = m.call(&"get_damage_vignette") as Node
	var hero: Node = m.call(&"get_player") as Node
	if cam == null or hero == null:
		fail_test("contrato: get_camera_controller() e get_player() nao podem ser nulos")
		return {}
	if not (v is Control):
		fail_test("contrato: get_damage_vignette() precisa devolver um Control (veio %s)" % v)
		return {}
	for meth: String in CAMERA_API:
		if not need_method(cam, meth):
			return {}
	for meth: String in VIGNETTE_API:
		if not need_method(v, meth):
			return {}
	return {"mode": m, "cam": cam, "v": v, "hero": hero, "camera3d": m.get_viewport().get_camera_3d()}


## Dano direto na heroina (caminho real de todo golpe inimigo: Player.take_hit), vida cheia antes.
func _hurt(hero: Node, amount: float, kind: String = "auto") -> void:
	hero.set(&"hp", float(hero.get(&"max_hp")))
	hero.call(&"take_hit", amount, SOURCE, kind)


func _alpha(w: Dictionary) -> float:
	return float((w["v"] as Object).call(&"get_alpha"))


func _alpha_at(w: Dictionary, uv: Vector2) -> float:
	return float((w["v"] as Object).call(&"alpha_at", uv))


func _shaking(w: Dictionary) -> bool:
	return bool((w["cam"] as Object).call(&"is_shaking"))


func _offset(w: Dictionary) -> Vector2:
	return (w["cam"] as Object).call(&"get_shake_offset") as Vector2


func _wait_wall(seconds: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < seconds:
		await wait_process_frames(1)


## Maior |deslocamento| do tremor durante `seconds` de parede, falhando se passar de `cap`.
func _peak_offset(w: Dictionary, seconds: float, cap: float, what: String) -> float:
	var peak: float = 0.0
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < seconds:
		await wait_process_frames(1)
		var l: float = _offset(w).length()
		peak = maxf(peak, l)
		if l > cap + EPS:
			fail_test("%s: tremor %.4f passou do teto %.4f" % [what, l, cap])
			return peak
	return peak


## Vinheta esperada (contrato): lerp(alpha_min, alpha_max, clamp(dano / (vida_max * fracao), 0, 1)).
func _expected_alpha(r: Resource, hero: Node, amount: float) -> float:
	var t: float = clampf(amount / (float(hero.get(&"max_hp")) * float(r.get("damage_full_fraction"))), 0.0, 1.0)
	return lerpf(float(r.get("vignette_alpha_min")), float(r.get("vignette_alpha_max")), t)


## Grava os golpes que a heroina recebe ([kind, amount]).
func _record_hits(hero: Node) -> Array:
	var got: Array = []
	hero.connect(&"hit_taken", func(amount: float, kind: String) -> void: got.append([kind, amount]))
	return got


## Depois de um golpe real: a camera treme e a vinheta acende (no maximo 1 quadro depois).
func _assert_feedback_after_hit(w: Dictionary, what: String) -> void:
	await wait_process_frames(1)
	assert_true(_shaking(w), "%s: a heroina recebeu dano, a camera treme" % what)
	assert_gt(_alpha(w), 0.0, "%s: a vinheta vermelha aparece" % what)
	assert_lt(_alpha_at(w, Vector2(0.5, 0.5)), EPS, "%s: o centro da tela fica limpo" % what)


func _canvas_layer_of(n: Node) -> CanvasLayer:
	var p: Node = n.get_parent()
	while p != null:
		if p is CanvasLayer:
			return p as CanvasLayer
		p = p.get_parent()
	return null


## Nos do modo fora dos inimigos (o Survivor solta ondas: elas nao contam aqui).
func _count_nodes(n: Node) -> int:
	var c: int = 1
	for ch: Node in n.get_children(true):
		if ch is Unit or ch.name == &"Dying":
			continue
		c += _count_nodes(ch)
	return c


## Corpo de uma funcao do script (da linha `func nome` ate a proxima `func` ou fim).
func _body(src: String, fn: String) -> String:
	var at: int = src.find("func %s(" % fn)
	if at < 0:
		return ""
	var nxt: int = src.find("\nfunc ", at + 1)
	return src.substr(at, nxt - at) if nxt >= 0 else src.substr(at)


# === dados ==============================================================================

func test_dados_do_dano_nas_faixas() -> void:
	var r: Resource = _params()
	if r == null:
		return
	var base: float = float(r.get("shake_amplitude"))
	var amp_max: float = float(r.get("shake_amplitude_max"))
	assert_between(amp_max, base * AMP_MAX_RATIO_MIN, AMP_MAX_CAP,
		"teto do tremor: >= %.1fx o tremor de golpe leve (da para sentir o dano maior) e <= %.1f m" % [AMP_MAX_RATIO_MIN, AMP_MAX_CAP])
	assert_between(float(r.get("damage_full_fraction")), FULL_FRACTION_MIN, FULL_FRACTION_MAX,
		"fracao da vida maxima que leva o feedback ao teto")
	assert_between(float(r.get("vignette_seconds")), VIGNETTE_SECONDS_MIN, VIGNETTE_SECONDS_MAX,
		"vinheta curta: aparece e some rapido (s)")
	var c: Color = r.get("vignette_color") as Color
	assert_true(c.r >= RED_MIN and c.g <= GREEN_BLUE_MAX and c.b <= GREEN_BLUE_MAX, "vinheta vermelha, veio %s" % c)
	var amin: float = float(r.get("vignette_alpha_min"))
	assert_between(amin, ALPHA_MIN_LOW, ALPHA_MIN_HIGH, "opacidade da vinheta num golpe leve (visivel, sem exagero)")
	assert_between(float(r.get("vignette_alpha_max")), amin + ALPHA_GAP, ALPHA_MAX_HIGH,
		"teto da vinheta: mais forte que o golpe leve e nunca opaca")


# === a vinheta no modo real ===============================================================

func test_vinheta_em_tela_cheia_por_baixo_do_hud_e_apagada_em_repouso() -> void:
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var m: Node = w["mode"]
	var v: Control = w["v"] as Control
	assert_true(m.is_ancestor_of(v), "a vinheta e do modo (sai junto com ele)")
	assert_eq(v.mouse_filter, Control.MOUSE_FILTER_IGNORE, "a vinheta nunca come clique")
	var rect: Rect2 = v.get_global_rect()
	var vp: Rect2 = v.get_viewport_rect()
	assert_lt(rect.position.distance_to(vp.position), PIXEL_TOL, "cobre a tela a partir do canto (veio %s)" % rect)
	assert_lt(rect.size.distance_to(vp.size), PIXEL_TOL, "cobre a tela inteira (%s x %s)" % [rect.size, vp.size])
	var layer: CanvasLayer = _canvas_layer_of(v)
	if layer == null:
		fail_test("contrato: a vinheta fica dentro de um CanvasLayer (por cima do mundo 3D)")
		return
	var hud: Node = m.call(&"get_hud") as Node
	if hud is CanvasLayer:
		assert_lt(layer.layer, (hud as CanvasLayer).layer, "a vinheta fica por baixo do HUD de habilidades")
	for n: Node in m.find_children("*", "CanvasLayer", true, false):
		if n != layer:
			assert_lt(layer.layer, (n as CanvasLayer).layer,
				"a vinheta fica por baixo de toda camada de HUD do modo (%s)" % n.name)
	assert_eq(_alpha(w), 0.0, "em repouso: sem vinheta")
	for i: int in GRID:
		for j: int in GRID:
			var uv: Vector2 = Vector2(float(i) / float(GRID - 1), float(j) / float(GRID - 1))
			assert_eq(_alpha_at(w, uv), 0.0, "em repouso: transparente em %s" % uv)
	assert_false(_shaking(w), "em repouso: sem tremor")


func test_dano_treme_a_camera_e_acende_a_vinheta_que_some_rapido() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var hero: Node = w["hero"]
	var c3: Camera3D = w["camera3d"]
	var rest_pos: Vector3 = c3.global_position
	var amount: float = float(hero.get(&"max_hp")) * float(r.get("damage_full_fraction")) * 0.5
	_hurt(hero, amount)
	await wait_process_frames(1)
	assert_true(_shaking(w), "a heroina recebeu dano: a camera treme")
	var peak: float = _alpha(w)
	assert_gt(peak, 0.0, "a heroina recebeu dano: a vinheta vermelha aparece")
	assert_almost_eq(peak, _expected_alpha(r, hero, amount), ALPHA_TOL, "a vinheta comeca no pico do golpe")
	var moved: float = 0.0
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < float(r.get("shake_seconds")) * 0.9:
		await wait_process_frames(1)
		var off: Vector2 = _offset(w)
		assert_almost_eq(c3.h_offset, off.x, EPS, "o tremor vai no h_offset da Camera3D")
		assert_almost_eq(c3.v_offset, off.y, EPS, "o tremor vai no v_offset da Camera3D")
		moved = maxf(moved, c3.global_position.distance_to(rest_pos))
	assert_lt(moved, 0.05, "o tremor nao mexe na posicao/seguimento da camera")
	var rest: float = float(r.get("vignette_seconds")) - float(Time.get_ticks_msec() - t0) / 1000.0
	await _wait_wall(maxf(rest * 0.4, 0.0))
	var mid: float = _alpha(w)
	assert_true(mid > 0.0 and mid < peak, "no meio do tempo a vinheta esta sumindo (%.3f de %.3f)" % [mid, peak])
	await _wait_wall(float(r.get("vignette_seconds")) + WALL_MARGIN)
	assert_eq(_alpha(w), 0.0, "a vinheta some (curta)")
	assert_eq(_alpha_at(w, Vector2.ZERO), 0.0, "nem a borda fica vermelha depois")
	assert_false(_shaking(w), "o tremor acabou")
	assert_eq(c3.h_offset, 0.0, "h_offset volta a 0")
	assert_eq(c3.v_offset, 0.0, "v_offset volta a 0")


func test_vinheta_so_nas_bordas_com_centro_transparente() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var hero: Node = w["hero"]
	_hurt(hero, float(hero.get(&"max_hp")))
	await wait_process_frames(1)
	var a: float = _alpha(w)
	assert_gt(a, 0.0, "golpe forte: vinheta acesa")
	for i: int in GRID:
		for j: int in GRID:
			var uv: Vector2 = Vector2(float(i) / float(GRID - 1), float(j) / float(GRID - 1))
			var x: float = _alpha_at(w, uv)
			assert_lte(x, a + EPS, "nenhum ponto passa da opacidade atual (%s)" % uv)
			if uv.x >= CENTER_LO and uv.x <= CENTER_HI and uv.y >= CENTER_LO and uv.y <= CENTER_HI:
				assert_lte(x, EPS, "o centro da tela fica transparente (%s = %.3f)" % [uv, x])
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
		assert_gte(_alpha_at(w, corner), a * 0.9, "os cantos ficam no maximo da vinheta (%s)" % corner)
	for edge: Vector2 in [Vector2(EDGE_IN, 0.5), Vector2(1.0 - EDGE_IN, 0.5), Vector2(0.5, EDGE_IN), Vector2(0.5, 1.0 - EDGE_IN)]:
		assert_gt(_alpha_at(w, edge), 0.0, "as bordas ficam vermelhas (%s)" % edge)
	var last: float = -1.0
	for k: int in GRID:
		var s: float = float(k) / float(GRID - 1)
		var x: float = _alpha_at(w, Vector2(0.5, 0.5).lerp(Vector2.ZERO, s))
		assert_gte(x, last - EPS, "a vinheta so cresce do centro para o canto (passo %d)" % k)
		last = x


# === de onde vem o dano (modo real, caminho real do golpe) ================================

func test_golpe_corpo_a_corpo_treme_e_avermelha() -> void:
	_seed_settings()
	var w: Dictionary = await _setup({"submode": "misto",
		"enemies": [{"pos": [1.5, 0, 0], "type": "melee"}], "enemies_passive": false})
	if w.is_empty():
		return
	var got: Array = _record_hits(w["hero"])
	await wait_until(func() -> bool: return not got.is_empty(), HIT_WAIT_S)
	if got.is_empty():
		fail_test("pre-condicao: o inimigo corpo a corpo acertou a heroina")
		return
	assert_eq(str(got[0][0]), "auto", "o golpe foi corpo a corpo")
	await _assert_feedback_after_hit(w, "corpo a corpo")


func test_projetil_treme_e_avermelha() -> void:
	_seed_settings()
	var r: float = num(Difficulty.params("bronze"), "ranged_attack_range")
	var w: Dictionary = await _setup({"submode": "misto",
		"enemies": [{"pos": [r - 1.0, 0, 0], "type": "ranged"}], "enemies_passive": false})
	if w.is_empty():
		return
	var got: Array = _record_hits(w["hero"])
	await wait_until(func() -> bool: return not got.is_empty(), HIT_WAIT_S)
	if got.is_empty():
		fail_test("pre-condicao: o projetil do atirador acertou a heroina")
		return
	assert_eq(str(got[0][0]), "projectile", "o golpe foi um projetil")
	await _assert_feedback_after_hit(w, "projetil")


func test_golpe_do_chefe_treme_e_avermelha() -> void:
	_seed_settings()
	var w: Dictionary = await _setup({"submode": "misto", "elo": "ouro", "map_seed": 1001,
		"enemies_passive": false})
	if w.is_empty():
		return
	var m: Node = w["mode"]
	var hero: Node3D = w["hero"] as Node3D
	for e: Variant in CHEFE.regulars((m.call(&"get_enemies") as Array).duplicate()):
		if not bool((e as Node).call(&"is_dead")):
			(e as Node).call(&"take_damage", 1.0e9, true)
	await wait_physics_frames(2)
	var bs: Array = CHEFE.bosses(m.call(&"get_enemies") as Array)
	if bs.is_empty():
		fail_test("pre-condicao: limpos os comuns, o chefe entra (D-134)")
		return
	var b: Node3D = bs[0] as Node3D
	b.global_position = hero.global_position + Vector3(1.5, 0.0, 0.0)
	(w["cam"] as Object).call(&"cancel_shake")
	var got: Array = _record_hits(hero)
	Log.clear_buffer()
	await wait_until(func() -> bool: return not got.is_empty(), HIT_WAIT_S)
	if got.is_empty():
		fail_test("pre-condicao: o chefe acertou a heroina")
		return
	var hits: Array = Log.find("combat", "hit_taken")
	if not hits.is_empty():
		assert_eq(str(((hits[0] as Dictionary).get("data", {}) as Dictionary).get("by", "")), str(b.name),
			"o golpe veio do chefe")
	await _assert_feedback_after_hit(w, "chefe")


# === atacar/acertar nao treme nem avermelha ===============================================

func test_atacar_e_acertar_nao_treme_nem_avermelha() -> void:
	_seed_settings()
	var w: Dictionary = await _setup({"submode": "misto", "enemies": [[3, 0, 0], [-3, 0, 0]]})
	if w.is_empty():
		return
	var m: Node = w["mode"]
	var hero: Node = w["hero"]
	var enemies: Array = m.call(&"get_enemies") as Array
	if enemies.size() < 2:
		fail_test("pre-condicao: 2 inimigos (veio %d)" % enemies.size())
		return
	var a: Node = enemies[0]
	var fb: Object = m.call(&"get_impact") as Object
	# Acerto direto da heroina (o caminho de todo golpe dela: take_damage by_player).
	a.set(&"hp", float(a.get(&"max_hp")))
	a.call(&"take_damage", 1.0, true)
	if fb != null and fb.has_method(&"is_hit_stop_active"):
		assert_true(bool(fb.call(&"is_hit_stop_active")), "D-143 segue: o hit-stop continua ao acertar")
	if a.has_method(&"get_flash_amount"):
		assert_gte(float(a.call(&"get_flash_amount")), 0.99, "D-143 segue: o flash no inimigo continua")
	for i: int in BURST:
		(enemies[i % 2] as Node).set(&"hp", float((enemies[i % 2] as Node).get(&"max_hp")))
		(enemies[i % 2] as Node).call(&"take_damage", 1.0, true)
		await wait_process_frames(1)
		assert_false(_shaking(w), "acertar um inimigo nao treme a camera (quadro %d)" % i)
		assert_eq(_offset(w), Vector2.ZERO, "deslocamento zero ao acertar")
		assert_eq(_alpha(w), 0.0, "acertar um inimigo nao acende a vinheta")
	# Ataque de verdade: ordem de atacar, a heroina bate ate o golpe pousar.
	var hp0: float = float(a.get(&"hp"))
	hero.call(&"command_attack", a)
	var t0: int = Time.get_ticks_msec()
	var landed: bool = false
	while float(Time.get_ticks_msec() - t0) / 1000.0 < ATTACK_WAIT_S:
		await wait_physics_frames(1)
		assert_false(_shaking(w), "atacando: a camera nunca treme")
		assert_eq(_alpha(w), 0.0, "atacando: a vinheta nunca acende")
		if float(a.get(&"hp")) < hp0 or bool(a.call(&"is_dead")):
			landed = true
			break
	assert_true(landed, "pre-condicao: o ataque da heroina acertou")
	await wait_process_frames(3)
	assert_false(_shaking(w), "depois do acerto: sem tremor")
	assert_eq(_alpha(w), 0.0, "depois do acerto: sem vinheta")


# === intensidade e teto ===================================================================

func test_intensidade_cresce_com_o_dano_e_tem_teto() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var hero: Node = w["hero"]
	var full: float = float(hero.get(&"max_hp")) * float(r.get("damage_full_fraction"))
	var base: float = float(r.get("shake_amplitude"))
	var cap: float = float(r.get("shake_amplitude_max"))
	var amin: float = float(r.get("vignette_alpha_min"))
	var amax: float = float(r.get("vignette_alpha_max"))
	var secs: float = float(r.get("shake_seconds"))
	var settle: float = maxf(secs, float(r.get("vignette_seconds"))) + WALL_MARGIN
	# Golpe minimo.
	_hurt(hero, full * 0.01)
	await wait_process_frames(1)
	var low: float = _alpha(w)
	assert_almost_eq(low, amin, ALPHA_TOL, "golpe minimo: vinheta no minimo dos dados")
	await _peak_offset(w, secs, base, "golpe minimo")
	await _wait_wall(settle)
	# Meio do caminho.
	_hurt(hero, full * 0.5)
	await wait_process_frames(1)
	var mid: float = _alpha(w)
	assert_almost_eq(mid, lerpf(amin, amax, 0.5), ALPHA_TOL, "golpe medio: vinheta no meio")
	await _wait_wall(settle)
	# No teto.
	_hurt(hero, full)
	await wait_process_frames(1)
	var top: float = _alpha(w)
	assert_almost_eq(top, amax, ALPHA_TOL, "golpe no teto: vinheta no maximo dos dados")
	var peak_top: float = await _peak_offset(w, secs, cap, "golpe no teto")
	assert_gt(peak_top, base * 1.1, "dano maior treme mais que o golpe leve (%.4f > %.4f)" % [peak_top, base])
	await _wait_wall(settle)
	# Muito alem do teto: nao passa.
	_hurt(hero, float(hero.get(&"max_hp")) * 0.95)
	await wait_process_frames(1)
	assert_lte(_alpha(w), amax + EPS, "dano enorme: vinheta nunca passa do teto")
	await _peak_offset(w, secs, cap, "dano enorme")
	assert_true(low < mid and mid < top, "a vinheta cresce com o dano (%.3f < %.3f < %.3f)" % [low, mid, top])


func test_golpes_seguidos_nao_somam_alem_do_teto_e_acabam_no_prazo() -> void:
	var r: Resource = _params()
	if r == null:
		return
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var hero: Node = w["hero"]
	var big: float = float(hero.get(&"max_hp")) * float(r.get("damage_full_fraction"))
	var cap: float = float(r.get("shake_amplitude_max"))
	var amax: float = float(r.get("vignette_alpha_max"))
	for _i: int in BURST:
		_hurt(hero, big)
	await wait_process_frames(1)
	assert_lte(_alpha(w), amax + EPS, "%d golpes no mesmo quadro: vinheta <= teto" % BURST)
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < float(r.get("shake_seconds")) * 2.0:
		_hurt(hero, big)
		await wait_process_frames(1)
		assert_lte(_offset(w).length(), cap + EPS, "golpes seguidos nao somam tremor")
		assert_lte(_alpha(w), amax + EPS, "golpes seguidos nao somam vinheta")
	await _wait_wall(maxf(float(r.get("shake_seconds")), float(r.get("vignette_seconds"))) + WALL_MARGIN)
	assert_false(_shaking(w), "o tremor para no prazo depois do ultimo golpe")
	assert_eq(_alpha(w), 0.0, "a vinheta some no prazo depois do ultimo golpe")


# === opcao de tremor ======================================================================

func test_opcao_de_tremor_desligada_mantem_a_vinheta() -> void:
	_seed_settings({SHAKE_KEY: false})
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var hero: Node = w["hero"]
	var c3: Camera3D = w["camera3d"]
	_hurt(hero, float(hero.get(&"max_hp")) * 0.2)
	await wait_process_frames(1)
	assert_gt(_alpha(w), 0.0, "opcao desligada: a vinheta continua (informacao de dano)")
	for i: int in BURST:
		await wait_process_frames(1)
		assert_false(_shaking(w), "opcao desligada: dano nao treme (quadro %d)" % i)
		assert_eq(_offset(w), Vector2.ZERO)
		assert_eq(c3.h_offset, 0.0)
		assert_eq(c3.v_offset, 0.0)


func test_desligar_no_meio_do_tremor_de_dano_zera_na_hora() -> void:
	_seed_settings({SHAKE_KEY: true})
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var sh: Object = _shared()
	if sh == null:
		return
	var hero: Node = w["hero"]
	_hurt(hero, float(hero.get(&"max_hp")) * 0.2)
	await wait_process_frames(1)
	assert_true(_shaking(w), "treme com a opcao ligada")
	sh.call(&"set_enabled", SHAKE_KEY, false)
	assert_false(_shaking(w), "desligar a opcao para o tremor na mesma chamada")
	assert_eq(_offset(w), Vector2.ZERO, "deslocamento zero na hora")
	assert_eq((w["camera3d"] as Camera3D).h_offset, 0.0, "h_offset zero na hora")
	assert_gt(_alpha(w), 0.0, "a vinheta nao depende da opcao")
	sh.call(&"set_enabled", SHAKE_KEY, true)
	_hurt(hero, float(hero.get(&"max_hp")) * 0.2)
	await wait_process_frames(1)
	assert_true(_shaking(w), "religada: o proximo dano volta a tremer")


# === golpe que nao tira vida ==============================================================

func test_golpe_bloqueado_ou_sem_dano_nao_dispara_nada() -> void:
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var hero: Node = w["hero"]
	_hurt(hero, 0.0)
	await wait_process_frames(2)
	assert_false(_shaking(w), "dano zero: sem tremor")
	assert_eq(_alpha(w), 0.0, "dano zero: sem vinheta")
	hero.call(&"grant_invulnerability", 5.0)
	_hurt(hero, float(hero.get(&"max_hp")) * 0.2)
	await wait_process_frames(2)
	assert_false(_shaking(w), "invulneravel: o golpe nao pega, sem tremor")
	assert_eq(_alpha(w), 0.0, "invulneravel: sem vinheta")


# === so apresentacao / D-002 ==============================================================

func test_vinheta_e_tremor_de_dano_nao_mudam_o_balanceamento() -> void:
	var r: Resource = _params()
	if r == null:
		return
	var runner: BalanceRunner = BalanceRunner.new()
	var with_fx: Dictionary = runner.run_kiting(self, BAL_LEVEL, BAL_REACTION_MS, BAL_ACCURACY, BAL_SEED)
	_set_param(r, "vignette_seconds", 0.0)
	_set_param(r, "vignette_alpha_min", 0.0)
	_set_param(r, "vignette_alpha_max", 0.0)
	_set_param(r, "shake_amplitude", 0.0)
	_set_param(r, "shake_amplitude_max", 0.0)
	_set_param(r, "shake_seconds", 0.0)
	var without_fx: Dictionary = runner.run_kiting(self, BAL_LEVEL, BAL_REACTION_MS, BAL_ACCURACY, BAL_SEED)
	assert_eq(with_fx, without_fx, "D-148: com e sem tremor/vinheta de dano a partida simulada e identica")


func test_danos_repetidos_nao_criam_nos_nem_alocam_por_quadro() -> void:
	_seed_settings()
	var w: Dictionary = await _setup()
	if w.is_empty():
		return
	var hero: Node = w["hero"]
	var v: Node = w["v"]
	var sc: Script = v.get_script() as Script
	if sc is GDScript:
		var body: String = _body((sc as GDScript).source_code, "_process")
		for bad: String in FRAME_FORBIDDEN:
			assert_false(body.contains(bad), "vinheta._process nao aloca (achou '%s')" % bad)
	for _i: int in NODE_WARMUP_HITS:
		_hurt(hero, float(hero.get(&"max_hp")) * 0.1)
		await wait_process_frames(8)
	var m: Node = w["mode"]
	var before: int = _count_nodes(m)
	for _i: int in NODE_MEASURE_HITS:
		_hurt(hero, float(hero.get(&"max_hp")) * 0.1)
		await wait_process_frames(8)
	var after: int = _count_nodes(m)
	assert_lte(after, before, "%d golpes nao criam nos (tremor/vinheta reaproveitam o que ja existe)" % NODE_MEASURE_HITS)
