extends "res://tests/_support/contract_test.gd"
## D-064: terceiro perigo novo do Reflexo, "Orbe Pesado". Um orbe largo (orbe_radius, bem
## maior que a bolha), lento e bem visivel aparece em `from` com um aviso claro (orbe_warn,
## corredor largo no chao) e depois viaja em linha reta ate `to` a orbe_speed. Encostar
## (distancia centro-jogador <= orbe_radius + corpo, varrendo o trecho do frame) = ACERTO
## "projectile" (D-025), uma vez so, e EMPURRA o jogador orbe_knockback metros na direcao
## de viagem do orbe (from -> to). Chegar a `to` sem encostar = desvio. Entra sempre no
## sorteio automatico (saco com todos os tipos), saindo da borda e passando pelo jogador.
## Contrato: tests/CONTRATO_perigos_reflexo.md (secao Orbe).

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const Rastro = preload("res://tests/_support/rastro_jogador.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const TYPE: String = "orbe"
const FIELDS: PackedStringArray = ["orbe_warn", "orbe_speed", "orbe_radius", "orbe_knockback"]
## Campos que precisam ser > 0 (o empurrao pode ser 0).
const POSITIVE: PackedStringArray = ["orbe_warn", "orbe_speed", "orbe_radius"]
const MODE_METHODS: PackedStringArray = ["get_player", "get_params", "fire_skill", "get_active_skills", "get_stats", "get_state"]
const RESOLVE_MARGIN: float = 2.0
const POS_TOL: float = 0.3
## Largo: orbe_radius >= WIDE_FACTOR x bolha_radius.
const WIDE_FACTOR: float = 1.5
## Empurrao "um pouco": orbe_knockback <= MAX_KNOCKBACK (m) e <= orbe_radius.
const MAX_KNOCKBACK: float = 2.0
## Frames ate o empurrao terminar (pode ser instantaneo ou curto).
const KNOCKBACK_FRAMES: int = 15
const KNOCKBACK_TOL: float = 0.2
## Visual distinto do vermelho inimigo das linhas: distancia RGB minima ao TIME_INIMIGO.
const MIN_COLOR_DISTANCE: float = 0.25
## Telegrafo: corredor paralelo ao caminho, pelo menos 90% da largura do orbe.
const PARALLEL_COS: float = 0.995
const CORRIDOR_FACTOR: float = 0.9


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


## Segundos ate o orbe de `from` a `to` terminar o trajeto.
func _travel(elo: String, from: Vector3, to: Vector3) -> float:
	return _p(elo, "orbe_warn") + from.distance_to(to) / _p(elo, "orbe_speed")


func _mode(cfg: Dictionary) -> Node:
	## Sem os campos do orbe os tempos viram NAN (espera infinita): falha ja.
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
	for meth: String in ["command_move", "apply_augment"]:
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


func _ground(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _material(mi: MeshInstance3D) -> BaseMaterial3D:
	var mat: Material = mi.material_override
	if mat == null:
		mat = mi.get_active_material(0)
	return mat as BaseMaterial3D


func _translucent(mi: MeshInstance3D) -> bool:
	var mat: BaseMaterial3D = _material(mi)
	return mat != null and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED


## O orbe: a maior esfera (SphereMesh) visivel e translucida dentro de `n`.
func _orb_mesh(n: Node) -> MeshInstance3D:
	var best: MeshInstance3D = null
	var best_r: float = -1.0
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if not mi.is_visible_in_tree() or not (mi.mesh is SphereMesh) or not _translucent(mi):
			continue
		var r: float = _sphere_radius(mi)
		if r > best_r:
			best_r = r
			best = mi
	return best


func _sphere_radius(mi: MeshInstance3D) -> float:
	return mi.global_transform.basis.get_scale().x * (mi.mesh as SphereMesh).radius


## Faixas de telegrafo visiveis (BoxMesh translucido): [{"dir", "length", "width"}] com o
## eixo horizontal mais comprido (dir/length) e o outro eixo horizontal (width).
func _strips(n: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if not mi.is_visible_in_tree() or not (mi.mesh is BoxMesh) or not _translucent(mi):
			continue
		var b: Basis = mi.global_transform.basis
		var size: Vector3 = (mi.mesh as BoxMesh).size
		var flats: Array[Vector2] = []
		for a: Vector3 in [b.x * size.x, b.y * size.y, b.z * size.z]:
			if absf(a.y) < 0.5 * a.length():
				flats.append(Vector2(a.x, a.z))
		if flats.size() < 2:
			continue
		flats.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.length() > y.length())
		if flats[0].length() < 1e-4:
			continue
		out.append({"dir": flats[0].normalized(), "length": flats[0].length(), "width": flats[1].length()})
	return out


# --- dados ------------------------------------------------------------------------------

func test_dados_do_orbe_por_elo() -> void:
	for elo: String in Rules.ELOS:
		var e: Resource = Perigos.entry(Perigos.DATA, elo)
		if e == null:
			fail_test("contrato: reflexo.tres sem %s" % elo)
			continue
		for f: String in POSITIVE:
			if need_prop(e, f):
				assert_gt(float(e.get(f)), 0.0, "%s.%s > 0" % [elo, f])
		if need_prop(e, "orbe_knockback"):
			var k: float = float(e.get("orbe_knockback"))
			assert_true(k >= 0.0, "%s: orbe_knockback >= 0" % elo)
			assert_true(k <= MAX_KNOCKBACK, "%s: empurra so um pouco (orbe_knockback <= %.1f m)" % [elo, MAX_KNOCKBACK])
			if "orbe_radius" in e:
				assert_true(k <= float(e.get("orbe_radius")), "%s: orbe_knockback <= orbe_radius" % elo)
		if need_prop(e, "orbe_radius") and need_prop(e, "bolha_radius"):
			assert_true(float(e.get("orbe_radius")) >= WIDE_FACTOR * float(e.get("bolha_radius")),
				"%s: orbe largo (orbe_radius >= %.1f x bolha_radius)" % [elo, WIDE_FACTOR])
		if need_prop(e, "orbe_speed") and need_prop(e, "skillshot_speed"):
			assert_lt(float(e.get("orbe_speed")), float(e.get("skillshot_speed")) * 0.5,
				"%s: orbe lento (menos da metade da velocidade do skillshot)" % elo)
		if need_prop(e, "orbe_warn") and need_prop(e, "bolha_warn"):
			assert_true(float(e.get("orbe_warn")) >= float(e.get("bolha_warn")),
				"%s: aviso claro (orbe_warn >= bolha_warn)" % elo)


func test_dados_do_orbe_ficam_mais_dificeis_com_o_elo() -> void:
	for i: int in range(1, Rules.ELOS.size()):
		var lo: String = Rules.ELOS[i - 1]
		var hi: String = Rules.ELOS[i]
		assert_true(_p(hi, "orbe_warn") <= _p(lo, "orbe_warn"), "orbe_warn nao sobe de %s para %s" % [lo, hi])
		assert_true(_p(hi, "orbe_speed") >= _p(lo, "orbe_speed"), "orbe_speed nao desce de %s para %s" % [lo, hi])


func test_orbe_registrado_e_com_regra_de_escape() -> void:
	assert_true(Perigos.registered_types().has(TYPE), "ReflexoSkill.TYPES inclui \"orbe\"")
	assert_true(Perigos.RULES.has(TYPE))


func test_orbe_escapavel_andando_com_reacao_do_elo() -> void:
	## Regra de D-064 (tests/test_perigos_escapaveis.gd), pior caso = caminho centrado no
	## jogador: anda de lado orbe_radius + corpo antes do contato.
	if is_nan(Perigos.spawn_distance()):
		fail_test("contrato: reflexo_mode.gd precisa de SPAWN_DISTANCE")
		return
	for elo: String in Rules.ELOS:
		var need: float = Perigos.need(TYPE, elo, _body())
		var budget: float = Perigos.escape_budget(TYPE, elo, _body())
		if is_nan(need) or is_nan(budget):
			fail_test("contrato: reflexo.tres/%s sem os campos do orbe" % elo)
			continue
		assert_true(budget >= need, "D-064 escapavel andando: " + Perigos.describe(TYPE, elo, _body()))


# --- disparo, aviso e visual ------------------------------------------------------------

func test_fire_skill_orbe_loga_warn_e_mostra_orbe_largo_translucido() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, 14]})
	if m == null:
		return
	var from: Vector3 = Vector3(-10, 0, 0)
	var to: Vector3 = Vector3(10, 0, 0)
	var id: int = _fire(m, from, to)
	assert_true(id >= 0, "fire_skill(\"orbe\") devolve um id")
	if id < 0:
		return
	var w: Dictionary = _event_for("warn", id)
	assert_false(w.is_empty(), "log reflexo/warn do orbe")
	assert_eq(str(w.get("type")), TYPE)
	assert_almost_eq(_v(w.get("from")), Vector2(-10, 0), Vector2(0.01, 0.01))
	assert_almost_eq(_v(w.get("to")), Vector2(10, 0), Vector2(0.01, 0.01))
	assert_almost_eq(float(w.get("warn_s", -1.0)), _p(elo, "orbe_warn"), 0.0001, "warn_s = orbe_warn")
	assert_eq(int(_stats(m).get("fired", -1)), 1)
	var active: Array = m.call(&"get_active_skills") as Array
	assert_eq(active.size(), 1, "o orbe e um perigo so (um id)")
	if active.size() != 1:
		return
	var node: Node3D = active[0] as Node3D
	assert_true(node != null and node.is_visible_in_tree(), "o orbe aparece na tela")
	await wait_physics_frames(1)
	var orb: MeshInstance3D = _orb_mesh(node)
	assert_not_null(orb, "visual: esfera (SphereMesh) visivel com material translucido")
	if orb == null:
		return
	var expected_r: float = _p(elo, "orbe_radius")
	assert_almost_eq(_sphere_radius(orb), expected_r, 0.05 * expected_r + 0.01, "o orbe tem o raio de orbe_radius")
	## Distinto do vermelho inimigo das linhas (skillshot/avanco).
	var mat: BaseMaterial3D = _material(orb)
	var c: Color = mat.albedo_color
	var red: Color = Palette.TIME_INIMIGO
	var dist: float = Vector3(c.r - red.r, c.g - red.g, c.b - red.b).length()
	assert_true(dist >= MIN_COLOR_DISTANCE,
		"a cor do orbe (%s) e distinta do vermelho inimigo (distancia RGB %.2f >= %.2f)" % [c, dist, MIN_COLOR_DISTANCE])
	## Durante o aviso o orbe ja aparece, parado em `from`.
	assert_almost_eq(_ground(orb.global_position), _ground(from), Vector2(POS_TOL, POS_TOL), "no aviso o orbe esta em from")
	## Aviso claro: corredor no chao ao longo do caminho, da largura do orbe.
	var dir: Vector2 = _ground(to - from).normalized()
	var corridor: bool = false
	for s: Dictionary in _strips(node):
		if absf((s["dir"] as Vector2).dot(dir)) >= PARALLEL_COS \
				and float(s["width"]) >= 2.0 * expected_r * CORRIDOR_FACTOR:
			corridor = true
	assert_true(corridor, "o aviso do orbe desenha no chao um corredor do caminho com a largura do orbe (>= %.2f m)" % [
		2.0 * expected_r * CORRIDOR_FACTOR])
	## Depois do aviso ele viaja de from para to a orbe_speed.
	var t: float = 0.5
	await wait_physics_frames(int(ceil((_p(elo, "orbe_warn") + t) * _tps())))
	var expect: Vector3 = from + (to - from).normalized() * _p(elo, "orbe_speed") * t
	assert_almost_eq(_ground(orb.global_position), _ground(expect),
		Vector2(POS_TOL + _p(elo, "orbe_speed") * 2.0 * _frame_s(), POS_TOL),
		"o orbe anda em linha de from para to a orbe_speed")


