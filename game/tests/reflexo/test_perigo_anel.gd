extends "res://tests/_support/contract_test.gd"
## D-064: quarto perigo novo do Reflexo, "Anel em Expansao". Um anel aparece num ponto
## (centro = `to` do fire_skill); o aviso (anel_warn) mostra o centro e um circulo do raio
## final (anel_max_radius). Depois do aviso a BORDA cresce de raio 0 a anel_max_radius em
## anel_expand_seconds (velocidade constante). So a borda machuca: uma faixa de largura
## anel_width atras da frente, raios [frente - anel_width, frente].
## Acerto = o corpo do jogador (distancia d ao centro, raio corpo) encosta na faixa, varrendo
## a frente no quadro: existe R em [frente_antes, frente_agora] com d - corpo <= R e
## R - anel_width <= d + corpo (posicao do jogador no quadro; nao varre o caminho do jogador).
## ACERTO "ability" (D-025), uma vez so. Seguro: ficar fora do raio final (d - corpo >
## anel_max_radius) ou estar dentro do disco ja varrido (d + corpo < frente - anel_width),
## por exemplo depois de um Flash para dentro. A frente chegou a anel_max_radius sem encostar
## = desvio (nao resolve antes disso).
## Contrato: tests/CONTRATO_perigos_reflexo.md (secao Anel).

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const Rastro = preload("res://tests/_support/rastro_jogador.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const TYPE: String = "anel"
const FIELDS: PackedStringArray = ["anel_warn", "anel_max_radius", "anel_expand_seconds", "anel_width"]
const MODE_METHODS: PackedStringArray = ["get_player", "get_params", "fire_skill", "get_active_skills", "get_stats", "get_state"]
const RESOLVE_MARGIN: float = 2.0
## Faixa fina: anel_width <= THIN_FACTOR x anel_max_radius.
const THIN_FACTOR: float = 0.25
## Tolerancia do instante do acerto (quadros de fisica).
const HIT_FRAME_TOL: int = 2
const RADIUS_TOL: float = 0.2
const CENTER_TOL: float = 0.15
## Borda vermelho inimigo: distancia RGB maxima ao Palette.TIME_INIMIGO.
const MAX_RED_DISTANCE: float = 0.35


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


## Segundos do aviso ate a frente chegar ao raio final.
func _total(elo: String) -> float:
	return _p(elo, "anel_warn") + _p(elo, "anel_expand_seconds")


## Velocidade da frente (m/s).
func _front_speed(elo: String) -> float:
	return _p(elo, "anel_max_radius") / _p(elo, "anel_expand_seconds")


func _mode(cfg: Dictionary) -> Node:
	## Sem os campos do anel os tempos viram NAN (espera infinita): falha ja.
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
	for meth: String in ["command_move", "cast_flash"]:
		if not need_method(p, meth):
			return null
	return p


func _stats(m: Node) -> Dictionary:
	return m.call(&"get_stats") as Dictionary


func _resolved(m: Node) -> int:
	var s: Dictionary = _stats(m)
	return int(s.get("dodged", 0)) + int(s.get("hit", 0)) + int(s.get("blocked", 0))


## Anel centrado em `center`; `from` (de onde e lancado) so enfeita, como no circulo.
func _fire(m: Node, center: Vector3) -> int:
	return int(m.call(&"fire_skill", TYPE, center + Vector3(10, 0, 0), center))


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


## Raio horizontal no mundo de um aro/disco visivel (TorusMesh: raio externo; CylinderMesh:
## maior raio), ou -1 se nao for um deles.
func _flat_radius(mi: MeshInstance3D) -> float:
	var sx: float = mi.global_transform.basis.x.length()
	if mi.mesh is TorusMesh:
		return sx * (mi.mesh as TorusMesh).outer_radius
	if mi.mesh is CylinderMesh:
		var c: CylinderMesh = mi.mesh as CylinderMesh
		return sx * maxf(c.top_radius, c.bottom_radius)
	return -1.0


## Aros/discos visiveis dentro de `n`: [{"mi", "radius", "center"}].
func _rings(n: Node, torus_only: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		if torus_only and not (mi.mesh is TorusMesh):
			continue
		var r: float = _flat_radius(mi)
		if r <= 0.0:
			continue
		out.append({"mi": mi, "radius": r, "center": _ground(mi.global_position)})
	return out


# --- dados ------------------------------------------------------------------------------

func test_dados_do_anel_por_elo() -> void:
	for elo: String in Rules.ELOS:
		var e: Resource = Perigos.entry(Perigos.DATA, elo)
		if e == null:
			fail_test("contrato: reflexo.tres sem %s" % elo)
			continue
		for f: String in FIELDS:
			if need_prop(e, f):
				assert_gt(float(e.get(f)), 0.0, "%s.%s > 0" % [elo, f])
		if need_prop(e, "anel_width") and need_prop(e, "anel_max_radius"):
			assert_true(float(e.get("anel_width")) <= THIN_FACTOR * float(e.get("anel_max_radius")),
				"%s: borda fina (anel_width <= %.2f x anel_max_radius)" % [elo, THIN_FACTOR])
		if need_prop(e, "anel_max_radius") and need_prop(e, "circle_radius"):
			assert_gt(float(e.get("anel_max_radius")), float(e.get("circle_radius")),
				"%s: o anel cobre mais que o circulo (anel_max_radius > circle_radius)" % elo)


func test_dados_do_anel_ficam_mais_dificeis_com_o_elo() -> void:
	for i: int in range(1, Rules.ELOS.size()):
		var lo: String = Rules.ELOS[i - 1]
		var hi: String = Rules.ELOS[i]
		assert_true(_p(hi, "anel_warn") <= _p(lo, "anel_warn"), "anel_warn nao sobe de %s para %s" % [lo, hi])
		assert_true(_p(hi, "anel_expand_seconds") <= _p(lo, "anel_expand_seconds"),
			"anel_expand_seconds nao sobe de %s para %s (a borda nao fica mais lenta)" % [lo, hi])


func test_anel_registrado_e_com_regra_de_escape() -> void:
	assert_true(Perigos.registered_types().has(TYPE), "ReflexoSkill.TYPES inclui \"anel\"")
	assert_true(Perigos.RULES.has(TYPE))


func test_anel_escapavel_andando_com_reacao_do_elo() -> void:
	## Pior caso = jogador no centro. (1) Sai do raio final andando reto para fora:
	## velocidade * (anel_warn + anel_expand_seconds - reacao) * 0,85 >= anel_max_radius + corpo.
	## (2) Sai de cima do centro antes de a borda nascer:
	## velocidade * (anel_warn - reacao) * 0,85 >= corpo.
	for elo: String in Rules.ELOS:
		var need: float = Perigos.need(TYPE, elo, _body())
		var budget: float = Perigos.escape_budget(TYPE, elo, _body())
		if is_nan(need) or is_nan(budget):
			fail_test("contrato: reflexo.tres/%s sem os campos do anel" % elo)
			continue
		assert_true(budget >= need, "D-064 escapavel andando: " + Perigos.describe(TYPE, elo, _body()))
		var start: float = Perigos.anel_start_budget(elo)
		assert_true(start >= _body(), "%s: sai do centro antes de a borda nascer (anda %.2f m no aviso, corpo %.2f)" % [
			elo, start, _body()])


# --- disparo, aviso e visual ------------------------------------------------------------

func test_fire_skill_anel_loga_warn_e_mostra_raio_final_e_anel_crescendo() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, 14]})
	if m == null:
		return
	var center: Vector3 = Vector3(-2, 0, 1)
	var id: int = _fire(m, center)
	assert_true(id >= 0, "fire_skill(\"anel\") devolve um id")
	if id < 0:
		return
	var w: Dictionary = _event_for("warn", id)
	assert_false(w.is_empty(), "log reflexo/warn do anel")
	assert_eq(str(w.get("type")), TYPE)
	assert_almost_eq(_v(w.get("to")), _ground(center), Vector2(0.01, 0.01), "to = centro do anel")
	assert_almost_eq(float(w.get("warn_s", -1.0)), _p(elo, "anel_warn"), 0.0001, "warn_s = anel_warn")
	assert_almost_eq(float(w.get("radius", -1.0)), _p(elo, "anel_max_radius"), 0.0001,
		"o warn do anel leva radius = anel_max_radius")
	assert_eq(int(_stats(m).get("fired", -1)), 1)
	var active: Array = m.call(&"get_active_skills") as Array
	assert_eq(active.size(), 1, "o anel e um perigo so (um id)")
	if active.size() != 1:
		return
	var node: Node3D = active[0] as Node3D
	assert_true(node != null and node.is_visible_in_tree(), "o anel aparece na tela")
	await wait_physics_frames(1)
	## Aviso: um circulo (TorusMesh ou CylinderMesh) do raio final, centrado no anel.
	var max_r: float = _p(elo, "anel_max_radius")
	var warn_circle: bool = false
	for r: Dictionary in _rings(node, false):
		if absf(float(r["radius"]) - max_r) <= 0.05 * max_r + 0.05 \
				and (r["center"] as Vector2).distance_to(_ground(center)) <= CENTER_TOL:
			warn_circle = true
	assert_true(warn_circle, "o aviso mostra no chao um circulo do raio final (%.2f m) no centro do anel" % max_r)
	## Meio da expansao: um aro (TorusMesh) translucido, vermelho inimigo, do raio da frente.
	var t: float = _p(elo, "anel_warn") + 0.5 * _p(elo, "anel_expand_seconds")
	await wait_physics_frames(int(round(t * _tps())) - 1)
	var front: float = 0.5 * max_r
	var tol: float = RADIUS_TOL + 2.0 * _front_speed(elo) / _tps()
	var ring: MeshInstance3D = null
	for r: Dictionary in _rings(node, true):
		if absf(float(r["radius"]) - front) <= tol \
				and (r["center"] as Vector2).distance_to(_ground(center)) <= CENTER_TOL:
			ring = r["mi"] as MeshInstance3D
	assert_not_null(ring, "no meio da expansao ha um aro (TorusMesh) do raio da frente (%.2f m), centrado no anel" % front)
	if ring == null:
		return
	assert_true(_translucent(ring), "a borda do anel e translucida")
	var mat: BaseMaterial3D = _material(ring)
	if mat != null:
		var c: Color = mat.albedo_color
		var red: Color = Palette.TIME_INIMIGO
		var dist: float = Vector3(c.r - red.r, c.g - red.g, c.b - red.b).length()
		assert_true(dist <= MAX_RED_DISTANCE, "a borda e vermelho inimigo (%s; distancia RGB %.2f <= %.2f)" % [
			c, dist, MAX_RED_DISTANCE])
	## O aro cresce: alguns quadros depois o raio e maior.
	var before: float = _flat_radius(ring)
	await wait_physics_frames(6)
	assert_gt(_flat_radius(ring), before, "o aro cresce com a expansao")


