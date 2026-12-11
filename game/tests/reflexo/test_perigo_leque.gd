extends "res://tests/_support/contract_test.gd"
## D-064: segundo perigo novo do Reflexo, "Leque de Disparos". Da mesma origem `from` saem
## leque_count (3 a 5) disparos finos e rapidos, abertos em leque de leque_spread_deg graus
## centrado na direcao from -> to, igualmente espacados (angulos -spread/2 ... +spread/2).
## Cada disparo percorre |to - from| na sua direcao a leque_speed depois do aviso
## (leque_warn, N linhas no chao) e se comporta como um skillshot: encostar (distancia do
## trecho varrido pela frente ao jogador <= leque_width/2 + corpo) = ACERTO "projectile"
## (D-025). O leque inteiro e UM perigo (um id): resolve UMA vez (o primeiro disparo que
## encosta = acerto; nenhum encosta ate o fim = desvio). Entre dois disparos vizinhos ha
## uma brecha onde o corpo do heroi cabe com folga na distancia do jogador.
## Contrato: tests/CONTRATO_perigos_reflexo.md (secao Leque).

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const Rastro = preload("res://tests/_support/rastro_jogador.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const TYPE: String = "leque"
const FIELDS: PackedStringArray = ["leque_warn", "leque_speed", "leque_width", "leque_count", "leque_spread_deg"]
const MODE_METHODS: PackedStringArray = ["get_player", "get_params", "fire_skill", "get_active_skills", "get_stats", "get_state"]
const MIN_COUNT: int = 3
const MAX_COUNT: int = 5
const RESOLVE_MARGIN: float = 2.0
## Comprimento alem do jogador nas linhas de teste (como LINE_OVERSHOOT).
const OVERSHOOT: float = 6.0
## Tolerancias do telegrafo: paralelo (|cos|) e distancia do centro da faixa ao eixo.
const PARALLEL_COS: float = 0.995
const AXIS_TOL: float = 0.05


func before_each() -> void:
	super()
	Log.clear_buffer()


# --- helpers --------------------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _body() -> float:
	return Player.BODY_RADIUS


func _p(elo: String, f: String) -> float:
	var e: Resource = Perigos.entry(Perigos.DATA, elo)
	if e == null:
		fail_test("contrato: reflexo.tres sem entrada para %s" % elo)
		return NAN
	return num(e, f)


func _fields_ok(elo: String) -> bool:
	var e: Resource = Perigos.entry(Perigos.DATA, elo)
	for f: String in FIELDS:
		if e == null or not (f in e):
			fail_test("contrato: reflexo.tres/%s sem %s" % [elo, f])
			return false
	if is_nan(Perigos.spawn_distance()):
		fail_test("contrato: reflexo_mode.gd precisa de SPAWN_DISTANCE")
		return false
	return true


## Segundos ate o leque de `from` a `to` terminar o trajeto (todos os disparos juntos).
func _travel(elo: String, from: Vector3, to: Vector3) -> float:
	return _p(elo, "leque_warn") + from.distance_to(to) / _p(elo, "leque_speed")


func _g(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _v3(v: Vector2) -> Vector3:
	return Vector3(v.x, 0.0, v.y)


## Direcoes (no chao) de cada disparo do leque de `from` para `to`.
func _dirs(elo: String, from: Vector3, to: Vector3) -> Array[Vector2]:
	var c: Vector2 = (_g(to) - _g(from)).normalized()
	var out: Array[Vector2] = []
	for a: float in Perigos.leque_angles(elo):
		out.append(c.rotated(a))
	return out


## Indice do disparo mais perto da direcao central (o central se N for impar).
func _center_index(elo: String) -> int:
	var angles: PackedFloat32Array = Perigos.leque_angles(elo)
	var best: int = 0
	for i: int in angles.size():
		if absf(angles[i]) < absf(angles[best]) - 1e-6:
			best = i
	return best


## Ponto na brecha entre os disparos `i` e o vizinho (i+1, ou i-1 se `i` for o ultimo),
## na bissetriz, a `radius` da origem.
func _gap_point(elo: String, from: Vector3, to: Vector3, i: int, radius: float) -> Vector3:
	var dirs: Array[Vector2] = _dirs(elo, from, to)
	var j: int = i + 1 if i + 1 < dirs.size() else i - 1
	var bis: Vector2 = (dirs[i] + dirs[j]).normalized()
	return _v3(_g(from) + bis * radius)


func _mode(cfg: Dictionary) -> Node:
	var elo: String = str(cfg.get("elo", "bronze"))
	if not _fields_ok(elo):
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
	if not need_method(p, "command_move"):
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


func _events_for(name: String, id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Log.find("reflexo", name):
		var d: Dictionary = e.get("data", {}) as Dictionary
		if int(d.get("id", -999)) == id:
			out.append(d)
	return out


func _event_for(name: String, id: int) -> Dictionary:
	var all: Array[Dictionary] = _events_for(name, id)
	return all[0] if not all.is_empty() else {}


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


## Faixas de telegrafo visiveis dentro de `n`: MeshInstance3D com BoxMesh e material
## translucido; devolve [{"dir": Vector2, "center": Vector2, "length": float}] do eixo mais
## comprido de cada faixa.
func _strips(n: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if not mi.is_visible_in_tree() or not (mi.mesh is BoxMesh):
			continue
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.get_active_material(0)
		if not (mat is BaseMaterial3D) or (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var b: Basis = mi.global_transform.basis
		var size: Vector3 = (mi.mesh as BoxMesh).size
		var axes: Array[Vector3] = [b.x * size.x, b.y * size.y, b.z * size.z]
		var long: Vector3 = axes[0]
		for a: Vector3 in axes:
			if a.length() > long.length():
				long = a
		var flat: Vector2 = Vector2(long.x, long.z)
		if flat.length() < 1e-4:
			continue
		out.append({"dir": flat.normalized(), "center": _g(mi.global_position), "length": flat.length()})
	return out


# --- dados ------------------------------------------------------------------------------

func test_dados_do_leque_por_elo() -> void:
	for elo: String in Rules.ELOS:
		var e: Resource = Perigos.entry(Perigos.DATA, elo)
		if e == null:
			fail_test("contrato: reflexo.tres sem %s" % elo)
			continue
		for f: String in FIELDS:
			if need_prop(e, f):
				assert_gt(float(e.get(f)), 0.0, "%s.%s > 0" % [elo, f])
		if need_prop(e, "leque_count"):
			var n: float = float(e.get("leque_count"))
			assert_eq(n, float(roundi(n)), "%s: leque_count e inteiro" % elo)
			assert_between(roundi(n), MIN_COUNT, MAX_COUNT, "%s: o leque tem de 3 a 5 disparos" % elo)
		if need_prop(e, "leque_spread_deg"):
			assert_lt(float(e.get("leque_spread_deg")), 180.0, "%s: o leque abre menos de 180 graus" % elo)
		if need_prop(e, "leque_width") and need_prop(e, "skillshot_width"):
			assert_lt(float(e.get("leque_width")), float(e.get("skillshot_width")),
				"%s: disparos finos (leque_width < skillshot_width)" % elo)
		if need_prop(e, "leque_speed") and need_prop(e, "skillshot_speed"):
			assert_true(float(e.get("leque_speed")) >= float(e.get("skillshot_speed")),
				"%s: disparos rapidos (leque_speed >= skillshot_speed)" % elo)


func test_dados_do_leque_ficam_mais_dificeis_com_o_elo() -> void:
	for i: int in range(1, Rules.ELOS.size()):
		var lo: String = Rules.ELOS[i - 1]
		var hi: String = Rules.ELOS[i]
		assert_true(_p(hi, "leque_warn") <= _p(lo, "leque_warn"), "leque_warn nao sobe de %s para %s" % [lo, hi])
		assert_true(_p(hi, "leque_speed") >= _p(lo, "leque_speed"), "leque_speed nao desce de %s para %s" % [lo, hi])


func test_brecha_entre_disparos_cabe_o_corpo() -> void:
	## Na distancia do jogador (SPAWN_DISTANCE da origem): brecha livre >= 2 x corpo x 1,2.
	var d: float = Perigos.spawn_distance()
	if is_nan(d):
		fail_test("contrato: reflexo_mode.gd precisa de SPAWN_DISTANCE")
		return
	var need: float = 2.0 * _body() * Perigos.LEQUE_GAP_FACTOR
	for elo: String in Rules.ELOS:
		var gap: float = Perigos.leque_gap(elo, d)
		if is_nan(gap):
			fail_test("contrato: reflexo.tres/%s sem os campos do leque" % elo)
			continue
		assert_true(gap >= need, "%s: brecha do leque a %.1f m = %.2f m, precisa >= %.2f m (2 x corpo x %.1f)" % [
			elo, d, gap, need, Perigos.LEQUE_GAP_FACTOR])


func test_leque_registrado_e_com_regra_de_escape() -> void:
	assert_true(Perigos.registered_types().has(TYPE), "ReflexoSkill.TYPES inclui \"leque\"")
	assert_true(Perigos.RULES.has(TYPE))


func test_leque_escapavel_andando_com_reacao_do_elo() -> void:
	## Regra de D-064 (tests/test_perigos_escapaveis.gd), pior caso = jogador em cima de um
	## disparo a SPAWN_DISTANCE: sai do corredor dele (leque_width/2 + corpo) para a brecha.
	if is_nan(Perigos.spawn_distance()):
		fail_test("contrato: reflexo_mode.gd precisa de SPAWN_DISTANCE")
		return
	for elo: String in Rules.ELOS:
		var need: float = Perigos.need(TYPE, elo, _body())
		var budget: float = Perigos.escape_budget(TYPE, elo, _body())
		if is_nan(need) or is_nan(budget):
			fail_test("contrato: reflexo.tres/%s sem os campos do leque" % elo)
			continue
		assert_true(budget >= need, "D-064 escapavel andando: " + Perigos.describe(TYPE, elo, _body()))


# --- disparo, aviso e visual ------------------------------------------------------------

func test_fire_skill_leque_loga_warn_e_mostra_n_linhas() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "player_pos": [12, 0, 12]})
	if m == null:
		return
	var from: Vector3 = Vector3(0, 0, 8)
	var to: Vector3 = Vector3(0, 0, -8)
	var id: int = _fire(m, from, to)
	assert_true(id >= 0, "fire_skill(\"leque\") devolve um id")
	if id < 0:
		return
	var n: int = roundi(_p(elo, "leque_count"))
	var w: Dictionary = _event_for("warn", id)
	assert_false(w.is_empty(), "log reflexo/warn do leque")
	assert_eq(str(w.get("type")), TYPE)
	assert_almost_eq(_v(w.get("from")), Vector2(0, 8), Vector2(0.01, 0.01))
	assert_almost_eq(_v(w.get("to")), Vector2(0, -8), Vector2(0.01, 0.01))
	assert_almost_eq(float(w.get("warn_s", -1.0)), _p(elo, "leque_warn"), 0.0001, "warn_s = leque_warn")
	assert_eq(int(w.get("count", -1)), n, "warn.count = leque_count")
	assert_eq(int(_stats(m).get("fired", -1)), 1, "o leque inteiro conta como 1 lancamento")
	var active: Array = m.call(&"get_active_skills") as Array
	assert_eq(active.size(), 1, "o leque e um perigo so (um id)")
	if active.size() != 1:
		return
	var node: Node3D = active[0] as Node3D
	assert_true(node != null and node.is_visible_in_tree(), "o leque aparece na tela")
	await wait_physics_frames(1)
	## Telegrafo: uma linha (faixa translucida) ao longo de cada disparo, nenhuma fora deles.
	var length: float = from.distance_to(to)
	var dirs: Array[Vector2] = _dirs(elo, from, to)
	var half: float = _p(elo, "leque_width") * 0.5 + AXIS_TOL
	var matched: Array[bool] = []
	matched.resize(dirs.size())
	matched.fill(false)
	var lines: int = 0
	for s: Dictionary in _strips(node):
		if float(s["length"]) < length * 0.5:
			continue  ## preenchimento ainda curto no comeco do aviso
		lines += 1
		var hit_any: bool = false
		for i: int in dirs.size():
			var a: Vector2 = _g(from)
			var b: Vector2 = a + dirs[i] * length
			if absf((s["dir"] as Vector2).dot(dirs[i])) >= PARALLEL_COS \
					and _dist_point_segment(s["center"] as Vector2, a, b) <= half:
				matched[i] = true
				hit_any = true
		assert_true(hit_any, "linha de telegrafo fora dos disparos do leque (dir %s, centro %s)" % [s["dir"], s["center"]])
	assert_gt(lines, 0, "o aviso do leque desenha linhas no chao")
	for i: int in dirs.size():
		assert_true(matched[i], "linha de telegrafo do disparo %d de %d (angulo %.1f graus)" % [
			i, n, rad_to_deg(Perigos.leque_angles(elo)[i])])


# --- acerto -----------------------------------------------------------------------------

func test_parado_no_disparo_central_toma_um_acerto_de_projetil() -> void:
	var elo: String = "ouro"
	if not _fields_ok(elo):
		return
	var d: float = Perigos.spawn_distance()
	var from: Vector3 = Vector3(0, 0, d)
	var to: Vector3 = Vector3(0, 0, -OVERSHOOT)
	var k: int = _center_index(elo)
	var me: Vector3 = _v3(_g(from) + _dirs(elo, from, to)[k] * d)
	var m: Node = await _mode({"elo": elo, "player_pos": [me.x, 0, me.z]})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: kinds.append(kind))
	var id: int = _fire(m, from, to)
	await _wait_resolved(m, 1, _travel(elo, from, to))
	## Espera o resto do trajeto: os outros disparos nao contam de novo.
	await wait_physics_frames(int(ceil(_travel(elo, from, to) * _tps())))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "parado em cima do disparo central: 1 acerto")
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds, ["projectile"] as Array[String], "o disparo do leque conta como projetil (D-025), uma vez")
	var hits: Array[Dictionary] = _events_for("hit", id)
	assert_eq(hits.size(), 1, "um log reflexo/hit para o leque")
	if hits.size() >= 1:
		assert_eq(str(hits[0].get("type")), TYPE)
		assert_eq(str(hits[0].get("kind")), "projectile")
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "o leque resolvido sai da lista")


