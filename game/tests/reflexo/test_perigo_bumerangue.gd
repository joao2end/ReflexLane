extends "res://tests/_support/contract_test.gd"
## D-064: sexto perigo novo do Reflexo, "Bumerangue". Um projetil de largura bumerangue_width
## sai de `from` na direcao `from -> to` (`to` so da a direcao), vai ate a PONTA, a
## bumerangue_range de `from`, e VOLTA pelo mesmo caminho ate `from`, sempre a bumerangue_speed
## (duas passagens). O aviso (bumerangue_warn) mostra a linha inteira (de `from` ate a ponta),
## que continua visivel ate o projetil voltar. Encostar (distancia do trecho varrido no quadro ao
## jogador <= largura/2 + corpo), na ida OU na volta = ACERTO "projectile" (D-025), uma vez so.
## Voltar a `from` sem encostar = desvio. Quem desviou da ida e entrou de novo na linha toma
## o acerto na volta. Entra sempre no sorteio automatico (saco com todos os tipos), saindo a
## SPAWN_DISTANCE do jogador com a linha passando por ele.
## Contrato: tests/CONTRATO_perigos_reflexo.md (secao Bumerangue).

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const Rastro = preload("res://tests/_support/rastro_jogador.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const TYPE: String = "bumerangue"
const FIELDS: PackedStringArray = ["bumerangue_warn", "bumerangue_speed", "bumerangue_range", "bumerangue_width"]
const MODE_METHODS: PackedStringArray = ["get_player", "get_params", "fire_skill", "get_active_skills", "get_stats", "get_state"]
const RESOLVE_MARGIN: float = 2.0
const POS_TOL: float = 0.3
## Tolerancia do instante do acerto (quadros de fisica).
const HIT_FRAME_TOL: int = 2
## Projetil: voa acima do chao (as faixas do telegrafo ficam a poucos cm).
const PROJECTILE_MIN_HEIGHT: float = 0.3
## Telegrafo: faixa paralela a linha, com o comprimento do alcance e a largura do projetil.
const PARALLEL_COS: float = 0.995
const STRIP_LENGTH_FACTOR: float = 0.95
const STRIP_WIDTH_FACTOR: float = 0.9
## Folga para "corpo inteiro fora" (m).
const SAFE_GAP: float = 0.5
const FAR: float = 30.0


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


## Raio de contato + corpo (distancia do eixo da linha em que o corpo encosta).
func _need(elo: String) -> float:
	return _p(elo, "bumerangue_width") * 0.5 + _body()


## Segundos do aviso ate a volta terminar (ida + volta = 2 x alcance).
func _total(elo: String) -> float:
	return _p(elo, "bumerangue_warn") + 2.0 * _p(elo, "bumerangue_range") / _p(elo, "bumerangue_speed")


## Segundos do aviso ate o projetil chegar a ponta e virar.
func _turn(elo: String) -> float:
	return _p(elo, "bumerangue_warn") + _p(elo, "bumerangue_range") / _p(elo, "bumerangue_speed")


func _mode(cfg: Dictionary) -> Node:
	## Sem os campos do bumerangue os tempos viram NAN (espera infinita): falha ja.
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


## Faixas de telegrafo visiveis (BoxMesh translucido): [{"dir", "length", "width", "center"}]
## com o eixo horizontal mais comprido (dir/length) e o outro eixo horizontal (width).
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
		out.append({"dir": flats[0].normalized(), "length": flats[0].length(), "width": flats[1].length(),
			"center": _ground(mi.global_position)})
	return out


## Existe a faixa da linha inteira: paralela a `dir`, comprimento >= 95% do alcance, largura
## >= 90% de bumerangue_width, centro perto do meio entre `from` e a ponta.
func _has_full_line(n: Node, elo: String, from: Vector2, tip: Vector2) -> bool:
	var dir: Vector2 = (tip - from).normalized()
	var mid: Vector2 = (from + tip) * 0.5
	var reach: float = _p(elo, "bumerangue_range")
	for s: Dictionary in _strips(n):
		if absf((s["dir"] as Vector2).dot(dir)) >= PARALLEL_COS \
				and float(s["length"]) >= STRIP_LENGTH_FACTOR * reach \
				and float(s["width"]) >= STRIP_WIDTH_FACTOR * _p(elo, "bumerangue_width") \
				and (s["center"] as Vector2).distance_to(mid) <= 0.1 * reach + POS_TOL:
			return true
	return false


## Posicoes (chao) das malhas visiveis do perigo que voam acima do chao (o projetil).
func _projectile_positions(n: Node) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi.is_visible_in_tree() and mi.global_position.y >= PROJECTILE_MIN_HEIGHT:
			out.append(_ground(mi.global_position))
	return out


func _near_any(points: Array[Vector2], expect: Vector2, tol: float) -> bool:
	for q: Vector2 in points:
		if q.distance_to(expect) <= tol:
			return true
	return false


# --- dados ------------------------------------------------------------------------------

func test_dados_do_bumerangue_por_elo() -> void:
	var d: float = Perigos.spawn_distance()
	if is_nan(d):
		fail_test("contrato: reflexo_mode.gd precisa de SPAWN_DISTANCE")
		return
	for elo: String in Rules.ELOS:
		var e: Resource = Perigos.entry(Perigos.DATA, elo)
		if e == null:
			fail_test("contrato: reflexo.tres sem %s" % elo)
			continue
		for f: String in FIELDS:
			if need_prop(e, f):
				assert_gt(float(e.get(f)), 0.0, "%s.%s > 0" % [elo, f])
		if need_prop(e, "bumerangue_range") and need_prop(e, "bumerangue_width"):
			## Na mira automatica a ida passa inteira pelo jogador: a volta e uma segunda passagem.
			var past: float = d + float(e.get("bumerangue_width")) * 0.5 + _body()
			assert_true(float(e.get("bumerangue_range")) >= past,
				"%s: bumerangue_range (%.2f) >= SPAWN_DISTANCE + largura/2 + corpo (%.2f): a ida passa do jogador" % [
					elo, float(e.get("bumerangue_range")), past])


func test_dados_do_bumerangue_ficam_mais_dificeis_com_o_elo() -> void:
	for i: int in range(1, Rules.ELOS.size()):
		var lo: String = Rules.ELOS[i - 1]
		var hi: String = Rules.ELOS[i]
		assert_true(_p(hi, "bumerangue_warn") <= _p(lo, "bumerangue_warn"), "bumerangue_warn nao sobe de %s para %s" % [lo, hi])
		assert_true(_p(hi, "bumerangue_speed") >= _p(lo, "bumerangue_speed"), "bumerangue_speed nao desce de %s para %s" % [lo, hi])


func test_bumerangue_registrado_e_com_regra_de_escape() -> void:
	assert_true(Perigos.registered_types().has(TYPE), "ReflexoSkill.TYPES inclui \"bumerangue\"")
	assert_true(Perigos.RULES.has(TYPE))


func test_bumerangue_escapavel_andando_com_reacao_do_elo() -> void:
	## Regra de D-064 na ida (pior caso = linha centrada no jogador a SPAWN_DISTANCE) e na volta
	## (quem esta na linha logo depois da ida sai de lado antes da volta).
	if is_nan(Perigos.spawn_distance()):
		fail_test("contrato: reflexo_mode.gd precisa de SPAWN_DISTANCE")
		return
	for elo: String in Rules.ELOS:
		var need: float = Perigos.need(TYPE, elo, _body())
		var budget: float = Perigos.escape_budget(TYPE, elo, _body())
		var back: float = Perigos.bumerangue_return_budget(elo, _body())
		if is_nan(need) or is_nan(budget) or is_nan(back):
			fail_test("contrato: reflexo.tres/%s sem os campos do bumerangue" % elo)
			continue
		assert_true(budget >= need, "D-064 ida escapavel andando: " + Perigos.describe(TYPE, elo, _body()))
		assert_true(back >= need, "D-064 volta escapavel andando: %s precisa %.2f m, da %.2f m" % [elo, need, back])


# --- disparo, aviso e visual ------------------------------------------------------------

func test_fire_skill_bumerangue_loga_warn_e_mostra_a_linha_inteira_ate_voltar() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, 14]})
	if m == null:
		return
	var reach: float = _p(elo, "bumerangue_range")
	var speed: float = _p(elo, "bumerangue_speed")
	var warn: float = _p(elo, "bumerangue_warn")
	## `to` mais perto que o alcance: so da a direcao; a ponta fica a bumerangue_range.
	var from: Vector3 = Vector3(-10, 0, 0)
	var to: Vector3 = Vector3(-7, 0, 0)
	var tip: Vector2 = Vector2(-10.0 + reach, 0.0)
	var id: int = _fire(m, from, to)
	assert_true(id >= 0, "fire_skill(\"bumerangue\") devolve um id")
	if id < 0:
		return
	var w: Dictionary = _event_for("warn", id)
	assert_false(w.is_empty(), "log reflexo/warn do bumerangue")
	assert_eq(str(w.get("type")), TYPE)
	assert_almost_eq(_v(w.get("from")), Vector2(-10, 0), Vector2(0.01, 0.01))
	assert_almost_eq(_v(w.get("to")), Vector2(-7, 0), Vector2(0.01, 0.01), "to = o alvo passado (direcao)")
	assert_almost_eq(float(w.get("warn_s", -1.0)), warn, 0.0001, "warn_s = bumerangue_warn")
	assert_almost_eq(float(w.get("range", -1.0)), reach, 0.0001, "range = bumerangue_range")
	assert_almost_eq(_v(w.get("tip")), tip, Vector2(0.01, 0.01), "tip = from + direcao * bumerangue_range")
	assert_eq(int(_stats(m).get("fired", -1)), 1)
	var active: Array = m.call(&"get_active_skills") as Array
	assert_eq(active.size(), 1, "o bumerangue e um perigo so (um id)")
	if active.size() != 1:
		return
	var node: Node3D = active[0] as Node3D
	assert_true(node != null and node.is_visible_in_tree(), "o bumerangue aparece na tela")
	await wait_physics_frames(1)
	var from2: Vector2 = _ground(from)
	assert_true(_has_full_line(node, elo, from2, tip),
		"no aviso: faixa translucida no chao de from ate a ponta (>= %.0f%% de %.2f m, largura >= %.0f%%)" % [
			STRIP_LENGTH_FACTOR * 100.0, reach, STRIP_WIDTH_FACTOR * 100.0])
	## Meio da ida: projetil a speed * t de from, ainda com a linha inteira visivel.
	var t_out: float = 0.5 * reach / speed
	await wait_physics_frames(int(ceil((warn + t_out) * _tps())) - 1)
	var tol: float = POS_TOL + speed * 2.0 * _frame_s()
	var exp_out: Vector2 = from2 + Vector2(1, 0) * speed * t_out
	assert_true(_near_any(_projectile_positions(node), exp_out, tol),
		"meio da ida: projetil (malha visivel a >= %.1f m do chao) perto de %s; achados %s" % [
			PROJECTILE_MIN_HEIGHT, exp_out, _projectile_positions(node)])
	assert_true(_has_full_line(node, elo, from2, tip), "a linha continua visivel na ida")
	## Meio da volta: projetil voltando da ponta para from; a linha continua visivel.
	var t_back: float = 0.5 * reach / speed
	await wait_physics_frames(int(round((reach / speed - t_out + t_back) * _tps())))
	var exp_back: Vector2 = tip - Vector2(1, 0) * speed * t_back
	assert_true(_near_any(_projectile_positions(node), exp_back, tol),
		"meio da volta: projetil perto de %s (voltando pelo mesmo caminho); achados %s" % [
			exp_back, _projectile_positions(node)])
	assert_true(_has_full_line(node, elo, from2, tip),
		"a linha continua visivel ate o projetil voltar (telegrafo da volta)")
	assert_eq(_resolved(m), 0, "o bumerangue ainda nao resolveu no meio da volta")