# --- acerto -----------------------------------------------------------------------------

## Parado a `r` m do centro (dentro do raio final): acerto quando a frente chega a r - corpo.
func _still_hit(elo: String, r: float) -> void:
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: kinds.append(kind))
	var center: Vector3 = Vector3(-r, 0, 0)
	var id: int = _fire(m, center)
	await wait_physics_frames(int(_p(elo, "anel_warn") * _tps()) - 2)
	assert_eq(_resolved(m), 0, "durante o aviso nada resolve")
	await _wait_resolved(m, 1, _total(elo))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "parado a %.2f m do centro: a borda acerta" % r)
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds, ["ability"] as Array[String], "o anel conta como habilidade (D-025), uma vez")
	var warns: Array[Dictionary] = _entries_for("warn", id)
	var hits: Array[Dictionary] = _entries_for("hit", id)
	assert_eq(hits.size(), 1, "um log reflexo/hit para o anel")
	if hits.size() >= 1 and warns.size() >= 1:
		assert_eq(str((hits[0].get("data", {}) as Dictionary).get("type")), TYPE)
		assert_eq(str((hits[0].get("data", {}) as Dictionary).get("kind")), "ability")
		var dt: int = int(hits[0].get("frame", -1)) - int(warns[0].get("frame", -1))
		var t_hit: float = _p(elo, "anel_warn") + maxf(r - _body(), 0.0) / _front_speed(elo)
		var expect: int = int(ceil(t_hit * _tps()))
		assert_true(absi(dt - expect) <= HIT_FRAME_TOL,
			"acerto quando a frente chega a r - corpo: %d quadros depois do aviso (esperado %d +- %d)" % [
				dt, expect, HIT_FRAME_TOL])
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "o anel resolvido sai da lista")
	## Espera o resto da expansao: nada conta de novo.
	await wait_physics_frames(int(ceil(_total(elo) * _tps())))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "um acerto so")
	assert_eq(kinds.size(), 1, "take_hit uma vez so")


