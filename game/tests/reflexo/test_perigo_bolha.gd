extends "res://tests/_support/contract_test.gd"
## D-064: primeiro perigo novo do Reflexo, "Bolha de Lentidao". Uma bolha redonda e
## translucida aparece em `from` (aviso curto, bolha_warn), depois flutua devagar em linha
## reta ate `to` a bolha_speed. Encostar (distancia centro-jogador <= bolha_radius + corpo)
## estoura a bolha: conta como ACERTO (reflexo/hit type "bolha", kind "ability") E deixa o
## jogador lento (velocidade x bolha_slow_factor por bolha_slow_seconds). Chegar a `to` sem
## encostar = desvio. Entra SEMPRE no sorteio automatico (saco com todos os tipos).
## Contrato: tests/CONTRATO_perigos_reflexo.md.

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const Rastro = preload("res://tests/_support/rastro_jogador.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const TYPE: String = "bolha"
const FIELDS: PackedStringArray = ["bolha_warn", "bolha_speed", "bolha_radius", "bolha_slow_factor", "bolha_slow_seconds"]
const MODE_METHODS: PackedStringArray = ["get_player", "get_params", "fire_skill", "get_active_skills", "get_stats", "get_state"]
const ALL_TYPES: PackedStringArray = ["skillshot", "circle", "dash", "bolha"]
const RESOLVE_MARGIN: float = 2.0
const POS_TOL: float = 0.3


func before_each() -> void:
	super()
	Log.clear_buffer()


# --- helpers --------------------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frame_s() -> float:
	return 1.0 / _tps()


func _body() -> float:
	return Player.BODY_RADIUS


func _p(elo: String, f: String) -> float:
	var e: Resource = Perigos.entry(Perigos.DATA, elo)
	if e == null:
		fail_test("contrato: reflexo.tres sem entrada para %s" % elo)
		return NAN
	return num(e, f)


func _speed(elo: String) -> float:
	return Perigos.player_speed(elo)


## Segundos ate a bolha de `from` a `to` terminar o trajeto.
func _travel(elo: String, from: Vector3, to: Vector3) -> float:
	return _p(elo, "bolha_warn") + from.distance_to(to) / _p(elo, "bolha_speed")


func _mode(cfg: Dictionary) -> Node:
	## Sem os campos da bolha os tempos viram NAN (espera infinita): falha ja.
	var elo: String = str(cfg.get("elo", "bronze"))
	var e: Resource = Perigos.entry(Perigos.DATA, elo)
	for f: String in FIELDS:
		if e == null or not (f in e):
			fail_test("contrato: reflexo.tres/%s sem %s" % [elo, f])
			return null
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_method(root, "scenario_setup") or not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	var full: Dictionary = {"spawn": "manual", "player_pos": [0, 0, 0], "augments": "off"}
	full.merge(cfg, true)
	root.call(&"scenario_setup", full)
	add_child_autofree(root)
	for meth: String in MODE_METHODS:
		if not need_method(root, meth):
			return null
	await wait_physics_frames(2)
	return root


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in ["command_move", "current_move_speed", "apply_augment"]:
		if not need_method(p, meth):
			return null
	return p


func _stats(m: Node) -> Dictionary:
	return m.call(&"get_stats") as Dictionary


func _resolved(m: Node) -> int:
	var s: Dictionary = _stats(m)
	return int(s.get("dodged", 0)) + int(s.get("hit", 0)) + int(s.get("blocked", 0))


func _fire(m: Node, from: Vector3, to: Vector3) -> int:
	return int(m.call(&"fire_skill", TYPE, from, to))


func _wait_resolved(m: Node, count: int, seconds: float) -> void:
	await wait_until(func() -> bool: return _resolved(m) >= count, seconds + RESOLVE_MARGIN)
	await wait_physics_frames(2)


func _event_for(name: String, id: int) -> Dictionary:
	for e: Dictionary in Log.find("reflexo", name):
		var d: Dictionary = e.get("data", {}) as Dictionary
		if int(d.get("id", -999)) == id:
			return d
	return {}


func _v(a: Variant) -> Vector2:
	var arr: Array = a as Array
	if arr == null or arr.size() < 2:
		return Vector2(INF, INF)
	return Vector2(float(arr[0]), float(arr[1]))


func _dist_point_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	if ab.length_squared() < 1e-9:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _count_nodes(n: Node) -> int:
	var c: int = 1
	for ch: Node in n.get_children():
		c += _count_nodes(ch)
	return c


## Anda `frames` frames para longe e devolve a distancia percorrida (velocidade real).
func _walk(p: Node3D, dir: Vector3, frames: int) -> float:
	var start: Vector3 = p.global_position
	p.call(&"command_move", start + dir * 40.0)
	await wait_physics_frames(frames)
	var walked: Vector3 = p.global_position - start
	walked.y = 0.0
	return walked.length()


## MeshInstance3D visivel com SphereMesh e material translucido dentro de `n` (a bolha).
func _bubble_mesh(n: Node) -> MeshInstance3D:
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if not mi.is_visible_in_tree() or not (mi.mesh is SphereMesh):
			continue
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.get_active_material(0)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return mi
	return null


func _ground(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# --- dados ------------------------------------------------------------------------------

func test_dados_da_bolha_por_elo() -> void:
	for elo: String in Rules.ELOS:
		var e: Resource = Perigos.entry(Perigos.DATA, elo)
		if e == null:
			fail_test("contrato: reflexo.tres sem %s" % elo)
			continue
		for f: String in FIELDS:
			if need_prop(e, f):
				assert_gt(float(e.get(f)), 0.0, "%s.%s > 0" % [elo, f])
		if need_prop(e, "bolha_slow_factor"):
			assert_lt(float(e.get("bolha_slow_factor")), 1.0, "%s: a bolha deixa mais lento (fator < 1)" % elo)
		if need_prop(e, "bolha_speed") and need_prop(e, "skillshot_speed"):
			assert_lt(float(e.get("bolha_speed")), float(e.get("skillshot_speed")) * 0.5,
				"%s: a bolha flutua devagar (menos da metade da velocidade do skillshot)" % elo)


func test_dados_da_bolha_ficam_mais_dificeis_com_o_elo() -> void:
	for i: int in range(1, Rules.ELOS.size()):
		var lo: String = Rules.ELOS[i - 1]
		var hi: String = Rules.ELOS[i]
		assert_true(_p(hi, "bolha_warn") <= _p(lo, "bolha_warn"), "bolha_warn nao sobe de %s para %s" % [lo, hi])
		assert_true(_p(hi, "bolha_speed") >= _p(lo, "bolha_speed"), "bolha_speed nao desce de %s para %s" % [lo, hi])


func test_bolha_registrada_e_com_regra_de_escape() -> void:
	assert_true(Perigos.registered_types().has(TYPE), "ReflexoSkill.TYPES inclui \"bolha\"")
	assert_true(Perigos.RULES.has(TYPE))


func test_bolha_escapavel_andando_com_reacao_do_elo() -> void:
	## Regra de D-064 (tests/test_perigos_escapaveis.gd), pior caso = caminho centrado no jogador.
	if is_nan(Perigos.spawn_distance()):
		fail_test("contrato: reflexo_mode.gd precisa de SPAWN_DISTANCE")
		return
	for elo: String in Rules.ELOS:
		var need: float = Perigos.need(TYPE, elo, _body())
		var budget: float = Perigos.escape_budget(TYPE, elo, _body())
		if is_nan(need) or is_nan(budget):
			fail_test("contrato: reflexo.tres/%s sem os campos da bolha" % elo)
			continue
		assert_true(budget >= need, "D-064 escapavel andando: " + Perigos.describe(TYPE, elo, _body()))


# --- disparo, aviso e visual ------------------------------------------------------------

func test_fire_skill_bolha_loga_warn_e_mostra_bolha_translucida() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var from: Vector3 = Vector3(-10, 0, 6)
	var to: Vector3 = Vector3(10, 0, 6)
	var id: int = _fire(m, from, to)
	assert_true(id >= 0, "fire_skill(\"bolha\") devolve um id")
	if id < 0:
		return
	var w: Dictionary = _event_for("warn", id)
	assert_false(w.is_empty(), "log reflexo/warn da bolha")
	assert_eq(str(w.get("type")), TYPE)
	assert_almost_eq(_v(w.get("from")), Vector2(-10, 6), Vector2(0.01, 0.01))
	assert_almost_eq(_v(w.get("to")), Vector2(10, 6), Vector2(0.01, 0.01))
	assert_almost_eq(float(w.get("warn_s", -1.0)), _p(elo, "bolha_warn"), 0.0001, "warn_s = bolha_warn")
	assert_eq(int(_stats(m).get("fired", -1)), 1)
	var active: Array = m.call(&"get_active_skills") as Array
	assert_eq(active.size(), 1)
	if active.size() != 1:
		return
	var node: Node3D = active[0] as Node3D
	assert_true(node != null and node.is_visible_in_tree(), "a bolha aparece na tela")
	await wait_physics_frames(1)
	var bubble: MeshInstance3D = _bubble_mesh(node)
	assert_not_null(bubble, "visual: esfera (SphereMesh) visivel com material translucido")
	if bubble == null:
		return
	## Durante o aviso a bolha ja aparece, parada em `from`.
	assert_almost_eq(_ground(bubble.global_position), _ground(from), Vector2(POS_TOL, POS_TOL),
		"no aviso a bolha esta em from")
	var expected_r: float = _p(elo, "bolha_radius")
	assert_almost_eq(bubble.global_transform.basis.get_scale().x * (bubble.mesh as SphereMesh).radius, expected_r,
		0.05 * expected_r + 0.01, "a bolha tem o raio de bolha_radius")
	## Depois do aviso ela flutua de from para to a bolha_speed.
	var t: float = 0.5
	await wait_physics_frames(int(ceil((_p(elo, "bolha_warn") + t) * _tps())))
	var dir: Vector3 = (to - from).normalized()
	var expect: Vector3 = from + dir * _p(elo, "bolha_speed") * t
	assert_almost_eq(_ground(bubble.global_position), _ground(expect),
		Vector2(POS_TOL + _p(elo, "bolha_speed") * 2.0 * _frame_s(), POS_TOL),
		"a bolha anda em linha de from para to a bolha_speed")


# --- acerto e lentidao ------------------------------------------------------------------

## Bolha atravessando a origem pelo eixo x; jogador parado na origem.
func _hit_still(m: Node, elo: String) -> int:
	var from: Vector3 = Vector3(-10, 0, 0)
	var to: Vector3 = Vector3(6, 0, 0)
	var id: int = _fire(m, from, to)
	await _wait_resolved(m, 1, _travel(elo, from, to))
	return id


func test_parado_no_caminho_toma_acerto_e_fica_lento() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: kinds.append(kind))
	var base: float = float(p.call(&"current_move_speed"))
	assert_almost_eq(base, _speed(elo), 0.001, "antes da bolha: velocidade do elo")
	var id: int = await _hit_still(m, elo)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "parado no caminho da bolha: acerto")
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds, ["ability"] as Array[String], "a bolha conta como habilidade (D-025)")
	var h: Dictionary = _event_for("hit", id)
	assert_false(h.is_empty(), "log reflexo/hit")
	assert_eq(str(h.get("type")), TYPE)
	assert_eq(str(h.get("kind")), "ability")
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "estourou: sai da lista")
	var factor: float = _p(elo, "bolha_slow_factor")
	assert_almost_eq(float(p.call(&"current_move_speed")), base * factor, 0.001,
		"lento: current_move_speed = velocidade x bolha_slow_factor")
	## Velocidade real: anda menos com o mesmo comando.
	var frames: int = mini(30, int(_p(elo, "bolha_slow_seconds") * _tps() * 0.5))
	var walked: float = await _walk(p, Vector3(0, 0, 1), frames)
	assert_almost_eq(walked, base * factor * frames * _frame_s(), base * 2.0 * _frame_s(),
		"command_move anda na velocidade reduzida")