func test_disparos_sobrepostos_acertam_uma_vez_so() -> void:
	## Perto da origem todos os disparos passam por cima do jogador: continua 1 acerto.
	var elo: String = "ouro"
	if not _fields_ok(elo):
		return
	var from: Vector3 = Vector3(0, 0, 0.6)
	var to: Vector3 = Vector3(0, 0, -12)
	var m: Node = await _mode({"elo": elo, "max_hits": 100})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: kinds.append(kind))
	var id: int = _fire(m, from, to)
	await _wait_resolved(m, 1, _travel(elo, from, to))
	await wait_physics_frames(int(ceil(_travel(elo, from, to) * _tps())))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "varios disparos em cima do jogador: um acerto so")
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds.size(), 1, "take_hit uma vez so")
	assert_eq(_events_for("hit", id).size(), 1, "um log reflexo/hit so")


# --- desvio -----------------------------------------------------------------------------

func test_passo_para_a_brecha_desvia() -> void:
	var elo: String = "ferro"
	if not _fields_ok(elo):
		return
	var d: float = Perigos.spawn_distance()
	var from: Vector3 = Vector3(0, 0, d)
	var to: Vector3 = Vector3(0, 0, -OVERSHOOT)
	var k: int = _center_index(elo)
	var me: Vector3 = _v3(_g(from) + _dirs(elo, from, to)[k] * d)
	var m: Node = await _mode({"elo": elo, "player_pos": [me.x, 0, me.z]})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var id: int = _fire(m, from, to)
	await wait_physics_frames(1)
	p.call(&"command_move", _gap_point(elo, from, to, k, d))
	await _wait_resolved(m, 1, _travel(elo, from, to))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "passo de lado para a brecha: desviou do leque")
	assert_eq(int(s.get("hit", -1)), 0)
	var dd: Dictionary = _event_for("dodge", id)
	assert_false(dd.is_empty(), "log reflexo/dodge")
	assert_eq(str(dd.get("type")), TYPE)
	assert_gt(float(dd.get("reaction_ms", -1.0)), 0.0, "reacao registrada")