func test_parado_dentro_do_raio_final_toma_a_borda_na_hora_certa() -> void:
	if not _fields_ok("ouro"):
		return
	await _still_hit("ouro", 0.5 * _p("ouro", "anel_max_radius"))


func test_parado_perto_do_raio_final_toma_a_borda_na_hora_certa_no_ferro() -> void:
	if not _fields_ok("ferro"):
		return
	await _still_hit("ferro", 0.8 * _p("ferro", "anel_max_radius"))


func test_parado_no_centro_toma_a_borda_logo_que_ela_nasce() -> void:
	## d = 0 < corpo: a faixa encosta no corpo no primeiro quadro da expansao.
	await _still_hit("ouro", 0.0)


func test_corpo_encostando_no_raio_final_tambem_acerta() -> void:
	## Centro do jogador fora do raio final, mas o corpo dentro: a frente encosta no fim.
	var elo: String = "ouro"
	if not _fields_ok(elo):
		return
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var d: float = _p(elo, "anel_max_radius") + _body() * 0.5
	_fire(m, Vector3(-d, 0, 0))
	await _wait_resolved(m, 1, _total(elo))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "o corpo dentro do raio final toma a borda no fim da expansao")


# --- desvio -----------------------------------------------------------------------------

func test_fora_do_raio_final_e_seguro_e_so_resolve_no_fim() -> void:
	var elo: String = "ouro"
	if not _fields_ok(elo):
		return
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var d: float = _p(elo, "anel_max_radius") + _body() + 0.3
	var id: int = _fire(m, Vector3(-d, 0, 0))
	await wait_physics_frames(int(_total(elo) * _tps() * 0.8))
	assert_eq(_resolved(m), 0, "o anel so termina quando a frente chega ao raio final")
	await _wait_resolved(m, 1, _total(elo))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "fora do raio final: desvio")
	assert_eq(int(s.get("hit", -1)), 0)
	var dd: Dictionary = _event_for("dodge", id)
	assert_false(dd.is_empty(), "log reflexo/dodge do anel")
	assert_eq(str(dd.get("type")), TYPE)
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0)