func test_lentidao_passa_depois_de_slow_seconds() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var base: float = float(p.call(&"current_move_speed"))
	await _hit_still(m, elo)
	assert_eq(int(_stats(m).get("hit", -1)), 1)
	assert_lt(float(p.call(&"current_move_speed")), base - 0.001, "logo depois do acerto: lento")
	await wait_physics_frames(int(ceil(_p(elo, "bolha_slow_seconds") * _tps())) + 6)
	assert_almost_eq(float(p.call(&"current_move_speed")), base, 0.001, "depois de bolha_slow_seconds: normal")
	var frames: int = 30
	var walked: float = await _walk(p, Vector3(0, 0, 1), frames)
	assert_almost_eq(walked, base * frames * _frame_s(), base * 2.0 * _frame_s(), "anda na velocidade normal de novo")


func test_duas_bolhas_nao_acumulam_lentidao() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "max_hits": 100})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var base: float = float(p.call(&"current_move_speed"))
	_fire(m, Vector3(-8, 0, 0), Vector3(6, 0, 0))
	_fire(m, Vector3(8, 0, 0), Vector3(-6, 0, 0))
	await _wait_resolved(m, 2, _travel(elo, Vector3(-8, 0, 0), Vector3(6, 0, 0)))
	assert_eq(int(_stats(m).get("hit", -1)), 2)
	assert_almost_eq(float(p.call(&"current_move_speed")), base * _p(elo, "bolha_slow_factor"), 0.001,
		"a lentidao renova, nao multiplica (fator, nao fator^2)")


