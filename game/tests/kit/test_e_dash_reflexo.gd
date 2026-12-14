extends "res://tests/_support/terreno_reflexo.gd"
## D-092/D-099: so no Reflexo, o E da heroina e um dash na direcao do cursor (distancia e tempo fixos,
## dos dados), que ignora barreiras e outros solidos no caminho; passar por cima de um buraco nao
## conta, terminar dentro de um conta; termina logo depois de um solido em que terminaria dentro;
## nunca sai da estrada (trilhos, D-090) nem da arena (estrada desligada); recarga propria nos
## dados, na barra como as outras, carta de Recarga (D-067) vale. No Kiting o E e o escudo (D-105;
## antes a Lanca da Mare, D-031). Contrato: tests/CONTRATO_e_dash_reflexo.md.
##
## Os testes andam quadro a quadro de fisica (tick_frames = await get_tree().physics_frame) com a
## estrada "manual" parada (road_speed 0), salvo onde dito.

const KIT_PATH: String = "res://data/kit_jogavel.tres"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const AUGMENTS: String = "res://data/aprimoramentos.tres"
const KIT_FIELDS: PackedStringArray = ["e_dash_distance", "e_dash_seconds", "e_dash_cooldown"]
## D-099: so os testes do reembolso e dos dados exigem estes.
const GRAZE_FIELDS: PackedStringArray = ["e_dash_graze_refund", "e_dash_graze_distance"]
const PLAYER_API: PackedStringArray = ["cast_e_dash", "is_e_dashing", "cooldown_remaining", "cooldown_duration"]
const FLAG: String = "e_dash_enabled"
## Tolerancia de posicao (m).
const POS_TOL: float = 0.05
## Parada: deriva maxima depois do dash (m).
const STILL_TOL: float = 0.001
## D-099: folga entre o corpo dela e a borda da area do perigo: "por pouco" e longe.
const GRAZE_NEAR_EXTRA: float = 0.3
const GRAZE_FAR_EXTRA: float = 3.0
## Sons aceitos para o dash (o som da tecla E, ou um proprio do dash).
const DASH_SOUNDS: PackedStringArray = ["ability_e", "e_dash"]


# --- apoio ---------------------------------------------------------------------------------

