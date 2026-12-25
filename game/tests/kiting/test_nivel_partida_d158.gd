extends "res://tests/_support/contract_test.gd"
## D-158 fase 2 (progressao no estilo do Megabonk, so a mecanica): inimigos mortos pela heroina soltam
## orbes de experiencia (valor por tipo e chefe em dados), coletados de perto com ima curto; a barra enche,
## ela sobe de nivel, a partida pausa e mostra 3 cartas (arma nova, melhoria de arma, tomo de atributo);
## os tomos de velocidade, ataque e recarga somam na MESMA pilha das quedas da D-157 (mesmo teto para a
## soma). Os itens continuam caindo dos monstros (correcao do usuario, 2026-12-19). Chefe da uma escolha
## extra garantida. Reinicio de fase mantem tudo; partida nova zera.
## HUD, teclado/mouse e trava: tests/hud/test_nivel_hud_d158.gd. Robos: tests/balanceamento/
## test_balanceamento_progressao_d158.gd. Contrato: tests/CONTRATO_progressao_d158_f2.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PARAMS: String = "res://data/nivel_partida.tres"
const PARAMS_SCRIPT: String = "res://src/core/leveling_params.gd"
const PICKUPS: String = "res://data/coletaveis_kiting.tres"
const ARSENAL: String = "res://data/arsenal.tres"
const FLOW: String = "res://src/ui/flow.gd"
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const LOG_CAT: String = "leveling"
const MAP_SEED: int = 1001
const EPS: float = 0.0005

const TYPES: PackedStringArray = ["melee", "ranged", "goo", "stunner"]
const SHARED: PackedStringArray = ["velocidade", "ataque", "recarga"]
const OWN_TOMES: PackedStringArray = ["dano", "vida", "coleta", "experiencia"]
const OWN_STAT: Dictionary = {"dano": "damage", "vida": "max_hp", "coleta": "pickup_radius", "experiencia": "xp_gain"}
const WEAPON_STATS: PackedStringArray = ["dano", "cadencia", "alcance"]
const KINDS: PackedStringArray = ["arma", "melhoria_arma", "tomo", "cura"]
const DEFAULT_WEAPON: String = "jato_agua"
const EXTRA_WEAPONS: Array = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare"]

## Faixas dos dados (contrato §2).
const TOME_RANGE: Dictionary = {
	"dano": [[0.04, 0.12], [0.15, 0.35]],
	"vida": [[0.05, 0.15], [0.20, 0.50]],
	"coleta": [[0.10, 0.35], [0.50, 1.50]],
	"experiencia": [[0.05, 0.15], [0.15, 0.40]],
}
const DECAY_MIN: float = 0.6
const DECAY_MAX: float = 0.9
const FIRST_STACK_MAX_SHARE: float = 0.4
const STACKS_BELOW_CAP: int = 3
## Tetos combinados (sanidade da D-157 com as cartas).
const ATTACK_FACTOR_MAX: float = 1.5
const DAMAGE_FACTOR_MAX: float = 2.0
const RANGE_FACTOR_MAX: float = 1.3
## Orbe: a ate 1,5 m de onde o inimigo morreu, no chao.
const ORB_NEAR: float = 1.5
const ORB_GROUND_TOL: float = 1.5
const LEVELING_API: PackedStringArray = ["get_level", "get_xp", "get_xp_to_next", "get_total_xp", "add_xp", "drop_xp",
	"get_orbs", "get_pickup_radius", "get_magnet_radius", "is_choosing", "get_cards", "get_pending_choices",
	"choose_card", "apply_card", "is_card_valid", "get_picks", "get_lock_left", "get_weapon_upgrade_level"]

static var _pts_cache: Array = []


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# === helpers ===================================================================================

func _params() -> Resource:
	if not ResourceLoader.exists(PARAMS_SCRIPT):
		fail_test("contrato D-158: falta o script %s (LevelingParams)" % PARAMS_SCRIPT)
		return null
	if not ResourceLoader.exists(PARAMS):
		fail_test("contrato D-158: falta %s" % PARAMS)
		return null
	var r: Resource = load(PARAMS)
	if r == null:
		fail_test("contrato D-158: %s nao carregou" % PARAMS)
	return r


func _pval(name: String) -> Variant:
	var p: Resource = _params()
	if p == null or not need_prop(p, name):
		return null
	return p.get(name)


func _xp_to_next(level: int) -> float:
	var p: Resource = _params()
	if p == null or not need_method(p, "xp_to_next"):
		return NAN
	return float(p.call(&"xp_to_next", level))


func _tome(id: String) -> Resource:
	var p: Resource = _params()
	if p == null or not need_method(p, "get_tome"):
		return null
	var t: Resource = p.call(&"get_tome", id) as Resource
	if t == null:
		fail_test("contrato D-158: get_tome('%s') nulo" % id)
	return t


static func bonus_of(b: float, d: float, cap: float, n: int) -> float:
	if n <= 0:
		return 0.0
	var raw: float = b * float(n) if absf(1.0 - d) < 1.0e-6 else b * (1.0 - pow(d, n)) / (1.0 - d)
	return minf(cap, raw)


func _weapon_upgrade(stat: String) -> Dictionary:
	var list: Variant = _pval("weapon_upgrades")
	if list == null:
		return {}
	for e: Variant in list as Array:
		var d: Dictionary = e as Dictionary
		if d != null and str(d.get("stat", "")) == stat:
			return d
	fail_test("contrato D-158: weapon_upgrades sem o stat '%s'" % stat)
	return {}


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "leveling": true, "pickup_drop_chance": 0.0}
	full.merge(cfg, true)
	if full.has("enemies") and full["enemies"] == null:
		full.erase("enemies")  # sem a chave: as levas normais da fase (com chefe, D-134)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_leveling", "get_player", "get_enemies", "get_run", "get_ground_height", "is_walkable"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	return m


func _lv(m: Node) -> Node:
	if m == null:
		return null
	var l: Node = m.call(&"get_leveling") as Node
	if l == null:
		fail_test("contrato D-158: com 'leveling' = true, get_leveling() devolve o no Leveling")
		return null
	for meth: String in LEVELING_API:
		if not need_method(l, meth):
			return null
	return l


## _points(n) falhando o teste se faltar ponto (devolve n pontos ou um vetor de zeros).
func _points_or_fail(n: int) -> Array:
	var pts: Array = await _points(n)
	if pts.size() < n:
		fail_test("pre-condicao: %d pontos andaveis no mapa %d (achou %d)" % [n, MAP_SEED, pts.size()])
		while pts.size() < n:
			pts.append(Vector3(12.0, 0.0, 12.0))
	return pts


