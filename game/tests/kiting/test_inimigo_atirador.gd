extends "res://tests/_support/contract_test.gd"
## D-030: segundo tipo de inimigo do Kiting, o atirador (ranged).
## D-025: projetil conta como acerto (kind "projectile"); D-023/D-037: acerto reinicia a fase
## e o reinicio remove os projeteis em voo. O corpo a corpo atual continua.
## Numeros (alcance, velocidade do projetil, windup...) vem de res://data/elos.tres (D-029):
## os testes leem os dados e so fixam relacoes. Contrato: tests/CONTRATO_inimigo_atirador.md.

## D-134: a fase so termina quando o chefe cai (apoio que mata os comuns e o chefe).
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const DIFFICULTY: String = "res://src/core/difficulty.gd"
const RUN: String = "res://src/modes/kiting/kiting_run.gd"
const PLAYER_SCRIPT: String = "res://src/core/player.gd"
const MELEE_SCRIPT: String = "res://src/modes/kiting/kiting_enemy.gd"
const ELO: String = "bronze"
const RANGED_FIELDS: PackedStringArray = [
	"ranged_attack_range", "ranged_projectile_speed", "ranged_projectile_radius",
	"ranged_windup", "ranged_attack_cooldown",
]
const MELEE: String = "melee"
const RANGED: String = "ranged"
const KIND_PROJECTILE: String = "projectile"
const KIND_AUTO: String = "auto"
## Com o jogador parado, o atirador nunca chega mais perto que esta fracao do alcance.
const KEEP_DISTANCE_FRACTION: float = 0.75
## O projetil que erra some depois de percorrer no maximo isto x alcance.
const MAX_TRAVEL_FACTOR: float = 1.5


# --- dados -----------------------------------------------------------------

func _params(elo: String) -> Object:
	var s: GDScript = need_script(DIFFICULTY)
	if s == null:
		return null
	return s.call(&"params", elo) as Object


func _f(field: String, elo: String = ELO) -> float:
	var p: Object = _params(elo)
	if p == null:
		fail_test("sem parametros para o elo %s" % elo)
		return NAN
	return num(p, field)


func _has_ranged_data(elo: String = ELO) -> bool:
	var p: Object = _params(elo)
	if p == null:
		fail_test("sem parametros para o elo %s" % elo)
		return false
	for field: String in RANGED_FIELDS:
		if not need_prop(p, field):
			return false
	return true


func _const(path: String, name: String) -> float:
	var s: GDScript = need_script(path)
	if s == null:
		return NAN
	var cm: Dictionary = s.get_script_constant_map()
	if not cm.has(name):
		fail_test("contrato: %s nao tem a constante %s" % [path, name])
		return NAN
	return float(cm[name])


func _player_radius() -> float:
	return _const(PLAYER_SCRIPT, "BODY_RADIUS")


func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


## KitingRun.enemy_types_for_phase e estatica: confere numa instancia.
func _has_types_fn(s: GDScript) -> bool:
	var inst: Object = s.new(ELO)
	if not inst.has_method(&"enemy_types_for_phase"):
		fail_test("contrato: KitingRun precisa de static func enemy_types_for_phase(phase) -> Array")
		return false
	return true


# --- cena ------------------------------------------------------------------

static func _ranged(pos: Array) -> Dictionary:
	return {"pos": pos, "type": RANGED}


func _mode(enemies: Array, extra: Dictionary = {}) -> Node:
	var cfg: Dictionary = {"elo": ELO, "player_pos": [0, 0, 0], "enemies": enemies}
	cfg.merge(extra, true)
	var m: Node = spawn_mode(SCENE, cfg)
	if m == null:
		return null
	for meth: String in ["get_player", "get_enemies", "get_run", "get_projectiles"]:
		if not need_method(m, meth):
			return null
	return m


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	if p == null or not need_method(p, "command_move") or not need_method(p, "take_hit"):
		return null
	return p


func _enemies(m: Node) -> Array:
	return m.call(&"get_enemies") as Array


