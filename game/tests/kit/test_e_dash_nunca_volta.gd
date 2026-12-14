extends "res://tests/_support/terreno_reflexo.gd"
## Relato do usuario (depois da D-106/D-109): "o avanco do personagem no modo de reflexo ainda esta
## voltando para posicoes anteriores; o personagem deve avancar para frente, nao para tras, nao
## voltar no tempo". Invariante do ponto de vista do jogador (estrada ligada): depois de um E, o
## `s` dela ao longo da estrada (eixo do mundo, frente = -s) nunca termina atras de onde ela
## apertou E, e durante o dash, o embalo (D-109) e os quadros seguintes ela nao anda para tras
## sem um comando novo do jogador. Vale para a posicao de fisica E para o modelo desenhado
## (posicao global interpolada do no do modelo).
## Reproduz com o caminho de entrada de verdade: tecla E (InputEventKey) com o mouse num ponto
## da tela e cliques direitos (InputEventMouseButton) para andar.
## Contrato: tests/CONTRATO_e_dash_reflexo.md, secao "Bug: o E ainda volta".

const KIT_PATH: String = "res://data/kit_jogavel.tres"
const PLAYER_API: PackedStringArray = ["cast_e_dash", "is_e_dashing", "cooldown_remaining", "is_staggered"]
## Quanto ela pode recuar num quadro sem ser "voltar" (m).
const BACK_TOL: float = 0.001
## Quadros observados depois do dash + embalo (como o teste da barreira da D-106).
const AFTER_FRAMES: int = 15


# --- apoio ---------------------------------------------------------------------------------

func kit() -> Resource:
	var k: Resource = ResourceLoader.load(KIT_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	if k == null:
		fail_test("falta %s" % KIT_PATH)
	return k


func dash_dist() -> float:
	return num(kit(), "e_dash_distance")


func dash_frames() -> int:
	return frames_of(num(kit(), "e_dash_seconds"))


func carry() -> float:
	var k: Resource = kit()
	return float(k.get("e_dash_carry_distance")) if k != null and "e_dash_carry_distance" in k else 0.0


func carry_frames() -> int:
	var k: Resource = kit()
	if k == null or not ("e_dash_carry_seconds" in k):
		return 0
	return frames_of(float(k.get("e_dash_carry_seconds")))


func reflexo(cfg: Dictionary = {}) -> Array:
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
	return [m, p]


func s_of(m: Node, p: Vector3) -> float:
	return along_of(m, flat(p))


## No do modelo desenhado (UnitModel.model); sem ele, a propria heroina.
func model_node(p: Player) -> Node3D:
	var um: Variant = p.call(&"get_model") if p.has_method("get_model") else null
	if um is Object and "model" in um and um.get("model") is Node3D:
		return um.get("model") as Node3D
	return p


func screen_of(m: Node, world: Vector3) -> Vector2:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
		return Vector2.ZERO
	return cam.unproject_position(world)


func move_mouse_to(m: Node, world: Vector3) -> void:
	var screen: Vector2 = screen_of(m, world)
	var mv: InputEventMouseMotion = InputEventMouseMotion.new()
	mv.position = screen
	mv.global_position = screen
	Input.parse_input_event(mv)
	await tick_frames(1)


## Clique direito (acao de mover) no ponto da tela sobre `world`.
func right_click(m: Node, world: Vector3) -> void:
	var screen: Vector2 = screen_of(m, world)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT
		ev.position = screen
		ev.global_position = screen
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await tick_frames(1)


## Tecla E apertada agora (o mouse ja foi posto com move_mouse_to).
func press_e() -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)


func release_e() -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.keycode = KEY_E
	ev.pressed = false
	Input.parse_input_event(ev)


