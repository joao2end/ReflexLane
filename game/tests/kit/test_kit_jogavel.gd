extends "res://tests/_support/contract_test.gd"
## D-031: kit do jogavel com as mecanicas da Vayne (nomes e visual originais).
##   Q rolamento curto + proximo ataque basico fortalecido
##   passiva inata "Ressaca" (D-069, sem tecla; era o W): 3 acertos seguidos no mesmo alvo = dano verdadeiro extra
##   (o W ativo "Correnteza" da D-069 fica em tests/kit/test_w_correnteza.gd)
##   E empurra o alvo; se bater numa parede, atordoa
##   R bonus de dano de ataque por um tempo; durante o R, o Q deixa invisivel
## D-032: D = Flash, F = Curar.  D-037: reinicio de fase volta tudo (inclusive recargas e buffs).
## Os numeros vem de res://data/kit_jogavel.tres (D-029: balanceamento por teste, nao por chute);
## aqui so se fixa a mecanica. Contrato completo: tests/CONTRATO_kit.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const KIT: String = "res://data/kit_jogavel.tres"
const WALL_LAYER: int = 2  ## camada de fisica das paredes (bit 2, valor 2)
const KIT_FIELDS: PackedStringArray = [
	"q_dash_distance", "q_bonus_damage", "q_cooldown",
	"w_hits_to_proc", "w_true_damage",
	"e_knockback_distance", "e_stun_seconds", "e_cooldown",
	"r_duration", "r_bonus_ad", "r_stealth_seconds", "r_cooldown",
	"flash_distance", "flash_cooldown",
	"heal_amount", "heal_speed_bonus", "heal_speed_seconds", "heal_cooldown",
]


func _kit() -> Resource:
	if not ResourceLoader.exists(KIT):
		fail_test("contrato: falta %s" % KIT)
		return null
	return load(KIT)


func _k(field: String) -> float:
	var k: Resource = _kit()
	if k == null:
		return NAN
	return num(k, field)


## Modo kiting com inimigos parados (nao andam nem atacam) nas posicoes dadas.
func _mode(enemies: Array, elo: String = "ouro") -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": elo, "player_pos": [0, 0, 0], "enemies": enemies, "enemies_passive": true})
	if m == null:
		return null
	if not need_method(m, "get_player") or not need_method(m, "get_enemies"):
		return null
	return m


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in ["cast_q", "cast_e", "cast_r", "cast_flash", "cast_heal", "cooldown_remaining",
			"attack_damage", "is_stealthed", "has_empowered_attack", "current_move_speed", "command_attack"]:
		if not need_method(p, meth):
			return null
	return p


func _enemy(m: Node, i: int) -> Node3D:
	var es: Array = m.call(&"get_enemies") as Array
	if es.size() <= i:
		fail_test("esperava pelo menos %d inimigos" % (i + 1))
		return null
	var e: Node3D = es[i] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	return e


## Coleta os danos que o alvo recebe do jogador (sinal damaged(amount, by_player)).
func _record(e: Node) -> Array[float]:
	var out: Array[float] = []
	if not e.has_signal(&"damaged"):
		fail_test("contrato: inimigo precisa do sinal damaged(amount, by_player)")
		return out
	e.connect(&"damaged", func(amount: float, by_player: bool) -> void:
		if by_player:
			out.append(amount))
	return out


func _cd(p: Node, slot: String) -> float:
	return float(p.call(&"cooldown_remaining", slot))


# --- dados -----------------------------------------------------------------

func test_kit_vive_num_recurso_de_dados() -> void:
	var k: Resource = _kit()
	if k == null:
		return
	for f: String in KIT_FIELDS:
		if need_prop(k, f):
			assert_gt(float(k.get(f)), 0.0, "%s deveria ser > 0" % f)
	assert_eq(int(_k("w_hits_to_proc")), 3, "D-031: dano verdadeiro a cada 3 acertos")
	assert_lt(_k("q_dash_distance"), _k("flash_distance"), "o rolamento e mais curto que o Flash")


# --- Q ---------------------------------------------------------------------

func test_q_rola_na_direcao_do_ponto() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	var start: Vector3 = p.global_position
	p.call(&"cast_q", start + Vector3(10, 0, 0))
	await wait_seconds(0.6)
	var moved: Vector3 = p.global_position - start
	assert_almost_eq(moved.length(), _k("q_dash_distance"), 0.3, "distancia do rolamento")
	assert_gt(moved.x, 0.0, "rolou para o lado do ponto")
	assert_true(bool(p.call(&"has_empowered_attack")), "Q deixa o proximo ataque fortalecido")


