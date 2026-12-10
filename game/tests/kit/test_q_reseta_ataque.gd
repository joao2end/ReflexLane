extends "res://tests/_support/contract_test.gd"
## D-031 (mecanicas da Vayne): o Q (Deslize) reinicia o tempo do ataque basico, como o
## Tumble da Vayne no LoL. Logo depois de um ataque basico (recarga do ataque correndo),
## usar o Q zera esse tempo: o ataque fortalecido sai assim que o rolamento termina e o
## alvo esta no alcance. Sem Q, o proximo ataque espera o attack_cooldown inteiro.
## Q em recarga nao reinicia nada; a recarga do proprio Q e as do E/R/D/F nao mudam.
## Contrato: tests/CONTRATO_q_reseta_ataque.md.
## Tempo medido em frames de fisica (o test.ps1 roda com --fixed-fps 60).

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const KIT: String = "res://data/kit_jogavel.tres"
## Inimigo perto (1,5 m): mesmo com o Q pela tecla (direcao do cursor, desconhecida no
## headless) o alvo continua no alcance depois de rolar 2,5 m.
const ENEMY_POS: Array = [1.5, 0, 0]
## Com reinicio, o 2o acerto chega bem antes desta fracao do attack_cooldown.
const RESET_FRACTION: float = 0.7
## Sem reinicio, o 2o acerto nao chega antes desta fracao do attack_cooldown.
const FULL_FRACTION: float = 0.85
## Folga (s) entre o fim do rolamento + voo do projetil e o acerto.
const SLACK: float = 0.15


func _k(field: String) -> float:
	if not ResourceLoader.exists(KIT):
		fail_test("contrato: falta %s" % KIT)
		return NAN
	return num(load(KIT), field)


func _mode(enemies: Array) -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": enemies, "enemies_passive": true})
	if m == null:
		return null
	if not need_method(m, "get_player") or not need_method(m, "get_enemies"):
		return null
	return m


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in ["cast_q", "cast_e", "cast_r", "cast_flash", "cast_heal", "cooldown_remaining",
			"command_attack", "has_empowered_attack"]:
		if not need_method(p, meth):
			return null
	if not need_prop(p, "attack_cooldown"):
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


## Acertos do jogador no alvo: [{"dmg": float, "frame": int}] (frame de fisica da chegada).
func _record(e: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not e.has_signal(&"damaged"):
		fail_test("contrato: inimigo precisa do sinal damaged(amount, by_player)")
		return out
	e.connect(&"damaged", func(amount: float, by_player: bool) -> void:
		if by_player:
			out.append({"dmg": amount, "frame": Engine.get_physics_frames()}))
	return out


func _secs(frames: int) -> float:
	return float(frames) / float(Engine.physics_ticks_per_second)


func _cd(p: Node, slot: String) -> float:
	return float(p.call(&"cooldown_remaining", slot))


func _atk_cd(p: Node) -> float:
	return float(p.call(&"attack_cooldown_remaining"))


func _press(key: int) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = key as Key
		ev.keycode = key as Key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


## Sobe o modo, manda atacar e espera o 1o acerto. Devolve [modo, jogador, alvo, acertos] ou [].
func _first_hit() -> Array:
	var m: Node = _mode([ENEMY_POS])
	if m == null:
		return []
	var p: Node3D = _player(m)
	var e: Node3D = _enemy(m, 0)
	if p == null or e == null:
		return []
	var hits: Array[Dictionary] = _record(e)
	await wait_physics_frames(2)
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return hits.size() >= 1, 3.0)
	if hits.size() < 1:
		fail_test("o jogador deveria ter acertado o alvo parado")
		return []
	return [m, p, e, hits]


func _wait_second_hit(hits: Array[Dictionary]) -> bool:
	await wait_until(func() -> bool: return hits.size() >= 2, 3.0)
	if hits.size() < 2:
		fail_test("o jogador deveria ter acertado 2 vezes, acertou %d" % hits.size())
		return false
	return true


# --- getter do tempo do ataque basico ----------------------------------------