## Pontos andaveis a 10-30 m da origem no mapa MAP_SEED (cacheados).
func _points(n: int) -> Array:
	if _pts_cache.size() >= n:
		return _pts_cache.slice(0, n)
	# Sonda sem a progressao (nao depende do codigo novo): so o mapa da semente.
	var probe: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [],
		"enemies_passive": true, "map_seed": MAP_SEED})
	if probe == null:
		return []
	await _step(3)
	var pts: Array = []
	var k: int = 0
	while pts.size() < 24 and k < 800:
		var a: float = float(k) * 2.399963
		var r: float = 10.0 + fposmod(float(k) * 1.7, 20.0)
		var x: float = cos(a) * r
		var z: float = sin(a) * r
		k += 1
		if bool(probe.call(&"is_walkable", x, z)):
			pts.append(Vector3(x, float(probe.call(&"get_ground_height", x, z)), z))
	probe.queue_free()
	await _step(2)
	_pts_cache = pts
	return pts.slice(0, mini(n, pts.size()))


func _place(m: Node, p: Node3D, x: float, z: float) -> void:
	p.call(&"stop")
	p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	p.reset_physics_interpolation()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _key(c: Dictionary) -> String:
	var kind: String = str(c.get("kind", ""))
	match kind:
		"melhoria_arma":
			return "melhoria_arma:%s:%s" % [c.get("id", ""), c.get("stat", "")]
		"cura":
			return "cura"
	return "%s:%s" % [kind, c.get("id", "")]


func _orb_sum(l: Node) -> float:
	var s: float = 0.0
	for o: Variant in l.call(&"get_orbs") as Array:
		s += float((o as Dictionary).get("xp", 0.0))
	return s


## Sobe um nivel (add_xp do que falta) e espera o painel abrir.
func _level_up(l: Node) -> void:
	l.call(&"add_xp", float(l.call(&"get_xp_to_next")) - float(l.call(&"get_xp")) + 0.01)
	await _step(2)


## Escolhe ate fechar todas as escolhas pendentes (carta 0).
func _drain(l: Node) -> void:
	var guard: int = 0
	while bool(l.call(&"is_choosing")) and guard < 20:
		l.call(&"choose_card", 0)
		guard += 1
		await _step(1)


## Confere uma rodada de cartas contra as regras do contrato §5. Devolve os tipos vistos.
func _check_cards(m: Node, l: Node, unlocked: Array, ctx: String) -> PackedStringArray:
	var kinds: PackedStringArray = PackedStringArray()
	var cards: Array = l.call(&"get_cards") as Array
	assert_eq(cards.size(), 3, "%s: 3 cartas" % ctx)
	var p: Node = m.call(&"get_player") as Node
	var kit: Array = p.call(&"get_weapon_ids") as Array
	var max_w: int = int((load(ARSENAL) as Resource).get("max_weapons"))
	var keys: Dictionary = {}
	for c: Variant in cards:
		var card: Dictionary = c as Dictionary
		if card == null:
			fail_test("%s: carta nao e Dictionary" % ctx)
			continue
		var kind: String = str(card.get("kind", ""))
		var key: String = _key(card)
		assert_false(keys.has(key), "%s: cartas distintas (%s repetida)" % [ctx, key])
		keys[key] = true
		assert_true(KINDS.has(kind), "%s: tipo valido (%s)" % [ctx, kind])
		assert_ne(str(card.get("name", "")).strip_edges(), "", "%s: carta com nome (%s)" % [ctx, key])
		assert_true(bool(l.call(&"is_card_valid", card)), "%s: is_card_valid(%s)" % [ctx, key])
		kinds.append(kind)
		var id: String = str(card.get("id", ""))
		match kind:
			"arma":
				assert_true(unlocked.has(id), "%s: arma liberada (%s)" % [ctx, id])
				assert_false(kit.has(id), "%s: arma fora do kit (%s)" % [ctx, id])
				assert_lt(kit.size(), max_w, "%s: carta de arma so com espaco no kit" % ctx)
			"melhoria_arma":
				assert_true(kit.has(id), "%s: melhoria de arma do kit (%s)" % [ctx, id])
				var stat: String = str(card.get("stat", ""))
				assert_true(WEAPON_STATS.has(stat), "%s: stat de arma valido (%s)" % [ctx, stat])
				var up: Dictionary = _weapon_upgrade(stat)
				if not up.is_empty():
					assert_lt(int(l.call(&"get_weapon_upgrade_level", id, stat)), int(up.get("max_level", 0)),
						"%s: melhoria abaixo do nivel maximo" % ctx)
			"tomo":
				var t: Resource = _tome(id)
				if t != null:
					assert_lt(float(p.call(&"get_upgrade_bonus", id)), float(t.get("stack_cap")) - 1.0e-6,
						"%s: tomo %s abaixo do teto" % [ctx, id])
	return kinds


func _kill_regulars(m: Node) -> void:
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		var u: Node = e as Node
		if u == null or not is_instance_valid(u) or CHEFE.is_boss(u):
			continue
		if u.has_method(&"is_dead") and bool(u.call(&"is_dead")):
			continue
		u.call(&"take_damage", 1.0e9, true)


# === dados =====================================================================================

func test_dados_da_progressao() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var s: GDScript = load(PARAMS_SCRIPT) as GDScript
	assert_eq(s.get_global_name(), &"LevelingParams", "class_name LevelingParams")
	var by_type: Variant = _pval("xp_by_type")
	if by_type == null:
		return
	var top: float = 0.0
	for t: String in TYPES:
		assert_true((by_type as Dictionary).has(t), "xp_by_type tem o tipo %s" % t)
		var v: float = float((by_type as Dictionary).get(t, 0.0))
		assert_between(v, 1.0, 10.0, "xp de %s em [1, 10]" % t)
		top = maxf(top, v)
	var boss: float = float(_pval("xp_boss"))
	assert_between(boss, 5.0, 40.0, "xp_boss em [5, 40]")
	assert_gte(boss, 3.0 * top, "o chefe vale ao menos 3x o maior comum")
	assert_between(float(_pval("xp_base")), 2.0, 10.0, "xp_base em [2, 10]")
	assert_between(float(_pval("xp_step")), 1.0, 6.0, "xp_step em [1, 6]")
	var prev: float = 0.0
	for lv: int in range(1, 21):
		var need: float = _xp_to_next(lv)
		assert_almost_eq(need, float(_pval("xp_base")) + float(_pval("xp_step")) * float(lv - 1), EPS,
			"xp_to_next(%d) = base + step (nivel - 1)" % lv)
		assert_gt(need, prev, "curva estritamente crescente (nivel %d)" % lv)
		prev = need
	assert_between(int(_pval("max_level")), 20, 99, "max_level em [20, 99]")
	var pick_r: float = float(_pval("orb_pickup_radius"))
	var mag_r: float = float(_pval("orb_magnet_radius"))
	assert_between(pick_r, 0.5, 1.5, "orb_pickup_radius em [0,5, 1,5]")
	assert_between(mag_r, 2.0, 5.0, "orb_magnet_radius em [2, 5] (ima curto)")
	assert_gt(mag_r, pick_r, "o ima alcanca mais que a coleta")
	assert_between(float(_pval("orb_magnet_speed")), 6.0, 20.0, "orb_magnet_speed em [6, 20]")
	assert_between(int(_pval("orb_max")), 24, 96, "orb_max em [24, 96]")
	assert_eq(int(_pval("cards_per_level")), 3, "3 cartas por nivel")
	var w: Dictionary = _pval("card_weights") as Dictionary
	for k: String in ["arma", "melhoria_arma", "tomo"]:
		assert_gt(float(w.get(k, 0.0)), 0.0, "card_weights[%s] > 0" % k)
	assert_between(float(_pval("choice_lock_seconds")), 0.3, 1.0, "choice_lock_seconds em [0,3, 1,0]")
	assert_between(int(_pval("boss_extra_choices")), 1, 2, "boss_extra_choices em [1, 2]")
	assert_eq(str(_pval("boss_reward")), "escolha", "fase 2: o chefe da escolha (bau e da fase 3)")
	assert_between(float(_pval("fallback_heal_frac")), 0.1, 0.5, "fallback_heal_frac em [0,1, 0,5]")