func _projectiles(m: Node) -> Array:
	return m.call(&"get_projectiles") as Array


func _type_of(e: Object) -> String:
	if not need_prop(e, "enemy_type"):
		return ""
	return str(e.get("enemy_type"))


## Primeiro inimigo com enemy_type == "ranged" (com o metodo is_winding_up).
func _shooter(m: Node) -> Node3D:
	for e: Variant in _enemies(m):
		var n: Node3D = e as Node3D
		if n != null and _type_of(n) == RANGED:
			if not need_method(n, "is_winding_up"):
				return null
			return n
	fail_test("contrato: nenhum inimigo com enemy_type == \"ranged\"")
	return null


## Kinds dos acertos que o jogador leva (sinal hit_taken(amount, kind)).
func _record_hits(p: Node) -> Array[String]:
	var out: Array[String] = []
	if not p.has_signal(&"hit_taken"):
		fail_test("contrato: Player precisa do sinal hit_taken(amount, kind)")
		return out
	p.connect(&"hit_taken", func(_amount: float, kind: String) -> void: out.append(kind))
	return out


static func _ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _has_visible_geometry(n: Node) -> bool:
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).is_visible_in_tree():
			return true
	return false


## Espera o primeiro projetil em voo (ou falha depois de `seconds`).
func _wait_projectile(m: Node, seconds: float = 10.0) -> Node3D:
	await wait_until(func() -> bool: return not _projectiles(m).is_empty(), seconds)
	var ps: Array = _projectiles(m)
	if ps.is_empty():
		fail_test("o atirador deveria ter disparado um projetil em %.1f s" % seconds)
		return null
	return ps[0] as Node3D


# --- dados por elo (D-010, D-029) ------------------------------------------

func test_dados_do_atirador_existem_em_todos_os_elos() -> void:
	for elo: String in Rules.ELOS:
		var p: Object = _params(elo)
		assert_not_null(p, "sem parametros para %s" % elo)
		if p == null:
			return
		for field: String in RANGED_FIELDS:
			if not need_prop(p, field):
				return
			assert_gt(num(p, field), 0.0, "%s.%s precisa ser > 0" % [elo, field])


func test_atirador_alcanca_mais_longe_que_o_corpo_a_corpo() -> void:
	var melee_range: float = _const(MELEE_SCRIPT, "ATTACK_RANGE")
	for elo: String in Rules.ELOS:
		if not _has_ranged_data(elo):
			return
		assert_gt(_f("ranged_attack_range", elo), melee_range,
			"%s: o atirador precisa disparar de mais longe que o corpo a corpo" % elo)


func test_projetil_e_desviavel_em_todos_os_elos() -> void:
	var body: float = _player_radius()
	for elo: String in Rules.ELOS:
		if not _has_ranged_data(elo):
			return
		var flight: float = _f("ranged_attack_range", elo) / _f("ranged_projectile_speed", elo)
		var sidestep: float = _f("player_move_speed", elo) * flight
		assert_gt(sidestep, _f("ranged_projectile_radius", elo) + body,
			"%s: reagindo no disparo, o jogador precisa conseguir sair da linha do projetil" % elo)


func test_subir_de_elo_nunca_deixa_o_atirador_mais_fraco() -> void:
	var prev_speed: float = -INF
	var prev_windup: float = INF
	for elo: String in Rules.ELOS:
		if not _has_ranged_data(elo):
			return
		var speed: float = _f("ranged_projectile_speed", elo)
		var windup: float = _f("ranged_windup", elo)
		assert_gte(speed, prev_speed, "%s: velocidade do projetil nao pode cair subindo de elo" % elo)
		assert_lte(windup, prev_windup, "%s: telegrafia nao pode ficar mais longa subindo de elo" % elo)
		prev_speed = speed
		prev_windup = windup


# --- composicao das fases (D-024, D-030) -----------------------------------