func kit() -> Resource:
	var k: Resource = ResourceLoader.load(KIT_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	if k == null:
		fail_test("falta %s" % KIT_PATH)
	return k


func kit_ok() -> bool:
	var k: Resource = kit()
	if k == null:
		return false
	for f: String in KIT_FIELDS:
		if not need_prop(k, f):
			return false
	return true


func graze_ok() -> bool:
	for f: String in GRAZE_FIELDS:
		if not need_prop(kit(), f):
			return false
	return true


func kv(field: String) -> float:
	return num(kit(), field)


func dash_dist() -> float:
	return kv("e_dash_distance")


func dash_frames() -> int:
	return frames_of(kv("e_dash_seconds"))


## D-109: com a estrada a investida termina com um embalo para frente (dado do kit; 0 sem ele).
func carry() -> float:
	var k: Resource = kit()
	return float(k.get("e_dash_carry_distance")) if k != null and "e_dash_carry_distance" in k else 0.0


func carry_frames() -> int:
	var k: Resource = kit()
	if k == null or not ("e_dash_carry_seconds" in k):
		return 0
	return frames_of(float(k.get("e_dash_carry_seconds")))


## Tolerancia extra do embalo (x0,8..1,1 no contrato da D-109).
func carry_tol() -> float:
	return carry() * 0.2


## D-109: quadros da queda visivel no buraco (0 sem o dado).
func fall_frames() -> int:
	var v: float = g_opt("hole_fall_seconds")
	return 0 if is_nan(v) else frames_of(v)


## Modo Reflexo (estrada "manual" parada) + heroina com a API do dash. [] se faltar algo.
func reflexo(cfg: Dictionary = {}) -> Array:
	if not kit_ok():
		return []
	var full: Dictionary = {"elo": "ouro", "road_speed": 0.0}
	full.merge(cfg, true)
	var m: Node = await mode(full)
	if m == null:
		return []
	var p: Player = player(m)
	if p == null:
		fail_test("sem heroina")
		return []
	for meth: String in PLAYER_API:
		if not need_method(p, meth):
			return []
	if not need_prop(p, FLAG):
		return []
	return [m, p]


## Lanca o dash e grava a posicao no chao a cada quadro de fisica por `frames` quadros.
func dash_track(p: Player, point: Vector3, frames: int) -> Array[Vector3]:
	var out: Array[Vector3] = [p.global_position]
	p.call(&"cast_e_dash", point)
	for i: int in frames:
		await tick_frames(1)
		out.append(p.global_position)
	return out


func ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func dash_logs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Log.find("combat", "ability"):
		var d: Dictionary = data_of(e)
		if str(d.get("slot", "")) == "e" and str(d.get("kind", "")) == "dash":
			out.append(e)
	return out


func sfx_count(names: PackedStringArray) -> int:
	var c: int = 0
	for n: String in names:
		c += Log.find("sfx", n).size()
	return c


## Meia largura andavel atravessada: estrada (D-088/D-090, pela API das faixas) ou a arena.
func half_across(m: Node) -> float:
	if m.has_method("get_lane_count") and m.has_method("get_lane_width"):
		return float(m.call(&"get_lane_count")) * float(m.call(&"get_lane_width")) * 0.5
	return ARENA_HALF


func move_mouse_to(m: Node, world: Vector3) -> void:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
		return
	var screen: Vector2 = cam.unproject_position(world)
	var mv: InputEventMouseMotion = InputEventMouseMotion.new()
	mv.position = screen
	mv.global_position = screen
	Input.parse_input_event(mv)
	await tick_frames(1)


func press(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await tick_frames(1)


func augment(id: String) -> Resource:
	var d: Resource = load(AUGMENTS)
	if d == null or not need_prop(d, "augments"):
		return null
	for v: Variant in d.get("augments") as Array:
		var a: Resource = v as Resource
		if a != null and str(a.get("id")) == id:
			return a
	fail_test("contrato: aprimoramento %s nao existe" % id)
	return null


# --- dados ---------------------------------------------------------------------------------

func test_dados_do_dash_no_kit() -> void:
	if not kit_ok():
		return
	assert_between(kv("e_dash_distance"), 3.5, 5.0, "D-099: dash de ~4,25 m")
	assert_between(kv("e_dash_seconds"), 0.12, 0.25, "D-099: dash de ~0,18 s")
	assert_between(kv("e_dash_cooldown"), 3.0, 6.0, "D-099: recarga ~4 s")
	if not graze_ok():
		return
	assert_between(kv("e_dash_graze_refund"), 0.5, 1.5, "D-099: desvio por pouco devolve ~1 s")
	assert_between(kv("e_dash_graze_distance"), 0.5, 1.5, "D-099: por pouco = a menos de ~1 m")
	assert_gt(kv("e_shield_cooldown"), 0.0, "D-105: o escudo (E do Kiting) tem a recarga dele")


# --- dash basico ---------------------------------------------------------------------------

func test_reflexo_liga_o_dash_do_e() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	assert_true(bool(s[1].get(FLAG)), "D-092: o Reflexo liga o E como dash")


func test_dash_anda_a_distancia_fixa_no_tempo_dos_dados() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var start: Vector3 = p.global_position
	## Ponto bem mais longe que a distancia: a distancia e fixa, nao ate o cursor.
	var far: Vector3 = start + at(m, -20.0, 0.0)
	var n: int = dash_frames()
	var nc: int = carry_frames()
	var track: Array[Vector3] = await dash_track(p, far, n + nc + 6)
	var want: Vector3 = start + at(m, -dash_dist(), 0.0)
	var end: Vector3 = track[track.size() - 1]
	## D-109: o dash anda e_dash_distance; depois o embalo leva mais e_dash_carry_distance.
	assert_lt(ground_dist(track[n], want), 0.01 + 0.002, "D-099: o dash anda exatamente e_dash_distance (%s, queria %s)" % [track[n], want])
	assert_lt(ground_dist(end, start + at(m, -dash_dist() - carry(), 0.0)), 0.01 + carry_tol(), "D-109: termina e_dash_distance + embalo na direcao do ponto (%s)" % [end])
	## Chega em e_dash_seconds (ease-out: a ponta final e lenta, entao chega a 1 cm um pouco antes).
	var arrive: int = -1
	for i: int in range(1, track.size()):
		if arrive < 0 and ground_dist(track[i], want) < 0.01:
			arrive = i
	assert_between(arrive, n - 2, n + 1, "chega em e_dash_seconds (%d quadros; chegou em %d)" % [n, arrive])
	assert_lt(ground_dist(track[n + nc + 6], track[n + nc + 1]), STILL_TOL, "D-099: termina parada depois do embalo (sem comando, nao desliza)")


## D-099: ease-out. Passo por quadro nunca cresce, o primeiro e bem maior que o medio, e o
## movimento comeca no mesmo quadro de fisica do comando (sem atraso).
func test_dash_e_ease_out_e_comeca_no_mesmo_quadro() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var start: Vector3 = p.global_position
	var n: int = dash_frames()
	var track: Array[Vector3] = await dash_track(p, start + at(m, -20.0, 0.0), n + 4)
	var steps: Array[float] = []
	for i: int in range(1, track.size()):
		steps.append(ground_dist(track[i], track[i - 1]))
	var mean: float = dash_dist() / float(n)
	assert_gt(steps[0], 0.0, "D-099: anda ja no primeiro quadro de fisica depois do comando")
	assert_gte(steps[0], 1.5 * mean, "D-099: primeiro passo >= 1,5x o passo medio (%.3f vs %.3f)" % [steps[0], mean])
	for i: int in range(1, steps.size()):
		assert_lte(steps[i], steps[i - 1] + 0.0001, "D-099: passo %d nao pode crescer (%.4f > %.4f)" % [i, steps[i], steps[i - 1]])
	assert_lt(steps[n - 1], steps[0] * 0.5, "D-099: o ultimo passo do dash e bem menor que o primeiro (freada)")


## D-099: o dash interrompe a ordem de movimento anterior: depois dele ela fica parada.
func test_dash_cancela_a_ordem_de_movimento() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	p.command_move(p.global_position + at(m, 0.0, 10.0))
	await tick_frames(5)
	var before: Vector3 = p.global_position
	var track: Array[Vector3] = await dash_track(p, before + at(m, -20.0, 0.0), dash_frames() + carry_frames() + 20)
	var end: Vector3 = track[track.size() - 1]
	assert_lt(ground_dist(end, before + at(m, -dash_dist() - carry(), 0.0)), 0.01 + carry_tol(),
		"D-099: o dash anda so a distancia dele + o embalo da D-109 (o movimento antigo foi cancelado)")
	assert_lt(ground_dist(track[track.size() - 1], track[dash_frames() + carry_frames() + 2]), STILL_TOL,
		"D-099: depois do dash fica parada, nao retoma o comando de andar")


func test_dash_vai_na_direcao_do_ponto_mesmo_perto() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var start: Vector3 = p.global_position
	var dir: Vector3 = (at(m, -1.0, 1.0)).normalized()
	var track: Array[Vector3] = await dash_track(p, start + dir * 1.5, dash_frames() + carry_frames() + 4)
	var end: Vector3 = track[track.size() - 1]
	assert_lt(ground_dist(end, start + dir * (dash_dist() + carry())), POS_TOL + carry_tol(),
		"D-092: distancia fixa mesmo com o cursor a 1,5 m (veio %s)" % [end - start])


func test_tecla_e_no_reflexo_faz_o_dash_para_o_cursor() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var start: Vector3 = p.global_position
	## D-106: com a estrada o dash so vai para frente (cursor inclina ate 45 graus); antes o cursor
	## ficava de lado (at(m, 0, 1)). Agora 30 graus a frente, que o cursor ainda controla.
	var dir: Vector3 = at(m, -cos(deg_to_rad(30.0)), sin(deg_to_rad(30.0)))
	await move_mouse_to(m, start + dir * 2.0)
	await press(KEY_E)
	await tick_frames(dash_frames() + carry_frames() + 4)
	var end: Vector3 = p.global_position
	assert_lt(ground_dist(end, start + dir * (dash_dist() + carry())), POS_TOL + carry_tol(),
		"D-092: E no Reflexo = dash de e_dash_distance para o cursor (andou %s)" % [end - start])
	assert_eq(dash_logs().size(), 1, "log combat/ability slot e, kind dash")


func test_dash_loga_e_toca_som() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	p.call(&"cast_e_dash", p.global_position + at(m, -5.0, 0.0))
	await tick_frames(1)
	var logs: Array[Dictionary] = dash_logs()
	assert_eq(logs.size(), 1, "D-021: combat/ability com slot \"e\" e kind \"dash\"")
	if logs.size() == 1:
		var dir: Vector2 = arr_v2(data_of(logs[0]).get("dir", null))
		assert_almost_eq(dir.dot(dir2(m) * -1.0), 1.0, 0.01, "campo dir: [x, z] unitario na direcao do dash")
	assert_eq(sfx_count(DASH_SOUNDS), 1, "o dash toca um som (%s)" % [DASH_SOUNDS])
	assert_true(bool(p.call(&"is_e_dashing")), "is_e_dashing() durante o dash")
	await tick_frames(dash_frames() + 2)
	assert_false(bool(p.call(&"is_e_dashing")), "is_e_dashing() falso depois")


# --- pose, rastro (D-099) ----------------------------------------------------------------

## Contrato: UnitModel.play_dash(seconds); current() == &"dash" durante o dash; depois acaba.
func test_modelo_toca_a_pose_de_dash_so_durante_o_dash() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var model: UnitModel = p.get_model()
	if model == null or not need_method(model, "play_dash"):
		return
	assert_ne(model.current(), &"dash", "antes do dash nao esta na pose")
	p.call(&"cast_e_dash", p.global_position + at(m, -5.0, 0.0))
	await tick_frames(2)
	assert_eq(model.current(), &"dash", "D-099: durante o dash o modelo toca a pose/animacao dash")
	await tick_frames(dash_frames() + 20)
	assert_ne(model.current(), &"dash", "depois do dash a pose acaba")


## Contrato: HeroFx.is_dash_trail_visible() (rastro leve em pool, criado no preaquecimento).
func test_rastro_do_dash_aparece_so_durante_e_e_em_pool() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var fx: HeroFx = p.get_fx()
	if not need_method(fx, "is_dash_trail_visible"):
		return
	assert_false(bool(fx.call(&"is_dash_trail_visible")), "sem dash o rastro esta escondido")
	var nodes_before: int = count_nodes(m)
	p.call(&"cast_e_dash", p.global_position + at(m, -5.0, 0.0))
	await tick_frames(3)
	assert_true(bool(fx.call(&"is_dash_trail_visible")), "D-099: rastro visivel durante o dash")
	assert_eq(count_nodes(m), nodes_before, "D-002: o rastro vem de um pool (nenhum no novo no dash)")
	await tick_frames(dash_frames() + 90)
	assert_false(bool(fx.call(&"is_dash_trail_visible")), "o rastro some depois do dash")


# --- desvio por pouco devolve recarga (D-099) -------------------------------------------

## Dispara um circulo parado cuja borda fica a `extra` m do corpo dela; devolve [id, quadros ate
## o desvio] (-1 se nao desviou). Ela nao se mexe.
func graze_run(m: Node, p: Player, extra: float) -> Array:
	var params: Resource = m.call(&"get_params") as Resource
	var radius: float = float(params.get("circle_radius"))
	var me: Vector3 = p.global_position
	var id: int = int(m.call(&"fire_skill", "circle", me + at(m, -12.0, 0.0), me + at(m, -(radius + body() + extra), 0.0)))
	var frames: int = 0
	for i: int in frames_of(float(params.get("circle_warn"))) + 30:
		await tick_frames(1)
		frames += 1
		if events("dodge").size() > 0:
			return [id, frames]
	return [id, -1]


func test_desvio_por_pouco_devolve_recarga_e_loga() -> void:
	if not graze_ok():
		return
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	p.call(&"cast_e_dash", p.global_position + at(m, 0.0, 1.0))
	await tick_frames(dash_frames() + 2)
	var before: float = float(p.call(&"cooldown_remaining", "e"))
	assert_gt(before, 3.0, "pre-condicao: E em recarga longa")
	var r: Array = await graze_run(m, p, GRAZE_NEAR_EXTRA)
	assert_gt(int(r[1]), 0, "pre-condicao: o circulo foi desviado")
	assert_eq(hits(m), 0, "pre-condicao: nao foi acerto")
	var want: float = before - float(r[1]) * dt() - kv("e_dash_graze_refund")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "e")), want, 3.0 * dt(),
		"D-099: desvio por pouco reduz a recarga do E em e_dash_graze_refund")
	var logs: Array[Dictionary] = Log.find("combat", "e_refund")
	assert_eq(logs.size(), 1, "D-021: um log combat/e_refund")
	if logs.size() == 1:
		assert_almost_eq(float(data_of(logs[0]).get("seconds", -1.0)), kv("e_dash_graze_refund"), 0.01, "log com seconds = reembolso")
		assert_eq(int(data_of(logs[0]).get("id", -999)), int(r[0]), "log com o id do perigo")


