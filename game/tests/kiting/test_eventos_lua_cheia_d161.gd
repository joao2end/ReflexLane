extends "res://tests/_support/contract_test.gd"
## D-161: Noite de Lua Cheia — uma noite por partida (a primeira) em que os inimigos ficam mais
## escondidos na sombra (D-141) e dao experiencia em dobro. Fora dessa noite (e sem a lua cheia
## sorteada) nada muda; na parte iluminada eles continuam normais.
## Contrato: tests/CONTRATO_eventos_d161.md (§7).

const E := preload("res://tests/_support/eventos_d161.gd")
const DN := preload("res://tests/_support/dia_noite.gd")
const LEVELING: String = "res://data/nivel_partida.tres"
const MAP_SEED: int = 1001
const EPS: float = 0.0005
const VIS_TOL: float = 0.02


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "events": true, "leveling": true, "loot": true,
		"pickups": false, "item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0,
		"chest_count": 0, "event_kinds": [], "full_moon": true}
	full.merge(cfg, true)
	var m: Node = spawn_mode(E.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_map_events", "get_day_night", "get_leveling", "get_light_concealment", "get_enemies"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	return m


func _ev(m: Node) -> Node:
	var ev: Node = m.call(&"get_map_events") as Node if m != null else null
	if ev == null:
		fail_test("contrato D-161: get_map_events() com 'events' = true")
		return null
	for meth: String in ["is_full_moon_drawn", "is_full_moon_active", "get_xp_mult"]:
		if not need_method(ev, meth):
			return null
	return ev


func _night() -> float:
	return DN.mid_of(DN.params(), &"noite")


func _cycle() -> float:
	return float(DN.params().get(&"cycle_seconds"))


func test_lua_cheia_so_na_primeira_noite_da_partida() -> void:
	var m: Node = await _mode()
	var ev: Node = _ev(m)
	if ev == null:
		return
	var dn: Object = m.call(&"get_day_night") as Object
	assert_true(bool(ev.call(&"is_full_moon_drawn")), "lua cheia sorteada (forcada)")
	assert_false(bool(ev.call(&"is_full_moon_active")), "de dia a lua cheia nao vale")
	assert_almost_eq(float(ev.call(&"get_xp_mult")), 1.0, EPS, "de dia: experiencia normal")
	dn.call(&"set_match_time", _night())
	await _step(2)
	assert_true(bool(ev.call(&"is_full_moon_active")), "a primeira noite e de lua cheia")
	assert_almost_eq(float(ev.call(&"get_xp_mult")), 2.0, EPS, "experiencia em dobro")
	assert_eq(Log.find(E.LOG_CAT, "full_moon_start").size(), 1, "log full_moon_start")
	dn.call(&"set_match_time", DN.mid_of(DN.params(), &"amanhecer"))
	await _step(2)
	assert_false(bool(ev.call(&"is_full_moon_active")), "amanheceu: acabou")
	dn.call(&"set_match_time", _night() + _cycle())
	await _step(2)
	assert_false(bool(ev.call(&"is_full_moon_active")), "uma noite por partida: a segunda noite e normal")
	assert_almost_eq(float(ev.call(&"get_xp_mult")), 1.0, EPS, "segunda noite: experiencia normal")


func test_partida_que_comeca_a_noite_tem_a_lua_cheia_nessa_noite() -> void:
	var m: Node = await _mode({"day_night_start": _night()})
	var ev: Node = _ev(m)
	if ev == null:
		return
	assert_true(bool(ev.call(&"is_full_moon_active")), "comecando de noite, a primeira noite e essa")


func test_sem_lua_cheia_a_noite_e_normal() -> void:
	var m: Node = await _mode({"full_moon": false, "day_night_start": _night()})
	var ev: Node = _ev(m)
	if ev == null:
		return
	assert_false(bool(ev.call(&"is_full_moon_drawn")), "sem lua cheia")
	assert_false(bool(ev.call(&"is_full_moon_active")), "noite normal")
	assert_almost_eq(float(ev.call(&"get_xp_mult")), 1.0, EPS, "experiencia normal")


func _xp_of_one_melee(cfg: Dictionary) -> float:
	var m: Node = await _mode(cfg)
	if m == null or _ev(m) == null:
		return NAN
	var lv: Node = m.call(&"get_leveling") as Node
	if lv == null:
		fail_test("D-161 depende da fase 2: get_leveling()")
		return NAN
	var xp0: float = float(lv.call(&"get_total_xp"))
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _step(3)
	var got: float = float(lv.call(&"get_total_xp")) - xp0
	m.queue_free()
	await _step(2)
	return got


func test_experiencia_em_dobro_na_lua_cheia() -> void:
	var base: float = float((load(LEVELING).get("xp_by_type") as Dictionary).get("melee", 0.0)) if ResourceLoader.exists(LEVELING) else 0.0
	var moon: float = await _xp_of_one_melee({"day_night_start": _night(), "xp_auto_collect": true})
	var normal: float = await _xp_of_one_melee({"day_night_start": _night(), "xp_auto_collect": true, "full_moon": false})
	var day: float = await _xp_of_one_melee({"xp_auto_collect": true})
	assert_almost_eq(normal, base, 0.01, "noite normal: experiencia do tipo")
	assert_almost_eq(day, base, 0.01, "de dia com a lua sorteada: experiencia do tipo")
	assert_almost_eq(moon, 2.0 * base, 0.01, "lua cheia: experiencia em dobro")


func test_orbe_solto_na_lua_cheia_vale_o_dobro() -> void:
	var m: Node = await _mode({"day_night_start": _night(), "xp_auto_collect": false})
	if m == null or _ev(m) == null:
		return
	var lv: Node = m.call(&"get_leveling") as Node
	if lv == null or not need_method(lv, "get_orbs"):
		return
	var base: float = float((load(LEVELING).get("xp_by_type") as Dictionary).get("melee", 0.0))
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _step(2)
	var orbs: Array = lv.call(&"get_orbs") as Array
	assert_eq(orbs.size(), 1, "um orbe")
	if orbs.size() == 1:
		assert_almost_eq(float((orbs[0] as Dictionary).get("xp", 0.0)), 2.0 * base, 0.01, "o orbe carrega o dobro")


## Distancia (m) da heroina, ao longo de +x, onde o chao fica na penumbra de noite.
func _penumbra_distance(m: Node) -> float:
	var oc: Node = m.call(&"get_light_concealment") as Node
	if oc == null or not need_method(oc, "get_light_level_at") or not need_method(oc, "get_params"):
		return -1.0
	var p: Resource = oc.call(&"get_params") as Resource
	var lit: float = float(p.get("lit_level"))
	var dark: float = float(p.get("dark_level"))
	var mid: float = (lit + dark) * 0.5
	var best: float = -1.0
	var best_gap: float = 1.0e9
	var d: float = 2.0
	while d < 14.0:
		var lvl: float = float(oc.call(&"get_light_level_at", Vector3(d, 0.0, 0.0)))
		if absf(lvl - mid) < best_gap:
			best_gap = absf(lvl - mid)
			best = d
		d += 0.25
	return best


func _visibilities(full_moon: bool, d: float) -> Array:
	var m: Node = await _mode({"day_night_start": _night(), "full_moon": full_moon,
		"enemies": [[d, 0, 0], [1.5, 0, 1.5]]})
	if m == null or _ev(m) == null:
		return []
	var oc: Node = m.call(&"get_light_concealment") as Node
	for meth: String in ["refresh", "get_target_visibility", "get_zone"]:
		if not need_method(oc, meth):
			return []
	oc.call(&"refresh")
	var es: Array = m.call(&"get_enemies") as Array
	var out: Array = [float(oc.call(&"get_target_visibility", es[0])), float(oc.call(&"get_target_visibility", es[1])),
		str(oc.call(&"get_zone", es[0])), float((oc.call(&"get_params") as Resource).get("min_visibility"))]
	m.queue_free()
	await _step(2)
	return out


func test_lua_cheia_esconde_mais_na_sombra_e_nao_na_luz() -> void:
	var probe: Node = await _mode({"day_night_start": _night(), "full_moon": false})
	if probe == null:
		return
	var d: float = _penumbra_distance(probe)
	probe.queue_free()
	await _step(2)
	if d < 0.0:
		return
	var normal: Array = await _visibilities(false, d)
	var moon: Array = await _visibilities(true, d)
	if normal.is_empty() or moon.is_empty():
		return
	assert_eq(str(normal[2]), "penumbra", "pre-condicao: inimigo na penumbra a %.2f m" % d)
	var hide: float = float(E.params().get("full_moon_hide_mult"))
	var vmin: float = float(normal[3])
	var want: float = vmin + (float(normal[0]) - vmin) * hide
	assert_lt(float(moon[0]), float(normal[0]), "na sombra a lua cheia esconde mais")
	assert_almost_eq(float(moon[0]), want, VIS_TOL, "visibilidade = min + (v - min) x full_moon_hide_mult")
	assert_almost_eq(float(moon[1]), 1.0, VIS_TOL, "perto da luz da heroina continua visivel")
	assert_almost_eq(float(normal[1]), 1.0, VIS_TOL, "pre-condicao: o perto e iluminado")