func test_dados_das_melhorias_de_arma() -> void:
	var totals: Dictionary = {}
	for stat: String in WEAPON_STATS:
		var up: Dictionary = _weapon_upgrade(stat)
		if up.is_empty():
			return
		var per: float = float(up.get("per_level", 0.0))
		var mx: int = int(up.get("max_level", 0))
		assert_between(per, 0.03, 0.15, "%s: per_level em [0,03, 0,15]" % stat)
		assert_between(mx, 2, 6, "%s: max_level em [2, 6]" % stat)
		totals[stat] = per * float(mx)
	var atk: Resource = _tome("ataque")
	var dmg: Resource = _tome("dano")
	if atk == null or dmg == null:
		return
	assert_lte((1.0 + float(atk.get("stack_cap"))) * (1.0 + float(totals["cadencia"])), ATTACK_FACTOR_MAX + EPS,
		"teto de ataque (D-157) x cadencia maxima <= 1,5")
	assert_lte((1.0 + float(dmg.get("stack_cap"))) * (1.0 + float(totals["dano"])), DAMAGE_FACTOR_MAX + EPS,
		"teto do tomo de dano x dano de arma maximo <= 2,0")
	assert_lte(1.0 + float(totals["alcance"]), RANGE_FACTOR_MAX + EPS, "alcance de arma maximo <= 1,3")


func test_dados_dos_tomos() -> void:
	var p: Resource = _params()
	if p == null or not need_method(p, "tome_ids"):
		return
	var ids: PackedStringArray = p.call(&"tome_ids") as PackedStringArray
	for id: String in SHARED + OWN_TOMES:
		assert_true(ids.has(id), "tome_ids() tem %s" % id)
	assert_eq(ids.size(), 12, "12 tomos (D-171: 7 da D-158 + 5 novos)")
	var shared: Variant = _pval("shared_tomes")
	if shared != null:
		var sh: PackedStringArray = PackedStringArray(shared as Array) if shared is Array else shared as PackedStringArray
		assert_eq(Array(sh).size(), 3, "shared_tomes = os 3 da D-157")
		for id: String in SHARED:
			assert_true(sh.has(id), "shared_tomes tem %s" % id)
	var pset: Resource = load(PICKUPS)
	for id: String in SHARED:
		var t: Resource = _tome(id)
		var item: Resource = pset.call(&"get_item", id) as Resource
		assert_true(t != null and t == item, "tomo %s e o MESMO PickupItem da D-157 (mesma pilha e teto)" % id)
	for id: String in OWN_TOMES:
		var t: Resource = _tome(id)
		if t == null:
			continue
		assert_eq(str(t.get("id")), id, "id do tomo %s" % id)
		assert_eq(str(t.get("kind")), "tomo", "%s: kind = tomo" % id)
		assert_eq(str(t.get("buff_stat")), str(OWN_STAT[id]), "%s: buff_stat" % id)
		var b: float = float(t.get("stack_bonus"))
		var d: float = float(t.get("stack_decay"))
		var cap: float = float(t.get("stack_cap"))
		var rg: Array = TOME_RANGE[id] as Array
		assert_between(b, float((rg[0] as Array)[0]), float((rg[0] as Array)[1]), "%s: stack_bonus na faixa" % id)
		assert_between(cap, float((rg[1] as Array)[0]), float((rg[1] as Array)[1]), "%s: stack_cap na faixa" % id)
		assert_between(d, DECAY_MIN, DECAY_MAX, "%s: stack_decay em [0,6, 0,9]" % id)
		assert_lte(b, FIRST_STACK_MAX_SHARE * cap + EPS, "%s: 1a pilha <= 40%% do teto" % id)
		assert_lt(bonus_of(b, d, cap, STACKS_BELOW_CAP), cap - 1.0e-6, "%s: 3 pilhas ainda abaixo do teto" % id)


# === ligado so quando pedido ===================================================================

func test_sem_leveling_nada_muda() -> void:
	var pts: Array = await _points_or_fail(2)
	var m: Node = await _mode({"leveling": false, "enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee"}]})
	if m == null:
		return
	assert_null(m.call(&"get_leveling"), "sem 'leveling': get_leveling() nulo")
	assert_null(m.find_child("XpOrbs", true, false), "sem 'leveling': nenhum no de orbes")
	assert_null(m.find_child("XpBar", true, false), "sem 'leveling': nenhuma barra de experiencia")
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _step(3)
	assert_eq(Log.find(LOG_CAT, "xp_dropped").size(), 0, "sem 'leveling': nenhum orbe solto")


func test_flow_liga_a_progressao_no_jogo_real() -> void:
	var s: GDScript = need_script(FLOW)
	if s == null:
		return
	for sub: String in ["misto", "range", "melee", "survivor"]:
		var extra: Dictionary = s.call(&"play_extra", "kiting", 300.0, sub) as Dictionary
		assert_true(bool(extra.get("leveling", false)), "Flow.play_extra(kiting, %s) liga a progressao" % sub)


# === orbes =====================================================================================