func test_desvio_longe_nao_devolve_recarga() -> void:
	if not graze_ok():
		return
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	p.call(&"cast_e_dash", p.global_position + at(m, 0.0, 1.0))
	await tick_frames(dash_frames() + 2)
	var before: float = float(p.call(&"cooldown_remaining", "e"))
	var r: Array = await graze_run(m, p, GRAZE_FAR_EXTRA)
	assert_gt(int(r[1]), 0, "pre-condicao: o circulo foi desviado")
	var want: float = before - float(r[1]) * dt()
	assert_almost_eq(float(p.call(&"cooldown_remaining", "e")), want, 3.0 * dt(), "D-099: desvio longe nao devolve recarga")
	assert_eq(Log.find("combat", "e_refund").size(), 0, "sem log de reembolso")


func test_reembolso_nao_deixa_a_recarga_abaixo_de_zero() -> void:
	if not graze_ok():
		return
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	p.call(&"cast_e_dash", p.global_position + at(m, 0.0, 1.0))
	var warn: float = float((m.call(&"get_params") as Resource).get("circle_warn"))
	## Espera ate sobrar so um pouco mais que o aviso: no desvio ainda restam ~0,3 s < reembolso.
	await wait_until(func() -> bool: return float(p.call(&"cooldown_remaining", "e")) <= warn + 0.3, kv("e_dash_cooldown") + 1.0)
	var r: Array = await graze_run(m, p, GRAZE_NEAR_EXTRA)
	assert_gt(int(r[1]), 0, "pre-condicao: desviou")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "e")), 0.0, 0.0001, "D-099: a recarga para em 0, nunca negativa")