# --- acerto e empurrao ------------------------------------------------------------------

func test_parado_no_caminho_toma_um_acerto_de_projetil_e_e_empurrado() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: kinds.append(kind))
	var from: Vector3 = Vector3(-10, 0, 0)
	var to: Vector3 = Vector3(6, 0, 0)
	var start: Vector3 = p.global_position
	var id: int = _fire(m, from, to)
	await wait_until(func() -> bool: return _resolved(m) >= 1, _travel(elo, from, to) + RESOLVE_MARGIN)
	await wait_physics_frames(KNOCKBACK_FRAMES)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "parado no caminho do orbe: acerto")
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds, ["projectile"] as Array[String], "o orbe conta como projetil (D-025), uma vez")
	var hits: Array[Dictionary] = _events_for("hit", id)
	assert_eq(hits.size(), 1, "um log reflexo/hit para o orbe")
	if hits.size() >= 1:
		assert_eq(str(hits[0].get("type")), TYPE)
		assert_eq(str(hits[0].get("kind")), "projectile")
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "o orbe resolvido sai da lista")
	## Empurrao: orbe_knockback metros na direcao de viagem (from -> to), no chao.
	var k: float = _p(elo, "orbe_knockback")
	var moved: Vector2 = _ground(p.global_position - start)
	assert_almost_eq(moved, Vector2(k, 0.0), Vector2(KNOCKBACK_TOL, KNOCKBACK_TOL),
		"empurrado orbe_knockback (%.2f m) na direcao do orbe; andou %s" % [k, moved])
	## Espera o resto do trajeto: nada conta de novo.
	await wait_physics_frames(int(ceil(_travel(elo, from, to) * _tps())))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "um acerto so")
	assert_eq(kinds.size(), 1, "take_hit uma vez so")