func test_flash_para_dentro_da_area_varrida_desvia() -> void:
	## Cruzar a faixa sem encostar (Flash) para o disco ja varrido = seguro.
	var elo: String = "ouro"
	if not _fields_ok(elo):
		return
	var max_r: float = _p(elo, "anel_max_radius")
	var w: float = _p(elo, "anel_width")
	var b: float = _body()
	var r: float = 0.9 * max_r
	## Flash quando a frente esta a 0,3 m de encostar; o jogador cai no centro.
	var front_at_flash: float = r - b - 0.3
	if front_at_flash - w <= b + 0.1:
		fail_test("contrato: anel_max_radius pequeno demais para o teste do Flash (%.2f)" % max_r)
		return
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var center: Vector3 = Vector3(-r, 0, 0)
	var id: int = _fire(m, center)
	var t_flash: float = _p(elo, "anel_warn") + front_at_flash / _front_speed(elo)
	await wait_physics_frames(int(floor(t_flash * _tps())))
	assert_eq(_resolved(m), 0, "a borda ainda nao encostou antes do Flash")
	p.call(&"cast_flash", center)
	await _wait_resolved(m, 1, _total(elo))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "Flash para dentro do disco ja varrido: desvio")
	assert_eq(int(s.get("hit", -1)), 0)
	assert_false(_event_for("dodge", id).is_empty(), "log reflexo/dodge do anel")


