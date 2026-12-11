extends "res://tests/_support/contract_test.gd"
## D-069: o W deixa de ser passivo e vira o ativo "Correnteza": ao apertar, +w_speed_bonus
## (fracao, 0,4 = +40%) de velocidade de movimento por w_duration s, instantaneo (nao
## interrompe nem reinicia o ataque basico, nao para o movimento), recarga w_cooldown s.
## Os 3 acertos seguidos no mesmo alvo continuam como passiva inata ("Ressaca", sem tecla).
## A carta de Recarga (D-067, cooldown_mult) vale tambem para o W. A barra de habilidades
## mostra a recarga do W (tests/hud/test_hud_habilidades.gd). Empilhamento escolhido: o W
## MULTIPLICA a velocidade final, depois das cartas e do Curar:
##   current_move_speed = (get_stat("move_speed") + bonus do Curar) * (1 + w_speed_bonus) * lentidao
## Contrato: tests/CONTRATO_w_correnteza.md. Tempo em frames de fisica (--fixed-fps 60).

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const KIT: String = "res://data/kit_jogavel.tres"
const AUGMENTS: String = "res://data/aprimoramentos.tres"
const W_FIELDS: PackedStringArray = ["w_speed_bonus", "w_duration", "w_cooldown"]
## Campos da passiva inata (nomes antigos mantidos para nao quebrar dados e testes).
const PASSIVE_FIELDS: PackedStringArray = ["w_hits_to_proc", "w_true_damage"]
const OTHER_SLOTS: PackedStringArray = ["q", "e", "r", "d", "f"]
const EPS: float = 0.001
## Folga de frames na duracao do efeito e na recarga.
const FRAME_SLACK: int = 3
## Sem reinicio do ataque, o proximo acerto nao chega antes desta fracao do attack_cooldown.
const FULL_FRACTION: float = 0.85
## E o W tambem nao atrasa o ataque: o proximo acerto chega antes desta fracao.
const LATE_FRACTION: float = 1.25
const FAR_ENEMY: Array = [-10, 0, -10]


func _frame_s() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)


func _frames(seconds: float) -> int:
	return roundi(seconds / _frame_s())


func _k(field: String) -> float:
	if not ResourceLoader.exists(KIT):
		fail_test("contrato: falta %s" % KIT)
		return NAN
	return num(ResourceLoader.load(KIT, "", ResourceLoader.CACHE_MODE_IGNORE), field)


func _mode(enemies: Array, passive: bool = true) -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": enemies, "enemies_passive": passive})
	if m == null:
		return null
	if not need_method(m, "get_player") or not need_method(m, "get_enemies"):
		return null
	return m


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in ["cast_w", "is_w_active", "cooldown_remaining", "cooldown_duration",
			"current_move_speed", "command_move", "command_attack", "attack_cooldown_remaining",
			"get_stat", "apply_augment", "cast_heal", "apply_slow", "is_dashing"]:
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


func _cd(p: Node, slot: String) -> float:
	return float(p.call(&"cooldown_remaining", slot))


func _speed(p: Node) -> float:
	return float(p.call(&"current_move_speed"))


func _active(p: Node) -> bool:
	return bool(p.call(&"is_w_active"))


func _aug(id: String) -> Resource:
	if not ResourceLoader.exists(AUGMENTS):
		fail_test("contrato: falta %s" % AUGMENTS)
		return null
	var d: Resource = load(AUGMENTS)
	if not need_prop(d, "augments"):
		return null
	for v: Variant in d.get("augments") as Array:
		var a: Resource = v as Resource
		if a != null and str(a.get("id")) == id:
			return a
	fail_test("contrato: aprimoramento %s nao existe" % id)
	return null


func _w_logs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Log.find("combat", "ability"):
		if str((e.get("data", {}) as Dictionary).get("slot", "")) == "w":
			out.append(e)
	return out


func _press(key: int) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = key as Key
		ev.keycode = key as Key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


# --- dados -----------------------------------------------------------------