## Aperta E (cursor a frente) e acompanha, quadro desenhado a quadro desenhado, o `s` da fisica e
## o do modelo interpolado por dash + embalo + AFTER_FRAMES quadros de fisica (+ `extra`).
## Devolve {s_press, s_end, phys_back, phys_back_i, model_back, track} (s_press = onde ela estava
## quando o E foi aceito, pelo sinal ability_cast("e"); back = maior recuo, em m, em relacao ao
## ponto mais a frente ja alcancado desde entao).
func dash_and_track(m: Node, p: Player, extra: int = 0) -> Dictionary:
	await move_mouse_to(m, p.global_position + at(m, -5.0, 0.0))
	var model: Node3D = model_node(p)
	var cast: Dictionary = {"s": NAN, "frame": -1}
	var on_cast: Callable = func(slot: String) -> void:
		if slot == "e" and is_nan(float(cast.s)):
			cast.s = s_of(m, p.global_position)
			cast.frame = Engine.get_physics_frames()
	p.ability_cast.connect(on_cast)
	press_e()
	var first: int = Engine.get_physics_frames()
	var total: int = dash_frames() + carry_frames() + AFTER_FRAMES + extra
	var best: float = INF
	var mbest: float = INF
	var back: float = 0.0
	var back_i: int = -1
	var mback: float = 0.0
	var track: Array[float] = []
	var released: bool = false
	while Engine.get_physics_frames() - first < total + 2:
		await get_tree().process_frame
		if not released:
			release_e()
			released = true
		if is_nan(float(cast.s)):
			continue
		if best == INF:
			best = float(cast.s)
		var s: float = s_of(m, p.global_position)
		track.append(snappedf(s, 0.01))
		best = minf(best, s)
		if s - best > back:
			back = s - best
			back_i = track.size() - 1
		## O modelo desenhado vem ate um quadro de fisica atras: conta a partir do 2o quadro do dash.
		if Engine.get_physics_frames() - int(cast.frame) >= 2:
			var ms: float = s_of(m, model.get_global_transform_interpolated().origin)
			mbest = minf(mbest, ms)
			mback = maxf(mback, ms - mbest)
	p.ability_cast.disconnect(on_cast)
	assert_false(is_nan(float(cast.s)), "pre-condicao: a tecla E lancou o dash (ability_cast 'e')")
	return {"s_press": float(cast.s), "s_end": s_of(m, p.global_position), "phys_back": back, "phys_back_i": back_i,
		"model_back": mback, "track": track}


func check_never_back(r: Dictionary, why: String) -> void:
	assert_lte(float(r.s_end), float(r.s_press) + BACK_TOL,
		"%s: terminou atras de onde apertou E (s no E %.2f, no fim %.2f; s: %s)" % [why, r.s_press, r.s_end, str(r.track)])
	assert_lte(float(r.phys_back), BACK_TOL,
		"%s: voltou %.2f m (fisica) no quadro %d sem comando novo (s: %s)" % [why, r.phys_back, r.phys_back_i, str(r.track)])
	assert_lte(float(r.model_back), BACK_TOL,
		"%s: o modelo desenhado voltou %.2f m (posicao interpolada)" % [why, r.model_back])


func wait_e_ready(p: Player) -> void:
	await wait_until(func() -> bool: return float(p.call(&"cooldown_remaining", "e")) <= 0.0, 8.0)
	await tick_frames(2)


# --- causa 1: limite antigo da arena (|s| <= 18 - corpo) no fim do dash -----------------------

## Medido: `ReflexoTerrain.dash_destination` prende o fim do dash em |s| <= ARENA_HALF - corpo
## (17,6 m), mas o embalo da D-109 (0,35 m, nao resolvido) e o andar (clique direito) a levam
## alem disso. O E seguinte, com o cursor a frente, e "preso" de volta a 17,6 m: o dash vai para
## TRAS (e o embalo continua para tras). Apertando E para frente sem parar, a partir do 5o dash
## ela volta (estrada a 3 m/s: o dash 4 termina em -17,95 com o embalo; o dash 5 volta para -17,53).
func test_e_seguidos_para_frente_nunca_voltam() -> void:
	var st: Array = await reflexo({"road_speed": 3.0})
	if st.is_empty():
		return
	var m: Node = st[0]
	var p: Player = st[1]
	for i: int in 6:
		await wait_e_ready(p)
		var r: Dictionary = await dash_and_track(m, p)
		check_never_back(r, "E numero %d para frente" % (i + 1))