func test_morte_pela_heroina_solta_orbe_com_valor_do_tipo() -> void:
	var pts: Array = await _points_or_fail(4)
	if pts.size() < 4:
		fail_test("pre-condicao: 4 pontos andaveis")
		return
	var list: Array = []
	for i: int in 4:
		list.append({"pos": [pts[i].x, 0.0, pts[i].z], "type": TYPES[i]})
	var m: Node = await _mode({"enemies": list})
	var l: Node = _lv(m)
	if l == null:
		return
	var by_type: Dictionary = _pval("xp_by_type") as Dictionary
	var enemies: Array = (m.call(&"get_enemies") as Array).duplicate()
	assert_eq(enemies.size(), 4, "pre-condicao: 4 inimigos")
	for e: Variant in enemies:
		var u: Node3D = e as Node3D
		var at: Vector3 = u.global_position
		var kind: String = str(u.get(&"enemy_type"))
		var before: int = (l.call(&"get_orbs") as Array).size()
		u.call(&"take_damage", 1.0e9, true)
		await _step(2)
		var orbs: Array = l.call(&"get_orbs") as Array
		assert_eq(orbs.size(), before + 1, "%s morto pela heroina: 1 orbe" % kind)
		if orbs.size() <= before:
			continue
		var o: Dictionary = orbs[orbs.size() - 1] as Dictionary
		var pos: Vector3 = o.get("pos", Vector3.INF) as Vector3
		assert_almost_eq(float(o.get("xp", 0.0)), float(by_type.get(kind, -1.0)), EPS, "%s: xp do tipo (dados)" % kind)
		assert_lte(_flat(pos, at), ORB_NEAR, "%s: orbe perto de onde morreu" % kind)
		assert_lte(absf(pos.y - float(m.call(&"get_ground_height", pos.x, pos.z))), ORB_GROUND_TOL,
			"%s: orbe no chao do relevo" % kind)
	assert_eq(Log.find(LOG_CAT, "xp_dropped").size(), 4, "log xp_dropped por orbe")
	assert_almost_eq(float(l.call(&"get_total_xp")), 0.0, EPS, "longe da heroina: nada coletado ainda")


func test_morte_que_nao_e_da_heroina_nao_solta_orbe() -> void:
	var pts: Array = await _points_or_fail(1)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee"}]})
	var l: Node = _lv(m)
	if l == null:
		return
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e9, false)
	await _step(3)
	assert_eq((l.call(&"get_orbs") as Array).size(), 0, "morte que nao e da heroina nao solta orbe")


func test_xp_auto_collect_entra_na_hora_sem_orbe() -> void:
	var pts: Array = await _points_or_fail(1)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "goo"}], "xp_auto_collect": true})
	var l: Node = _lv(m)
	if l == null:
		return
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _step(2)
	assert_eq((l.call(&"get_orbs") as Array).size(), 0, "xp_auto_collect: sem orbe no chao")
	assert_almost_eq(float(l.call(&"get_total_xp")), float((_pval("xp_by_type") as Dictionary)["goo"]), EPS,
		"xp_auto_collect: a experiencia do gosmento entra na hora")


func test_orbe_fora_do_ima_fica_e_dentro_voa_ate_ela() -> void:
	var pts: Array = await _points_or_fail(6)
	var m: Node = await _mode({"enemies": []})
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var q: Vector3 = pts[0] as Vector3
	var mag: float = float(l.call(&"get_magnet_radius"))
	var pick: float = float(l.call(&"get_pickup_radius"))
	assert_almost_eq(mag, float(_pval("orb_magnet_radius")), EPS, "sem tomo: ima = orb_magnet_radius")
	assert_almost_eq(pick, float(_pval("orb_pickup_radius")), EPS, "raio de coleta dos dados")
	# Heroina longe: o orbe fica parado.
	if bool(m.call(&"is_walkable", q.x + mag + 3.0, q.z)):
		_place(m, p, q.x + mag + 3.0, q.z)
	else:
		_place(m, p, 0.0, 0.0)
	assert_true(bool(l.call(&"drop_xp", q.x, q.z, 5.0)), "drop_xp solta o orbe")
	await _step(2)
	var o0: Dictionary = (l.call(&"get_orbs") as Array)[0] as Dictionary
	var start: Vector3 = o0["pos"] as Vector3
	if _flat(start, p.global_position) <= mag + 0.5:
		fail_test("pre-condicao: heroina fora do ima")
		return
	await _step(30)
	var o1: Dictionary = (l.call(&"get_orbs") as Array)[0] as Dictionary
	assert_lte(_flat(o1["pos"] as Vector3, start), 0.05, "fora do ima o orbe fica parado")
	assert_almost_eq(float(l.call(&"get_total_xp")), 0.0, EPS, "nada coletado de longe")
	# Heroina dentro do ima (fora do raio de coleta): o orbe voa ate ela.
	var placed: bool = false
	var want: float = (mag + pick) * 0.5
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0
		var hx: float = start.x + cos(a) * want
		var hz: float = start.z + sin(a) * want
		if bool(m.call(&"is_walkable", hx, hz)):
			_place(m, p, hx, hz)
			placed = true
			break
	if not placed:
		fail_test("pre-condicao: ponto andavel dentro do ima")
		return
	var frames: int = ceili((mag / float(_pval("orb_magnet_speed")) + 0.5) * float(Engine.physics_ticks_per_second))
	var got: bool = false
	for f: int in frames:
		await get_tree().physics_frame
		if (l.call(&"get_orbs") as Array).is_empty():
			got = true
			break
	assert_true(got, "dentro do ima o orbe voa ate ela e e coletado (<= ima/velocidade + 0,5 s)")
	assert_almost_eq(float(l.call(&"get_total_xp")), 5.0, EPS, "o valor do orbe entra na experiencia")
	assert_gte(Log.find(LOG_CAT, "xp_collected").size(), 1, "log xp_collected")


func test_orbe_no_raio_de_coleta_entra_em_2_quadros() -> void:
	var pts: Array = await _points_or_fail(1)
	var m: Node = await _mode({"enemies": []})
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var q: Vector3 = pts[0] as Vector3
	_place(m, p, q.x, q.z)
	l.call(&"drop_xp", q.x, q.z, 3.0)
	await _step(2)
	assert_eq((l.call(&"get_orbs") as Array).size(), 0, "em cima do orbe: coletado em <= 2 quadros")
	assert_almost_eq(float(l.call(&"get_total_xp")), 3.0, EPS, "xp do orbe entrou")


func test_orbes_em_pool_sem_criar_nos() -> void:
	var pts: Array = await _points_or_fail(10)
	var m: Node = await _mode({"enemies": []})
	var l: Node = _lv(m)
	if l == null:
		return
	var root: Node = m.find_child("XpOrbs", true, false)
	assert_not_null(root, "contrato D-158: no 'XpOrbs' (pool dos orbes)")
	if root == null:
		return
	var ids: Dictionary = {}
	for n: Node in root.find_children("*", "", true, false):
		ids[n.get_instance_id()] = true
	var p: Node3D = m.call(&"get_player") as Node3D
	for i: int in 10:
		var q: Vector3 = pts[i] as Vector3
		l.call(&"drop_xp", q.x, q.z, 1.0)
	await _step(2)
	for i: int in 10:
		var q: Vector3 = pts[i] as Vector3
		_place(m, p, q.x, q.z)
		await _step(2)
	var after: Dictionary = {}
	for n: Node in root.find_children("*", "", true, false):
		after[n.get_instance_id()] = true
	assert_eq(after.keys().size(), ids.keys().size(), "soltar e coletar orbes nao cria nem apaga nos (D-002)")
	for k: Variant in after:
		assert_true(ids.has(k), "mesmos nos no pool")