func test_jogador_expoe_o_tempo_restante_do_ataque_basico() -> void:
	var s: Array = await _first_hit()
	if s.is_empty():
		return
	var p: Node3D = s[1]
	if not need_method(p, "attack_cooldown_remaining"):
		return
	var cd: float = float(p.get("attack_cooldown"))
	var left: float = _atk_cd(p)
	assert_gt(left, 0.0, "logo depois de um acerto o ataque basico esta em recarga")
	assert_lte(left, cd, "nunca passa do attack_cooldown")


# --- o mecanismo ---------------------------------------------------------------

func test_q_logo_depois_de_um_ataque_zera_o_tempo_do_ataque_basico() -> void:
	var s: Array = await _first_hit()
	if s.is_empty():
		return
	var p: Node3D = s[1]
	if not need_method(p, "attack_cooldown_remaining"):
		return
	assert_gt(_atk_cd(p), 0.0, "pre-condicao: ataque basico em recarga")
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 1))
	assert_eq(_atk_cd(p), 0.0, "D-031 (Vayne): o Q zera o tempo do ataque basico")


func test_q_reinicia_o_ataque_o_proximo_sai_assim_que_o_rolamento_termina() -> void:
	var s: Array = await _first_hit()
	if s.is_empty():
		return
	var p: Node3D = s[1]
	var hits: Array[Dictionary] = s[3]
	var cd: float = float(p.get("attack_cooldown"))
	var q_frame: int = Engine.get_physics_frames()
	# Rola de lado: o alvo continua no alcance.
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 1))
	if not await _wait_second_hit(hits):
		return
	var interval: float = _secs(int(hits[1]["frame"]) - int(hits[0]["frame"]))
	var after_q: float = _secs(int(hits[1]["frame"]) - q_frame)
	var flight: float = 3.0 / _k("attack_projectile_speed")
	assert_lt(interval, cd * RESET_FRACTION,
		"com o Q o 2o acerto veio %.2f s depois do 1o; o attack_cooldown (%.2f s) nao deveria segurar" % [interval, cd])
	assert_lt(after_q, _k("q_dash_seconds") + flight + SLACK,
		"o ataque fortalecido sai assim que o rolamento termina (veio %.2f s depois do Q)" % after_q)
	assert_almost_eq(float(hits[1]["dmg"]) - float(hits[0]["dmg"]), _k("q_bonus_damage"), 0.01,
		"o ataque reiniciado e o fortalecido")


func test_tecla_q_reinicia_o_ataque_basico() -> void:
	var s: Array = await _first_hit()
	if s.is_empty():
		return
	var p: Node3D = s[1]
	var hits: Array[Dictionary] = s[3]
	var cd: float = float(p.get("attack_cooldown"))
	var q_frame: int = Engine.get_physics_frames()
	await _press(KEY_Q)
	assert_gt(_cd(p, "q"), 0.0, "a tecla Q usou o Deslize")
	if p.has_method(&"attack_cooldown_remaining"):
		assert_eq(_atk_cd(p), 0.0, "tecla Q: tempo do ataque basico zerado")
	else:
		fail_test("contrato: Player precisa de attack_cooldown_remaining()")
	if not await _wait_second_hit(hits):
		return
	var interval: float = _secs(int(hits[1]["frame"]) - int(hits[0]["frame"]))
	var after_q: float = _secs(int(hits[1]["frame"]) - q_frame)
	var flight: float = 4.0 / _k("attack_projectile_speed")
	assert_lt(interval, cd * RESET_FRACTION,
		"tecla Q: 2o acerto %.2f s depois do 1o (attack_cooldown %.2f s)" % [interval, cd])
	assert_lt(after_q, _k("q_dash_seconds") + flight + SLACK,
		"tecla Q: ataque fortalecido %.2f s depois do Q" % after_q)
	assert_almost_eq(float(hits[1]["dmg"]) - float(hits[0]["dmg"]), _k("q_bonus_damage"), 0.01,
		"tecla Q: o ataque reiniciado e o fortalecido")


# --- guardas (comportamento que ja esta certo e tem que continuar) -----------

func test_sem_q_o_proximo_ataque_espera_o_attack_cooldown_inteiro() -> void:
	var s: Array = await _first_hit()
	if s.is_empty():
		return
	var p: Node3D = s[1]
	var hits: Array[Dictionary] = s[3]
	var cd: float = float(p.get("attack_cooldown"))
	if not await _wait_second_hit(hits):
		return
	var interval: float = _secs(int(hits[1]["frame"]) - int(hits[0]["frame"]))
	assert_gte(interval, cd * FULL_FRACTION, "sem Q: 2o acerto %.2f s depois do 1o (attack_cooldown %.2f s)" % [interval, cd])
	assert_almost_eq(float(hits[1]["dmg"]), float(hits[0]["dmg"]), 0.01, "sem Q nenhum dos dois e fortalecido")