func test_dados_do_w_e_da_passiva_no_kit() -> void:
	if not ResourceLoader.exists(KIT):
		fail_test("contrato: falta %s" % KIT)
		return
	var k: Resource = ResourceLoader.load(KIT, "", ResourceLoader.CACHE_MODE_IGNORE)
	for f: String in W_FIELDS:
		if need_prop(k, f):
			assert_gt(float(k.get(f)), 0.0, "D-069: %s > 0" % f)
	for f: String in PASSIVE_FIELDS:
		if need_prop(k, f):
			assert_gt(float(k.get(f)), 0.0, "D-069: a passiva inata continua com %s" % f)
	if not ("w_speed_bonus" in k and "w_duration" in k and "w_cooldown" in k):
		return
	assert_lt(float(k.get("w_speed_bonus")), 1.0, "w_speed_bonus e fracao (0,4 = +40%), nao m/s")
	assert_lt(float(k.get("w_duration")), float(k.get("w_cooldown")), "o efeito acaba antes da recarga")


# --- efeito -----------------------------------------------------------------

func test_w_acelera_na_hora_e_volta_exatamente_depois_da_duracao() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	var base: float = _speed(p)
	var bonus: float = _k("w_speed_bonus")
	assert_false(_active(p), "W comeca inativo")
	p.call(&"cast_w")
	assert_true(_active(p), "instantaneo: ativo na mesma chamada")
	assert_almost_eq(_speed(p), base * (1.0 + bonus), EPS, "D-069: +%d%% de velocidade" % roundi(bonus * 100.0))
	var start_frame: int = Engine.get_physics_frames()
	var last_fast: int = -1
	var limit: int = _frames(_k("w_duration")) + 30
	while Engine.get_physics_frames() - start_frame < limit:
		await wait_physics_frames(1)
		if _active(p):
			last_fast = Engine.get_physics_frames() - start_frame
			assert_almost_eq(_speed(p), base * (1.0 + bonus), EPS, "velocidade acelerada enquanto dura")
		else:
			break
	var lasted: int = last_fast + 1
	assert_almost_eq(float(lasted), float(_frames(_k("w_duration"))), float(FRAME_SLACK),
		"dura w_duration (%d frames, esperado %d)" % [lasted, _frames(_k("w_duration"))])
	assert_false(_active(p), "o W acaba")
	assert_almost_eq(_speed(p), base, EPS, "a velocidade volta exatamente ao valor de antes")


func test_w_faz_andar_mais_rapido_sem_parar_o_movimento() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	var base: float = _speed(p)
	var target: Vector3 = p.global_position + Vector3(40, 0, 0)
	p.call(&"command_move", target)
	await wait_physics_frames(3)
	p.call(&"cast_w")
	var start: Vector3 = p.global_position
	var f0: int = Engine.get_physics_frames()
	await wait_physics_frames(30)
	var frames: int = Engine.get_physics_frames() - f0
	var walked: float = p.global_position.distance_to(start)
	var fast: float = base * (1.0 + _k("w_speed_bonus"))
	assert_almost_eq(walked, fast * frames * _frame_s(), fast * 2.0 * _frame_s(),
		"anda na velocidade do W (%.2f m em %d frames)" % [walked, frames])
	assert_gt(p.global_position.x, start.x, "continua indo para o mesmo ponto (W nao cancela o movimento)")
	assert_false(bool(p.call(&"is_dashing")), "W nao e um avanco/rolamento")


# --- recarga ----------------------------------------------------------------

func test_w_tem_recarga_e_nao_pode_ser_reusado_antes() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	var base: float = _speed(p)
	assert_eq(_cd(p, "w"), 0.0, "W comeca pronto")
	assert_almost_eq(float(p.call(&"cooldown_duration", "w")), _k("w_cooldown"), EPS, "cooldown_duration(\"w\") = w_cooldown")
	p.call(&"cast_w")
	assert_almost_eq(_cd(p, "w"), _k("w_cooldown"), EPS, "usar o W poe w_cooldown na recarga")
	await wait_seconds(_k("w_duration") + 0.2)
	assert_false(_active(p))
	var cd: float = _cd(p, "w")
	assert_gt(cd, 0.0, "ainda em recarga depois do efeito")
	p.call(&"cast_w")
	assert_false(_active(p), "W em recarga nao reativa")
	assert_almost_eq(_speed(p), base, EPS, "W em recarga nao acelera")
	assert_lte(_cd(p, "w"), cd, "W em recarga nao reinicia a recarga")
	await wait_seconds(cd + 0.1)
	assert_eq(_cd(p, "w"), 0.0, "recarga termina")
	p.call(&"cast_w")
	assert_true(_active(p), "pronto de novo: reativa")
	assert_almost_eq(_cd(p, "w"), _k("w_cooldown"), EPS)


