extends "res://tests/_support/contract_test.gd"
## D-064: quinto perigo novo do Reflexo, "Varredura em Cone". Uma cunha (setor circular) sai
## de um vertice (`from` do fire_skill) na direcao `from -> to`, com abertura cone_angle_deg
## (total; meia abertura de cada lado do eixo) e alcance cone_range. O aviso (cone_warn) mostra
## a cunha no chao, que se enche do vertice ate o alcance; no fim do aviso a varredura bate
## de uma vez (instantanea, como o circulo, mas em cunha).
## Acerto = o corpo do jogador (raio corpo) encosta na cunha no quadro da batida (distancia do
## centro do jogador a cunha <= corpo). ACERTO "ability" (D-025), uma vez so. Fora da abertura
## ou alem do alcance (corpo inteiro fora) = desvio, resolvido no quadro da batida.
## Mira automatica: vertice a CONE_ORIGIN_DISTANCE (constante de reflexo_mode.gd) do jogador,
## jogador dentro da cunha. Contrato: tests/CONTRATO_perigos_reflexo.md (secao Cone).

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const Rastro = preload("res://tests/_support/rastro_jogador.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const TYPE: String = "cone"
const FIELDS: PackedStringArray = ["cone_warn", "cone_range", "cone_angle_deg"]
const MODE_METHODS: PackedStringArray = ["get_player", "get_params", "fire_skill", "get_active_skills", "get_stats", "get_state"]
const RESOLVE_MARGIN: float = 2.0
## Abertura maxima (graus).
const MAX_ANGLE_DEG: float = 120.0
## Tolerancia do instante da batida (quadros de fisica).
const HIT_FRAME_TOL: int = 2
## Folga para "corpo inteiro fora" nos testes de desvio (m).
const SAFE_GAP: float = 0.3
## Visual: vertices da malha da cunha ficam a no maximo isto da cunha (m).
const WEDGE_TOL: float = 0.2
## Visual: tolerancia angular da abertura desenhada (graus).
const ANGLE_TOL_DEG: float = 4.0
## Visual: a malha da cunha vai ate o alcance (fracao).
const REACH_FRACTION: float = 0.95
## Visual: o preenchimento cresce pelo menos isto (m) entre 25% e 80% do aviso.
const FILL_GROWTH: float = 0.1
## Cunha vermelho inimigo: distancia RGB maxima ao Palette.TIME_INIMIGO.
const MAX_RED_DISTANCE: float = 0.35
## Para onde o robo anda: bem longe.
const FAR: float = 30.0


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
	return true


func _origin_ok() -> bool:
	var d: float = Perigos.cone_origin_distance()
	if is_nan(d):
		fail_test("contrato: reflexo_mode.gd precisa da constante CONE_ORIGIN_DISTANCE (vertice do cone na mira automatica)")
		return false
	return true


func _half(elo: String) -> float:
	return Perigos.cone_half_angle(elo)


func _mode(cfg: Dictionary) -> Node:
	## Sem os campos do cone os tempos viram NAN (espera infinita): falha ja.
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


## Dispara um cone de modo que o jogador (na origem do mundo) fique na posicao local `q` da
## cunha: eixo = +x do mundo, vertice em (-q.x, 0, -q.y). `to` so da a direcao.
func _fire_local(m: Node, q: Vector2) -> int:
	var apex: Vector3 = Vector3(-q.x, 0.0, -q.y)
	return int(m.call(&"fire_skill", TYPE, apex, apex + Vector3(10, 0, 0)))


func _wait_resolved(m: Node, count: int, seconds: float) -> void:
	await wait_until(func() -> bool: return _resolved(m) >= count, seconds + RESOLVE_MARGIN)
	await wait_physics_frames(2)


## Entradas completas do Log (com "frame") de reflexo/<name> para o id.
func _entries_for(name: String, id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Log.find("reflexo", name):
		var d: Dictionary = e.get("data", {}) as Dictionary
		if int(d.get("id", -999)) == id:
			out.append(e)
	return out


func _event_for(name: String, id: int) -> Dictionary:
	var all: Array[Dictionary] = _entries_for(name, id)
	return all[0].get("data", {}) as Dictionary if not all.is_empty() else {}


func _v(a: Variant) -> Vector2:
	var arr: Array = a as Array
	if arr == null or arr.size() < 2:
		return Vector2(INF, INF)
	return Vector2(float(arr[0]), float(arr[1]))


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


func _red(mi: MeshInstance3D) -> float:
	var mat: BaseMaterial3D = _material(mi)
	if mat == null:
		return INF
	var c: Color = mat.albedo_color
	var red: Color = Palette.TIME_INIMIGO
	return Vector3(c.r - red.r, c.g - red.g, c.b - red.b).length()


## Vertices da malha no mundo (chao, x/z), de todas as superficies.
func _world_vertices(mi: MeshInstance3D) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	if mi.mesh == null:
		return out
	var xf: Transform3D = mi.global_transform
	for s: int in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		if arrays.size() <= Mesh.ARRAY_VERTEX or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			out.append(_ground(xf * v))
	return out


## Malhas visiveis dentro de `n` cuja geometria cabe na cunha (com WEDGE_TOL):
## [{"mi", "reach" (maior distancia ao vertice), "angle" (maior desvio angular do eixo, rad)}].
func _wedge_meshes(n: Node, apex: Vector2, axis: Vector2, half: float, reach: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		var verts: PackedVector2Array = _world_vertices(mi)
		if verts.size() < 3:
			continue
		var inside: bool = true
		var far: float = 0.0
		var ang: float = 0.0
		for p: Vector2 in verts:
			if Perigos.cone_distance(p, apex, axis, half, reach) > WEDGE_TOL:
				inside = false
				break
			var v: Vector2 = p - apex
			far = maxf(far, v.length())
			if v.length() > 0.5:
				ang = maxf(ang, absf(axis.angle_to(v)))
		if inside:
			out.append({"mi": mi, "reach": far, "angle": ang})
	return out


# --- dados ------------------------------------------------------------------------------

func test_dados_do_cone_por_elo() -> void:
	if not _origin_ok():
		return
	var d: float = Perigos.cone_origin_distance()
	assert_gt(d, 0.0, "CONE_ORIGIN_DISTANCE > 0")
	for elo: String in Rules.ELOS:
		var e: Resource = Perigos.entry(Perigos.DATA, elo)
		if e == null:
			fail_test("contrato: reflexo.tres sem %s" % elo)
			continue
		for f: String in FIELDS:
			if need_prop(e, f):
				assert_gt(float(e.get(f)), 0.0, "%s.%s > 0" % [elo, f])
		if need_prop(e, "cone_angle_deg"):
			assert_true(float(e.get("cone_angle_deg")) <= MAX_ANGLE_DEG,
				"%s: cone_angle_deg <= %.0f (%.1f)" % [elo, MAX_ANGLE_DEG, float(e.get("cone_angle_deg"))])
		if need_prop(e, "cone_range"):
			assert_gt(float(e.get("cone_range")), d,
				"%s: o alcance passa do jogador na mira automatica (cone_range > CONE_ORIGIN_DISTANCE %.2f)" % [elo, d])


func test_aviso_do_cone_nao_sobe_com_o_elo() -> void:
	for i: int in range(1, Rules.ELOS.size()):
		var lo: String = Rules.ELOS[i - 1]
		var hi: String = Rules.ELOS[i]
		assert_true(_p(hi, "cone_warn") <= _p(lo, "cone_warn"), "cone_warn nao sobe de %s para %s" % [lo, hi])


func test_cone_registrado_e_com_regra_de_escape() -> void:
	assert_true(Perigos.registered_types().has(TYPE), "ReflexoSkill.TYPES inclui \"cone\"")
	assert_true(Perigos.RULES.has(TYPE))
	_origin_ok()


func test_cone_escapavel_andando_com_reacao_do_elo() -> void:
	## Pior caso = jogador no eixo a CONE_ORIGIN_DISTANCE do vertice. Distancia de escape =
	## min(d * tan(meia) + corpo / cos(meia), cone_range - d + corpo).
	if not _origin_ok():
		return
	for elo: String in Rules.ELOS:
		var need: float = Perigos.need(TYPE, elo, _body())
		var budget: float = Perigos.escape_budget(TYPE, elo, _body())
		if is_nan(need) or is_nan(budget):
			fail_test("contrato: reflexo.tres/%s sem os campos do cone" % elo)
			continue
		assert_true(budget >= need, "D-064 escapavel andando: " + Perigos.describe(TYPE, elo, _body()))


# --- disparo, aviso e visual ------------------------------------------------------------

func test_fire_skill_cone_loga_warn_e_mostra_cunha_que_se_enche() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, 14]})
	if m == null:
		return
	var apex: Vector3 = Vector3(-6, 0, -4)
	var to: Vector3 = Vector3(2, 0, 2)
	var id: int = int(m.call(&"fire_skill", TYPE, apex, to))
	assert_true(id >= 0, "fire_skill(\"cone\") devolve um id")
	if id < 0:
		return
	var w: Dictionary = _event_for("warn", id)
	assert_false(w.is_empty(), "log reflexo/warn do cone")
	assert_eq(str(w.get("type")), TYPE)
	assert_almost_eq(_v(w.get("from")), _ground(apex), Vector2(0.01, 0.01), "from = vertice")
	assert_almost_eq(_v(w.get("to")), _ground(to), Vector2(0.01, 0.01), "to = direcao")
	assert_almost_eq(float(w.get("warn_s", -1.0)), _p(elo, "cone_warn"), 0.0001, "warn_s = cone_warn")
	assert_almost_eq(float(w.get("angle_deg", -1.0)), _p(elo, "cone_angle_deg"), 0.0001,
		"o warn do cone leva angle_deg = cone_angle_deg")
	assert_almost_eq(float(w.get("range", -1.0)), _p(elo, "cone_range"), 0.0001,
		"o warn do cone leva range = cone_range")
	assert_eq(int(_stats(m).get("fired", -1)), 1)
	var active: Array = m.call(&"get_active_skills") as Array
	assert_eq(active.size(), 1, "o cone e um perigo so (um id)")
	if active.size() != 1:
		return
	var node: Node3D = active[0] as Node3D
	assert_true(node != null and node.is_visible_in_tree(), "o cone aparece na tela")
	var a2: Vector2 = _ground(apex)
	var axis: Vector2 = _ground(to - apex)
	var half: float = _half(elo)
	var reach: float = _p(elo, "cone_range")
	var warn: float = _p(elo, "cone_warn")
	## 25% do aviso: a cunha inteira (alcance e abertura) desenhada, translucida, vermelha.
	await wait_physics_frames(maxi(int(round(0.25 * warn * _tps())), 1))
	var early: Array[Dictionary] = _wedge_meshes(node, a2, axis, half, reach)
	var outline: MeshInstance3D = null
	for e: Dictionary in early:
		if float(e["reach"]) >= REACH_FRACTION * reach \
				and float(e["angle"]) >= half - deg_to_rad(ANGLE_TOL_DEG):
			var mi: MeshInstance3D = e["mi"] as MeshInstance3D
			if _translucent(mi) and _red(mi) <= MAX_RED_DISTANCE:
				outline = mi
	assert_not_null(outline, ("o aviso mostra no chao uma cunha translucida vermelho inimigo do vertice ate o alcance " +
		"(%.2f m) com a abertura toda (%.1f graus); malhas na cunha: %d") % [reach, rad_to_deg(2.0 * half), early.size()])
	## O preenchimento cresce do vertice para o alcance durante o aviso.
	var before: Dictionary = {}
	for e: Dictionary in early:
		before[e["mi"]] = float(e["reach"])
	await wait_physics_frames(maxi(int(round(0.55 * warn * _tps())), 1))
	assert_eq(_resolved(m), 0, "durante o aviso nada resolve")
	var grew: bool = false
	for e: Dictionary in _wedge_meshes(node, a2, axis, half, reach):
		if before.has(e["mi"]) and float(e["reach"]) >= float(before[e["mi"]]) + FILL_GROWTH:
			grew = true
	assert_true(grew, "uma malha dentro da cunha cresce do vertice para o alcance durante o aviso (preenchimento)")