func test_pool_cheio_soma_no_orbe_mais_antigo() -> void:
	var pts: Array = await _points_or_fail(4)
	var m: Node = await _mode({"enemies": []})
	var l: Node = _lv(m)
	if l == null:
		return
	var cap: int = int(_pval("orb_max"))
	var p: Node3D = m.call(&"get_player") as Node3D
	_place(m, p, 0.0, 0.0)
	var total: float = 0.0
	for i: int in cap + 5:
		var q: Vector3 = pts[i % pts.size()] as Vector3
		l.call(&"drop_xp", q.x, q.z, 1.0 + float(i % 3))
		total += 1.0 + float(i % 3)
	await _step(2)
	assert_eq((l.call(&"get_orbs") as Array).size(), cap, "no maximo orb_max orbes no chao")
	assert_almost_eq(_orb_sum(l), total, EPS, "com o pool cheio a experiencia soma no mais antigo (nada se perde)")


# === subida de nivel ===========================================================================

func test_subida_de_nivel_abre_3_cartas_e_pausa() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	assert_eq(int(l.call(&"get_level")), 1, "comeca no nivel 1")
	assert_almost_eq(float(l.call(&"get_xp_to_next")), _xp_to_next(1), EPS, "get_xp_to_next = xp_to_next(1)")
	assert_false(bool(l.call(&"is_choosing")), "sem subida, sem painel")
	l.call(&"add_xp", _xp_to_next(1) - 0.5)
	await _step(2)
	assert_eq(int(l.call(&"get_level")), 1, "abaixo do limiar nao sobe")
	assert_false(bool(l.call(&"is_choosing")), "abaixo do limiar sem painel")
	l.call(&"add_xp", 1.0)
	await _step(2)
	assert_eq(int(l.call(&"get_level")), 2, "cruzou o limiar: nivel 2")
	assert_almost_eq(float(l.call(&"get_xp")), 0.5, EPS, "sobra 0,5 de experiencia no nivel novo")
	assert_true(bool(l.call(&"is_choosing")), "subiu: painel de escolha aberto")
	assert_eq((l.call(&"get_cards") as Array).size(), 3, "3 cartas")
	assert_eq(int(l.call(&"get_pending_choices")), 1, "1 escolha pendente")
	var ups: Array[Dictionary] = Log.find(LOG_CAT, "level_up")
	assert_eq(ups.size(), 1, "log level_up")
	if ups.size() == 1:
		assert_eq(int((ups[0]["data"] as Dictionary).get("level", 0)), 2, "level_up com o nivel novo")
	assert_eq(Log.find(LOG_CAT, "choice_open").size(), 1, "log choice_open")


func test_duas_subidas_de_uma_vez_viram_duas_escolhas() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	l.call(&"add_xp", _xp_to_next(1) + _xp_to_next(2))
	await _step(2)
	assert_eq(int(l.call(&"get_level")), 3, "duas subidas")
	assert_eq(int(l.call(&"get_pending_choices")), 2, "duas escolhas pendentes")
	assert_true(bool(l.call(&"choose_card", 0)), "choose_card(0)")
	await _step(2)
	assert_true(bool(l.call(&"is_choosing")), "a segunda escolha abre em seguida")
	assert_eq(int(l.call(&"get_pending_choices")), 1, "falta 1")
	assert_true(bool(l.call(&"choose_card", 2)), "choose_card(2)")
	await _step(2)
	assert_false(bool(l.call(&"is_choosing")), "sem pendentes, o jogo retoma")
	assert_eq((l.call(&"get_picks") as Array).size(), 2, "2 escolhas registradas")
	assert_eq(Log.find(LOG_CAT, "card_chosen").size(), 2, "log card_chosen por escolha")


func test_partida_para_enquanto_escolhe() -> void:
	var pts: Array = await _points_or_fail(1)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee"}],
		"enemies_passive": false})
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	p.call(&"grant_invulnerability", 1.0e6)
	await _step(5)
	await _level_up(l)
	assert_true(bool(l.call(&"is_choosing")), "pre-condicao: escolhendo")
	p.call(&"command_move", Vector3(6.0, 0.0, 0.0))
	var run: Object = m.call(&"get_run") as Object
	var t0: float = float((run.get("clock") as Object).get("elapsed"))
	var hp0: Vector3 = p.global_position
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	var ep0: Vector3 = e.global_position
	await _step(30)
	assert_almost_eq(float((run.get("clock") as Object).get("elapsed")), t0, EPS, "escolhendo: o relogio da partida para")
	assert_lte(_flat(p.global_position, hp0), 0.01, "escolhendo: a heroina nao anda")
	assert_lte(_flat(e.global_position, ep0), 0.01, "escolhendo: o inimigo nao anda")
	l.call(&"choose_card", 0)
	await _step(30)
	assert_gt(float((run.get("clock") as Object).get("elapsed")), t0 + 0.2, "escolheu: o relogio volta a andar")


# === cartas ====================================================================================

func test_cartas_validas_ao_longo_de_30_subidas() -> void:
	# D-158 fase 1: save novo comeca com 1 espaco de arma; o teste precisa de 2.
	var m: Node = await _mode({"unlocked_weapons": EXTRA_WEAPONS, "weapons": [DEFAULT_WEAPON], "weapon_slots": 2})
	var l: Node = _lv(m)
	if l == null:
		return
	var seen: Dictionary = {}
	for k: int in 30:
		await _level_up(l)
		if not bool(l.call(&"is_choosing")):
			fail_test("subida %d: painel nao abriu" % k)
			return
		for kind: String in _check_cards(m, l, EXTRA_WEAPONS, "subida %d" % (k + 1)):
			seen[kind] = true
		# Escolhe uma carta que nao seja arma (o kit continua com espaco e a carta de arma pode voltar).
		var cards: Array = l.call(&"get_cards") as Array
		var pick: int = 0
		for i: int in cards.size():
			if str((cards[i] as Dictionary).get("kind", "")) != "arma":
				pick = i
				break
		l.call(&"choose_card", pick)
		await _step(1)
	for kind: String in ["arma", "melhoria_arma", "tomo"]:
		assert_true(seen.has(kind), "em 30 subidas aparece carta do tipo %s" % kind)