func test_q_tem_recarga() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	p.call(&"cast_q", Vector3(10, 0, 0))
	await wait_seconds(0.6)
	var pos: Vector3 = p.global_position
	assert_gt(_cd(p, "q"), 0.0, "Q deveria entrar em recarga")
	p.call(&"cast_q", Vector3(-10, 0, 0))
	await wait_seconds(0.3)
	assert_almost_eq(p.global_position.distance_to(pos), 0.0, 0.05, "Q em recarga nao pode rolar")


func test_q_fortalece_so_o_proximo_ataque() -> void:
	var m: Node = _mode([[2, 0, 0]])
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _enemy(m, 0)
	if p == null or e == null:
		return
	var hits: Array[float] = _record(e)
	await wait_physics_frames(2)
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 1))
	await wait_seconds(0.6)
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return hits.size() >= 2, 6.0)
	if hits.size() < 2:
		fail_test("o jogador deveria ter acertado 2 vezes, acertou %d" % hits.size())
		return
	assert_almost_eq(hits[0] - hits[1], _k("q_bonus_damage"), 0.01, "1o ataque depois do Q leva o bonus, o 2o nao")
	assert_false(bool(p.call(&"has_empowered_attack")))


# --- W ---------------------------------------------------------------------

func test_w_terceiro_acerto_seguido_da_dano_verdadeiro() -> void:
	var m: Node = _mode([[2, 0, 0]])
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _enemy(m, 0)
	if p == null or e == null:
		return
	var hits: Array[float] = _record(e)
	await wait_physics_frames(2)
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return hits.size() >= 4, 10.0)
	if hits.size() < 4:
		fail_test("esperava 4 acertos, vieram %d" % hits.size())
		return
	assert_almost_eq(hits[0], hits[1], 0.01, "1o e 2o acertos normais")
	assert_almost_eq(hits[2] - hits[1], _k("w_true_damage"), 0.01, "3o acerto seguido = dano verdadeiro extra")
	assert_almost_eq(hits[3], hits[0], 0.01, "a contagem recomeca depois do 3o")


func test_w_trocar_de_alvo_zera_a_contagem() -> void:
	var m: Node = _mode([[2, 0, 0], [0, 0, 2]])
	if m == null:
		return
	var p: Node3D = _player(m)
	var a: Node3D = _enemy(m, 0)
	var b: Node3D = _enemy(m, 1)
	if p == null or a == null or b == null:
		return
	var ha: Array[float] = _record(a)
	var hb: Array[float] = _record(b)
	await wait_physics_frames(2)
	p.call(&"command_attack", a)
	await wait_until(func() -> bool: return ha.size() >= 2, 6.0)
	p.call(&"command_attack", b)
	await wait_until(func() -> bool: return hb.size() >= 1, 6.0)
	p.call(&"command_attack", a)
	await wait_until(func() -> bool: return ha.size() >= 3, 6.0)
	if ha.size() < 3:
		fail_test("acertos insuficientes no alvo A")
		return
	assert_almost_eq(ha[2], ha[0], 0.01, "trocou de alvo no meio: o 3o acerto em A nao conta como seguido")


# --- E ---------------------------------------------------------------------

func test_e_empurra_sem_parede_e_nao_atordoa() -> void:
	var m: Node = _mode([[2, 0, 0]])
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _enemy(m, 0)
	if p == null or e == null or not need_method(e, "is_stunned"):
		return
	await wait_physics_frames(2)
	var start: Vector3 = e.global_position
	p.call(&"cast_e", e)
	await wait_seconds(1.0)
	var pushed: Vector3 = e.global_position - start
	assert_almost_eq(pushed.length(), _k("e_knockback_distance"), 0.3, "distancia do empurrao")
	assert_gt(pushed.x, 0.0, "empurrado para longe do jogador")
	assert_false(bool(e.call(&"is_stunned")), "sem parede nao atordoa")
	assert_gt(_cd(p, "e"), 0.0, "E entra em recarga")


func test_e_contra_parede_atordoa() -> void:
	var m: Node = _mode([[2, 0, 0]])
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _enemy(m, 0)
	if p == null or e == null or not need_method(e, "is_stunned"):
		return
	var wall: StaticBody3D = StaticBody3D.new()
	wall.collision_layer = WALL_LAYER
	wall.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.5, 3.0, 10.0)
	shape.shape = box
	wall.add_child(shape)
	m.add_child(wall)
	var wall_x: float = 2.0 + _k("e_knockback_distance") * 0.5
	wall.global_position = Vector3(wall_x, 1.0, 0.0)
	await wait_physics_frames(3)
	p.call(&"cast_e", e)
	await wait_seconds(0.5)
	assert_lt(e.global_position.x, wall_x, "o alvo para na parede")
	assert_true(bool(e.call(&"is_stunned")), "bateu na parede: atordoado")
	await wait_seconds(_k("e_stun_seconds") + 0.3)
	assert_false(bool(e.call(&"is_stunned")), "o atordoamento acaba")


# --- R ---------------------------------------------------------------------