# --- acerto -----------------------------------------------------------------------------

## Jogador parado na posicao local `q` da cunha: acerto no quadro da batida.
func _still_hit(elo: String, q: Vector2, why: String) -> void:
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: kinds.append(kind))
	var id: int = _fire_local(m, q)
	var warn: float = _p(elo, "cone_warn")
	await wait_physics_frames(maxi(int(warn * _tps()) - 2, 1))
	assert_eq(_resolved(m), 0, "durante o aviso nada resolve")
	await _wait_resolved(m, 1, warn)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "%s: a varredura acerta" % why)
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds, ["ability"] as Array[String], "o cone conta como habilidade (D-025), uma vez")
	var warns: Array[Dictionary] = _entries_for("warn", id)
	var hits: Array[Dictionary] = _entries_for("hit", id)
	assert_eq(hits.size(), 1, "um log reflexo/hit para o cone")
	if hits.size() >= 1 and warns.size() >= 1:
		assert_eq(str((hits[0].get("data", {}) as Dictionary).get("type")), TYPE)
		assert_eq(str((hits[0].get("data", {}) as Dictionary).get("kind")), "ability")
		var dt: int = int(hits[0].get("frame", -1)) - int(warns[0].get("frame", -1))
		var expect: int = int(ceil(warn * _tps()))
		assert_true(absi(dt - expect) <= HIT_FRAME_TOL,
			"a batida sai no fim do aviso: %d quadros depois do aviso (esperado %d +- %d)" % [dt, expect, HIT_FRAME_TOL])
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "o cone resolvido sai da lista")
	await wait_physics_frames(int(ceil(warn * _tps())))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "um acerto so")
	assert_eq(kinds.size(), 1, "take_hit uma vez so")