func test_kit_cheio_nao_oferece_arma() -> void:
	var m: Node = await _mode({"unlocked_weapons": EXTRA_WEAPONS, "weapons": [DEFAULT_WEAPON, "arco_longo"]})
	var l: Node = _lv(m)
	if l == null:
		return
	for k: int in 15:
		await _level_up(l)
		for c: Variant in l.call(&"get_cards") as Array:
			assert_ne(str((c as Dictionary).get("kind", "")), "arma", "kit com 2 armas: nenhuma carta de arma")
		l.call(&"choose_card", 0)
		await _step(1)


func test_save_novo_nao_oferece_arma() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	for k: int in 15:
		await _level_up(l)
		for c: Variant in l.call(&"get_cards") as Array:
			assert_ne(str((c as Dictionary).get("kind", "")), "arma", "save novo (so o padrao): nenhuma carta de arma")
		l.call(&"choose_card", 0)
		await _step(1)


func test_tomo_no_teto_nao_aparece() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node = m.call(&"get_player") as Node
	var vel: Resource = _tome("velocidade")
	if vel == null:
		return
	for k: int in 40:
		p.call(&"add_upgrade", vel)  # pilhas que cairam dos monstros (D-157)
	assert_false(bool(l.call(&"is_card_valid", {"kind": "tomo", "id": "velocidade"})),
		"velocidade no teto (pelas quedas): o tomo nao e valido")
	for k: int in 20:
		await _level_up(l)
		for c: Variant in l.call(&"get_cards") as Array:
			assert_ne(_key(c as Dictionary), "tomo:velocidade", "tomo no teto nao aparece")
		l.call(&"choose_card", 0)
		await _step(1)


func test_cartas_sao_deterministicas() -> void:
	var runs: Array = []
	for r: int in 2:
		var m: Node = await _mode({"unlocked_weapons": EXTRA_WEAPONS, "weapons": [DEFAULT_WEAPON]})
		var l: Node = _lv(m)
		if l == null:
			return
		var keys: PackedStringArray = PackedStringArray()
		for k: int in 6:
			await _level_up(l)
			for c: Variant in l.call(&"get_cards") as Array:
				keys.append(_key(c as Dictionary))
			l.call(&"choose_card", 1)
			await _step(1)
		runs.append(keys)
		m.queue_free()
		await _step(2)
	assert_eq(runs[0], runs[1], "mesma semente e mesmas escolhas: mesmas cartas")


# === efeitos ===================================================================================

func test_tomo_compartilhado_soma_na_pilha_da_queda() -> void:
	var m: Node = await _mode({"pickup_lifetime_seconds": 600.0})
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var pk: Node = m.call(&"get_pickups") as Node
	var vel: Resource = _tome("velocidade")
	if pk == null or vel == null:
		fail_test("pre-condicao: itens ligados e tomo de velocidade")
		return
	# Queda da D-157 (continua: "os itens sao dropados ao matar os monstros").
	var i: int = int(pk.call(&"drop_item", "velocidade", 0.0, 0.0))
	assert_gte(i, 0, "a melhoria de velocidade ainda cai (D-157)")
	await _step(3)
	assert_eq(int(p.call(&"get_upgrade_stacks", "velocidade")), 1, "coletou a queda: 1 pilha")
	assert_true(bool(l.call(&"apply_card", {"kind": "tomo", "id": "velocidade"})), "apply_card(tomo velocidade)")
	assert_eq(int(p.call(&"get_upgrade_stacks", "velocidade")), 2, "o tomo soma na MESMA pilha da queda")
	var want: float = bonus_of(float(vel.get("stack_bonus")), float(vel.get("stack_decay")), float(vel.get("stack_cap")), 2)
	assert_almost_eq(float(p.call(&"get_upgrade_bonus", "velocidade")), want, EPS, "bonus de 2 pilhas pela formula da D-157")
	assert_almost_eq(float(p.call(&"current_move_speed")), num(p, "move_speed") * (1.0 + want), 0.01,
		"velocidade com o bonus somado")


func test_tomos_de_ataque_e_recarga_somam_na_pilha() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node = m.call(&"get_player") as Node
	var i0: float = float(p.call(&"get_attack_interval"))
	var cd0: float = float(p.call(&"cooldown_duration", "q"))
	assert_true(bool(l.call(&"apply_card", {"kind": "tomo", "id": "ataque"})), "apply_card(tomo ataque)")
	assert_true(bool(l.call(&"apply_card", {"kind": "tomo", "id": "recarga"})), "apply_card(tomo recarga)")
	var ba: float = float(p.call(&"get_upgrade_bonus", "ataque"))
	var br: float = float(p.call(&"get_upgrade_bonus", "recarga"))
	assert_eq(int(p.call(&"get_upgrade_stacks", "ataque")), 1, "1 pilha de ataque")
	assert_eq(int(p.call(&"get_upgrade_stacks", "recarga")), 1, "1 pilha de recarga")
	assert_almost_eq(float(p.call(&"get_attack_interval")), i0 / (1.0 + ba), EPS, "intervalo / (1 + bonus)")
	assert_almost_eq(float(p.call(&"cooldown_duration", "q")), cd0 * (1.0 - br), EPS, "recarga x (1 - bonus)")


func test_tomos_novos_mudam_os_atributos() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node = m.call(&"get_player") as Node
	var d0: float = float(p.call(&"attack_damage"))
	var mx0: float = num(p, "max_hp")
	var hp0: float = num(p, "hp")
	var mag0: float = float(l.call(&"get_magnet_radius"))
	for id: String in OWN_TOMES:
		assert_true(bool(l.call(&"apply_card", {"kind": "tomo", "id": id})), "apply_card(tomo %s)" % id)
		assert_eq(int(p.call(&"get_upgrade_stacks", id)), 1, "tomo %s: 1 pilha" % id)
	var bd: float = float(p.call(&"get_upgrade_bonus", "dano"))
	var bv: float = float(p.call(&"get_upgrade_bonus", "vida"))
	var bc: float = float(p.call(&"get_upgrade_bonus", "coleta"))
	var bx: float = float(p.call(&"get_upgrade_bonus", "experiencia"))
	for pair: Array in [[bd, "dano"], [bv, "vida"], [bc, "coleta"], [bx, "experiencia"]]:
		var t: Resource = _tome(str(pair[1]))
		if t != null:
			assert_almost_eq(float(pair[0]), float(t.get("stack_bonus")), EPS, "1 pilha de %s = stack_bonus" % pair[1])
	assert_almost_eq(float(p.call(&"attack_damage")), d0 * (1.0 + bd), EPS, "tomo dano: dano x (1 + bonus)")
	assert_almost_eq(num(p, "max_hp"), mx0 * (1.0 + bv), EPS, "tomo vida: vida maxima x (1 + bonus)")
	assert_almost_eq(num(p, "hp"), hp0 + mx0 * bv, EPS, "tomo vida: a vida atual sobe o mesmo tanto")
	assert_almost_eq(float(l.call(&"get_magnet_radius")), mag0 * (1.0 + bc), EPS, "tomo coleta: ima x (1 + bonus)")
	var x0: float = float(l.call(&"get_total_xp"))
	l.call(&"add_xp", 1.0)
	assert_almost_eq(float(l.call(&"get_total_xp")) - x0, 1.0 + bx, EPS, "tomo experiencia: ganho x (1 + bonus)")


