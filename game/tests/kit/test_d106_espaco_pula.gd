extends "res://tests/_support/terreno_reflexo.gd"
## D-106 (3) + D-108: so no Reflexo com a estrada ligada, Espaco faz a heroina pular no lugar com
## gravidade propria e forte (dado space_jump_gravity ~30 m/s2, pico space_jump_apex ~2,2 m, ~0,77 s
## no ar; a rampa segue com jump_gravity, D-097), so no chao, com recarga curta
## (~0,8 s); no ar ela fica imune ao que e do chao e aos perigos rasteiros como no salto da rampa
## (D-085). Ignorado no ar, pendurada no gancho ou atordoada. Com a estrada, Espaco nao centraliza
## a camera (ela ja segue). Estrada desligada e Kiting: Espaco continua centralizando a camera
## (D-033/D-086) e nao pula (guardas). Contrato: tests/CONTRATO_d106_reflexo.md.

const KIT_PATH: String = "res://data/kit_jogavel.tres"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const JUMP_FIELDS: PackedStringArray = ["space_jump_apex", "space_jump_gravity", "space_jump_cooldown"]
const PLAYER_API: PackedStringArray = ["cast_space_jump", "is_airborne", "cooldown_remaining"]
const FLAG: String = "space_jump_enabled"
const JUMP_SOUNDS: PackedStringArray = ["space_jump", "jump"]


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
	for f: String in JUMP_FIELDS:
		if not need_prop(k, f):
			return false
	return true


func kv(field: String) -> float:
	return num(kit(), field)


## Velocidade vertical de saida e tempo no ar do pulo (D-108: gravidade propria space_jump_gravity).
func vy0() -> float:
	return sqrt(2.0 * kv("space_jump_gravity") * kv("space_jump_apex"))


func air_frames() -> int:
	return frames_of(2.0 * vy0() / kv("space_jump_gravity"))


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