## Jogador parado na posicao local `q` da cunha: desvio no quadro da batida (nao antes).
func _still_safe(elo: String, q: Vector2, why: String) -> void:
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var id: int = _fire_local(m, q)
	var warn: float = _p(elo, "cone_warn")
	await wait_physics_frames(maxi(int(warn * _tps()) - 2, 1))
	assert_eq(_resolved(m), 0, "o cone so resolve na batida, no fim do aviso")
	await _wait_resolved(m, 1, warn)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "%s: desvio" % why)
	assert_eq(int(s.get("hit", -1)), 0, "%s: nao toma acerto" % why)
	var dd: Dictionary = _event_for("dodge", id)
	assert_false(dd.is_empty(), "log reflexo/dodge do cone")
	assert_eq(str(dd.get("type")), TYPE)
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "o cone resolvido sai da lista")


## Posicao local na borda de cima da cunha, a `along` do vertice, deslocada `out` m para fora
## (perpendicular a borda; negativo = para dentro).
func _edge_point(elo: String, along: float, out: float) -> Vector2:
	var h: float = _half(elo)
	return Vector2(cos(h), sin(h)) * along + Vector2(-sin(h), cos(h)) * out


func test_parado_no_eixo_dentro_do_alcance_toma_a_batida_na_hora_certa() -> void:
	if not _fields_ok("ouro"):
		return
	await _still_hit("ouro", Vector2(0.5 * _p("ouro", "cone_range"), 0.0), "parado no eixo a meio alcance")