# --- recarga, barra e carta ----------------------------------------------------------------

func test_recarga_bloqueia_novo_dash() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	p.call(&"cast_e_dash", p.global_position + at(m, -5.0, 0.0))
	await tick_frames(dash_frames() + 2)
	assert_almost_eq(float(p.call(&"cooldown_remaining", "e")), kv("e_dash_cooldown") - float(dash_frames() + 2) * dt(),
		3.0 * dt(), "D-092: recarga do dash = e_dash_cooldown")
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), kv("e_dash_cooldown"), 0.001,
		"no Reflexo a recarga cheia do E e a do dash")
	await tick_frames(carry_frames() + 2)  # D-109: espera o embalo acabar antes de medir
	var here: Vector3 = p.global_position
	## D-106: com a estrada o dash so vai para frente (-s); antes este teste mirava para tras (+s).
	p.call(&"cast_e_dash", here + at(m, -5.0, 0.0))
	await tick_frames(dash_frames() + 2)
	assert_lt(ground_dist(p.global_position, here), STILL_TOL, "em recarga o dash nao sai")
	assert_eq(dash_logs().size(), 1, "em recarga nao loga outro dash")
	await wait_until(func() -> bool: return float(p.call(&"cooldown_remaining", "e")) <= 0.0, kv("e_dash_cooldown") + 1.0)
	p.call(&"cast_e_dash", here + at(m, -5.0, 0.0))
	await tick_frames(dash_frames() + carry_frames() + 2)
	assert_lt(ground_dist(p.global_position, here + at(m, -dash_dist() - carry(), 0.0)), POS_TOL + carry_tol(), "recarga acabou: dash de novo (+ embalo, D-109)")