func test_parado_na_brecha_desvia() -> void:
	## A brecha e segura de verdade: quem ja esta no meio dela nao toma acerto.
	var elo: String = "desafiante"
	if not _fields_ok(elo):
		return
	var d: float = Perigos.spawn_distance()
	var from: Vector3 = Vector3(0, 0, d)
	var to: Vector3 = Vector3(0, 0, -OVERSHOOT)
	var gap: Vector3 = _gap_point(elo, from, to, _center_index(elo), d)
	var m: Node = await _mode({"elo": elo, "player_pos": [gap.x, 0, gap.z]})
	if m == null:
		return
	_fire(m, from, to)
	await _wait_resolved(m, 1, _travel(elo, from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "parado no meio da brecha: desvio")
	assert_eq(int(_stats(m).get("hit", -1)), 0)


func test_sair_do_leque_pelo_lado_desvia() -> void:
	var elo: String = "ferro"
	if not _fields_ok(elo):
		return
	var d: float = Perigos.spawn_distance()
	var from: Vector3 = Vector3(0, 0, d)
	var to: Vector3 = Vector3(0, 0, -OVERSHOOT)
	var dirs: Array[Vector2] = _dirs(elo, from, to)
	var last: Vector2 = dirs[dirs.size() - 1]
	var center: Vector2 = (_g(to) - _g(from)).normalized()
	var out: Vector2 = Vector2(-last.y, last.x)
	if out.dot(last - center) < 0.0:
		out = -out
	var me: Vector3 = _v3(_g(from) + last * d)
	var m: Node = await _mode({"elo": elo, "player_pos": [me.x, 0, me.z]})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	_fire(m, from, to)
	await wait_physics_frames(1)
	p.call(&"command_move", me + _v3(out) * 30.0)
	await _wait_resolved(m, 1, _travel(elo, from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "em cima do disparo da ponta, saiu para fora do leque: desvio")
	assert_eq(int(_stats(m).get("hit", -1)), 0)


func test_leque_longe_e_desvio_e_so_resolve_no_fim() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, -14]})
	if m == null:
		return
	var from: Vector3 = Vector3(0, 0, 0)
	var to: Vector3 = Vector3(0, 0, 8)
	_fire(m, from, to)
	await wait_physics_frames(int(_travel(elo, from, to) * _tps() * 0.8))
	assert_eq(_resolved(m), 0, "o leque so termina quando os disparos chegam ao fim")
	await _wait_resolved(m, 1, _travel(elo, from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1)
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0)