func test_parado_perto_da_borda_toma_a_batida_no_ferro() -> void:
	if not _fields_ok("ferro"):
		return
	await _still_hit("ferro", _edge_point("ferro", 0.7 * _p("ferro", "cone_range"), -0.2), "parado dentro, perto da borda")


func test_corpo_encostando_na_borda_lateral_tambem_acerta() -> void:
	## Centro fora da abertura, mas o corpo cruza a borda: acerto.
	if not _fields_ok("ouro"):
		return
	await _still_hit("ouro", _edge_point("ouro", 0.6 * _p("ouro", "cone_range"), 0.5 * _body()),
		"corpo encostando na borda lateral")


func test_corpo_encostando_no_alcance_tambem_acerta() -> void:
	if not _fields_ok("ouro"):
		return
	await _still_hit("ouro", Vector2(_p("ouro", "cone_range") + 0.5 * _body(), 0.0), "corpo encostando no alcance")


func test_fora_da_abertura_e_seguro() -> void:
	if not _fields_ok("ouro"):
		return
	await _still_safe("ouro", _edge_point("ouro", 0.6 * _p("ouro", "cone_range"), _body() + SAFE_GAP),
		"fora da abertura (corpo inteiro fora da borda)")


func test_fora_da_abertura_do_outro_lado_e_seguro() -> void:
	if not _fields_ok("ouro"):
		return
	var q: Vector2 = _edge_point("ouro", 0.6 * _p("ouro", "cone_range"), _body() + SAFE_GAP)
	await _still_safe("ouro", Vector2(q.x, -q.y), "fora da abertura, do outro lado do eixo")