func test_barra_mostra_a_recarga_do_dash_no_slot_e() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	if not need_method(m, "get_hud"):
		return
	var slot: Node = (m.call(&"get_hud") as Node).call(&"get_slot", "e") as Node
	if slot == null:
		fail_test("falta o slot e")
		return
	assert_true(bool(slot.call(&"is_ready")), "E comeca pronto")
	if slot.has_method("get_duration_text"):
		assert_eq(str(slot.call(&"get_duration_text")), AbilitySlot.duration_text(kv("e_dash_cooldown")),
			"o canto do slot E mostra a recarga cheia do dash")
	p.call(&"cast_e_dash", p.global_position + at(m, -5.0, 0.0))
	await tick_frames(2)
	var cd: float = float(p.call(&"cooldown_remaining", "e"))
	assert_gt(cd, 0.0, "E em recarga")
	assert_false(bool(slot.call(&"is_ready")), "slot E em recarga")
	assert_eq(str(slot.call(&"get_cooldown_text")), str(int(ceil(cd))), "numero = segundos restantes")
	assert_between(float(slot.call(&"get_cooldown_ratio")), 0.9, 1.0, "acabou de usar: quase cheia")


func test_carta_de_recarga_reduz_o_dash() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var a: Resource = augment("recarga_rara")
	if a == null:
		return
	p.apply_augment(a)
	var mult: float = p.get_stat("cooldown_mult")
	assert_lt(mult, 1.0, "pre-condicao: carta de recarga aplicada")
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), kv("e_dash_cooldown") * mult, 0.001,
		"D-067/D-092: recarga cheia do dash = e_dash_cooldown x cooldown_mult")
	p.call(&"cast_e_dash", p.global_position + at(m, -5.0, 0.0))
	await tick_frames(1)
	assert_almost_eq(float(p.call(&"cooldown_remaining", "e")), kv("e_dash_cooldown") * mult, 2.0 * dt(),
		"o dash real entra na recarga reduzida")