# --- acerto -----------------------------------------------------------------------------

func test_parado_na_linha_toma_um_acerto_de_projetil_na_ida() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: kinds.append(kind))
	var x0: float = 6.0
	var from: Vector3 = Vector3(-x0, 0, 0)
	var id: int = _fire(m, from, Vector3(x0, 0, 0))
	await _wait_resolved(m, 1, _total(elo))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "parado na linha: acerto")
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds, ["projectile"] as Array[String], "o bumerangue conta como projetil (D-025), uma vez")
	var warns: Array[Dictionary] = _entries_for("warn", id)
	var hits: Array[Dictionary] = _entries_for("hit", id)
	assert_eq(hits.size(), 1, "um log reflexo/hit para o bumerangue")
	if hits.size() >= 1 and warns.size() >= 1:
		var hd: Dictionary = hits[0].get("data", {}) as Dictionary
		assert_eq(str(hd.get("type")), TYPE)
		assert_eq(str(hd.get("kind")), "projectile")
		assert_eq(str(hd.get("pass")), "ida", "acerto na ida: pass = \"ida\"")
		var dt: int = int(hits[0].get("frame", -1)) - int(warns[0].get("frame", -1))
		var expect: int = int(ceil((_p(elo, "bumerangue_warn") + (x0 - _need(elo)) / _p(elo, "bumerangue_speed")) * _tps()))
		assert_true(absi(dt - expect) <= HIT_FRAME_TOL,
			"acerto quando a frente chega: %d quadros depois do aviso (esperado %d +- %d)" % [dt, expect, HIT_FRAME_TOL])
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "o bumerangue resolvido sai da lista")
	## Espera a volta inteira: nada conta de novo.
	await wait_physics_frames(int(ceil(_total(elo) * _tps())))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "um acerto so (a volta nao acerta de novo)")
	assert_eq(kinds.size(), 1, "take_hit uma vez so")