func test_alem_do_alcance_e_seguro() -> void:
	if not _fields_ok("ouro"):
		return
	await _still_safe("ouro", Vector2(_p("ouro", "cone_range") + _body() + SAFE_GAP, 0.0), "alem do alcance")


func test_atras_do_vertice_e_seguro() -> void:
	if not _fields_ok("ouro"):
		return
	await _still_safe("ouro", Vector2(-(_body() + SAFE_GAP), 0.0), "atras do vertice")


# --- andar para fora ---------------------------------------------------------------------

func _bot_escape(elo: String) -> void:
	## Pior caso da mira automatica: no eixo a CONE_ORIGIN_DISTANCE do vertice. Espera a reacao
	## do elo e anda reto pelo caminho mais curto (de lado ou para tras, como a regra).
	if not _fields_ok(elo) or not _origin_ok():
		return
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var d: float = Perigos.cone_origin_distance()
	var id: int = _fire_local(m, Vector2(d, 0.0))
	await wait_physics_frames(int(ceil(float(Perigos.REACTION_S[elo]) * _tps())))
	var sideways: bool = Perigos.cone_escape_sideways(elo, _body())
	p.call(&"command_move", Vector3(0, 0, FAR) if sideways else Vector3(FAR, 0, 0))
	await _wait_resolved(m, 1, _p(elo, "cone_warn"))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "%s: robo com a reacao do elo sai do cone andando %s (%s)" % [
		elo, "de lado" if sideways else "para tras", Perigos.describe(TYPE, elo, _body())])
	assert_eq(int(_stats(m).get("hit", -1)), 0)
	var dd: Dictionary = _event_for("dodge", id)
	assert_gt(float(dd.get("reaction_ms", -1.0)), 0.0, "reacao registrada")


func test_robo_escapa_do_cone_no_ferro() -> void:
	await _bot_escape("ferro")


func test_robo_escapa_do_cone_no_ouro() -> void:
	await _bot_escape("ouro")


func test_robo_escapa_do_cone_no_desafiante() -> void:
	await _bot_escape("desafiante")


func test_andar_de_lado_cedo_sai_do_cone() -> void:
	## Dentro da cunha, perto da borda: um passo de lado logo no aviso = desvio.
	var elo: String = "ouro"
	if not _fields_ok(elo):
		return
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var h: float = _half(elo)
	_fire_local(m, _edge_point(elo, 0.6 * _p(elo, "cone_range"), -0.3))
	await wait_physics_frames(2)
	## Para fora, perpendicular a borda de cima (local (-sin, cos) -> mundo (x, z)).
	p.call(&"command_move", Vector3(-sin(h), 0, cos(h)) * FAR)
	await _wait_resolved(m, 1, _p(elo, "cone_warn"))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "andando para fora da borda antes da batida: desvio")
	assert_eq(int(_stats(m).get("hit", -1)), 0)