func test_q_em_recarga_nao_reinicia_o_ataque() -> void:
	var m: Node = _mode([ENEMY_POS])
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _enemy(m, 0)
	if p == null or e == null:
		return
	var hits: Array[Dictionary] = _record(e)
	await wait_physics_frames(2)
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 1))
	await wait_seconds(_k("q_dash_seconds") + 0.1)
	var q_cd_before: float = _cd(p, "q")
	assert_gt(q_cd_before, 0.0, "pre-condicao: Q em recarga")
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return hits.size() >= 1, 3.0)
	if hits.size() < 1:
		fail_test("o jogador deveria ter acertado o alvo parado")
		return
	var cd: float = float(p.get("attack_cooldown"))
	var atk_before: float = _atk_cd(p) if p.has_method(&"attack_cooldown_remaining") else NAN
	p.call(&"cast_q", p.global_position + Vector3(0, 0, -1))
	if not is_nan(atk_before):
		assert_eq(_atk_cd(p), atk_before, "Q em recarga nao mexe no tempo do ataque basico")
	if not await _wait_second_hit(hits):
		return
	var interval: float = _secs(int(hits[1]["frame"]) - int(hits[0]["frame"]))
	assert_gte(interval, cd * FULL_FRACTION, "Q em recarga: 2o acerto %.2f s depois do 1o (attack_cooldown %.2f s)" % [interval, cd])
	assert_almost_eq(float(hits[1]["dmg"]), float(hits[0]["dmg"]) - _k("q_bonus_damage"), 0.01,
		"Q em recarga nao fortalece de novo (so o 1o acerto tinha o bonus)")


func test_q_nao_mexe_nas_recargas_do_q_e_r_d_f() -> void:
	var m: Node = _mode([ENEMY_POS, [-3, 0, 0]])
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _enemy(m, 0)
	var other: Node3D = _enemy(m, 1)
	if p == null or e == null or other == null:
		return
	var hits: Array[Dictionary] = _record(e)
	await wait_physics_frames(2)
	p.call(&"cast_e", other)
	p.call(&"cast_r")
	p.call(&"cast_flash", p.global_position + Vector3(0, 0, -0.5))
	p.call(&"cast_heal")
	await wait_physics_frames(1)
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return hits.size() >= 1, 3.0)
	if hits.size() < 1:
		fail_test("o jogador deveria ter acertado o alvo parado")
		return
	var before: Dictionary = {}
	for slot: String in ["e", "r", "d", "f"]:
		before[slot] = _cd(p, slot)
		assert_gt(float(before[slot]), 0.0, "pre-condicao: %s em recarga" % slot.to_upper())
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 1))
	assert_almost_eq(_cd(p, "q"), _k("q_cooldown"), 0.001, "o Q entra na recarga inteira dele")
	for slot: String in ["e", "r", "d", "f"]:
		assert_eq(_cd(p, slot), float(before[slot]), "o Q nao mexe na recarga do %s" % slot.to_upper())
	# Recarga do Q: > 0 e so diminui enquanto o jogador ataca, ate perto do fim.
	var prev: float = _cd(p, "q")
	# Conta frames de fisica de verdade (wait_physics_frames(1) pode avancar mais de um).
	var frames: int = int((_k("q_cooldown") - 0.2) * Engine.physics_ticks_per_second)
	var start: int = Engine.get_physics_frames()
	var bad: String = ""
	while Engine.get_physics_frames() - start < frames:
		await wait_physics_frames(1)
		var now: float = _cd(p, "q")
		if bad.is_empty() and (now <= 0.0 or now > prev):
			bad = "frame %d: recarga do Q foi de %.3f para %.3f" % [Engine.get_physics_frames() - start, prev, now]
		prev = now
	assert_true(bad.is_empty(), "recarga do Q deveria ficar > 0 e so diminuir: %s" % bad)
	assert_gte(hits.size(), 3, "o jogador continuou atacando durante a checagem")