func test_alcance_vem_dos_dados_e_nao_do_to() -> void:
	## `to` a 3 m so da a direcao: o jogador a 80% do alcance, na linha, toma o acerto.
	var elo: String = "ferro"
	if not _fields_ok(elo):
		return
	var x: float = 0.8 * _p(elo, "bumerangue_range")
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var from: Vector3 = Vector3(-x, 0, 0)
	_fire(m, from, from + Vector3(3, 0, 0))
	await _wait_resolved(m, 1, _total(elo))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "a ida vai ate bumerangue_range (passa do `to`) e acerta o jogador")


func test_alem_da_ponta_e_desvio() -> void:
	## Na linha, mas alem da ponta (corpo inteiro fora): o projetil vira antes e nunca encosta.
	var elo: String = "ouro"
	if not _fields_ok(elo):
		return
	var x: float = _p(elo, "bumerangue_range") + _need(elo) + SAFE_GAP
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var from: Vector3 = Vector3(-x, 0, 0)
	var id: int = _fire(m, from, Vector3(0, 0, 0))
	await _wait_resolved(m, 1, _total(elo))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "alem da ponta: desvio")
	assert_eq(int(s.get("hit", -1)), 0)
	assert_eq(str(_event_for("dodge", id).get("type")), TYPE)