# --- pool -------------------------------------------------------------------------------

func test_cones_usam_pool_sem_crescer_nos() -> void:
	var elo: String = "desafiante"
	if not _fields_ok(elo):
		return
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, -15]})
	if m == null:
		return
	var batch: int = 3
	var resolved: int = 0
	var baseline: int = -1
	for round_i: int in 3:
		for i: int in batch:
			var apex: Vector3 = Vector3(-8.0 + float(i) * 8.0, 0, 4)
			m.call(&"fire_skill", TYPE, apex, apex + Vector3(0, 0, 10))
		resolved += batch
		await _wait_resolved(m, resolved, _p(elo, "cone_warn"))
		assert_eq(_resolved(m), resolved, "rodada %d resolvida" % round_i)
		var count: int = _count_nodes(m)
		if baseline < 0:
			baseline = count
		else:
			assert_true(count <= baseline, "nos depois de %d cones (%d) <= depois de %d (%d)" % [resolved, count, batch, baseline])


# --- lancamento automatico --------------------------------------------------------------

func _auto_warns(seed_value: int, frames: int) -> Array[Dictionary]:
	var cfg: Dictionary = {"elo": "diamante", "spawn": "auto", "spawn_interval": 0.2, "max_hits": 100000}
	if seed_value >= 0:
		cfg["seed"] = seed_value
	var m: Node = await _mode(cfg)
	var out: Array[Dictionary] = []
	if m == null:
		return out
	## O orbe empurra o jogador; cada aviso leva a posicao dele no aviso ("player").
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


func test_auto_inclui_o_cone_sempre_e_pega_o_jogador() -> void:
	var types: PackedStringArray = Perigos.registered_types()
	var n: int = types.size()
	assert_true(types.has(TYPE), "ReflexoSkill.TYPES inclui \"cone\"")
	if not _fields_ok("diamante") or not _origin_ok():
		return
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
	var d: float = Perigos.cone_origin_distance()
	var half: float = _half("diamante")
	var reach: float = _p("diamante", "cone_range")
	var cones: int = 0
	for w: Dictionary in warns:
		if str(w.get("type")) != TYPE:
			continue
		cones += 1
		var apex: Vector2 = _v(w.get("from"))
		var me: Vector2 = w.get("player", Vector2.ZERO) as Vector2
		assert_almost_eq(apex.distance_to(me), d, 0.05,
			"cone automatico: vertice a CONE_ORIGIN_DISTANCE (%.2f m) do jogador no aviso" % d)
		var inside: float = Perigos.cone_distance(me, apex, _v(w.get("to")) - apex, half, reach)
		assert_true(inside <= 0.01, "cone automatico: o jogador esta dentro da cunha no aviso (%.2f m fora)" % inside)
	assert_gt(cones, 0)


func test_auto_com_seed_e_deterministico_com_cone() -> void:
	if not _fields_ok("diamante"):
		return
	var frames: int = int((0.5 + 0.2 * 1.5 * float(ReflexoSkill.TYPES.size())) * _tps())
	var a: Array[Dictionary] = await _auto_warns(31, frames)
	Log.clear_buffer()
	var b: Array[Dictionary] = await _auto_warns(31, frames)
	assert_true(a.size() >= 10, "lancamentos na 1a partida (%d)" % a.size())
	assert_eq(a.size(), b.size(), "mesma seed: mesmo numero de lancamentos")
	var cones: int = 0
	for i: int in mini(a.size(), b.size()):
		if str(a[i].get("type")) == TYPE:
			cones += 1
		assert_eq(str(a[i].get("type")), str(b[i].get("type")), "lancamento %d: mesmo tipo" % i)
		assert_almost_eq(_v(a[i].get("from")), _v(b[i].get("from")), Vector2(0.001, 0.001), "lancamento %d: mesmo from" % i)
		assert_almost_eq(_v(a[i].get("to")), _v(b[i].get("to")), Vector2(0.001, 0.001), "lancamento %d: mesmo to" % i)
	assert_gt(cones, 0, "a sequencia com seed inclui o cone")