func test_escudo_bloqueia_a_bolha_sem_lentidao() -> void:
	## D-060: carga de escudo absorve o acerto; a bolha bloqueada tambem nao deixa lento.
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var aug_script: GDScript = need_script("res://src/core/augment.gd")
	if aug_script == null:
		return
	var aug: Resource = aug_script.new() as Resource
	var eff: Array[Dictionary] = [{"stat": "shield_hits", "op": "add", "value": 1.0}]
	aug.set("effects", eff)
	p.call(&"apply_augment", aug)
	var base: float = float(p.call(&"current_move_speed"))
	await _hit_still(m, elo)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("blocked", -1)), 1, "escudo absorveu a bolha")
	assert_eq(int(s.get("hit", -1)), 0)
	assert_almost_eq(float(p.call(&"current_move_speed")), base, 0.001, "bloqueada: sem lentidao")


# --- desvio -----------------------------------------------------------------------------

func test_sair_do_caminho_desvia_sem_lentidao() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var base: float = float(p.call(&"current_move_speed"))
	var from: Vector3 = Vector3(-10, 0, 0)
	var to: Vector3 = Vector3(6, 0, 0)
	var id: int = _fire(m, from, to)
	await wait_physics_frames(1)
	p.call(&"command_move", Vector3(0, 0, _p(elo, "bolha_radius") + _body() + 3.0))
	await _wait_resolved(m, 1, _travel(elo, from, to))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "saiu do caminho: desviou")
	assert_eq(int(s.get("hit", -1)), 0)
	var d: Dictionary = _event_for("dodge", id)
	assert_false(d.is_empty(), "log reflexo/dodge")
	assert_eq(str(d.get("type")), TYPE)
	assert_gt(float(d.get("reaction_ms", -1.0)), 0.0, "reacao registrada")
	assert_almost_eq(float(p.call(&"current_move_speed")), base, 0.001, "desviou: sem lentidao")