# --- obstaculos ----------------------------------------------------------------------------

func test_dash_atravessa_barreira_e_termina_depois_dela() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var bar: int = add(m, "barreira", at(m, -dash_dist() * 0.5, 0.0), 3.0)
	assert_gt(bar, -1, "pre-condicao: barreira criada")
	var r: Rect2 = rect_of(patch(m, bar))
	assert_true(r.has_point(Vector2(0.0, 0.0) + dir2(m) * (-dash_dist() * 0.5)), "pre-condicao: barreira no caminho")
	assert_lt(r.size.dot(dir2(m).abs()) * 0.5 + body(), dash_dist() * 0.5, "pre-condicao: o fim do dash fica fora dela")
	var start: Vector3 = p.global_position
	var track: Array[Vector3] = await dash_track(p, start + at(m, -20.0, 0.0), dash_frames() + carry_frames() + 10)
	var end: Vector3 = track[track.size() - 1]
	assert_lt(ground_dist(end, start + at(m, -dash_dist() - carry(), 0.0)), POS_TOL + carry_tol(),
		"D-092/D-109: atravessa a barreira e termina na distancia cheia + embalo (veio s=%.2f c=%.2f)" % [along_of(m, flat(end)), cross_of(m, flat(end))])
	var prev: float = along_of(m, flat(track[0]))
	var passed_inside: bool = false
	for q: Vector3 in track:
		var a: float = along_of(m, flat(q))
		assert_lte(a, prev + 0.001, "sem empurrao para tras durante o dash")
		prev = a
		if rect_dist(flat(q), r) < body():
			passed_inside = true
	assert_true(passed_inside, "o corpo passou por dentro da barreira")
	assert_eq(hits(m), 0, "atravessar a barreira nao e acerto")
	assert_lt(ground_dist(track[track.size() - 1], track[dash_frames() + carry_frames() + 2]), STILL_TOL, "a barreira nao a empurra depois")


func test_dash_que_terminaria_dentro_de_solido_termina_logo_depois() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var bar: int = add(m, "barreira", at(m, -dash_dist(), 0.0), 3.0)
	assert_gt(bar, -1, "pre-condicao: barreira criada")
	var r: Rect2 = rect_of(patch(m, bar))
	var sp: Vector2 = span(r, dir2(m))
	var start: Vector3 = p.global_position
	await dash_track(p, start + at(m, -20.0, 0.0), dash_frames() + carry_frames() + 10)
	var end2: Vector2 = flat(p.global_position)
	## D-109: depois de sair da barreira o embalo leva mais e_dash_carry_distance para frente.
	var exit_s: float = sp.x - body() - carry()
	assert_between(along_of(m, end2), exit_s - 0.1 - carry_tol(), exit_s + 0.02 + carry_tol(),
		"D-092: termina logo depois da barreira, do lado de saida (s %.2f, saida %.2f)" % [along_of(m, end2), exit_s])
	assert_almost_eq(cross_of(m, end2), 0.0, POS_TOL, "na mesma linha do dash")
	assert_gte(rect_dist(end2, r), body() - 0.02, "o corpo nao fica dentro do solido")
	assert_eq(hits(m), 0, "nao e acerto")