func test_escudo_bloqueia_o_orbe_sem_empurrao() -> void:
	## D-060: carga de escudo absorve o acerto; o orbe bloqueado tambem nao empurra.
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
	var start: Vector3 = p.global_position
	var from: Vector3 = Vector3(-10, 0, 0)
	var to: Vector3 = Vector3(6, 0, 0)
	_fire(m, from, to)
	await _wait_resolved(m, 1, _travel(elo, from, to))
	await wait_physics_frames(KNOCKBACK_FRAMES)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("blocked", -1)), 1, "escudo absorveu o orbe")
	assert_eq(int(s.get("hit", -1)), 0)
	assert_almost_eq(_ground(p.global_position), _ground(start), Vector2(KNOCKBACK_TOL, KNOCKBACK_TOL),
		"bloqueado: sem empurrao")


# --- desvio -----------------------------------------------------------------------------

func test_andar_de_lado_desvia() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var from: Vector3 = Vector3(-10, 0, 0)
	var to: Vector3 = Vector3(6, 0, 0)
	var id: int = _fire(m, from, to)
	await wait_physics_frames(1)
	p.call(&"command_move", Vector3(0, 0, _p(elo, "orbe_radius") + _body() + 3.0))
	await _wait_resolved(m, 1, _travel(elo, from, to))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "andou de lado: desviou do orbe")
	assert_eq(int(s.get("hit", -1)), 0)
	var d: Dictionary = _event_for("dodge", id)
	assert_false(d.is_empty(), "log reflexo/dodge")
	assert_eq(str(d.get("type")), TYPE)
	assert_gt(float(d.get("reaction_ms", -1.0)), 0.0, "reacao registrada")