func key_event(code: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func press(code: Key) -> void:
	for pressed: bool in [true, false]:
		key_event(code, pressed)
		await tick_frames(1)


func jump_logs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Log.find("combat", "ability"):
		if str(data_of(e).get("slot", "")) == "jump":
			out.append(e)
	return out


func sfx_count(names: PackedStringArray) -> int:
	var c: int = 0
	for n: String in names:
		c += Log.find("sfx", n).size()
	return c


## Pula e acompanha: [quadros no ar, pico, alturas por quadro].
func jump_track(p: Player) -> Array:
	p.call(&"cast_space_jump")
	var ys: Array[float] = [p.global_position.y]
	var peak: float = 0.0
	var air: int = 0
	for i: int in air_frames() + 20:
		await tick_frames(1)
		ys.append(p.global_position.y)
		peak = maxf(peak, p.global_position.y)
		if not bool(p.call(&"is_airborne")):
			break
		air += 1
	return [air, peak, ys]


# --- dados e liga/desliga ------------------------------------------------------------------

func test_dados_do_pulo() -> void:
	if not kit_ok():
		return
	assert_between(kv("space_jump_apex"), 2.0, 2.4, "D-108: pico ~2,2 m")
	assert_between(kv("space_jump_gravity"), 25.0, 35.0, "D-108: gravidade propria forte ~30 m/s2")
	assert_gt(kv("space_jump_gravity"), 3.0 * g("jump_gravity"), "D-108: bem mais forte que a da rampa")
	assert_between(kv("space_jump_cooldown"), 0.5, 1.2, "D-106: recarga curta ~0,8 s")
	assert_between(2.0 * vy0() / kv("space_jump_gravity"), 0.6, 0.9, "D-108: ~0,77 s no ar")


func test_reflexo_com_estrada_liga_o_pulo() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	assert_true(bool(s[1].get(FLAG)), "D-106: com a estrada Espaco pula")


# --- fisica --------------------------------------------------------------------------------

func test_pulo_da_rampa_segue_com_a_gravidade_da_rampa() -> void:
	## Guarda (D-108): a rampa continua com terreno_reflexo.jump_gravity (D-097); so o Espaco mudou.
	assert_almost_eq(g("jump_gravity"), 4.4, 0.001, "D-108: jump_gravity da rampa inalterada (4,4 m/s2)")
	assert_lt(g("jump_gravity"), 10.0, "a rampa nao usa a gravidade forte do Espaco")


func test_pulo_no_lugar_com_a_fisica_do_pulo_do_espaco() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var start: Vector3 = p.global_position
	var r: Array = await jump_track(p)
	var air: int = int(r[0])
	var peak: float = float(r[1])
	var ys: Array[float] = r[2]
	assert_almost_eq(peak, kv("space_jump_apex"), 0.06, "D-106: pico = space_jump_apex")
	assert_between(air, air_frames() - 2, air_frames() + 2, "D-108: tempo no ar da space_jump_gravity (%d, queria %d)" % [air, air_frames()])
	assert_lt(float(air) * dt(), 0.9, "D-108: o pulo dura menos de 0,9 s no ar (%d quadros)" % air)
	assert_gt(ys[1], 0.0, "sai do chao no primeiro quadro")
	for i: int in range(1, ys.size()):
		assert_lt(absf(ys[i] - ys[i - 1]), 1.5 * vy0() * dt() + 0.01, "arco liso (quadro %d)" % i)
	assert_lt(flat(p.global_position).distance_to(flat(start)), 0.001, "no lugar (sem comando nao anda)")
	assert_almost_eq(p.global_position.y, 0.0, Y_TOL, "pousa no chao")
	assert_eq(hits(m), 0, "sem acerto")


func test_tecla_espaco_pula_loga_e_toca_som() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var p: Player = s[1]
	await press(KEY_SPACE)
	assert_true(bool(p.call(&"is_airborne")), "D-106: Espaco no Reflexo com estrada pula")
	assert_gt(p.global_position.y, 0.0, "subindo")
	assert_eq(jump_logs().size(), 1, "D-021: log combat/ability com slot \"jump\"")
	assert_eq(sfx_count(JUMP_SOUNDS), 1, "um som de pulo (%s)" % [JUMP_SOUNDS])


func test_recarga_curta_do_pulo() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var p: Player = s[1]
	p.call(&"cast_space_jump")
	await tick_frames(1)
	assert_almost_eq(float(p.call(&"cooldown_remaining", "jump")), kv("space_jump_cooldown"), 2.0 * dt(),
		"D-106: recarga space_jump_cooldown (cooldown_remaining(\"jump\"))")
	await wait_until(func() -> bool: return not bool(p.call(&"is_airborne")), 4.0)
	if kv("space_jump_cooldown") < float(air_frames()) * dt():
		assert_eq(float(p.call(&"cooldown_remaining", "jump")), 0.0, "pousou depois da recarga acabar")
		p.call(&"cast_space_jump")
		await tick_frames(1)
		assert_true(bool(p.call(&"is_airborne")), "pula de novo ao pousar")


func test_espaco_no_ar_e_ignorado() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var p: Player = s[1]
	p.call(&"cast_space_jump")
	await tick_frames(air_frames() / 2)
	assert_true(bool(p.call(&"is_airborne")), "pre-condicao: no ar")
	await wait_until(func() -> bool: return float(p.call(&"cooldown_remaining", "jump")) <= 0.0, 2.0)
	var left: int = 0
	await press(KEY_SPACE)
	while bool(p.call(&"is_airborne")) and left < air_frames() + 10:
		await tick_frames(1)
		left += 1
	assert_lt(left, air_frames() / 2 + 4, "D-106: no ar Espaco nao pula de novo (o pouso nao atrasa)")
	assert_eq(jump_logs().size(), 1, "um pulo so")


func test_espaco_pendurada_no_gancho_e_ignorado() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	if not need_method(m, "add_ring") or not need_method(p, "is_hanging"):
		return
	m.call(&"add_ring", at(m, -3.0, 0.0) + Vector3.UP * (g("ring_height_min") + 0.3))
	p.call(&"cast_r")
	await wait_until(func() -> bool: return bool(p.call(&"is_hanging")), 1.0)
	assert_true(bool(p.call(&"is_hanging")), "pre-condicao: pendurada")
	await press(KEY_SPACE)
	assert_true(bool(p.call(&"is_hanging")), "D-106: pendurada, Espaco nao solta nem pula")
	assert_eq(jump_logs().size(), 0, "sem pulo")


func test_espaco_atordoada_e_ignorado() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var p: Player = s[1]
	if not need_method(p, "apply_stun"):
		return
	p.call(&"apply_stun", 1.0)
	await tick_frames(1)
	await press(KEY_SPACE)
	assert_false(bool(p.call(&"is_airborne")), "atordoada (D-105) nao pula")
	assert_eq(jump_logs().size(), 0, "sem pulo")


# --- imunidade (como o salto da rampa, D-085) ----------------------------------------------

func test_buraco_passa_embaixo_durante_o_pulo() -> void:
	var road: float = 4.5
	var s: Array = await reflexo({"road_speed": road})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var size: float = 2.0
	## O buraco chega nela ~0,1 s depois do pulo e passa inteiro antes do pouso.
	var hole: int = add(m, "buraco", at(m, -(size * 0.5 + body() + road * 0.1), 0.0), size)
	assert_gt(hole, -1, "pre-condicao: buraco")
	var pass_s: float = (size + 2.0 * body() + road * 0.1) / road
	assert_lt(pass_s + 0.1, float(air_frames()) * dt(), "pre-condicao: o buraco passa todo durante o pulo")
	p.call(&"cast_space_jump")
	await wait_until(func() -> bool: return not bool(p.call(&"is_airborne")), 4.0)
	await tick_frames(3)
	assert_eq(hits(m), 0, "D-106: no pulo o buraco passa embaixo sem queda")


func test_barreira_passa_embaixo_durante_o_pulo() -> void:
	var road: float = 4.5
	var s: Array = await reflexo({"road_speed": road})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var depth: float = g("barrier_depth")
	var bar: int = add(m, "barreira", at(m, -(depth * 0.5 + body() + road * 0.1), 0.0), 3.0)
	assert_gt(bar, -1, "pre-condicao: barreira")
	var start: Vector3 = p.global_position
	p.call(&"cast_space_jump")
	var pushed: float = 0.0
	for i: int in air_frames() + 30:
		await tick_frames(1)
		pushed = maxf(pushed, flat(p.global_position).distance_to(flat(start)))
		if not bool(p.call(&"is_airborne")):
			break
	assert_lt(pushed, 0.001, "D-106: no pulo a barreira passa embaixo sem empurrar")
	assert_eq(hits(m), 0, "sem acerto")


func test_pulo_desvia_do_perigo_rasteiro() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var warn: float = float((m.call(&"get_params") as Resource).get("circle_warn"))
	var me: Vector3 = p.global_position
	m.call(&"fire_skill", "circle", me + at(m, -12.0, 0.0), me)
	## pula de modo que o circulo resolva no meio do pulo
	var lead: float = float(air_frames()) * dt() * 0.5
	await tick_frames(maxi(frames_of(warn - lead), 0))
	p.call(&"cast_space_jump")
	await wait_until(func() -> bool: return events("dodge").size() + events("hit").size() > 0, warn + 1.0)
	assert_eq(hits(m), 0, "D-106: no pulo o circulo (rasteiro) nao acerta")
	var ev: Array[Dictionary] = events("dodge")
	assert_eq(ev.size(), 1, "conta como desvio")
	if ev.size() == 1:
		assert_true(bool(data_of(ev[0]).get("airborne", false)), "desvio no ar")


# --- camera e guardas ----------------------------------------------------------------------

## Com a estrada a camera ja segue (D-091): Espaco nao tem camera para centralizar.
func test_estrada_espaco_nao_mexe_na_camera() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	assert_null(m.find_child("CameraCenter", true, false), "com a estrada nao ha CameraCenter")
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	var before: Vector3 = cam.global_position
	key_event(KEY_SPACE, true)
	await tick_frames(5)
	key_event(KEY_SPACE, false)
	await tick_frames(1)
	assert_lt(cam.global_position.distance_to(before), 0.001, "Espaco nao move a camera (ela parada)")


func test_estrada_desligada_espaco_centraliza_e_nao_pula() -> void:
	var s: Array = await reflexo({"terrain": "off", "player_pos": [6, 0, 6]})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	assert_false(bool(p.get(FLAG)), "sem estrada Espaco nao pula")
	var cc: Node = m.find_child("CameraCenter", true, false)
	assert_not_null(cc, "sem estrada o CameraCenter continua (D-033)")
	key_event(KEY_SPACE, true)
	await tick_frames(3)
	if cc != null:
		assert_true(bool(cc.call(&"is_centered")), "Espaco segurado centraliza a camera")
	assert_false(bool(p.call(&"is_airborne")), "e nao pula")
	key_event(KEY_SPACE, false)
	await tick_frames(1)
	assert_eq(jump_logs().size(), 0, "sem log de pulo")


func test_kiting_espaco_nao_pula() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Player = m.call(&"get_player") as Player
	if FLAG in p:
		assert_false(bool(p.get(FLAG)), "no Kiting Espaco nao pula")
	key_event(KEY_SPACE, true)
	await tick_frames(3)
	assert_false(p.is_airborne(), "Kiting: Espaco nao pula (centraliza a camera, D-086)")
	assert_almost_eq(p.global_position.y, 0.0, 0.001, "no chao")
	key_event(KEY_SPACE, false)
	await tick_frames(1)
	assert_eq(jump_logs().size(), 0, "sem log de pulo")