func test_w_nao_mexe_nas_outras_recargas_nem_no_q() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 3))
	p.call(&"cast_r")
	await wait_physics_frames(2)
	var before: Dictionary = {}
	for s: String in OTHER_SLOTS:
		before[s] = _cd(p, s)
	var empowered: bool = bool(p.call(&"has_empowered_attack"))
	p.call(&"cast_w")
	for s: String in OTHER_SLOTS:
		assert_eq(_cd(p, s), float(before[s]), "W nao muda a recarga de %s" % s)
	assert_eq(bool(p.call(&"has_empowered_attack")), empowered, "W nao mexe no ataque fortalecido do Q")


# --- ataque basico e passiva inata -------------------------------------------

## D-069: instantaneo, nao interrompe nem reinicia o ataque basico; a passiva (3 acertos)
## continua contando com o W usado no meio da sequencia.
func test_w_no_meio_dos_ataques_nao_interrompe_nem_reinicia_e_a_passiva_continua() -> void:
	var m: Node = _mode([[2, 0, 0]])
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _enemy(m, 0)
	if p == null or e == null:
		return
	var hits: Array[float] = []
	var hit_frames: Array[int] = []
	e.connect(&"damaged", func(amount: float, by_player: bool) -> void:
		if by_player:
			hits.append(amount)
			hit_frames.append(Engine.get_physics_frames()))
	await wait_physics_frames(2)
	p.call(&"command_attack", e)
	var guard: int = 0
	while float(p.call(&"attack_cooldown_remaining")) <= 0.0 and guard < 120:
		await wait_physics_frames(1)
		guard += 1
	var acd: float = float(p.call(&"attack_cooldown_remaining"))
	assert_gt(acd, 0.0, "o 1o ataque saiu")
	var pos: Vector3 = p.global_position
	p.call(&"cast_w")
	assert_eq(float(p.call(&"attack_cooldown_remaining")), acd, "W nao zera nem aumenta o tempo do ataque basico")
	assert_eq(p.global_position, pos, "W nao move o jogador na hora")
	await wait_until(func() -> bool: return hits.size() >= 3, 6.0)
	if hits.size() < 3:
		fail_test("W cancelou os ataques: esperava 3 acertos, vieram %d" % hits.size())
		return
	var cd_frames: float = float(num(p, "attack_cooldown")) / _frame_s()
	for i: int in [1, 2]:
		var gap: int = hit_frames[i] - hit_frames[i - 1]
		assert_gte(float(gap), FULL_FRACTION * cd_frames, "acerto %d: W nao reiniciou o ataque (%d frames)" % [i + 1, gap])
		assert_lte(float(gap), LATE_FRACTION * cd_frames, "acerto %d: W nao atrasou o ataque (%d frames)" % [i + 1, gap])
	assert_almost_eq(hits[0], hits[1], 0.01, "1o e 2o acertos normais")
	assert_almost_eq(hits[2] - hits[1], _k("w_true_damage"), 0.01,
		"D-069: a passiva inata (3o acerto seguido) continua, mesmo com o W no meio")


# --- cartas (D-067) ------------------------------------------------------------

func test_carta_de_recarga_tambem_reduz_o_w() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	var a: Resource = _aug("recarga_rara")
	if p == null or a == null:
		return
	await wait_physics_frames(2)
	p.call(&"apply_augment", a)
	var mult: float = float(p.call(&"get_stat", "cooldown_mult"))
	assert_lt(mult, 1.0, "a carta de recarga reduz o cooldown_mult")
	assert_almost_eq(float(p.call(&"cooldown_duration", "w")), _k("w_cooldown") * mult, EPS,
		"D-069: recarga cheia do W = w_cooldown x cooldown_mult")
	p.call(&"cast_w")
	assert_almost_eq(_cd(p, "w"), _k("w_cooldown") * mult, EPS, "o cast real do W entra na recarga reduzida")