func test_composicao_das_fases() -> void:
	var s: GDScript = need_script(RUN)
	if s == null:
		return
	if not _has_types_fn(s):
		return
	for phase: int in range(1, Rules.KITING_MAX_ENEMIES + 1):
		var types: Array = s.call(&"enemy_types_for_phase", phase) as Array
		assert_eq(types.size(), int(s.call(&"enemies_for_phase", phase)), "D-024: fase %d tem %d inimigos" % [phase, phase])
		for t: Variant in types:
			## D-105: o Gosmento ("goo") e o Atordoador ("stunner") entram nas fases altas do Misto.
			assert_has([MELEE, RANGED, "goo", "stunner"], str(t), "fase %d: tipo desconhecido %s" % [phase, t])
		if phase <= 2:
			assert_false(types.has(RANGED), "fase %d: so corpo a corpo" % phase)
		else:
			assert_true(types.has(RANGED), "fase %d: precisa de pelo menos um atirador" % phase)
			assert_true(types.has(MELEE), "fase %d: precisa de pelo menos um corpo a corpo" % phase)
		assert_eq(s.call(&"enemy_types_for_phase", phase), types, "fase %d: composicao deterministica" % phase)


func test_fase_3_normal_cria_os_tipos_da_composicao() -> void:
	var s: GDScript = need_script(RUN)
	if s == null or not _has_types_fn(s):
		return
	var m: Node = spawn_mode(SCENE, {"elo": ELO, "phase": 3, "enemies_passive": true})
	if m == null or not need_method(m, "get_enemies"):
		return
	await wait_physics_frames(3)
	var got: Array = []
	for e: Variant in _enemies(m):
		got.append(_type_of(e as Object))
	var want: Array = (s.call(&"enemy_types_for_phase", 3) as Array).duplicate()
	got.sort()
	want.sort()
	assert_eq(got, want, "a fase 3 normal cria os tipos de enemy_types_for_phase(3)")