func test_desviou_da_ida_e_voltou_para_a_linha_toma_o_acerto_na_volta() -> void:
	## O jogador comeca ao lado da linha (fora), espera a ida passar por ele e entra na linha:
	## o projetil volta pelo mesmo caminho e acerta (pass = "volta").
	var elo: String = "ferro"
	if not _fields_ok(elo):
		return
	var need: float = _need(elo)
	var side: float = need + SAFE_GAP
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, side]})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: kinds.append(kind))
	var d: float = Perigos.spawn_distance()
	var from: Vector3 = Vector3(-d, 0, 0)
	var speed: float = _p(elo, "bumerangue_speed")
	var id: int = _fire(m, from, Vector3(0, 0, 0))
	## A ida passa por x = 0 e o corpo deixa de poder encostar quando o centro passa de x = need.
	var cleared: float = _p(elo, "bumerangue_warn") + (d + need + POS_TOL) / speed
	await wait_physics_frames(int(ceil(cleared * _tps())))
	assert_eq(_resolved(m), 0, "ao lado da linha: a ida passou sem encostar")
	p.call(&"command_move", Vector3(0, 0, 0))
	await wait_physics_frames(maxi(int(ceil(_turn(elo) * _tps())) - int(ceil(cleared * _tps())), 1))
	assert_eq(int(_stats(m).get("hit", -1)), 0, "ate a ponta nada acertou (o jogador entrou na linha depois da ida)")
	await _wait_resolved(m, 1, _total(elo) - _turn(elo))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "voltou para a linha: a volta acerta")
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds, ["projectile"] as Array[String], "acerto de projetil na volta, uma vez")
	var warns: Array[Dictionary] = _entries_for("warn", id)
	var hits: Array[Dictionary] = _entries_for("hit", id)
	assert_eq(hits.size(), 1, "um log reflexo/hit")
	if hits.size() >= 1 and warns.size() >= 1:
		var hd: Dictionary = hits[0].get("data", {}) as Dictionary
		assert_eq(str(hd.get("type")), TYPE)
		assert_eq(str(hd.get("kind")), "projectile")
		assert_eq(str(hd.get("pass")), "volta", "acerto na volta: pass = \"volta\"")
		## A volta chega em x = need (vindo da ponta) em warn + (range + (range - d - need)) / speed.
		var dt: int = int(hits[0].get("frame", -1)) - int(warns[0].get("frame", -1))
		var reach: float = _p(elo, "bumerangue_range")
		var expect: int = int(ceil((_p(elo, "bumerangue_warn") + (2.0 * reach - d - need) / speed) * _tps()))
		assert_true(absi(dt - expect) <= HIT_FRAME_TOL,
			"acerto quando a volta chega: %d quadros depois do aviso (esperado %d +- %d)" % [dt, expect, HIT_FRAME_TOL])
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "o bumerangue resolvido sai da lista")