func test_dash_por_cima_do_buraco_nao_conta() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var hole: int = add(m, "buraco", at(m, -dash_dist() * 0.5, 0.0), 2.0)
	assert_gt(hole, -1, "pre-condicao: buraco criado")
	var start: Vector3 = p.global_position
	await dash_track(p, start + at(m, -20.0, 0.0), dash_frames() + carry_frames() + 10)
	assert_eq(hits(m), 0, "D-092: passar por cima do buraco no dash nao e queda")
	assert_eq(events("hit").size(), 0, "sem reflexo/hit")
	assert_lt(ground_dist(p.global_position, start + at(m, -dash_dist() - carry(), 0.0)), POS_TOL + carry_tol(), "termina do outro lado (+ embalo, D-109)")


func test_dash_que_termina_no_buraco_conta() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var hole: int = add(m, "buraco", at(m, -dash_dist(), 0.0), 2.0)
	assert_gt(hole, -1, "pre-condicao: buraco criado")
	var start: Vector3 = p.global_position
	## D-109: o acerto sai depois da queda visivel.
	await dash_track(p, start + at(m, -20.0, 0.0), dash_frames() + carry_frames() + fall_frames() + 6)
	assert_eq(hits(m), 1, "D-092: terminar dentro do buraco = um acerto (regra do buraco)")
	var ev: Dictionary = event_for("hit", hole)
	assert_eq(str(data_of(ev).get("type", "")), "buraco", "reflexo/hit do buraco")


# --- limites -------------------------------------------------------------------------------

func test_dash_nao_sai_da_estrada() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var lim: float = half_across(m) - body()
	var c0: float = lim - 1.5
	p.global_position = at(m, 0.0, c0)
	p.reset_physics_interpolation()
	await tick_frames(1)
	## D-106: com a estrada o cursor de lado inclina o dash so ate 45 graus para frente (antes ia
	## reto para o lado e `s` nao mudava). O trilho corta so o atravessado: `s` = -d cos 45.
	await dash_track(p, p.global_position + at(m, 0.0, 20.0), dash_frames() + carry_frames() + 6)
	var end2: Vector2 = flat(p.global_position)
	assert_between(cross_of(m, end2), lim - 0.1, lim + 0.02,
		"D-090/D-092: o dash para no trilho (c %.2f, limite %.2f)" % [cross_of(m, end2), lim])
	assert_almost_eq(along_of(m, end2), -(dash_dist() + carry()) * cos(deg_to_rad(45.0)), POS_TOL + carry_tol(), "D-106: anda para frente o componente dos 45 graus (+ embalo, D-109)")
	assert_true(walkable(m, end2.x, end2.y), "termina num ponto andavel")


func test_estrada_desligada_dash_anda_e_para_na_arena() -> void:
	var s: Array = await reflexo({"terrain": "off", "player_pos": [0, 0, 0]})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	assert_true(bool(p.get(FLAG)), "D-092: com a estrada desligada o E tambem e dash")
	await dash_track(p, Vector3(20, 0, 0), dash_frames() + 4)
	assert_lt(ground_dist(p.global_position, Vector3(dash_dist(), 0, 0)), POS_TOL, "estrada desligada: dash cheio")
	var s2: Array = await reflexo({"terrain": "off", "player_pos": [16, 0, 0]})
	if s2.is_empty():
		return
	var p2: Player = s2[1]
	await dash_track(p2, Vector3(40, 0, 0), dash_frames() + 4)
	var lim: float = ARENA_HALF - body()
	assert_between(p2.global_position.x, lim - 0.1, lim + 0.02, "nao sai da arena (x %.2f)" % p2.global_position.x)


