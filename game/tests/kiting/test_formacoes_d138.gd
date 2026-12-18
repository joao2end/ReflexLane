extends "res://tests/_support/contract_test.gd"
## D-138: formacoes de inimigos por leva, no modo Kiting (cena real, mapa fixo, headless).
## Cada leva entra numa formacao (plano por submodo e fase, escolta no chefe, sorteio no Survivor);
## cada formacao se move do seu jeito (Complemento da D-138) e toda acao forte tem aviso visual
## antes (telegrafia): cerco fecha devagar e sincronizado deixando a brecha; barreira avanca em
## passos curtos com os ranged atras disparando em salva; a ponta da cunha carrega com brilho
## crescente e investe reto e muito rapido; a pinca corre em arco pelos flancos; a escolta do chefe
## canaliza um circulo no chao que cresce e explode. Melee seguram a formacao ate a heroina entrar
## no alcance de engajamento; ranged ficam atras da linha melee e reposicionam quando ela cai.
## Dados e geometria pura: tests/kiting/test_formacoes_dados_d138.gd.
## Contrato: tests/CONTRATO_formacoes_d138.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const FORMATIONS_SCRIPT: String = "res://src/core/enemy_formations.gd"
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const MAP_SEED: int = 1001
## D-136: o nivel vence o elo; "elo" fica para o modo de hoje (antes da D-136 entrar no main).
const LEVEL: String = "medio"
const ELO: String = "ouro"
const MODE_API: PackedStringArray = ["get_player", "get_enemies", "get_run", "get_fog", "get_formation_id",
	"get_formation_info"]
const ENEMY_API: PackedStringArray = ["get_formation_slot", "get_formation_telegraph", "get_telegraph_progress"]
const ENEMY_PROPS: PackedStringArray = ["formation_id", "formation_role", "formation_state", "formation_group"]
const INFO_KEYS: PackedStringArray = ["id", "toward", "radius", "anchor", "phase"]
## Distancia maxima entre o ponto de surgimento e o slot ideal (o slot e ajustado para chao andavel).
const SNAP_MAX_M: float = 2.5
const ESCAPE_EPS: float = 0.01


# --- apoio ----------------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frames(seconds: float) -> int:
	return int(round(seconds * _tps()))


func _step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _api() -> GDScript:
	var s: GDScript = need_script(FORMATIONS_SCRIPT)
	if s == null:
		return null
	for d: Dictionary in s.get_script_method_list():
		if str(d.get("name", "")) == "layout_slots":
			return s
	fail_test("contrato: EnemyFormations.layout_slots()")
	return null


## Kiting no mapa fixo, sem itens. `cfg` sobrescreve (ex.: "formation", "phase", "submode").
func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"level": LEVEL, "elo": ELO, "player_pos": [0, 0, 0], "map_seed": MAP_SEED,
		"pickups": false, "enemies_passive": false}
	full.merge(cfg, true)
	Log.clear_buffer()
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in MODE_API:
		if not need_method(m, meth):
			return null
	return m