# --- desvio -----------------------------------------------------------------------------

func test_andar_de_lado_desvia_e_so_resolve_quando_volta() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var from: Vector3 = Vector3(-6, 0, 0)
	var id: int = _fire(m, from, Vector3(6, 0, 0))
	await wait_physics_frames(1)
	p.call(&"command_move", Vector3(0, 0, _need(elo) + 3.0))
	## Passou da ponta (ja virou) e esta voltando: ainda nao resolve.
	await wait_physics_frames(int(ceil((_turn(elo) + 0.8 * (_total(elo) - _turn(elo))) * _tps())))
	assert_eq(_resolved(m), 0, "o bumerangue so termina quando volta a from (duas passagens)")
	await _wait_resolved(m, 1, _total(elo))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "andou de lado e ficou fora: desviou das duas passagens")
	assert_eq(int(s.get("hit", -1)), 0)
	var d: Dictionary = _event_for("dodge", id)
	assert_false(d.is_empty(), "log reflexo/dodge")
	assert_eq(str(d.get("type")), TYPE)
	assert_gt(float(d.get("reaction_ms", -1.0)), 0.0, "reacao registrada")
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "o bumerangue resolvido sai da lista")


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
	## Pior caso da mira automatica: linha centrada no jogador, saindo a SPAWN_DISTANCE.
	var from: Vector3 = Vector3(0, 0, d)
	_fire(m, from, Vector3(0, 0, 0))
	await wait_physics_frames(int(ceil(float(Perigos.REACTION_S[elo]) * _tps())))
	p.call(&"command_move", Vector3(FAR, 0, 0))
	await _wait_resolved(m, 1, _total(elo))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "%s: robo com a reacao do elo escapa do bumerangue (%s)" % [
		elo, Perigos.describe(TYPE, elo, _body())])
	assert_eq(int(_stats(m).get("hit", -1)), 0)