# --- no ar ---------------------------------------------------------------------------------

## Decisao do testador (D-092 nao diz): no ar o dash sai, anda a distancia cheia (nao vezes o
## controle no ar) e a altura segue o arco do salto; o pouso continua no tempo do salto.
## D-097 (gravidade fixa): o salto vem de uma rampa de verdade (estrada a 3 m/s) e o tempo no ar
## e o da fisica (air_s), nao mais Player.jump(jump_seconds, ...) direto.
func test_no_ar_o_dash_sai_e_mantem_o_arco() -> void:
	var road: float = 3.0
	var s: Array = await reflexo({"road_speed": road})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var length: float = g("ramp_length")
	add(m, "rampa", at(m, -0.5 - length * 0.5, 0.0))
	var t_take: float = (0.5 + length) / road + 1.0
	for i: int in frames_of(t_take):
		await tick_frames(1)
		if airborne(p):
			break
	if not airborne(p):
		fail_test("a rampa nao a lancou")
		return
	var secs: float = air_s(road)
	await tick_frames(3)
	assert_true(airborne(p), "pre-condicao: no ar")
	var start: Vector3 = p.global_position
	var ys: Array[float] = [start.y]
	p.call(&"cast_e_dash", start + at(m, -20.0, 0.0))
	var landed: int = -1
	for i: int in frames_of(secs) + 4:
		await tick_frames(1)
		ys.append(p.global_position.y)
		if landed < 0 and not airborne(p):
			landed = i + 1
		if i + 1 == dash_frames() + 1:
			assert_lt(ground_dist(p.global_position, start + at(m, -dash_dist(), 0.0)), POS_TOL,
				"no ar o dash anda a distancia cheia")
			if dash_frames() + 4 < frames_of(secs) - 3:
				assert_true(airborne(p), "o dash nao derruba do salto")
	assert_eq(dash_logs().size(), 1, "dash no ar logado")
	## decolou ~1 quadro antes da primeira leitura no ar; +3 quadros de espera antes do dash
	assert_between(landed + 3, frames_of(secs) - 2, frames_of(secs) + 3, "pousa no tempo do salto (+-2 quadros)")
	var vmax: float = sqrt(pow(takeoff_vy(road), 2.0) + 2.0 * g("jump_gravity") * g("ramp_height"))
	var max_dy: float = 1.5 * dt() * vmax + 0.01
	for i: int in range(1, ys.size()):
		if ys[i] > 0.0:
			assert_lt(absf(ys[i] - ys[i - 1]), max_dy, "a altura segue o arco (sem degrau no quadro %d)" % i)


# --- Kiting: E = escudo (D-105), nunca dash -----------------------------------------------

func test_kiting_e_e_escudo_e_nao_dash() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Player = m.call(&"get_player") as Player
	if p == null:
		fail_test("sem heroina")
		return
	if kit_ok():
		assert_almost_eq(p.cooldown_duration("e"), kv("e_shield_cooldown"), 0.001, "no Kiting a recarga do E e a do escudo (D-105)")
	if need_prop(p, FLAG):
		assert_false(bool(p.get(FLAG)), "no Kiting o E nao e dash")
	var start: Vector3 = p.global_position
	await move_mouse_to(m, start + Vector3(3, 0, 0))
	await press(KEY_E)
	await tick_frames(12)
	assert_lt(ground_dist(p.global_position, start), STILL_TOL, "E no Kiting nao anda (nao e dash)")
	## D-105: sem alvo o E levanta o escudo e entra em recarga (antes, sem alvo a Lanca nao fazia nada).
	assert_almost_eq(p.cooldown_remaining("e"), kv("e_shield_cooldown"), 0.4, "E sem alvo no Kiting levanta o escudo e gasta")
	if need_method(p, "is_e_shield_up"):
		assert_true(bool(p.call(&"is_e_shield_up")), "E no Kiting = escudo de pe")
	if need_method(p, "cast_e_dash"):
		p.call(&"cast_e_dash", start + Vector3(5, 0, 0))
		await tick_frames(12)
		assert_lt(ground_dist(p.global_position, start), STILL_TOL, "cast_e_dash nao faz nada no Kiting")
	assert_eq(dash_logs().size(), 0, "sem dash no Kiting")