func _hero(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _enemies(m: Node) -> Array:
	return m.call(&"get_enemies") as Array


func _info(m: Node) -> Dictionary:
	return m.call(&"get_formation_info") as Dictionary


func _enemy_ok(e: Object) -> bool:
	for meth: String in ENEMY_API:
		if not need_method(e, meth):
			return false
	for prop: String in ENEMY_PROPS:
		if not need_prop(e, prop):
			return false
	return true


func _g(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _state(e: Object) -> String:
	return str(e.get("formation_state"))


func _role(e: Object) -> String:
	return str(e.get("formation_role"))


func _of_role(m: Node, role: String) -> Array:
	var out: Array = []
	for e: Variant in _enemies(m):
		if e is Object and "formation_role" in (e as Object) and _role(e as Object) == role:
			out.append(e)
	return out


func _invulnerable(m: Node) -> void:
	_hero(m).call(&"grant_invulnerability", 1.0e6)


func _logs(ev: String) -> Array[Dictionary]:
	return Log.find("formation", ev)


func _behavior(s: GDScript, id: String) -> Dictionary:
	return s.call(&"behavior", id, LEVEL) as Dictionary


func _table(s: GDScript) -> Resource:
	return s.call(&"get_default") as Resource


## Espera ate `pred` ser verdadeiro (no maximo `seconds`). Devolve os quadros esperados (-1 se nao).
func _wait(pred: Callable, seconds: float) -> int:
	for f: int in _frames(seconds):
		if bool(pred.call()):
			return f
		await _step(1)
	return -1 if not bool(pred.call()) else _frames(seconds)


## Par telegraph -> action de `action` nos logs (o primeiro de cada). Devolve [tele, act] ou [].
func _telegraph_pair(action: String) -> Array:
	var tele: Dictionary = {}
	for d: Dictionary in _logs("telegraph"):
		if str((d["data"] as Dictionary).get("action", "")) == action:
			tele = d
			break
	if tele.is_empty():
		return []
	for d: Dictionary in _logs("action"):
		if str((d["data"] as Dictionary).get("action", "")) == action and int(d["frame"]) >= int(tele["frame"]):
			return [tele, d]
	return [tele, {}]


# === entrada em formacao ==========================================================

func test_cada_fase_entra_na_formacao_do_plano() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	for sub: String in ["misto", "range", "melee"]:
		var m: Node = _mode({"submode": sub, "phase": 3, "enemies_passive": true})
		if m == null:
			return
		await _step(2)
		var want: String = str(s.call(&"formation_for_phase", 3, sub))
		assert_eq(str(m.call(&"get_formation_id")), want, "%s fase 3: formacao do plano" % sub)
		var starts: Array[Dictionary] = _logs("start")
		assert_eq(starts.size(), 1, "%s: log formation/start uma vez" % sub)
		if starts.size() == 1:
			var d: Dictionary = starts[0]["data"] as Dictionary
			for k: String in ["id", "phase", "submode", "units"]:
				assert_true(d.has(k), "formation/start tem '%s'" % k)
			assert_eq(str(d.get("id", "")), want)
			assert_eq(int(d.get("units", 0)), _enemies(m).size())
		var info: Dictionary = _info(m)
		for k: String in INFO_KEYS:
			assert_true(info.has(k), "%s: get_formation_info() tem '%s'" % [sub, k])
		var types: Array[String] = []
		for e: Variant in _enemies(m):
			types.append(str((e as Object).get("enemy_type")))
		var roles: PackedStringArray = s.call(&"roles", want, types) as PackedStringArray
		var slots: Array = s.call(&"layout_slots", want, types, _hero(m).global_position,
			info.get("toward", Vector3(1, 0, 0)), float(info.get("radius", 13.0)), 0.0) as Array
		var i: int = 0
		for e: Variant in _enemies(m):
			var o: Object = e as Object
			if not _enemy_ok(o):
				break
			assert_eq(str(o.get("formation_id")), want, "%s: inimigo marcado com a formacao" % sub)
			if i < roles.size():
				assert_eq(_role(o), roles[i], "%s: papel do inimigo %d" % [sub, i])
			if i < slots.size():
				assert_lte(_g((o as Node3D).global_position, slots[i] as Vector3), SNAP_MAX_M,
					"%s: inimigo %d nasce no slot da formacao (ajustado ao chao)" % [sub, i])
			i += 1
		m.queue_free()
		await _step(1)


func test_formacao_forcada_nasce_fora_da_visao_em_chao_andavel() -> void:
	var cases: Array = [["cerco", "range", 3], ["barreira", "misto", 3], ["cunha", "melee", 3], ["pinca", "range", 4]]
	for c: Array in cases:
		var m: Node = _mode({"formation": c[0], "submode": c[1], "phase": c[2], "enemies_passive": true})
		if m == null:
			return
		await _step(2)
		assert_eq(str(m.call(&"get_formation_id")), str(c[0]), "cenario 'formation' forca %s" % c[0])
		var fog: Object = m.call(&"get_fog") as Object
		for e: Variant in _enemies(m):
			var p: Vector3 = (e as Node3D).global_position
			assert_false(bool(fog.call(&"is_point_visible", p.x, p.z)), "%s: %s nasce fora da visao" % [c[0], p])
			assert_true(bool(m.call(&"is_walkable", p.x, p.z)), "%s: %s nasce em chao andavel" % [c[0], p])
		m.queue_free()
		await _step(1)


func test_reinicio_da_fase_volta_a_mesma_formacao() -> void:
	var m: Node = _mode({"submode": "misto", "phase": 3, "enemies_passive": true})
	if m == null:
		return
	await _step(2)
	var id0: String = str(m.call(&"get_formation_id"))
	var pos0: Array[Vector3] = []
	for e: Variant in _enemies(m):
		pos0.append((e as Node3D).global_position)
	_hero(m).call(&"take_hit", 1.0, "test")
	await _step(3)
	assert_eq(str(m.call(&"get_formation_id")), id0, "D-037: o reinicio volta a mesma formacao")
	var i: int = 0
	for e: Variant in _enemies(m):
		if i < pos0.size():
			assert_lte(_g((e as Node3D).global_position, pos0[i]), 0.5, "D-037: inimigo %d volta ao slot do inicio" % i)
		if e is Object and "formation_id" in (e as Object):
			assert_eq(str((e as Object).get("formation_id")), id0)
		i += 1


func test_inimigos_passivos_ficam_parados_na_formacao() -> void:
	var m: Node = _mode({"formation": "cerco", "submode": "melee", "phase": 5, "enemies_passive": true})
	if m == null:
		return
	await _step(2)
	var pos0: Array[Vector3] = []
	for e: Variant in _enemies(m):
		pos0.append((e as Node3D).global_position)
	await _step(_frames(1.0))
	var i: int = 0
	for e: Variant in _enemies(m):
		assert_lte(_g((e as Node3D).global_position, pos0[i]), 0.05, "enemies_passive: a formacao nao anda")
		i += 1


# === cerco =========================================================================

func test_cerco_fecha_devagar_sincronizado_e_mantem_a_brecha() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var m: Node = _mode({"formation": "cerco", "submode": "melee", "phase": 5})
	if m == null:
		return
	_invulnerable(m)
	await _step(3)
	var b: Dictionary = _behavior(s, "cerco")
	var t: Resource = _table(s)
	var tol: float = float(t.get("slot_tolerance_m"))
	var min_gap: float = float(t.get("min_escape_gap_deg"))
	var hero: Vector3 = _hero(m).global_position
	var es: Array = _enemies(m)
	assert_eq(es.size(), 5)
	for e: Variant in es:
		if not _enemy_ok(e as Object):
			return
		assert_eq(_role(e as Object), "anel", "papel no cerco = anel")
	var r0: float = _ring_radius(es, hero)
	var secs: float = 1.5
	await _step(_frames(secs))
	var r1: float = _ring_radius(es, hero)
	assert_lt(r1, r0 - 0.1, "o anel fecha (%.2f -> %.2f m)" % [r0, r1])
	assert_lte(r0 - r1, float(b.get("close_rate", 0.0)) * secs + 0.1, "o anel fecha no maximo a close_rate (passo lento)")
	var slots: Array = []
	for e: Variant in es:
		var o: Object = e as Object
		var slot: Vector3 = o.call(&"get_formation_slot") as Vector3
		slots.append(slot)
		assert_almost_eq(_g(slot, hero), r1, 0.05, "sincronizado: todos os slots no mesmo raio")
		assert_lte(_g((o as Node3D).global_position, slot), tol, "cada um no seu slot (passo junto)")
		assert_eq(_state(o), "hold", "longe dela, o cerco segura a formacao")
	assert_gte(rad_to_deg(_largest_gap(hero, slots)), min_gap - ESCAPE_EPS, "a brecha continua aberta enquanto fecha")


func _ring_radius(es: Array, hero: Vector3) -> float:
	var sum: float = 0.0
	for e: Variant in es:
		sum += _g((e as Object).call(&"get_formation_slot") as Vector3, hero)
	return sum / maxf(float(es.size()), 1.0)


static func _largest_gap(c: Vector3, pts: Array) -> float:
	var angs: Array[float] = []
	for p: Vector3 in pts:
		angs.append(fposmod(atan2(p.z - c.z, p.x - c.x), TAU))
	angs.sort()
	var best: float = 0.0
	for i: int in angs.size():
		var nxt: float = angs[(i + 1) % angs.size()] + (TAU if i == angs.size() - 1 else 0.0)
		best = maxf(best, nxt - angs[i])
	return best if not angs.is_empty() else TAU


# === barreira ========================================================================

func test_melee_seguram_a_formacao_ate_ela_entrar_no_engajamento() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var m: Node = _mode({"formation": "barreira", "submode": "misto", "phase": 3})
	if m == null:
		return
	_invulnerable(m)
	var tol: float = float(_table(s).get("slot_tolerance_m"))
	var engage: float = float(_behavior(s, "barreira").get("engage_range", 0.0))
	await _step(_frames(1.0))
	var guards: Array = _of_role(m, "guarda")
	assert_eq(guards.size(), 2, "barreira da fase 3 do Misto: 2 guardas melee")
	if guards.is_empty():
		return
	for e: Variant in guards:
		var o: Object = e as Object
		if not _enemy_ok(o):
			return
		assert_eq(_state(o), "hold", "melee seguram a formacao com ela longe")
		assert_lte(_g((o as Node3D).global_position, o.call(&"get_formation_slot") as Vector3), tol, "guarda no slot")
	# Ela entra no alcance de engajamento de um guarda: ele sai da formacao e avanca.
	var g: Node3D = guards[0] as Node3D
	var to_g: Vector3 = g.global_position - _hero(m).global_position
	to_g.y = 0.0
	var spot: Vector3 = g.global_position - to_g.normalized() * engage * 0.5
	_hero(m).call(&"reset_to", spot)
	_invulnerable(m)
	var f: int = await _wait(func() -> bool: return _state(g) == "engage", 0.5)
	assert_gte(f, 0, "dentro do engage_range o guarda engaja em ate 0,5 s (estado '%s')" % _state(g))
	var eng: Array[Dictionary] = _logs("engage")
	assert_gte(eng.size(), 1, "log formation/engage")
	if not eng.is_empty():
		assert_eq(str((eng[0]["data"] as Dictionary).get("role", "")), "guarda")


func test_ranged_ficam_atras_da_linha_e_reposicionam_quando_ela_cai() -> void:
	var m: Node = _mode({"formation": "barreira", "submode": "misto", "phase": 4})
	if m == null:
		return
	_invulnerable(m)
	await _step(_frames(1.0))
	var info: Dictionary = _info(m)
	var dir: Vector3 = info.get("toward", Vector3.ZERO)
	var hero: Vector3 = _hero(m).global_position
	var guards: Array = _of_role(m, "guarda")
	var salvo: Array = _of_role(m, "salva")
	assert_eq(guards.size(), 3, "fase 4 do Misto: 3 guardas")
	assert_eq(salvo.size(), 1, "fase 4 do Misto: 1 atirador na salva")
	if guards.is_empty() or salvo.is_empty():
		return
	var front: float = -INF
	for e: Variant in guards:
		front = maxf(front, ((e as Node3D).global_position - hero).dot(dir))
	for e: Variant in salvo:
		assert_gte(((e as Node3D).global_position - hero).dot(dir), front - 0.3, "o ranged fica atras da linha melee")
		assert_eq(_state(e as Object), "hold")
	for e: Variant in guards:
		(e as Node).call(&"take_damage", 1.0e9, true)
	var f: int = await _wait(func() -> bool: return not _logs("broken").is_empty(), 0.5)
	assert_gte(f, 0, "log formation/broken quando a linha melee cai")
	for e: Variant in salvo:
		assert_eq(_state(e as Object), "reposition", "sem a linha melee, os ranged reposicionam")


func test_salva_da_barreira_tem_carga_antes_de_disparar() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var m: Node = _mode({"formation": "barreira", "submode": "misto", "phase": 5})
	if m == null:
		return
	_invulnerable(m)
	await _step(3)
	var salvo: Array = _of_role(m, "salva")
	assert_gte(salvo.size(), 2, "fase 5 do Misto: varios na salva")
	if salvo.is_empty():
		return
	# Ela chega perto da fila de tras (dentro do alcance dos atiradores).
	var r: Node3D = salvo[0] as Node3D
	var to_r: Vector3 = r.global_position - _hero(m).global_position
	to_r.y = 0.0
	_hero(m).call(&"reset_to", r.global_position - to_r.normalized() * 5.0)
	_invulnerable(m)
	await _wait(func() -> bool: return not _telegraph_pair("volley").is_empty() and not (_telegraph_pair("volley")[1] as Dictionary).is_empty(), 6.0)
	var pair: Array = _telegraph_pair("volley")
	assert_false(pair.is_empty(), "aviso (formation/telegraph 'volley') antes da salva")
	if pair.size() < 2 or (pair[1] as Dictionary).is_empty():
		fail_test("a salva (formation/action 'volley') nao saiu")
		return
	var gap: int = int(pair[1]["frame"]) - int(pair[0]["frame"])
	var charge: float = float(_behavior(s, "barreira").get("volley_charge_s", 0.0))
	assert_gte(gap, _frames(charge) - 2, "carga da salva dura volley_charge_s (%d quadros)" % gap)
	assert_gte(int((pair[1]["data"] as Dictionary).get("shooters", 0)), 2, "salva = varios atirando juntos")


# === cunha ===========================================================================

func test_cunha_carrega_com_brilho_crescente_e_investe_reto_e_rapido() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var b: Dictionary = _behavior(s, "cunha")
	var engage: float = float(b.get("engage_range", 0.0))
	var start: Array = [0.0, 0.0, maxf(engage * 0.8, 3.0)]
	var m: Node = _mode({"formation": "cunha", "submode": "melee", "phase": 1,
		"enemies": [{"pos": start, "type": "melee"}]})
	if m == null:
		return
	_invulnerable(m)
	var es: Array = _enemies(m)
	if es.size() != 1 or not _enemy_ok(es[0] as Object):
		fail_test("cunha da fase 1: 1 inimigo (a ponta)")
		return
	var lead: Node3D = es[0] as Node3D
	assert_eq(_role(lead), "ponta")
	var f: int = await _wait(func() -> bool: return _state(lead) == "charge", 2.0)
	assert_gte(f, 0, "com ela no engage_range, a ponta comeca a carregar (estado '%s')" % _state(lead))
	if f < 0:
		return
	var tele: Node3D = lead.call(&"get_formation_telegraph") as Node3D
	assert_not_null(tele, "a carga tem telegrafia (brilho)")
	if tele != null:
		assert_true(tele.is_visible_in_tree(), "brilho visivel durante a carga")
	var p0: float = float(lead.call(&"get_telegraph_progress"))
	var at: Vector3 = lead.global_position
	await _step(_frames(float(b.get("charge_seconds", 0.0)) * 0.5))
	var p1: float = float(lead.call(&"get_telegraph_progress"))
	assert_gt(p1, p0, "o brilho cresce durante a carga (%.2f -> %.2f)" % [p0, p1])
	assert_lte(_g(lead.global_position, at), 0.1, "agachada carregando: a ponta nao anda")
	var g: int = await _wait(func() -> bool: return _state(lead) == "dash", float(b.get("charge_seconds", 0.0)) + 1.0)
	assert_gte(g, 0, "depois da carga, a investida")
	if g < 0:
		return
	var pts: Array[Vector3] = [lead.global_position]
	var n: int = 0
	while _state(lead) == "dash" and n < _frames(2.0):
		await _step(1)
		pts.append(lead.global_position)
		n += 1
	if pts.size() >= 3:
		var speed: float = _g(pts[2], pts[0]) / (2.0 / _tps())
		assert_gte(speed, float(b.get("dash_speed", 0.0)) * 0.8, "investida muito rapida (%.1f m/s)" % speed)
		var a: Vector3 = pts[0]
		var z: Vector3 = pts[pts.size() - 1]
		var line: Vector3 = (z - a)
		line.y = 0.0
		var dev: float = 0.0
		if line.length() > 0.01:
			var u: Vector3 = line.normalized()
			for p: Vector3 in pts:
				var q: Vector3 = p - a
				q.y = 0.0
				dev = maxf(dev, (q - u * q.dot(u)).length())
		assert_lte(dev, 0.25, "investida em linha reta (desvio %.2f m)" % dev)
		assert_lte(_g(z, a), float(b.get("dash_distance", 0.0)) + 0.5, "investida do tamanho de dash_distance")
	var pair: Array = _telegraph_pair("dash")
	assert_eq(pair.size(), 2, "logs formation/telegraph e formation/action da investida")
	if pair.size() == 2 and not (pair[1] as Dictionary).is_empty():
		assert_gte(int(pair[1]["frame"]) - int(pair[0]["frame"]), _frames(float(b.get("charge_seconds", 0.0))) - 2,
			"a investida so sai depois de charge_seconds de aviso")
	if tele != null:
		await _step(2)
		assert_false(tele.is_visible_in_tree() and _state(lead) != "charge", "o brilho some fora da carga")


# === pinca ===========================================================================

func test_pinca_grupos_correm_em_arco_pelos_flancos_e_se_encontram() -> void:
	var m: Node = _mode({"formation": "pinca", "submode": "melee", "phase": 4})
	if m == null:
		return
	_invulnerable(m)
	await _step(3)
	var a: Array = _of_role(m, "pinca_a")
	var b: Array = _of_role(m, "pinca_b")
	assert_true(not a.is_empty() and not b.is_empty(), "dois grupos (pinca_a e pinca_b)")
	if a.is_empty() or b.is_empty():
		return
	for e: Variant in a:
		assert_eq(int((e as Object).get("formation_group")), 0)
	for e: Variant in b:
		assert_eq(int((e as Object).get("formation_group")), 1)
	var hero: Vector3 = _hero(m).global_position
	var ca0: Vector3 = _centroid(a)
	var cb0: Vector3 = _centroid(b)
	var sep0: float = _sep(hero, ca0, cb0)
	await _step(_frames(1.5))
	var ca1: Vector3 = _centroid(a)
	var cb1: Vector3 = _centroid(b)
	var sep1: float = _sep(hero, ca1, cb1)
	assert_lt(_g(ca1, hero), _g(ca0, hero), "grupo A se aproxima")
	assert_lt(_g(cb1, hero), _g(cb0, hero), "grupo B se aproxima")
	assert_gte(rad_to_deg(absf(angle_difference(_polar(hero, ca0), _polar(hero, ca1)))), 10.0, "grupo A corre em arco (gira em volta dela)")
	assert_gte(rad_to_deg(absf(angle_difference(_polar(hero, cb0), _polar(hero, cb1)))), 10.0, "grupo B corre em arco")
	assert_lt(sep1, sep0 - deg_to_rad(10.0), "os grupos se encontram (separacao %.0f -> %.0f graus)" % [rad_to_deg(sep0), rad_to_deg(sep1)])


func _centroid(list: Array) -> Vector3:
	var c: Vector3 = Vector3.ZERO
	for e: Variant in list:
		c += (e as Node3D).global_position
	return c / maxf(float(list.size()), 1.0)


func _polar(c: Vector3, p: Vector3) -> float:
	return atan2(p.z - c.z, p.x - c.x)


func _sep(c: Vector3, a: Vector3, b: Vector3) -> float:
	return absf(angle_difference(_polar(c, a), _polar(c, b)))


# === escolta (fase do chefe, D-134) ====================================================

func test_chefe_entra_com_a_escolta() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	for sub: String in ["misto", "range", "melee"]:
		var m: Node = _mode({"submode": sub, "phase": 1, "enemies_passive": true})
		if m == null:
			return
		await _step(3)
		for e: Variant in _enemies(m).duplicate():
			(e as Node).call(&"take_damage", 1.0e9, true)
		await _step(2)
		var boss: Node3D = (m.call(&"get_boss") as Node3D) if m.has_method(&"get_boss") else null
		assert_not_null(boss, "%s: chefe em campo" % sub)
		assert_eq(str(m.call(&"get_formation_id")), "escolta", "%s: a fase do chefe usa a escolta" % sub)
		var esc: Array = _of_role(m, "escolta")
		var lay: Dictionary = (s.call(&"get_formation", "escolta") as Resource).get("layout") as Dictionary
		assert_eq(esc.size(), int(lay.get("escort_units", -1)), "%s: escort_units guardas" % sub)
		var et: Dictionary = _table(s).get("escort_types") as Dictionary
		for e: Variant in esc:
			assert_eq(str((e as Object).get("enemy_type")), str(et.get(sub, "?")), "%s: tipo da escolta" % sub)
			assert_false(CHEFE.is_boss(e), "a escolta nao e chefe")
			if boss != null:
				assert_lte(_g((e as Node3D).global_position, boss.global_position), float(lay.get("radius", 0.0)) + SNAP_MAX_M,
					"%s: escolta em volta do chefe" % sub)
		# Chefe derrubado: a fase acaba (D-134) e a escolta sai junto.
		CHEFE.kill_boss(m)
		await _step(3)
		assert_eq(_of_role(m, "escolta").size(), 0, "%s: a escolta sai de campo quando o chefe cai" % sub)
		assert_eq(int((m.call(&"get_run") as Object).get("phase")), 2, "%s: o chefe derrubado termina a fase" % sub)
		m.queue_free()
		await _step(1)


func test_escolta_canaliza_area_que_cresce_e_explode() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var b: Dictionary = _behavior(s, "escolta")
	var m: Node = _mode({"submode": "misto", "phase": 1})
	if m == null:
		return
	_invulnerable(m)
	await _step(3)
	for e: Variant in _enemies(m).duplicate():
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _step(2)
	var esc: Array = _of_role(m, "escolta")
	if esc.is_empty():
		fail_test("sem escolta (formation_role 'escolta') com o chefe")
		return
	var guard: Node3D = esc[0] as Node3D
	if not _enemy_ok(guard):
		return
	var to_g: Vector3 = guard.global_position - _hero(m).global_position
	to_g.y = 0.0
	var spot: Vector3 = guard.global_position - to_g.normalized() * float(b.get("engage_range", 0.0)) * 0.5
	_hero(m).call(&"reset_to", spot)
	_invulnerable(m)
	var channeling: Callable = func() -> bool:
		for e: Variant in esc:
			if is_instance_valid(e) and _state(e as Object) == "channel":
				return true
		return false
	var f: int = await _wait(channeling, 3.0)
	assert_gte(f, 0, "com ela perto, a escolta canaliza")
	if f < 0:
		return
	var chan: Node3D = null
	for e: Variant in esc:
		if _state(e as Object) == "channel":
			chan = e as Node3D
	var tele: Node3D = chan.call(&"get_formation_telegraph") as Node3D
	assert_not_null(tele, "a canalizacao marca um circulo no chao")
	var her: Vector3 = _hero(m).global_position
	if tele != null:
		assert_true(tele.is_visible_in_tree(), "circulo visivel")
		assert_lte(_g(tele.global_position, her), 1.0, "o circulo cai onde ela estava")
	var p0: float = float(chan.call(&"get_telegraph_progress"))
	await _step(_frames(float(b.get("channel_seconds", 0.0)) * 0.5))
	assert_gt(float(chan.call(&"get_telegraph_progress")), p0, "o circulo cresce")
	await _wait(func() -> bool: return _telegraph_pair("aoe").size() == 2 and not (_telegraph_pair("aoe")[1] as Dictionary).is_empty(),
		float(b.get("channel_seconds", 0.0)) + 1.0)
	var pair: Array = _telegraph_pair("aoe")
	assert_eq(pair.size(), 2, "logs formation/telegraph e formation/action da area")
	if pair.size() == 2 and not (pair[1] as Dictionary).is_empty():
		assert_gte(int(pair[1]["frame"]) - int(pair[0]["frame"]), _frames(float(b.get("channel_seconds", 0.0))) - 2,
			"a area so explode depois de channel_seconds de aviso")
		assert_almost_eq(float((pair[1]["data"] as Dictionary).get("radius", 0.0)), float(b.get("aoe_radius", -1.0)), 0.05,
			"a explosao tem o raio aoe_radius")


# === Survivor ==========================================================================

func test_survivor_levas_entram_em_formacao_sorteada() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var m: Node = _mode({"submode": "survivor", "enemies_passive": true})
	if m == null:
		return
	var pool: PackedStringArray = _table(s).get("survivor_pool") as PackedStringArray
	var f: int = await _wait(func() -> bool: return not _enemies(m).is_empty(), 5.0)
	assert_gte(f, 0, "o Survivor faz surgir inimigos")
	if f < 0:
		return
	var e: Object = _enemies(m)[0] as Object
	if not _enemy_ok(e):
		return
	assert_true(pool.has(str(e.get("formation_id"))), "leva do Survivor numa formacao do survivor_pool ('%s')" % e.get("formation_id"))
	var starts: Array[Dictionary] = _logs("start")
	assert_gte(starts.size(), 1, "formation/start no Survivor")
	if not starts.is_empty():
		assert_eq(str((starts[0]["data"] as Dictionary).get("submode", "")), "survivor")