func test_melhorias_de_arma() -> void:
	var m: Node = await _mode({"unlocked_weapons": EXTRA_WEAPONS, "weapons": [DEFAULT_WEAPON, "arco_longo"]})
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node = m.call(&"get_player") as Node
	assert_eq(str(p.call(&"get_weapon_id")), DEFAULT_WEAPON, "pre-condicao: o padrao na mao")
	p.call(&"select_weapon", 1)
	var arco_dmg: float = float(p.call(&"attack_damage"))
	p.call(&"select_weapon", 0)
	var d0: float = float(p.call(&"attack_damage"))
	var i0: float = float(p.call(&"get_attack_interval"))
	var r0: float = float(p.call(&"get_attack_range"))
	var per: Dictionary = {}
	for stat: String in WEAPON_STATS:
		var up: Dictionary = _weapon_upgrade(stat)
		if up.is_empty():
			return
		per[stat] = float(up.get("per_level", 0.0))
	for k: int in 2:
		assert_true(bool(l.call(&"apply_card", {"kind": "melhoria_arma", "id": DEFAULT_WEAPON, "stat": "dano"})),
			"apply_card(melhoria dano) %d" % (k + 1))
	assert_true(bool(l.call(&"apply_card", {"kind": "melhoria_arma", "id": DEFAULT_WEAPON, "stat": "cadencia"})), "cadencia")
	assert_true(bool(l.call(&"apply_card", {"kind": "melhoria_arma", "id": DEFAULT_WEAPON, "stat": "alcance"})), "alcance")
	assert_eq(int(l.call(&"get_weapon_upgrade_level", DEFAULT_WEAPON, "dano")), 2, "2 niveis de dano")
	assert_almost_eq(float(p.call(&"attack_damage")), d0 * (1.0 + 2.0 * float(per["dano"])), EPS, "dano x (1 + per x niveis)")
	assert_almost_eq(float(p.call(&"get_attack_interval")), i0 / (1.0 + float(per["cadencia"])), EPS, "intervalo / (1 + per)")
	assert_almost_eq(float(p.call(&"get_attack_range")), r0 * (1.0 + float(per["alcance"])), EPS, "alcance x (1 + per)")
	p.call(&"select_weapon", 1)
	assert_almost_eq(float(p.call(&"attack_damage")), arco_dmg, EPS, "a melhoria e da arma: o arco nao ganhou dano")


func test_melhoria_de_arma_no_maximo_nao_e_valida() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var up: Dictionary = _weapon_upgrade("cadencia")
	if up.is_empty():
		return
	var card: Dictionary = {"kind": "melhoria_arma", "id": DEFAULT_WEAPON, "stat": "cadencia"}
	for k: int in int(up.get("max_level", 0)):
		assert_true(bool(l.call(&"apply_card", card)), "nivel %d de cadencia" % (k + 1))
	assert_false(bool(l.call(&"is_card_valid", card)), "no nivel maximo a melhoria nao e valida")
	assert_false(bool(l.call(&"apply_card", card)), "apply_card de carta invalida devolve false")
	assert_eq(int(l.call(&"get_weapon_upgrade_level", DEFAULT_WEAPON, "cadencia")), int(up.get("max_level", 0)),
		"nao passa do maximo")
	assert_false(bool(l.call(&"is_card_valid", {"kind": "melhoria_arma", "id": "arco_longo", "stat": "dano"})),
		"arma fora do kit: melhoria invalida")


func test_carta_de_arma_entra_no_kit_sem_trocar_a_mao() -> void:
	# D-158 fase 1: save novo comeca com 1 espaco de arma; o teste precisa de 2.
	var m: Node = await _mode({"unlocked_weapons": EXTRA_WEAPONS, "weapons": [DEFAULT_WEAPON], "weapon_slots": 2})
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node = m.call(&"get_player") as Node
	assert_false(bool(l.call(&"is_card_valid", {"kind": "arma", "id": "lanca_geada"})), "arma travada: invalida")
	assert_false(bool(l.call(&"is_card_valid", {"kind": "arma", "id": DEFAULT_WEAPON})), "arma ja no kit: invalida")
	assert_true(bool(l.call(&"apply_card", {"kind": "arma", "id": "besta_rapida"})), "apply_card(arma besta)")
	var kit: Array = p.call(&"get_weapon_ids") as Array
	assert_true(kit.has("besta_rapida"), "a arma entrou no kit")
	assert_eq(str(p.call(&"get_weapon_id")), DEFAULT_WEAPON, "a mao nao muda")
	p.call(&"select_weapon", 1)
	assert_eq(str(p.call(&"get_weapon_id")), "besta_rapida", "troca com 2 (slot 1) pega a arma nova")
	assert_false(bool(l.call(&"is_card_valid", {"kind": "arma", "id": "arco_longo"})), "kit cheio: outra arma invalida")


func test_sanidade_com_tudo_no_maximo() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node = m.call(&"get_player") as Node
	var i0: float = float(p.call(&"get_attack_interval"))
	var d0: float = float(p.call(&"attack_damage"))
	var r0: float = float(p.call(&"get_attack_range"))
	var atk: Resource = _tome("ataque")
	for k: int in 60:
		p.call(&"add_upgrade", atk)
	for card: Dictionary in [{"kind": "tomo", "id": "dano"}, {"kind": "melhoria_arma", "id": DEFAULT_WEAPON, "stat": "dano"},
			{"kind": "melhoria_arma", "id": DEFAULT_WEAPON, "stat": "cadencia"},
			{"kind": "melhoria_arma", "id": DEFAULT_WEAPON, "stat": "alcance"}]:
		var g: int = 0
		while bool(l.call(&"is_card_valid", card)) and g < 80:
			l.call(&"apply_card", card)
			g += 1
	assert_gte(float(p.call(&"get_attack_interval")), i0 / ATTACK_FACTOR_MAX - EPS, "ataque no maximo: <= 1,5x mais rapido")
	assert_lte(float(p.call(&"attack_damage")), d0 * DAMAGE_FACTOR_MAX + EPS, "dano no maximo: <= 2,0x")
	assert_lte(float(p.call(&"get_attack_range")), r0 * RANGE_FACTOR_MAX + EPS, "alcance no maximo: <= 1,3x")