func test_orbe_longe_e_desvio_e_so_resolve_em_to() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var off: float = _p(elo, "orbe_radius") + _body() + 1.0
	var from: Vector3 = Vector3(-6, 0, off)
	var to: Vector3 = Vector3(6, 0, off)
	_fire(m, from, to)
	await wait_physics_frames(int(_travel(elo, from, to) * _tps() * 0.8))
	assert_eq(_resolved(m), 0, "o orbe so termina ao chegar em to")
	await _wait_resolved(m, 1, _travel(elo, from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1)
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0)


func _bot_escape(elo: String) -> void:
	if not _fields_ok(elo):
		return
	var d: float = Perigos.spawn_distance()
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
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "%s: robo com a reacao do elo escapa do orbe (%s)" % [
		elo, Perigos.describe(TYPE, elo, _body())])


func test_robo_escapa_do_orbe_no_ferro() -> void:
	await _bot_escape("ferro")


func test_robo_escapa_do_orbe_no_desafiante() -> void:
	await _bot_escape("desafiante")


# --- pool -------------------------------------------------------------------------------

func test_orbes_usam_pool_sem_crescer_nos() -> void:
	var elo: String = "desafiante"
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, -14]})
	if m == null:
		return
	var batch: int = 3
	var resolved: int = 0
	var baseline: int = -1
	for round_i: int in 3:
		for i: int in batch:
			var x: float = -8.0 + float(i) * 8.0
			_fire(m, Vector3(x, 0, 0), Vector3(x, 0, 8))
		resolved += batch
		await _wait_resolved(m, resolved, _travel(elo, Vector3(0, 0, 0), Vector3(0, 0, 8)))
		assert_eq(_resolved(m), resolved, "rodada %d resolvida" % round_i)
		var count: int = _count_nodes(m)
		if baseline < 0:
			baseline = count
		else:
			assert_true(count <= baseline, "nos depois de %d orbes (%d) <= depois de %d (%d)" % [resolved, count, batch, baseline])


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