func _bot_escape(elo: String) -> void:
	if not _fields_ok(elo):
		return
	var d: float = Perigos.spawn_distance()
	## Pior caso da mira automatica: jogador em cima do disparo central, a SPAWN_DISTANCE.
	var from: Vector3 = Vector3(0, 0, d)
	var to: Vector3 = Vector3(0, 0, -OVERSHOOT)
	var k: int = _center_index(elo)
	var me: Vector3 = _v3(_g(from) + _dirs(elo, from, to)[k] * d)
	var m: Node = await _mode({"elo": elo, "player_pos": [me.x, 0, me.z]})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	_fire(m, from, to)
	await wait_physics_frames(int(ceil(float(Perigos.REACTION_S[elo]) * _tps())))
	p.call(&"command_move", _gap_point(elo, from, to, k, d))
	await _wait_resolved(m, 1, _travel(elo, from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "%s: robo com a reacao do elo passa para a brecha (%s)" % [
		elo, Perigos.describe(TYPE, elo, _body())])


func test_robo_escapa_do_leque_no_ferro() -> void:
	await _bot_escape("ferro")


func test_robo_escapa_do_leque_no_desafiante() -> void:
	await _bot_escape("desafiante")


# --- pool -------------------------------------------------------------------------------

func test_leques_usam_pool_sem_crescer_nos() -> void:
	var elo: String = "desafiante"
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, -14]})
	if m == null:
		return
	var batch: int = 4
	var resolved: int = 0
	var baseline: int = -1
	for round_i: int in 3:
		for i: int in batch:
			var x: float = -6.0 + float(i) * 4.0
			_fire(m, Vector3(x, 0, 0), Vector3(x, 0, 8))
		resolved += batch
		await _wait_resolved(m, resolved, _travel(elo, Vector3(0, 0, 0), Vector3(0, 0, 8)))
		assert_eq(_resolved(m), resolved, "rodada %d resolvida" % round_i)
		var count: int = _count_nodes(m)
		if baseline < 0:
			baseline = count
		else:
			assert_true(count <= baseline, "nos depois de %d leques (%d) <= depois de %d (%d)" % [resolved, count, batch, baseline])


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