## Ela anda para frente com o clique direito ate passar de 17,6 m (o andar nao tem esse limite);
## o E com o cursor a frente nao pode traze-la de volta (medido: de s = -20,4 o dash voltou 3,2 m).
func test_e_depois_de_andar_bem_para_frente_nao_volta() -> void:
	var st: Array = await reflexo({"road_speed": 4.5})
	if st.is_empty():
		return
	var m: Node = st[0]
	var p: Player = st[1]
	var lim: float = 18.0 - body()
	for i: int in 12:
		if s_of(m, p.global_position) < -(lim + 1.5):
			break
		await right_click(m, p.global_position + at(m, -4.0, 0.0))
		await tick_frames(40)
	p.stop()
	await tick_frames(20)
	assert_lt(s_of(m, p.global_position), -(lim + 0.5),
		"pre-condicao: andando com o clique direito ela passa de %.1f m a frente (s = %.2f)" % [lim, s_of(m, p.global_position)])
	var r: Dictionary = await dash_and_track(m, p)
	check_never_back(r, "E depois de andar alem de %.1f m" % lim)


# --- causa 2: o tropeco da barreira (D-109) volta depois do dash ------------------------------

## Medido: andando contra uma barreira ela tropeca (begin_stagger: recuo de barrier_knockback em
## barrier_stagger_seconds, para tras). O E no meio do tropeco atravessa a barreira, mas o dash nao
## cancela o tropeco: ele fica congelado durante o dash e volta depois (em `_d109_motion` o tropeco
## vem antes do embalo), empurrando-a para tras (medido: 0,38 m em 12 quadros, estrada 3,8 m/s).
func check_dash_during_stagger(road: float) -> void:
	var st: Array = await reflexo({"road_speed": road})
	if st.is_empty():
		return
	var m: Node = st[0]
	var p: Player = st[1]
	var depth: float = g("barrier_depth")
	## Barreira a ~2 m a frente, na faixa dela; ela anda para alem dela com o clique direito.
	var bar: int = add(m, "barreira", p.global_position + at(m, -(body() + depth * 0.5 + 1.5), 0.0), 3.0)
	assert_gt(bar, -1, "pre-condicao: barreira criada")
	await right_click(m, p.global_position + at(m, -8.0, 0.0))
	await wait_until(func() -> bool: return bool(p.call(&"is_staggered")), 3.0)
	assert_true(bool(p.call(&"is_staggered")), "pre-condicao: andando contra a barreira ela tropeca (D-109)")
	var r: Dictionary = await dash_and_track(m, p)
	check_never_back(r, "estrada %.1f m/s: E no meio do tropeco" % road)
	assert_false(bool(p.call(&"is_staggered")), "o E encerra o tropeco (nao volta a empurra-la depois)")


func test_e_no_meio_do_tropeco_nao_retoma_o_tropeco() -> void:
	await check_dash_during_stagger(0.0)


func test_e_no_meio_do_tropeco_estrada_andando() -> void:
	await check_dash_during_stagger(4.5)


# --- causa 3: barreira que chega durante o embalo (D-109) -------------------------------------