func test_auto_inclui_o_orbe_sempre_e_mira_no_jogador() -> void:
	var types: PackedStringArray = Perigos.registered_types()
	var n: int = types.size()
	assert_true(types.has(TYPE), "ReflexoSkill.TYPES inclui \"orbe\"")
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
	var orbes: int = 0
	for w: Dictionary in warns:
		if str(w.get("type")) != TYPE:
			continue
		orbes += 1
		var from: Vector2 = _v(w.get("from"))
		var to: Vector2 = _v(w.get("to"))
		var me: Vector2 = w.get("player", Vector2.ZERO) as Vector2
		assert_true(_dist_point_segment(me, from, to) <= _p("diamante", "orbe_radius") + 0.01,
			"orbe automatico passa pelo jogador")
		assert_true(from.distance_to(me) >= d - 0.01, "orbe automatico sai a pelo menos SPAWN_DISTANCE (%.2f)" % from.distance_to(me))
	assert_gt(orbes, 0)


func test_auto_com_seed_e_deterministico_com_orbe() -> void:
	var frames: int = int(2.5 * _tps())
	var a: Array[Dictionary] = await _auto_warns(13, frames)
	Log.clear_buffer()
	var b: Array[Dictionary] = await _auto_warns(13, frames)
	assert_true(a.size() >= 10, "lancamentos na 1a partida (%d)" % a.size())
	assert_eq(a.size(), b.size(), "mesma seed: mesmo numero de lancamentos")
	var orbes: int = 0
	for i: int in mini(a.size(), b.size()):
		if str(a[i].get("type")) == TYPE:
			orbes += 1
		assert_eq(str(a[i].get("type")), str(b[i].get("type")), "lancamento %d: mesmo tipo" % i)
		assert_almost_eq(_v(a[i].get("from")), _v(b[i].get("from")), Vector2(0.001, 0.001), "lancamento %d: mesmo from" % i)
		assert_almost_eq(_v(a[i].get("to")), _v(b[i].get("to")), Vector2(0.001, 0.001), "lancamento %d: mesmo to" % i)
	assert_gt(orbes, 0, "a sequencia com seed inclui o orbe")