func test_r_da_bonus_de_dano_por_um_tempo() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	var base: float = float(p.call(&"attack_damage"))
	p.call(&"cast_r")
	await wait_physics_frames(2)
	assert_almost_eq(float(p.call(&"attack_damage")), base + _k("r_bonus_ad"), 0.01, "R soma dano de ataque")
	assert_gt(_cd(p, "r"), 0.0)
	await wait_seconds(_k("r_duration") + 0.3)
	assert_almost_eq(float(p.call(&"attack_damage")), base, 0.01, "o bonus do R acaba")


func test_q_durante_r_deixa_invisivel() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	p.call(&"cast_q", Vector3(5, 0, 0))
	await wait_physics_frames(2)
	assert_false(bool(p.call(&"is_stealthed")), "Q sem R nao deixa invisivel")
	await wait_seconds(_k("q_cooldown") + 0.2)
	p.call(&"cast_r")
	p.call(&"cast_q", Vector3(-5, 0, 0))
	await wait_physics_frames(2)
	assert_true(bool(p.call(&"is_stealthed")), "Q durante o R deixa invisivel")
	await wait_seconds(_k("r_stealth_seconds") + 0.2)
	assert_false(bool(p.call(&"is_stealthed")), "a invisibilidade acaba")


# --- D (Flash) e F (Curar) -------------------------------------------------

func test_flash_teleporta_ate_a_distancia_maxima() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	var start: Vector3 = p.global_position
	p.call(&"cast_flash", start + Vector3(0, 0, 20))
	await wait_physics_frames(1)
	assert_almost_eq(p.global_position.distance_to(start + Vector3(0, 0, _k("flash_distance"))), 0.0, 0.1, "Flash e instantaneo e limitado")
	assert_gt(_cd(p, "d"), 0.0, "Flash entra em recarga")


func test_flash_perto_vai_ate_o_ponto() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	var target: Vector3 = p.global_position + Vector3(1, 0, 0)
	p.call(&"cast_flash", target)
	await wait_physics_frames(1)
	assert_almost_eq(p.global_position.distance_to(target), 0.0, 0.1)


func test_curar_recupera_vida_e_acelera() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null or not need_prop(p, "hp") or not need_prop(p, "max_hp"):
		return
	await wait_physics_frames(2)
	var max_hp: float = num(p, "max_hp")
	p.set("hp", max_hp * 0.5)
	var speed: float = float(p.call(&"current_move_speed"))
	p.call(&"cast_heal")
	await wait_physics_frames(1)
	assert_almost_eq(num(p, "hp"), minf(max_hp, max_hp * 0.5 + _k("heal_amount")), 0.01, "Curar recupera vida")
	assert_almost_eq(float(p.call(&"current_move_speed")), speed + _k("heal_speed_bonus"), 0.01, "Curar acelera")
	assert_gt(_cd(p, "f"), 0.0)
	await wait_seconds(_k("heal_speed_seconds") + 0.2)
	assert_almost_eq(float(p.call(&"current_move_speed")), speed, 0.01, "a aceleracao acaba")


func test_curar_nao_passa_da_vida_maxima() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	p.call(&"cast_heal")
	await wait_physics_frames(1)
	assert_almost_eq(num(p, "hp"), num(p, "max_hp"), 0.01)


# --- teclas (D-004, D-032) -------------------------------------------------

func _press(key: int) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = key as Key
		ev.keycode = key as Key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


func test_teclas_q_r_d_f_usam_as_habilidades() -> void:
	var m: Node = _mode([[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	for pair: Array in [[KEY_Q, "q"], [KEY_R, "r"], [KEY_D, "d"], [KEY_F, "f"]]:
		await _press(int(pair[0]))
		await wait_physics_frames(2)
		assert_gt(_cd(p, str(pair[1])), 0.0, "tecla %s deveria usar a habilidade" % str(pair[1]).to_upper())


# --- reinicio de fase (D-037) ----------------------------------------------

func test_reinicio_de_fase_zera_recargas_e_efeitos() -> void:
	var m: Node = spawn_mode(SCENE, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]]})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null or not need_method(m, "get_run"):
		return
	await wait_physics_frames(2)
	var base: float = float(p.call(&"attack_damage"))
	p.call(&"cast_r")
	p.call(&"cast_flash", Vector3(3, 0, 0))
	await wait_physics_frames(2)
	(m.call(&"get_run") as Object).call(&"on_player_hit", "auto")
	await wait_physics_frames(3)
	assert_eq(_cd(p, "r"), 0.0, "D-037: recarga do R volta ao inicio")
	assert_eq(_cd(p, "d"), 0.0, "D-037: recarga do Flash volta ao inicio")
	assert_almost_eq(float(p.call(&"attack_damage")), base, 0.01, "D-037: bonus do R removido")