## Medido: o fim do dash (D-106) e resolvido contra as barreiras onde estarao no fim do DASH, mas
## a D-109 acrescentou o embalo (e_dash_carry_distance em e_dash_carry_seconds) sem resolve-lo.
## Uma barreira livre no fim do dash a encontra no meio do embalo: `_unblock_player` a joga para
## tras da barreira e `_road_push` a arrasta com a estrada (medido: estrada 4,5 m/s, barreira em
## s = -6,5: fim do dash -4,25, embalo ate -4,44, depois volta 0,075 m por quadro, -2,48 em 40
## quadros). Mesma regra da D-106: termina do lado do horizonte da barreira e nao volta durante
## o dash, o embalo e os 15 quadros seguintes.
func check_barrier_during_carry(road: float) -> void:
	var st: Array = await reflexo({"road_speed": road})
	if st.is_empty():
		return
	var m: Node = st[0]
	var p: Player = st[1]
	if carry() <= 0.0:
		pass_test("sem embalo (D-109) nao ha o que conferir")
		return
	var depth: float = g("barrier_depth")
	var dist: float = dash_dist()
	var moved: float = road * float(dash_frames()) * dt()
	var moved_carry: float = road * float(carry_frames()) * dt()
	## No fim do dash a frente da barreira fica a `gap` do corpo dela; o embalo + a estrada fecham
	## essa folga no meio do embalo.
	var gap: float = 0.5 * (moved_carry + carry())
	var s_b: float = -(dist + body() + depth * 0.5 + moved + gap)
	var start: Vector3 = p.global_position
	var bar: int = add(m, "barreira", start + at(m, s_b, 0.0), 3.0)
	assert_gt(bar, -1, "pre-condicao: barreira criada")
	var r0: Rect2 = rect_of(patch(m, bar))
	var r_end: Rect2 = Rect2(r0.position + dir2(m) * moved, r0.size)
	assert_gte(rect_dist(flat(start + at(m, -dist, 0.0)), r_end), body() + 0.01,
		"pre-condicao: no fim do dash a barreira ainda nao a toca")
	var r: Dictionary = await dash_and_track(m, p)
	check_never_back(r, "estrada %.1f m/s: barreira que chega no embalo" % road)
	var rb: Rect2 = rect_of(patch(m, bar))
	var end2: Vector2 = flat(p.global_position)
	assert_gte(rect_dist(end2, rb), body() - 0.02, "nao fica dentro da barreira")
	assert_lt(along_of(m, end2), span(rb, dir2(m)).x,
		"D-092/D-106: termina do lado do horizonte da barreira (s %.2f, frente dela %.2f)" % [along_of(m, end2), span(rb, dir2(m)).x])
	assert_eq(hits(m), 0, "nao e acerto")


func test_barreira_que_chega_durante_o_embalo_nao_joga_para_tras() -> void:
	await check_barrier_during_carry(4.5)


func test_barreira_que_chega_durante_o_embalo_estrada_rapida() -> void:
	await check_barrier_during_carry(7.0)


# --- guardas (passam hoje) --------------------------------------------------------------------

## Uma ordem de andar para tras dada antes do E nao e retomada depois (D-099), nem com a estrada
## andando; o modelo desenhado tambem nao volta.
func test_ordem_de_andar_para_tras_antes_do_e_nao_e_retomada() -> void:
	for road: float in [0.0, 4.5, 7.0]:
		var st: Array = await reflexo({"road_speed": road})
		if st.is_empty():
			return
		var m: Node = st[0]
		var p: Player = st[1]
		await right_click(m, p.global_position + at(m, 6.0, 1.0))
		await tick_frames(8)
		var r: Dictionary = await dash_and_track(m, p, 30)
		check_never_back(r, "estrada %.1f m/s: ordem para tras antes do E" % road)
		remove_child(m)
		m.free()


## Pisos molhado e pegajoso no fim do dash nao a fazem voltar (embalo/aderencia da D-109).
func test_piso_molhado_ou_pegajoso_no_fim_nao_faz_voltar() -> void:
	for ty: String in ["molhado", "pegajoso"]:
		for road: float in [4.5, 7.0]:
			var st: Array = await reflexo({"road_speed": road})
			if st.is_empty():
				return
			var m: Node = st[0]
			var p: Player = st[1]
			add(m, ty, p.global_position + at(m, -dash_dist(), 0.0), 3.0)
			var r: Dictionary = await dash_and_track(m, p, 30)
			check_never_back(r, "estrada %.1f m/s: piso %s no fim" % [road, ty])
			remove_child(m)
			m.free()