func test_w_multiplica_a_velocidade_das_cartas() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	var a: Resource = _aug("velocidade_rara")
	if p == null or a == null:
		return
	await wait_physics_frames(2)
	p.call(&"apply_augment", a)
	var with_card: float = float(p.call(&"get_stat", "move_speed"))
	assert_almost_eq(_speed(p), with_card, EPS, "carta aplicada")
	p.call(&"cast_w")
	assert_almost_eq(_speed(p), with_card * (1.0 + _k("w_speed_bonus")), EPS,
		"empilhamento: W multiplica a velocidade ja com as cartas")


func test_w_multiplica_o_curar_e_a_lentidao_multiplica_tudo() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	var stat: float = float(p.call(&"get_stat", "move_speed"))
	var mult: float = 1.0 + _k("w_speed_bonus")
	p.call(&"cast_heal")
	p.call(&"cast_w")
	var heal_bonus: float = float(p.call(&"get_stat", "heal_speed_bonus"))
	assert_almost_eq(_speed(p), (stat + heal_bonus) * mult, EPS, "(velocidade + bonus do Curar) x W")
	p.call(&"apply_slow", 0.5, 5.0)
	assert_almost_eq(_speed(p), (stat + heal_bonus) * mult * 0.5, EPS, "a lentidao multiplica o resultado")


# --- tecla, log e sinal -----------------------------------------------------

func test_tecla_w_usa_a_correnteza() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	await wait_physics_frames(2)
	await _press(KEY_W)
	await wait_physics_frames(1)
	assert_gt(_cd(p, "w"), 0.0, "a tecla W (acao ability_w) usa o W")
	assert_true(_active(p), "a tecla W acelera")


func test_w_registra_evento_no_log_e_emite_o_sinal() -> void:
	var m: Node = _mode([FAR_ENEMY])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	if not p.has_signal(&"ability_cast"):
		fail_test("contrato: Player precisa do sinal ability_cast(slot)")
		return
	var slots: Array[String] = []
	p.connect(&"ability_cast", func(slot: String) -> void: slots.append(slot))
	await wait_physics_frames(2)
	Log.clear_buffer()
	p.call(&"cast_w")
	var logs: Array[Dictionary] = _w_logs()
	assert_eq(logs.size(), 1, "D-021: um combat/ability com slot w por uso")
	if logs.size() == 1:
		var data: Dictionary = logs[0].get("data", {}) as Dictionary
		assert_almost_eq(float(data.get("duration", -1.0)), _k("w_duration"), EPS, "log traz a duracao")
		assert_almost_eq(float(data.get("speed", -1.0)), _speed(p), EPS, "log traz a velocidade acelerada")
	assert_eq(slots, ["w"] as Array[String], "sinal ability_cast(\"w\")")
	p.call(&"cast_w")
	assert_eq(_w_logs().size(), 1, "W em recarga nao loga")
	assert_eq(slots.size(), 1, "W em recarga nao emite o sinal")


# --- reinicio de fase (D-037) --------------------------------------------------

func test_reinicio_de_fase_zera_recarga_e_efeito_do_w() -> void:
	var m: Node = _mode([FAR_ENEMY], false)
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null or not need_method(m, "get_run"):
		return
	await wait_physics_frames(2)
	var base: float = _speed(p)
	p.call(&"cast_w")
	await wait_physics_frames(2)
	(m.call(&"get_run") as Object).call(&"on_player_hit", "auto")
	await wait_physics_frames(3)
	assert_eq(_cd(p, "w"), 0.0, "D-037: recarga do W volta ao inicio")
	assert_false(_active(p), "D-037: efeito do W removido")
	assert_almost_eq(_speed(p), base, EPS, "D-037: velocidade normal")