func test_auto_inclui_o_leque_sempre_e_mira_no_jogador() -> void:
	var types: PackedStringArray = Perigos.registered_types()
	var n: int = types.size()
	assert_true(types.has(TYPE), "ReflexoSkill.TYPES inclui \"leque\"")
	var warns: Array[Dictionary] = await _auto_warns(-1, int((1.5 + 0.2 * 3.0 * float(ReflexoSkill.TYPES.size())) * _tps()))
	assert_true(warns.size() >= 3 * n, "muitos lancamentos (%d)" % warns.size())
	if warns.size() < 3 * n or n == 0:
		return
	## Saco embaralhado: cada bloco de N lancamentos (N = tipos registrados) tem cada tipo uma vez.
	for block: int in 3:
		var seen: Dictionary = {}
		for i: int in range(block * n, block * n + n):
			seen[str(warns[i].get("type"))] = true
		for t: String in types:
			assert_true(seen.has(t), "bloco %d de %d lancamentos tem %s" % [block, n, t])
	var d: float = Perigos.spawn_distance()
	var leques: int = 0
	for w: Dictionary in warns:
		if str(w.get("type")) != TYPE:
			continue
		leques += 1
		var from: Vector2 = _v(w.get("from"))
		var to: Vector2 = _v(w.get("to"))
		var me: Vector2 = w.get("player", Vector2.ZERO) as Vector2
		assert_true(_dist_point_segment(me, from, to) <= _p("diamante", "leque_width") * 0.5 + 0.01,
			"leque automatico: a direcao central passa pelo jogador")
		assert_true(from.distance_to(me) >= d - 0.01, "leque automatico sai a pelo menos SPAWN_DISTANCE (%.2f)" % from.distance_to(me))
		assert_eq(int(w.get("count", -1)), roundi(_p("diamante", "leque_count")), "warn.count = leque_count")
	assert_gt(leques, 0)


func test_auto_com_seed_e_deterministico_com_leque() -> void:
	var frames: int = int(2.0 * _tps())
	var a: Array[Dictionary] = await _auto_warns(11, frames)
	Log.clear_buffer()
	var b: Array[Dictionary] = await _auto_warns(11, frames)
	assert_true(a.size() >= 8, "lancamentos na 1a partida (%d)" % a.size())
	assert_eq(a.size(), b.size(), "mesma seed: mesmo numero de lancamentos")
	var leques: int = 0
	for i: int in mini(a.size(), b.size()):
		if str(a[i].get("type")) == TYPE:
			leques += 1
		assert_eq(str(a[i].get("type")), str(b[i].get("type")), "lancamento %d: mesmo tipo" % i)
		assert_almost_eq(_v(a[i].get("from")), _v(b[i].get("from")), Vector2(0.001, 0.001), "lancamento %d: mesmo from" % i)
		assert_almost_eq(_v(a[i].get("to")), _v(b[i].get("to")), Vector2(0.001, 0.001), "lancamento %d: mesmo to" % i)
	assert_gt(leques, 0, "a sequencia com seed inclui o leque")