func test_cura_quando_faltam_opcoes() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node = m.call(&"get_player") as Node
	p.set(&"hp", num(p, "max_hp") * 0.2)
	assert_true(bool(l.call(&"apply_card", {"kind": "cura", "id": "cura"})), "apply_card(cura)")
	assert_almost_eq(num(p, "hp"), num(p, "max_hp") * (0.2 + float(_pval("fallback_heal_frac"))), 0.01,
		"cura fallback_heal_frac da vida maxima")


func test_escolher_registra_e_emite() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	watch_signals(l)
	await _level_up(l)
	var cards: Array = l.call(&"get_cards") as Array
	if cards.size() < 2:
		fail_test("pre-condicao: cartas abertas")
		return
	var key: String = _key(cards[1] as Dictionary)
	assert_true(bool(l.call(&"choose_card", 1)), "choose_card(1)")
	assert_eq(l.call(&"get_picks") as Array, [key], "get_picks tem a chave da carta escolhida")
	assert_signal_emitted(l, "leveled_up", "sinal leveled_up")
	assert_signal_emitted_with_parameters(l, "card_chosen", [key])
	var ev: Array[Dictionary] = Log.find(LOG_CAT, "card_chosen")
	assert_eq(ev.size(), 1, "log card_chosen")
	if ev.size() == 1:
		assert_eq(str((ev[0]["data"] as Dictionary).get("key", "")), key, "log card_chosen com a chave")
	assert_false(bool(l.call(&"choose_card", 0)), "sem painel aberto choose_card devolve false")


# === chefe =====================================================================================

func test_chefe_da_escolha_extra_orbe_e_mantem_a_queda_da_d157() -> void:
	var m: Node = await _mode({"enemies": null, "pickup_lifetime_seconds": 600.0})
	var l: Node = _lv(m)
	if l == null:
		return
	(m.call(&"get_player") as Node3D).call(&"grant_invulnerability", 36000.0)
	var b: Node3D = null
	for k: int in 8:
		await _drain(l)
		_kill_regulars(m)
		await _step(2)
		await _drain(l)
		b = m.call(&"get_boss") as Node3D if m.has_method(&"get_boss") else null
		if b != null:
			break
	if b == null:
		fail_test("D-134: limpos os comuns, o chefe nao entrou")
		return
	await _drain(l)
	Log.clear_buffer()
	var pend0: int = int(l.call(&"get_pending_choices"))
	b.call(&"take_damage", 1.0e9, true)
	await _step(2)
	var extra: int = int(_pval("boss_extra_choices"))
	assert_true(bool(l.call(&"is_choosing")), "chefe morto pela heroina: painel de escolha aberto")
	assert_gte(int(l.call(&"get_pending_choices")), pend0 + extra, "boss_extra_choices escolhas a mais")
	var boss_open: bool = false
	for ev: Dictionary in Log.find(LOG_CAT, "choice_open"):
		if bool((ev["data"] as Dictionary).get("boss", false)):
			boss_open = true
	assert_true(boss_open, "log choice_open com boss = true")
	var boss_orb: bool = false
	for ev: Dictionary in Log.find(LOG_CAT, "xp_dropped"):
		if absf(float((ev["data"] as Dictionary).get("xp", 0.0)) - float(_pval("xp_boss"))) < EPS:
			boss_orb = true
	assert_true(boss_orb, "o chefe solta o orbe de xp_boss")
	var boss_item: bool = false
	for ev: Dictionary in Log.find("pickup", "dropped"):
		if bool((ev["data"] as Dictionary).get("boss", false)):
			boss_item = true
	assert_true(boss_item, "a queda garantida da D-157 continua (correcao do usuario: itens caem dos monstros)")


# === reinicio e partida nova ===================================================================

func test_reinicio_de_fase_mantem_nivel_e_escolhas() -> void:
	var pts: Array = await _points_or_fail(1)
	# D-158 fase 1: save novo comeca com 1 espaco de arma; o teste precisa de 2.
	var m: Node = await _mode({"unlocked_weapons": EXTRA_WEAPONS, "weapons": [DEFAULT_WEAPON], "weapon_slots": 2})
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	await _level_up(l)
	await _level_up(l)
	await _drain(l)
	l.call(&"add_xp", 1.0)
	l.call(&"apply_card", {"kind": "melhoria_arma", "id": DEFAULT_WEAPON, "stat": "dano"})
	l.call(&"apply_card", {"kind": "tomo", "id": "vida"})
	l.call(&"apply_card", {"kind": "arma", "id": "arco_longo"})
	var q: Vector3 = pts[0] as Vector3
	l.call(&"drop_xp", q.x, q.z, 2.0)
	await _step(2)
	var lvl: int = int(l.call(&"get_level"))
	var xp: float = float(l.call(&"get_xp"))
	var picks: Array = (l.call(&"get_picks") as Array).duplicate()
	var mx: float = num(p, "max_hp")
	var d: float = float(p.call(&"attack_damage"))
	p.call(&"take_hit", 1.0, "teste", "auto")
	await _step(3)
	assert_gte(int((m.call(&"get_run") as Object).get("phase_restarts")), 1, "o acerto reiniciou a fase (D-023)")
	assert_eq(int(l.call(&"get_level")), lvl, "reinicio mantem o nivel")
	assert_almost_eq(float(l.call(&"get_xp")), xp, EPS, "reinicio mantem a experiencia")
	assert_eq(l.call(&"get_picks") as Array, picks, "reinicio mantem as escolhas")
	assert_eq(int(l.call(&"get_weapon_upgrade_level", DEFAULT_WEAPON, "dano")), 1, "reinicio mantem a melhoria de arma")
	assert_almost_eq(num(p, "max_hp"), mx, EPS, "reinicio mantem o tomo de vida")
	assert_almost_eq(float(p.call(&"attack_damage")), d, EPS, "reinicio mantem o dano")
	assert_true((p.call(&"get_weapon_ids") as Array).has("arco_longo"), "reinicio mantem a arma da carta no kit")
	assert_almost_eq(_orb_sum(l), 2.0, EPS, "os orbes no chao ficam")


func test_partida_nova_comeca_no_nivel_1() -> void:
	var m1: Node = await _mode()
	var l1: Node = _lv(m1)
	if l1 == null:
		return
	await _level_up(l1)
	await _drain(l1)
	l1.call(&"apply_card", {"kind": "tomo", "id": "dano"})
	m1.queue_free()
	await _step(2)
	var m2: Node = await _mode()
	var l2: Node = _lv(m2)
	if l2 == null:
		return
	assert_eq(int(l2.call(&"get_level")), 1, "partida nova: nivel 1")
	assert_almost_eq(float(l2.call(&"get_total_xp")), 0.0, EPS, "partida nova: sem experiencia")
	assert_eq((l2.call(&"get_picks") as Array).size(), 0, "partida nova: sem escolhas")
	assert_eq(int((m2.call(&"get_player") as Node).call(&"get_upgrade_stacks", "dano")), 0, "partida nova: sem tomos")