func test_robo_escapa_do_bumerangue_no_ferro() -> void:
	await _bot_escape("ferro")


func test_robo_escapa_do_bumerangue_no_ouro() -> void:
	await _bot_escape("ouro")


func test_robo_escapa_do_bumerangue_no_desafiante() -> void:
	await _bot_escape("desafiante")


# --- pool -------------------------------------------------------------------------------

func test_bumerangues_usam_pool_sem_crescer_nos() -> void:
	var elo: String = "desafiante"
	var m: Node = await _mode({"elo": elo, "player_pos": [0, 0, -16]})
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
		await _wait_resolved(m, resolved, _total(elo))
		assert_eq(_resolved(m), resolved, "rodada %d resolvida" % round_i)
		var count: int = _count_nodes(m)
		if baseline < 0:
			baseline = count
		else:
			assert_true(count <= baseline, "nos depois de %d bumerangues (%d) <= depois de %d (%d)" % [resolved, count, batch, baseline])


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


func test_auto_inclui_o_bumerangue_sempre_e_mira_no_jogador() -> void:
	var types: PackedStringArray = Perigos.registered_types()
	var n: int = types.size()
	assert_true(types.has(TYPE), "ReflexoSkill.TYPES inclui \"bumerangue\"")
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
	var d: float = Perigos.spawn_distance()
	var reach: float = _p("diamante", "bumerangue_range")
	var count: int = 0
	for w: Dictionary in warns:
		if str(w.get("type")) != TYPE:
			continue
		count += 1
		var from: Vector2 = _v(w.get("from"))
		var tip: Vector2 = _v(w.get("tip"))
		var me: Vector2 = w.get("player", Vector2.ZERO) as Vector2
		assert_almost_eq(from.distance_to(tip), reach, 0.01, "ponta a bumerangue_range de from")
		assert_true(_dist_point_segment(me, from, tip) <= _p("diamante", "bumerangue_width") * 0.5 + 0.01,
			"bumerangue automatico: a linha passa pelo jogador")
		assert_true(from.distance_to(me) >= d - 0.01,
			"bumerangue automatico sai a pelo menos SPAWN_DISTANCE (%.2f)" % from.distance_to(me))
	assert_gt(count, 0)


func test_auto_com_seed_e_deterministico_com_bumerangue() -> void:
	if not _fields_ok("diamante"):
		return
	var frames: int = int((0.5 + 0.2 * 1.5 * float(ReflexoSkill.TYPES.size())) * _tps())
	var a: Array[Dictionary] = await _auto_warns(37, frames)
	Log.clear_buffer()
	var b: Array[Dictionary] = await _auto_warns(37, frames)
	assert_true(a.size() >= 10, "lancamentos na 1a partida (%d)" % a.size())
	assert_eq(a.size(), b.size(), "mesma seed: mesmo numero de lancamentos")
	var count: int = 0
	for i: int in mini(a.size(), b.size()):
		if str(a[i].get("type")) == TYPE:
			count += 1
		assert_eq(str(a[i].get("type")), str(b[i].get("type")), "lancamento %d: mesmo tipo" % i)
		assert_almost_eq(_v(a[i].get("from")), _v(b[i].get("from")), Vector2(0.001, 0.001), "lancamento %d: mesmo from" % i)
		assert_almost_eq(_v(a[i].get("to")), _v(b[i].get("to")), Vector2(0.001, 0.001), "lancamento %d: mesmo to" % i)
	assert_gt(count, 0, "a sequencia com seed inclui o bumerangue")