func test_bolha_longe_e_desvio_e_some_em_to() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var off: float = _p(elo, "bolha_radius") + _body() + 1.0
	var from: Vector3 = Vector3(-6, 0, off)
	var to: Vector3 = Vector3(6, 0, off)
	_fire(m, from, to)
	## Nao resolve antes de chegar em `to`.
	await wait_physics_frames(int(_travel(elo, from, to) * _tps() * 0.8))
	assert_eq(_resolved(m), 0, "a bolha so termina ao chegar em to")
	await _wait_resolved(m, 1, _travel(elo, from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1)
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0)


func _bot_escape(elo: String) -> void:
	var d: float = Perigos.spawn_distance()
	if is_nan(d):
		fail_test("contrato: reflexo_mode.gd precisa de SPAWN_DISTANCE")
		return
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	## Pior caso da mira automatica: caminho centrado no jogador, saindo a SPAWN_DISTANCE.
	var from: Vector3 = Vector3(0, 0, d)
	var to: Vector3 = Vector3(0, 0, -6.0)
	_fire(m, from, to)
	await wait_physics_frames(int(ceil(float(Perigos.REACTION_S[elo]) * _tps())))
	p.call(&"command_move", Vector3(30, 0, 0))
	await _wait_resolved(m, 1, _travel(elo, from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "%s: robo com a reacao do elo escapa da bolha (%s)" % [
		elo, Perigos.describe(TYPE, elo, _body())])


func test_robo_escapa_da_bolha_no_ferro() -> void:
	await _bot_escape("ferro")


func test_robo_escapa_da_bolha_no_desafiante() -> void:
	await _bot_escape("desafiante")


# --- pool -------------------------------------------------------------------------------

func test_bolhas_usam_pool_sem_crescer_nos() -> void:
	var elo: String = "desafiante"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var batch: int = 5
	var resolved: int = 0
	var baseline: int = -1
	for round_i: int in 3:
		for i: int in batch:
			var z: float = 8.0 + float(i) * 2.0
			_fire(m, Vector3(-4, 0, z), Vector3(4, 0, z))
		resolved += batch
		await _wait_resolved(m, resolved, _travel(elo, Vector3(-4, 0, 0), Vector3(4, 0, 0)))
		assert_eq(_resolved(m), resolved, "rodada %d resolvida" % round_i)
		var count: int = _count_nodes(m)
		if baseline < 0:
			baseline = count
		else:
			assert_true(count <= baseline, "nos depois de %d bolhas (%d) <= depois de %d (%d)" % [resolved, count, batch, baseline])


# --- lancamento automatico --------------------------------------------------------------

func _auto_warns(seed_value: int, frames: int) -> Array[Dictionary]:
	var cfg: Dictionary = {"elo": "diamante", "spawn": "auto", "spawn_interval": 0.2, "max_hits": 100000}
	if seed_value >= 0:
		cfg["seed"] = seed_value
	var m: Node = await _mode(cfg)
	var out: Array[Dictionary] = []
	if m == null:
		return out
	## D-064: o orbe empurra o jogador; cada aviso leva a posicao dele no aviso ("player").
	var rastro: Rastro = Rastro.new(get_tree(), m.call(&"get_player") as Node3D, Vector2.ZERO)
	await wait_physics_frames(frames)
	rastro.stop()
	for e: Dictionary in Log.find("reflexo", "warn"):
		var d: Dictionary = (e.get("data", {}) as Dictionary).duplicate()
		d["player"] = rastro.at(int(e.get("frame", -1)))
		out.append(d)
	remove_child(m)
	m.free()
	return out


func test_auto_inclui_a_bolha_sempre_e_mira_no_jogador() -> void:
	## O saco tem todos os tipos registrados (D-064: cresce a cada perigo novo).
	var types: PackedStringArray = Perigos.registered_types()
	for t: String in ALL_TYPES:
		assert_true(types.has(t), "ReflexoSkill.TYPES inclui %s" % t)
	var n: int = maxi(types.size(), 1)
	var warns: Array[Dictionary] = await _auto_warns(-1, int((1.5 + 0.2 * 3.0 * float(ReflexoSkill.TYPES.size())) * _tps()))
	assert_true(warns.size() >= 3 * n, "muitos lancamentos (%d)" % warns.size())
	if warns.size() < 3 * n:
		return
	## Saco embaralhado: cada bloco de N lancamentos (N = tipos registrados) tem cada tipo uma vez.
	for block: int in 3:
		var seen: Dictionary = {}
		for i: int in range(block * n, block * n + n):
			seen[str(warns[i].get("type"))] = true
		for t: String in types:
			assert_true(seen.has(t), "bloco %d de %d lancamentos tem %s" % [block, n, t])
	var d: float = Perigos.spawn_distance()
	var bolhas: int = 0
	for w: Dictionary in warns:
		if str(w.get("type")) != TYPE:
			continue
		bolhas += 1
		var from: Vector2 = _v(w.get("from"))
		var to: Vector2 = _v(w.get("to"))
		var me: Vector2 = w.get("player", Vector2.ZERO) as Vector2
		assert_true(_dist_point_segment(me, from, to) <= _p("diamante", "bolha_radius") + 0.01,
			"bolha automatica passa pelo jogador")
		assert_true(from.distance_to(me) >= d - 0.01, "bolha automatica sai a pelo menos SPAWN_DISTANCE (%.2f)" % from.distance_to(me))
	assert_gt(bolhas, 0)


func test_auto_com_seed_e_deterministico() -> void:
	var frames: int = int(1.5 * _tps())
	var a: Array[Dictionary] = await _auto_warns(7, frames)
	Log.clear_buffer()
	var b: Array[Dictionary] = await _auto_warns(7, frames)
	assert_true(a.size() >= 6, "lancamentos na 1a partida (%d)" % a.size())
	assert_eq(a.size(), b.size(), "mesma seed: mesmo numero de lancamentos")
	for i: int in mini(a.size(), b.size()):
		assert_eq(str(a[i].get("type")), str(b[i].get("type")), "lancamento %d: mesmo tipo" % i)
		assert_almost_eq(_v(a[i].get("from")), _v(b[i].get("from")), Vector2(0.001, 0.001), "lancamento %d: mesmo from" % i)
		assert_almost_eq(_v(a[i].get("to")), _v(b[i].get("to")), Vector2(0.001, 0.001), "lancamento %d: mesmo to" % i)