func _bot_escape(elo: String) -> void:
	## Pior caso: anel centrado no jogador. Espera a reacao do elo e anda reto para fora.
	if not _fields_ok(elo):
		return
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var id: int = _fire(m, Vector3.ZERO)
	await wait_physics_frames(int(ceil(float(Perigos.REACTION_S[elo]) * _tps())))
	p.call(&"command_move", Vector3(30, 0, 0))
	await _wait_resolved(m, 1, _total(elo))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "%s: robo com a reacao do elo sai do anel andando (%s)" % [
		elo, Perigos.describe(TYPE, elo, _body())])
	assert_eq(int(_stats(m).get("hit", -1)), 0)
	var d: Dictionary = _event_for("dodge", id)
	assert_gt(float(d.get("reaction_ms", -1.0)), 0.0, "reacao registrada")


func test_robo_escapa_do_anel_no_ferro() -> void:
	await _bot_escape("ferro")


func test_robo_escapa_do_anel_no_ouro() -> void:
	await _bot_escape("ouro")


func test_robo_escapa_do_anel_no_desafiante() -> void:
	await _bot_escape("desafiante")


# --- pool -------------------------------------------------------------------------------

func test_aneis_usam_pool_sem_crescer_nos() -> void:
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
			_fire(m, Vector3(-8.0 + float(i) * 8.0, 0, 6))
		resolved += batch
		await _wait_resolved(m, resolved, _total(elo))
		assert_eq(_resolved(m), resolved, "rodada %d resolvida" % round_i)
		var count: int = _count_nodes(m)
		if baseline < 0:
			baseline = count
		else:
			assert_true(count <= baseline, "nos depois de %d aneis (%d) <= depois de %d (%d)" % [resolved, count, batch, baseline])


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


func test_auto_inclui_o_anel_sempre_e_cerca_o_jogador() -> void:
	var types: PackedStringArray = Perigos.registered_types()
	var n: int = types.size()
	assert_true(types.has(TYPE), "ReflexoSkill.TYPES inclui \"anel\"")
	if not _fields_ok("diamante"):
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
	var aneis: int = 0
	for w: Dictionary in warns:
		if str(w.get("type")) != TYPE:
			continue
		aneis += 1
		var center: Vector2 = _v(w.get("to"))
		var me: Vector2 = w.get("player", Vector2.ZERO) as Vector2
		assert_true(center.distance_to(me) <= _p("diamante", "anel_max_radius") + 0.01,
			"anel automatico: o jogador esta dentro do raio final no aviso (%.2f m do centro)" % center.distance_to(me))
	assert_gt(aneis, 0)


func test_auto_com_seed_e_deterministico_com_anel() -> void:
	if not _fields_ok("diamante"):
		return
	var frames: int = int(2.5 * _tps())
	var a: Array[Dictionary] = await _auto_warns(29, frames)
	Log.clear_buffer()
	var b: Array[Dictionary] = await _auto_warns(29, frames)
	assert_true(a.size() >= 10, "lancamentos na 1a partida (%d)" % a.size())
	assert_eq(a.size(), b.size(), "mesma seed: mesmo numero de lancamentos")
	var aneis: int = 0
	for i: int in mini(a.size(), b.size()):
		if str(a[i].get("type")) == TYPE:
			aneis += 1
		assert_eq(str(a[i].get("type")), str(b[i].get("type")), "lancamento %d: mesmo tipo" % i)
		assert_almost_eq(_v(a[i].get("from")), _v(b[i].get("from")), Vector2(0.001, 0.001), "lancamento %d: mesmo from" % i)
		assert_almost_eq(_v(a[i].get("to")), _v(b[i].get("to")), Vector2(0.001, 0.001), "lancamento %d: mesmo to" % i)
	assert_gt(aneis, 0, "a sequencia com seed inclui o anel")