func test_setup_aceita_tipo_por_inimigo() -> void:
	var m: Node = _mode([[8, 0, 0], _ranged([-8, 0, 0]), {"pos": [0, 0, 8], "type": MELEE}], {"enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(3)
	var es: Array = _enemies(m)
	assert_eq(es.size(), 3)
	if es.size() != 3:
		return
	var want_types: Array = [MELEE, RANGED, MELEE]
	var want_pos: Array = [Vector3(8, 0, 0), Vector3(-8, 0, 0), Vector3(0, 0, 8)]
	for i: int in 3:
		var e: Node3D = es[i] as Node3D
		assert_eq(_type_of(e), want_types[i], "inimigo %d" % i)
		assert_almost_eq(_ground_dist(e.global_position, want_pos[i]), 0.0, 0.05, "inimigo %d na posicao do setup" % i)


# --- comportamento do atirador ---------------------------------------------

func test_atirador_se_aproxima_ate_o_alcance_e_mantem_distancia() -> void:
	if not _has_ranged_data():
		return
	var r: float = _f("ranged_attack_range")
	var m: Node = _mode([_ranged([r + 4.0, 0, 0])])
	if m == null:
		return
	var p: Node3D = _player(m)
	var s: Node3D = _shooter(m)
	if p == null or s == null:
		return
	var min_d: float = INF
	var dist_at_fire: float = -1.0
	var frames: int = int((4.0 / _f("enemy_move_speed") + _f("ranged_windup") + 3.0) * _tps())
	for i: int in frames:
		await wait_physics_frames(1)
		if not is_instance_valid(s):
			break
		var d: float = _ground_dist(s.global_position, p.global_position)
		min_d = minf(min_d, d)
		if dist_at_fire < 0.0 and not _projectiles(m).is_empty():
			dist_at_fire = d
	assert_gte(dist_at_fire, 0.0, "o atirador deveria disparar")
	if dist_at_fire >= 0.0:
		assert_lte(dist_at_fire, r + 0.15, "dispara de dentro do alcance (ranged_attack_range)")
	assert_gte(min_d, r * KEEP_DISTANCE_FRACTION, "o atirador mantem distancia (nao vira corpo a corpo)")


func test_telegrafa_antes_de_disparar() -> void:
	if not _has_ranged_data():
		return
	var r: float = _f("ranged_attack_range")
	var windup: float = _f("ranged_windup")
	var m: Node = _mode([_ranged([r + 1.5, 0, 0])])
	if m == null:
		return
	var s: Node3D = _shooter(m)
	if s == null:
		return
	# D-131: sem linha de trajeto no chao. O filho Telegraph some (ou nunca fica visivel); a
	# telegrafia continua sendo is_winding_up() + a animacao de ataque no proprio atirador.
	var tele: Node3D = s.get_node_or_null("Telegraph") as Node3D
	var start_frame: int = -1
	var fire_frame: int = -1
	var limit: int = int((windup + 6.0) * _tps())
	for i: int in limit:
		await wait_physics_frames(1)
		var now: int = Engine.get_physics_frames()
		var winding: bool = bool(s.call(&"is_winding_up"))
		if not _projectiles(m).is_empty():
			fire_frame = now
			break
		if winding:
			if start_frame < 0:
				start_frame = now
				assert_true(tele == null or not tele.is_visible_in_tree(), "D-131: sem linha de trajeto durante a telegrafia")
		else:
			assert_true(tele == null or not tele.is_visible_in_tree(), "D-131: sem linha de trajeto fora da telegrafia")
			if start_frame >= 0:
				fail_test("a telegrafia terminou sem disparar")
				return
	assert_gt(start_frame, -1, "o atirador deveria telegrafar (is_winding_up)")
	assert_gt(fire_frame, -1, "o atirador deveria disparar depois da telegrafia")
	if start_frame < 0 or fire_frame < 0:
		return
	var measured: float = float(fire_frame - start_frame) / _tps()
	assert_almost_eq(measured, windup, 3.0 / _tps() + 0.02, "telegrafia dura ranged_windup")
	await wait_physics_frames(2)
	assert_false(bool(s.call(&"is_winding_up")), "depois do disparo nao esta mais telegrafando")
	assert_true(tele == null or not tele.is_visible_in_tree(), "D-131: sem linha de trajeto depois do disparo")


func test_projetil_e_visivel_e_viaja_com_o_tempo() -> void:
	if not _has_ranged_data():
		return
	var r: float = _f("ranged_attack_range")
	var speed: float = _f("ranged_projectile_speed")
	var m: Node = _mode([_ranged([r + 1.0, 0, 0])])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null or _shooter(m) == null:
		return
	var hits: Array[String] = _record_hits(p)
	Log.clear_buffer()
	var pr: Node3D = await _wait_projectile(m)
	if pr == null:
		return
	assert_gte(Log.find("combat", "projectile_fired").size(), 1, "falta log combat/projectile_fired")
	assert_true(pr.is_visible_in_tree(), "projetil visivel")
	assert_true(_has_visible_geometry(pr), "projetil precisa de uma malha visivel")
	if need_prop(pr, "hit_radius"):
		assert_almost_eq(num(pr, "hit_radius"), _f("ranged_projectile_radius"), 0.001, "hit_radius vem dos dados")
	var gap: float = _ground_dist(pr.global_position, p.global_position)
	assert_gt(gap, _f("ranged_projectile_radius") + _player_radius(), "nao e instantaneo: nasce longe do jogador")
	assert_eq(hits.size(), 0, "ainda nao acertou no instante do disparo")
	var a: Vector3 = pr.global_position
	var f0: int = Engine.get_physics_frames()
	await wait_physics_frames(6)
	if not is_instance_valid(pr):
		fail_test("o projetil sumiu cedo demais")
		return
	var dt: float = float(Engine.get_physics_frames() - f0) / _tps()
	var b: Vector3 = pr.global_position
	assert_almost_eq(_ground_dist(a, b) / dt, speed, speed * 0.2, "velocidade do projetil = ranged_projectile_speed")
	var to_player: Vector3 = Vector3(p.global_position.x - a.x, 0.0, p.global_position.z - a.z).normalized()
	var moved: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	assert_gt(moved.dot(to_player), 0.95, "o projetil vai na direcao do jogador")


func test_parado_leva_acerto_de_projetil_e_a_fase_recomeca() -> void:
	if not _has_ranged_data():
		return
	var r: float = _f("ranged_attack_range")
	var m: Node = _mode([_ranged([r + 1.0, 0, 0])])
	if m == null:
		return
	var p: Node3D = _player(m)
	var run: Object = m.call(&"get_run") as Object
	if p == null or run == null or _shooter(m) == null:
		return
	var hits: Array[String] = _record_hits(p)
	Log.clear_buffer()
	await wait_until(func() -> bool: return int(run.get("hits_taken")) >= 1, 10.0)
	assert_gte(int(run.get("hits_taken")), 1, "parado diante do atirador, o jogador deveria levar acerto")
	if hits.is_empty():
		return
	assert_eq(hits[0], KIND_PROJECTILE, "D-025: o acerto do atirador e do tipo projectile")
	assert_eq(str(run.get("state")), "running", "D-023: acerto nao encerra a partida")
	assert_gte(int(run.get("phase_restarts")), 1, "D-023: o acerto reinicia a fase")
	assert_gte(Log.find("combat", "projectile_hit").size(), 1, "falta log combat/projectile_hit")
	var kinds: Array = Log.find("combat", "hit_taken").map(func(e: Dictionary) -> String: return str((e["data"] as Dictionary).get("kind", "")))
	assert_has(kinds, KIND_PROJECTILE, "combat/hit_taken com kind projectile")


func test_desvio_lateral_faz_o_projetil_errar_e_sumir() -> void:
	if not _has_ranged_data():
		return
	var r: float = _f("ranged_attack_range")
	var speed: float = _f("ranged_projectile_speed")
	var radius: float = _f("ranged_projectile_radius")
	var m: Node = _mode([_ranged([r + 1.0, 0, 0])])
	if m == null:
		return
	var p: Node3D = _player(m)
	var s: Node3D = _shooter(m)
	var run: Object = m.call(&"get_run") as Object
	if p == null or s == null or run == null or not need_prop(s, "passive"):
		return
	var hits: Array[String] = _record_hits(p)
	Log.clear_buffer()
	var pr: Node3D = await _wait_projectile(m)
	if pr == null:
		return
	s.set("passive", true)  # sem novos disparos; o projetil ja disparado continua
	var a: Vector3 = pr.global_position
	var dir: Vector3 = Vector3(p.global_position.x - a.x, 0.0, p.global_position.z - a.z).normalized()
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
	p.call(&"command_move", p.global_position + side * (radius + _player_radius() + 2.0))
	await wait_physics_frames(4)
	if not is_instance_valid(pr):
		fail_test("o projetil sumiu cedo demais")
		return
	var early: Vector3 = Vector3(pr.global_position.x - a.x, 0.0, pr.global_position.z - a.z).normalized()
	var b: Vector3 = pr.global_position
	await wait_physics_frames(4)
	if is_instance_valid(pr) and pr.is_inside_tree():
		var late: Vector3 = Vector3(pr.global_position.x - b.x, 0.0, pr.global_position.z - b.z).normalized()
		assert_gt(late.dot(early), 0.99, "o projetil vai em linha reta (nao persegue o jogador)")
	var lifetime: float = MAX_TRAVEL_FACTOR * r / speed + 0.5
	await wait_until(func() -> bool: return _projectiles(m).is_empty(), lifetime)
	assert_true(_projectiles(m).is_empty(), "o projetil que errou some (percorre no maximo 1,5x o alcance)")
	assert_eq(hits.size(), 0, "desviando para o lado, o jogador nao leva acerto")
	assert_eq(int(run.get("hits_taken")), 0)
	assert_gte(Log.find("combat", "projectile_missed").size(), 1, "falta log combat/projectile_missed")
	assert_eq(Log.find("combat", "projectile_hit").size(), 0)


func test_d037_reinicio_de_fase_remove_projeteis_e_recria_o_atirador() -> void:
	if not _has_ranged_data():
		return
	var r: float = _f("ranged_attack_range")
	var start: Vector3 = Vector3(r + 1.0, 0.0, 0.0)
	var m: Node = _mode([_ranged([start.x, 0, 0])])
	if m == null:
		return
	var p: Node3D = _player(m)
	var run: Object = m.call(&"get_run") as Object
	if p == null or run == null or _shooter(m) == null:
		return
	var pr: Node3D = await _wait_projectile(m)
	if pr == null:
		return
	p.call(&"take_hit", 1.0, "teste", KIND_AUTO)  # outro acerto reinicia a fase com o projetil em voo
	await wait_physics_frames(2)
	assert_eq(int(run.get("phase_restarts")), 1, "D-023: acerto reinicia a fase")
	assert_true(_projectiles(m).is_empty(), "D-037: reinicio remove os projeteis em voo")
	var box: Node = m.get_node_or_null("Projectiles")
	assert_not_null(box, "contrato: falta o no Projectiles na raiz do modo")
	if box != null:
		assert_eq(box.get_child_count(), 0, "D-037: Projectiles fica vazio no reinicio")
	var es: Array = _enemies(m)
	assert_eq(es.size(), 1)
	if es.size() == 1:
		var e: Node3D = es[0] as Node3D
		assert_eq(_type_of(e), RANGED, "D-037: o reinicio recria o atirador")
		assert_almost_eq(_ground_dist(e.global_position, start), 0.0, 0.3, "D-037: atirador volta a posicao inicial")


func test_atirador_passivo_nao_telegrafa_nem_dispara() -> void:
	if not _has_ranged_data():
		return
	var r: float = _f("ranged_attack_range")
	var m: Node = _mode([_ranged([r * 0.7, 0, 0])], {"enemies_passive": true})
	if m == null:
		return
	var s: Node3D = _shooter(m)
	if s == null:
		return
	var limit: int = int((_f("ranged_windup") + 1.0) * _tps())
	for i: int in limit:
		await wait_physics_frames(1)
		if bool(s.call(&"is_winding_up")):
			fail_test("enemies_passive: o atirador nao telegrafa")
			return
	assert_true(_projectiles(m).is_empty(), "enemies_passive: o atirador nao dispara")


func test_atirador_morre_e_a_fase_avanca() -> void:
	var m: Node = _mode([_ranged([6, 0, 0])], {"enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	var s: Node3D = _shooter(m)
	if s == null or not need_method(s, "take_damage"):
		return
	s.call(&"take_damage", 1.0e6, true)
	# D-134: limpos os comuns, entra o chefe; a fase 1 so acaba com ele derrubado.
	if int(run.get("phase")) == 1:
		await CHEFE.clear_phase(get_tree(), m)
	await wait_until(func() -> bool: return int(run.get("phase")) == 2, 3.0)
	assert_eq(int(run.get("phase")), 2, "matar o atirador (e o chefe, D-134) limpa a fase 1")


func test_corpo_a_corpo_continua_com_ataque_basico() -> void:
	var m: Node = _mode([[2, 0, 0]])
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var es: Array = _enemies(m)
	if es.is_empty():
		fail_test("sem inimigos")
		return
	assert_eq(_type_of(es[0] as Object), MELEE, "entrada [x,y,z] e corpo a corpo")
	var hits: Array[String] = _record_hits(p)
	await wait_until(func() -> bool: return not hits.is_empty(), 6.0)
	assert_false(hits.is_empty(), "parado ao lado do corpo a corpo, leva acerto")
	if not hits.is_empty():
		assert_eq(hits[0], KIND_AUTO, "o corpo a corpo acerta com ataque basico (auto)")
	assert_true(_projectiles(m).is_empty(), "o corpo a corpo nao dispara projeteis")
