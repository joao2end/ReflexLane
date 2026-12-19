extends "res://tests/_support/contract_test.gd"
## D-158 fase 3 na partida: ouro da partida que cai dos monstros (separado das Perolas), itens passivos
## que caem dos monstros (correcao do usuario: "os itens sao dropados ao matar os monstros"; chance
## pequena no comum, maior na elite, chefe garante um bau gratis), elites, baus espalhados no mapa
## pagos com o ouro (preco sobe a cada bau aberto) e abertos de perto com tecla/clique, unicos por
## partida, sorteio deterministico com a semente, reinicio e partida nova, pressao com os itens.
## Efeitos de cada item: tests/kiting/test_itens_efeitos_d158.gd. HUD: tests/hud/test_itens_hud_d158.gd.
## Contrato: tests/CONTRATO_progressao_d158_f3.md (§5-§9).

const I := preload("res://tests/_support/itens_d158.gd")
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const FLOW: String = "res://src/ui/flow.gd"
const LEVELING: String = "res://data/nivel_partida.tres"
const MAP_SEED: int = 1001
const OTHER_SEEDS: Array[int] = [2002, 3003, 4004]
const EPS: float = 0.0005
const TYPES: PackedStringArray = ["melee", "ranged", "goo", "stunner"]
const DROP_NEAR: float = 1.5
const CHEST_NEAR: float = 3.0
const GROUND_TOL: float = 1.5
const LOOT_API: PackedStringArray = ["get_gold", "add_gold", "drop_gold", "get_coins", "get_coin_pickup_radius",
	"get_magnet_radius", "get_items", "get_stacks", "add_item", "get_bonus", "get_luck", "is_in_pool", "draw_item",
	"get_item_drops", "drop_passive", "get_chests", "get_chest_price", "get_chests_opened", "open_chest",
	"open_nearest", "spawn_chest", "get_chest_label"]

static var _pts_cache: Array = []


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _params() -> Resource:
	if not ResourceLoader.exists(I.PARAMS):
		fail_test("contrato D-158 f3: falta %s" % I.PARAMS)
		return null
	return load(I.PARAMS)


func _pv(name: String) -> Variant:
	var p: Resource = _params()
	if p == null or not need_prop(p, name):
		return null
	return p.get(name)


func _price(n: int) -> int:
	var p: Resource = _params()
	if p == null or not need_method(p, "chest_price"):
		return -1
	return int(p.call(&"chest_price", n))


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "loot": true, "pickup_drop_chance": 0.0,
		"item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0, "chest_count": 0,
		"unlocked_items": Array(I.ids())}
	full.merge(cfg, true)
	if full.has("enemies") and full["enemies"] == null:
		full.erase("enemies")  # sem a chave: as levas normais (com chefe, D-134)
	if full.has("unlocked_items") and full["unlocked_items"] == null:
		full.erase("unlocked_items")  # sem a chave: o que o save liberou
	var m: Node = spawn_mode(I.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_loot", "get_player", "get_enemies", "get_run", "get_ground_height", "is_walkable"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	return m


func _loot(m: Node) -> Node:
	if m == null:
		return null
	var l: Node = m.call(&"get_loot") as Node
	if l == null:
		fail_test("contrato D-158 f3: com 'loot' = true, get_loot() devolve o no Loot")
		return null
	for meth: String in LOOT_API:
		if not need_method(l, meth):
			return null
	return l


func _points_or_fail(n: int) -> Array:
	var pts: Array = await _points(n)
	if pts.size() < n:
		fail_test("pre-condicao: %d pontos andaveis no mapa %d (achou %d)" % [n, MAP_SEED, pts.size()])
		while pts.size() < n:
			pts.append(Vector3(12.0, 0.0, 12.0))
	return pts


## Pontos andaveis a 10-30 m da origem no mapa MAP_SEED (cacheados; sonda sem os itens).
func _points(n: int) -> Array:
	if _pts_cache.size() >= n:
		return _pts_cache.slice(0, n)
	var probe: Node = spawn_mode(I.SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [],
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


func _kill_all(m: Node, by_player: bool = true) -> void:
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		var u: Node = e as Node
		if u != null and is_instance_valid(u) and not bool(u.call(&"is_dead")):
			u.call(&"take_damage", 1.0e9, by_player)


func _chest_pos(l: Node, i: int) -> Vector3:
	var cs: Array = l.call(&"get_chests") as Array
	if i < 0 or i >= cs.size():
		fail_test("bau %d nao existe (%d baus)" % [i, cs.size()])
		return Vector3.ZERO
	return (cs[i] as Dictionary).get("pos", Vector3.ZERO) as Vector3


func _chest(l: Node, i: int) -> Dictionary:
	var cs: Array = l.call(&"get_chests") as Array
	return cs[i] as Dictionary if i >= 0 and i < cs.size() else {}


func _item_ids(l: Node) -> Array:
	var out: Array = []
	for e: Variant in l.call(&"get_items") as Array:
		out.append(str((e as Dictionary).get("id", "")))
	return out


func _total_stacks(l: Node) -> int:
	var n: int = 0
	for e: Variant in l.call(&"get_items") as Array:
		n += int((e as Dictionary).get("stacks", 0))
	return n


## Abre um bau gratis ao lado da heroina `n` vezes; devolve os ids que vieram ("" = sem item).
func _open_free(m: Node, l: Node, n: int, min_rarity: String = "comum") -> Array:
	var p: Node3D = m.call(&"get_player") as Node3D
	var out: Array = []
	for k: int in n:
		var at: Vector3 = p.global_position
		var i: int = int(l.call(&"spawn_chest", at.x + 0.5, at.z, true, min_rarity))
		var before: Array = (l.call(&"get_items") as Array).duplicate(true)
		var ok: bool = bool(l.call(&"open_chest", i))
		assert_true(ok, "bau gratis ao lado abre (%d)" % k)
		var got: String = ""
		for e: Variant in l.call(&"get_items") as Array:
			var d: Dictionary = e as Dictionary
			var had: int = 0
			for b: Variant in before:
				if str((b as Dictionary)["id"]) == str(d["id"]):
					had = int((b as Dictionary)["stacks"])
			if int(d["stacks"]) > had:
				got = str(d["id"])
		out.append(got)
	return out


# === ligado so quando pedido ===================================================================

func test_sem_loot_nada_muda() -> void:
	var pts: Array = await _points_or_fail(2)
	var m: Node = await _mode({"loot": false, "pickups": false, "enemies": [
		{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee", "elite": true},
		{"pos": [pts[1].x, 0.0, pts[1].z], "type": "goo"}]})
	if m == null:
		return
	assert_null(m.call(&"get_loot"), "sem 'loot': get_loot() nulo")
	for nm: String in ["Loot", "GoldCoins", "Chests", "GoldCounter", "LootItems"]:
		assert_null(m.find_child(nm, true, false), "sem 'loot': nenhum no %s" % nm)
	for e: Variant in m.call(&"get_enemies") as Array:
		if (e as Node).has_method(&"is_elite"):
			assert_false(bool((e as Node).call(&"is_elite")), "sem 'loot': nenhuma elite (a chave 'elite' e ignorada)")
		else:
			fail_test("contrato D-158 f3: KitingEnemy.is_elite()")
	_kill_all(m)
	await _step(3)
	assert_eq(Log.find(I.LOG_CAT, "gold_dropped").size(), 0, "sem 'loot': nenhum ouro")
	assert_eq(Log.find(I.LOG_CAT, "item_dropped").size(), 0, "sem 'loot': nenhum item")
	if m.has_method(&"get_power"):
		assert_almost_eq(float(m.call(&"get_power")), 0.0, EPS, "sem itens, quedas nem progressao: poder 0 (D-158)")


func test_flow_liga_os_itens_no_jogo_real() -> void:
	var s: GDScript = need_script(FLOW)
	if s == null:
		return
	for sub: String in ["misto", "range", "melee", "survivor"]:
		var extra: Dictionary = s.call(&"play_extra", "kiting", 300.0, sub) as Dictionary
		assert_true(bool(extra.get("loot", false)), "Flow.play_extra(kiting, %s) liga os itens" % sub)
		assert_true(bool(extra.get("leveling", false)), "a fase 2 continua ligada (%s)" % sub)


# === ouro ======================================================================================

func test_morte_pela_heroina_solta_ouro_do_tipo() -> void:
	var pts: Array = await _points_or_fail(4)
	var list: Array = []
	for i: int in 4:
		list.append({"pos": [pts[i].x, 0.0, pts[i].z], "type": TYPES[i]})
	var m: Node = await _mode({"enemies": list})
	var l: Node = _loot(m)
	if l == null:
		return
	var by_type: Dictionary = _pv("gold_by_type") as Dictionary
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		var u: Node3D = e as Node3D
		var at: Vector3 = u.global_position
		var kind: String = str(u.get(&"enemy_type"))
		var before: int = (l.call(&"get_coins") as Array).size()
		u.call(&"take_damage", 1.0e9, true)
		await _step(2)
		var coins: Array = l.call(&"get_coins") as Array
		assert_eq(coins.size(), before + 1, "%s morto pela heroina: 1 moeda" % kind)
		if coins.size() <= before:
			continue
		var c: Dictionary = coins[coins.size() - 1] as Dictionary
		var pos: Vector3 = c.get("pos", Vector3.INF) as Vector3
		assert_almost_eq(float(c.get("gold", 0.0)), float(by_type.get(kind, -1.0)), EPS, "%s: ouro do tipo" % kind)
		assert_lte(I.flat(pos, at), DROP_NEAR, "%s: moeda perto de onde morreu" % kind)
		assert_lte(absf(pos.y - float(m.call(&"get_ground_height", pos.x, pos.z))), GROUND_TOL, "%s: no chao" % kind)
	assert_eq(Log.find(I.LOG_CAT, "gold_dropped").size(), 4, "log gold_dropped por moeda")
	assert_eq(int(l.call(&"get_gold")), 0, "longe da heroina: nada coletado ainda")


func test_morte_que_nao_e_da_heroina_nao_solta_nada() -> void:
	var pts: Array = await _points_or_fail(1)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee", "elite": true}],
		"item_drop_chance": 1.0, "elite_chest_chance": 1.0})
	var l: Node = _loot(m)
	if l == null:
		return
	_kill_all(m, false)
	await _step(3)
	assert_eq((l.call(&"get_coins") as Array).size(), 0, "morte que nao e dela: sem ouro")
	assert_eq((l.call(&"get_item_drops") as Array).size(), 0, "morte que nao e dela: sem item")
	assert_eq((l.call(&"get_chests") as Array).size(), 0, "morte que nao e dela: sem bau")


func test_moeda_fora_do_ima_fica_e_dentro_voa_ate_ela() -> void:
	var pts: Array = await _points_or_fail(2)
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var q: Vector3 = pts[0] as Vector3
	var mag: float = float(l.call(&"get_magnet_radius"))
	var pick: float = float(l.call(&"get_coin_pickup_radius"))
	assert_almost_eq(mag, float(_pv("coin_magnet_radius")), EPS, "sem item: ima = coin_magnet_radius")
	assert_almost_eq(pick, float(_pv("coin_pickup_radius")), EPS, "raio de coleta dos dados")
	_place(m, p, 0.0, 0.0)
	assert_true(bool(l.call(&"drop_gold", q.x, q.z, 3.0)), "drop_gold solta a moeda")
	await _step(30)
	var c0: Dictionary = (l.call(&"get_coins") as Array)[0] as Dictionary
	var start: Vector3 = c0["pos"] as Vector3
	assert_eq(int(l.call(&"get_gold")), 0, "fora do ima: nada")
	var want: float = (mag + pick) * 0.5
	var placed: bool = false
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0
		if bool(m.call(&"is_walkable", start.x + cos(a) * want, start.z + sin(a) * want)):
			_place(m, p, start.x + cos(a) * want, start.z + sin(a) * want)
			placed = true
			break
	if not placed:
		fail_test("pre-condicao: lugar andavel dentro do ima")
		return
	var frames: int = ceili((mag / float(_pv("coin_magnet_speed")) + 0.5) * 60.0)
	await _step(frames)
	assert_eq((l.call(&"get_coins") as Array).size(), 0, "dentro do ima a moeda voa ate ela e e coletada")
	assert_eq(int(l.call(&"get_gold")), 3, "ouro coletado")
	assert_gt(Log.find(I.LOG_CAT, "gold_collected").size(), 0, "log gold_collected")


func test_coleta_automatica_e_ouro_separado_das_perolas() -> void:
	var pts: Array = await _points_or_fail(1)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "goo"}], "loot_auto_collect": true})
	var l: Node = _loot(m)
	if l == null:
		return
	var store: ProgressStore = ProgressStore.new()
	var pearls0: int = store.pearls()
	_kill_all(m)
	await _step(2)
	assert_eq((l.call(&"get_coins") as Array).size(), 0, "loot_auto_collect: sem moeda no chao")
	assert_eq(int(l.call(&"get_gold")), int((_pv("gold_by_type") as Dictionary)["goo"]), "ouro do gosmento entra na hora")
	assert_eq(ProgressStore.new().pearls(), pearls0, "o ouro da partida nao e Perola (nao vai ao save)")


func test_moedas_em_pool_e_pool_cheio_soma_na_mais_antiga() -> void:
	var pts: Array = await _points_or_fail(4)
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var root: Node = m.find_child("GoldCoins", true, false)
	if root == null:
		fail_test("contrato D-158 f3: no 'GoldCoins' (pool das moedas, D-002)")
		return
	var count0: int = root.get_child_count()
	var cap: int = int(_pv("coin_max"))
	for k: int in cap + 3:
		var q: Vector3 = pts[k % 4] as Vector3
		l.call(&"drop_gold", q.x + 0.1 * float(k % 7), q.z, 1.0)
	await _step(2)
	assert_eq(root.get_child_count(), count0, "soltar moedas nao cria nos (pool)")
	var coins: Array = l.call(&"get_coins") as Array
	assert_eq(coins.size(), cap, "no maximo coin_max moedas no chao")
	var s: float = 0.0
	for c: Variant in coins:
		s += float((c as Dictionary)["gold"])
	assert_almost_eq(s, float(cap + 3), EPS, "o ouro nunca se perde: soma na moeda mais antiga")


# === itens dos monstros, elites e chefe =========================================================

func test_item_cai_do_monstro_e_e_coletado_de_perto() -> void:
	var pts: Array = await _points_or_fail(2)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee"}], "item_drop_chance": 1.0})
	var l: Node = _loot(m)
	if l == null:
		return
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	var at: Vector3 = e.global_position
	e.call(&"take_damage", 1.0e9, true)
	await _step(2)
	var drops: Array = l.call(&"get_item_drops") as Array
	assert_eq(drops.size(), 1, "item_drop_chance 1: o monstro solta um item passivo")
	if drops.is_empty():
		return
	var d: Dictionary = drops[0] as Dictionary
	var pos: Vector3 = d["pos"] as Vector3
	assert_lte(I.flat(pos, at), DROP_NEAR, "item perto de onde morreu")
	assert_true(I.ids().has(str(d["id"])), "item valido")
	assert_eq(_total_stacks(l), 0, "longe: ainda no chao")
	await _step(120)
	assert_eq((l.call(&"get_item_drops") as Array).size(), 1, "o item no chao nao some sozinho")
	var p: Node3D = m.call(&"get_player") as Node3D
	_place(m, p, pos.x, pos.z)
	await _step(3)
	assert_eq((l.call(&"get_item_drops") as Array).size(), 0, "de perto a heroina pega o item")
	assert_eq(int(l.call(&"get_stacks", str(d["id"]))), 1, "o item entra no inventario")
	assert_gt(Log.find(I.LOG_CAT, "item_added").size(), 0, "log item_added")


func test_chance_zero_nao_solta_item() -> void:
	var pts: Array = await _points_or_fail(3)
	var list: Array = []
	for i: int in 3:
		list.append({"pos": [pts[i].x, 0.0, pts[i].z], "type": "melee"})
	var m: Node = await _mode({"enemies": list})
	var l: Node = _loot(m)
	if l == null:
		return
	_kill_all(m)
	await _step(3)
	assert_eq((l.call(&"get_item_drops") as Array).size(), 0, "item_drop_chance 0: nenhum item")


func test_elite_mais_forte_marcada_e_com_mais_ouro_e_bau() -> void:
	var pts: Array = await _points_or_fail(2)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee", "elite": true},
		{"pos": [pts[1].x, 0.0, pts[1].z], "type": "melee"}], "elite_chest_chance": 1.0})
	var l: Node = _loot(m)
	if l == null:
		return
	var en: Array = (m.call(&"get_enemies") as Array).duplicate()
	var elite: Node3D = null
	var plain: Node3D = null
	for e: Variant in en:
		if not (e as Node).has_method(&"is_elite"):
			fail_test("contrato D-158 f3: KitingEnemy.is_elite()")
			return
		if bool((e as Node).call(&"is_elite")):
			elite = e as Node3D
		else:
			plain = e as Node3D
	if elite == null or plain == null:
		fail_test("cenario 'elite': true faz uma elite (e so ela)")
		return
	assert_almost_eq(num(elite, "max_hp") / num(plain, "max_hp"), float(_pv("elite_hp_mult")), 0.01,
		"elite tem elite_hp_mult x a vida do mesmo tipo")
	assert_not_null(elite.find_child("EliteMark", true, false), "elite com marca visual (no 'EliteMark')")
	assert_gt(elite.scale.x, plain.scale.x * 1.05, "elite maior")
	assert_false(CHEFE.is_boss(elite), "elite nao e chefe")
	var at: Vector3 = elite.global_position
	elite.call(&"take_damage", 1.0e9, true)
	await _step(2)
	var coins: Array = l.call(&"get_coins") as Array
	assert_eq(coins.size(), 1, "elite solta ouro")
	if coins.size() == 1:
		var want: float = float((_pv("gold_by_type") as Dictionary)["melee"]) * float(_pv("gold_elite_mult"))
		assert_almost_eq(float((coins[0] as Dictionary)["gold"]), want, EPS, "ouro da elite = tipo x gold_elite_mult")
	var cs: Array = l.call(&"get_chests") as Array
	assert_eq(cs.size(), 1, "elite_chest_chance 1: solta um bau gratis")
	if cs.size() == 1:
		var c: Dictionary = cs[0] as Dictionary
		assert_true(bool(c.get("free", false)), "bau da elite e gratis")
		assert_false(bool(c.get("open", true)), "bau fechado")
		assert_lte(I.flat(c["pos"] as Vector3, at), CHEST_NEAR, "bau perto de onde a elite morreu")
		assert_true(bool(m.call(&"is_walkable", (c["pos"] as Vector3).x, (c["pos"] as Vector3).z)), "bau em ponto andavel")


func test_elite_sem_sorte_nao_solta_bau() -> void:
	var pts: Array = await _points_or_fail(1)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "ranged", "elite": true}]})
	var l: Node = _loot(m)
	if l == null:
		return
	_kill_all(m)
	await _step(2)
	assert_eq((l.call(&"get_chests") as Array).size(), 0, "elite_chest_chance 0: sem bau")


func test_elites_nas_levas_com_a_chance_dos_dados() -> void:
	var m: Node = await _mode({"enemies": null, "elite_chance": 1.0})
	var l: Node = _loot(m)
	if l == null:
		return
	var regs: Array = CHEFE.regulars(m.call(&"get_enemies") as Array)
	assert_gt(regs.size(), 0, "leva normal com inimigos")
	var n: int = 0
	for e: Variant in regs:
		if (e as Node).has_method(&"is_elite") and bool((e as Node).call(&"is_elite")):
			n += 1
	assert_eq(n, regs.size(), "elite_chance 1: todo comum da leva vira elite")
	assert_gt(Log.find(I.LOG_CAT, "elite_spawned").size(), 0, "log elite_spawned")
	var m2: Node = await _mode({"enemies": null, "elite_chance": 0.0})
	if m2 == null:
		return
	for e: Variant in CHEFE.regulars(m2.call(&"get_enemies") as Array):
		assert_false(bool((e as Node).call(&"is_elite")), "elite_chance 0: nenhuma elite")


func test_chefe_solta_bau_gratis_acima_do_comum_e_ouro() -> void:
	var m: Node = await _mode({"enemies": null})
	var l: Node = _loot(m)
	if l == null:
		return
	(m.call(&"get_player") as Node3D).call(&"grant_invulnerability", 36000.0)
	var b: Node3D = null
	for k: int in 8:
		for e: Variant in CHEFE.regulars(m.call(&"get_enemies") as Array):
			(e as Node).call(&"take_damage", 1.0e9, true)
		await _step(2)
		b = m.call(&"get_boss") as Node3D if m.has_method(&"get_boss") else null
		if b != null:
			break
	if b == null:
		fail_test("D-134: limpos os comuns, o chefe nao entrou")
		return
	assert_false(b.has_method(&"is_elite") and bool(b.call(&"is_elite")), "o chefe nao e elite")
	var at: Vector3 = b.global_position
	var n0: int = (l.call(&"get_chests") as Array).size()
	var coins0: int = (l.call(&"get_coins") as Array).size()
	b.call(&"take_damage", 1.0e9, true)
	await _step(3)
	var cs: Array = l.call(&"get_chests") as Array
	assert_eq(cs.size(), n0 + 1, "chefe morto pela heroina: bau gratis garantido")
	if cs.size() > n0:
		var c: Dictionary = cs[cs.size() - 1] as Dictionary
		assert_true(bool(c.get("free", false)), "bau do chefe e gratis")
		assert_eq(str(c.get("min_rarity", "")), str(_pv("boss_chest_min_rarity")), "raridade minima do bau do chefe")
		assert_lte(I.flat(c["pos"] as Vector3, at), CHEST_NEAR, "bau perto de onde o chefe caiu")
	var coins: Array = l.call(&"get_coins") as Array
	assert_eq(coins.size(), coins0 + 1, "chefe solta ouro")
	if coins.size() > coins0:
		assert_almost_eq(float((coins[coins.size() - 1] as Dictionary)["gold"]), float(_pv("gold_boss")), EPS, "gold_boss")


# === baus ======================================================================================

func test_baus_espalhados_no_mapa_com_o_preco_base() -> void:
	var m: Node = await _mode({"chest_count": -1})
	var l: Node = _loot(m)
	if l == null:
		return
	var cs: Array = l.call(&"get_chests") as Array
	assert_eq(cs.size(), int(_pv("chest_count")), "chest_count baus no comeco da partida")
	var sp: float = float(_pv("chest_min_spacing"))
	var far: float = float(_pv("chest_min_from_start"))
	var bounds: Rect2 = m.call(&"get_map_bounds") as Rect2 if m.has_method(&"get_map_bounds") else Rect2()
	for i: int in cs.size():
		var c: Dictionary = cs[i] as Dictionary
		var pos: Vector3 = c["pos"] as Vector3
		assert_false(bool(c["free"]), "bau do mapa e pago")
		assert_false(bool(c["open"]), "comeca fechado")
		assert_eq(int(c["price"]), _price(0), "preco do primeiro bau")
		assert_true(bool(m.call(&"is_walkable", pos.x, pos.z)), "bau %d em ponto andavel" % i)
		assert_gte(I.flat(pos, Vector3.ZERO), far - EPS, "bau %d longe do comeco" % i)
		if bounds.size != Vector2.ZERO:
			assert_true(bounds.has_point(Vector2(pos.x, pos.z)), "bau %d dentro do mapa" % i)
		for j: int in range(i + 1, cs.size()):
			assert_gte(I.flat(pos, (cs[j] as Dictionary)["pos"] as Vector3), sp - EPS, "baus %d e %d espacados" % [i, j])
	assert_eq(int(l.call(&"get_chest_price")), _price(0), "get_chest_price() = chest_price(0)")
	var root: Node = m.find_child("Chests", true, false)
	assert_not_null(root, "no 'Chests' (pool dos baus)")
	# Mesma semente, mesmos lugares.
	var m2: Node = await _mode({"chest_count": -1})
	var l2: Node = _loot(m2)
	if l2 == null:
		return
	var cs2: Array = l2.call(&"get_chests") as Array
	assert_eq(cs2.size(), cs.size(), "mesma semente: mesmos baus")
	for i: int in mini(cs.size(), cs2.size()):
		assert_lte(I.flat((cs[i] as Dictionary)["pos"] as Vector3, (cs2[i] as Dictionary)["pos"] as Vector3), 0.01,
			"mesma semente: bau %d no mesmo lugar" % i)


func test_bau_pago_cobra_e_o_preco_sobe() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var at: Vector3 = p.global_position
	var a: int = int(l.call(&"spawn_chest", at.x + 0.8, at.z, false, "comum"))
	var b: int = int(l.call(&"spawn_chest", at.x - 0.8, at.z, false, "comum"))
	l.call(&"add_gold", 1000.0)
	var g0: int = int(l.call(&"get_gold"))
	var p0: int = _price(0)
	assert_eq(int(_chest(l, a).get("price", -1)), p0, "bau pago mostra o preco atual")
	assert_true(bool(l.call(&"open_chest", a)), "com ouro e perto: abre")
	assert_eq(int(l.call(&"get_gold")), g0 - p0, "cobra o preco")
	assert_eq(_total_stacks(l), 1, "da um item")
	assert_true(bool(_chest(l, a).get("open", false)), "fica aberto")
	assert_eq(int(l.call(&"get_chests_opened")), 1, "1 bau pago aberto")
	assert_eq(int(l.call(&"get_chest_price")), _price(1), "o proximo custa chest_price(1)")
	assert_eq(int(_chest(l, b).get("price", -1)), _price(1), "os outros baus mostram o preco novo")
	assert_false(bool(l.call(&"open_chest", a)), "bau aberto nao abre de novo")
	assert_true(bool(l.call(&"open_chest", b)), "o segundo abre")
	assert_eq(int(l.call(&"get_gold")), g0 - p0 - _price(1), "cobra o preco maior")
	assert_eq(int(l.call(&"get_chest_price")), _price(2), "e sobe de novo")
	var ev: Array = Log.find(I.LOG_CAT, "chest_opened")
	assert_eq(ev.size(), 2, "log chest_opened por bau")
	if ev.size() == 2:
		var d: Dictionary = ev[1]["data"] as Dictionary
		for k: String in ["index", "price", "free", "item", "rarity"]:
			assert_true(d.has(k), "chest_opened traz '%s'" % k)
		assert_eq(int(d.get("price", -1)), _price(1), "chest_opened com o preco pago")


func test_sem_ouro_ou_longe_nao_abre() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var at: Vector3 = p.global_position
	var i: int = int(l.call(&"spawn_chest", at.x + 0.8, at.z, false, "comum"))
	l.call(&"add_gold", float(_price(0) - 1))
	assert_false(bool(l.call(&"open_chest", i)), "ouro abaixo do preco: nao abre")
	assert_eq(int(l.call(&"get_gold")), _price(0) - 1, "nada cobrado")
	assert_eq(_total_stacks(l), 0, "nenhum item")
	assert_gt(Log.find(I.LOG_CAT, "chest_denied").size(), 0, "log chest_denied")
	l.call(&"add_gold", 1.0)
	var pts: Array = await _points_or_fail(1)
	var q: Vector3 = pts[0] as Vector3
	var far_i: int = int(l.call(&"spawn_chest", q.x, q.z, false, "comum"))
	var fr: Dictionary = _chest(l, far_i)
	assert_gt(I.flat(fr.get("pos", Vector3.ZERO) as Vector3, p.global_position), float(_pv("chest_open_radius")),
		"pre-condicao: bau longe")
	assert_false(bool(l.call(&"open_chest", far_i)), "longe (fora de chest_open_radius): nao abre")
	assert_eq(int(l.call(&"get_gold")), _price(0), "nada cobrado de longe")
	assert_true(bool(l.call(&"open_chest", i)), "com o ouro exato e perto: abre")
	assert_eq(int(l.call(&"get_gold")), 0, "ouro exato gasto")


func test_bau_gratis_nao_cobra_nem_sobe_o_preco() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var got: Array = _open_free(m, l, 2)
	assert_eq(int(l.call(&"get_gold")), 0, "bau gratis nao cobra")
	assert_eq(int(l.call(&"get_chests_opened")), 0, "bau gratis nao conta para o preco")
	assert_eq(int(l.call(&"get_chest_price")), _price(0), "preco nao sobe")
	assert_eq(got.filter(func(x: Variant) -> bool: return str(x) != "").size(), 2, "cada bau gratis da um item")


func test_tecla_g_abre_o_bau_mais_perto() -> void:
	assert_eq(int(Rules.KEY_ACTIONS.get("interact", -1)), KEY_G, "D-158 f3: tecla G = interagir (abrir bau)")
	assert_true(InputMap.has_action(&"interact"), "acao 'interact' no Input Map")
	var cs: GDScript = load("res://src/ui/controles.gd") as GDScript
	if cs != null:
		var names: Dictionary = cs.get_script_constant_map().get("ACTION_NAMES", {}) as Dictionary
		assert_eq(str(names.get("interact", "")), "Interagir", "a tela de controles nomeia a tecla de interagir")
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var at: Vector3 = p.global_position
	var near: int = int(l.call(&"spawn_chest", at.x + 0.6, at.z, false, "comum"))
	var other: int = int(l.call(&"spawn_chest", at.x - 1.6, at.z, false, "comum"))
	l.call(&"add_gold", 500.0)
	await _step(2)
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_G
		ev.keycode = KEY_G
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)
	await _step(2)
	assert_true(bool(_chest(l, near).get("open", false)), "G abre o bau mais perto")
	assert_false(bool(_chest(l, other).get("open", true)), "so um bau por toque")
	var pts: Array = await _points_or_fail(1)
	var q: Vector3 = pts[0] as Vector3
	_place(m, p, q.x, q.z)
	await _step(2)
	assert_false(bool(l.call(&"open_nearest")), "sem bau no raio: G nao faz nada")
	assert_false(bool(_chest(l, other).get("open", true)), "o bau longe continua fechado")


func test_clique_esquerdo_no_bau_perto_abre() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var at: Vector3 = p.global_position
	var i: int = int(l.call(&"spawn_chest", at.x + 1.0, at.z + 0.5, false, "comum"))
	l.call(&"add_gold", 500.0)
	await _step(2)
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
		return
	var screen: Vector2 = cam.unproject_position(_chest_pos(l, i) + Vector3(0.0, 0.4, 0.0))
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = screen
		ev.global_position = screen
		Input.parse_input_event(ev)
		await wait_physics_frames(1)
	await _step(2)
	assert_true(bool(_chest(l, i).get("open", false)), "clique esquerdo no bau perto abre")


# === sorteio, unicos e pilhas ===================================================================

func test_bau_com_raridade_minima() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Resource = _params()
	for id: Variant in _open_free(m, l, 8, "raro"):
		var it: Resource = p.call(&"get_item", str(id)) as Resource
		if it == null:
			fail_test("bau gratis raro sem item")
			continue
		assert_true(["raro", "lendario"].has(str(it.get("rarity"))), "bau 'raro' nunca da abaixo de raro (%s)" % id)


func test_unico_uma_vez_por_partida_mesmo_no_chao() -> void:
	var pts: Array = await _points_or_fail(2)
	var uid: String = I.unique_ids()[0]
	var m: Node = await _mode({"unlocked_items": [uid], "item_drop_chance": 1.0,
		"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee"}, {"pos": [pts[1].x, 0.0, pts[1].z], "type": "melee"}]})
	var l: Node = _loot(m)
	if l == null:
		return
	assert_true(bool(l.call(&"is_in_pool", uid)), "unico liberado comeca no sorteio")
	_kill_all(m)
	await _step(3)
	var drops: Array = l.call(&"get_item_drops") as Array
	assert_eq(drops.size(), 1, "o unico no chao fica reservado: o 2o monstro nao solta outro")
	assert_false(bool(l.call(&"is_in_pool", uid)), "no chao: fora do sorteio")
	var g0: int = int(l.call(&"get_gold"))
	var got: Array = _open_free(m, l, 1)
	assert_eq(str(got[0]), "", "sem item no sorteio: o bau nao da o unico de novo")
	assert_eq(int(l.call(&"get_gold")), g0 + int(_pv("fallback_gold")), "bau vazio da fallback_gold")
	assert_gt(Log.find(I.LOG_CAT, "chest_empty").size(), 0, "log chest_empty")
	var p: Node3D = m.call(&"get_player") as Node3D
	var dp: Vector3 = (drops[0] as Dictionary)["pos"] as Vector3
	_place(m, p, dp.x, dp.z)
	await _step(3)
	assert_eq(int(l.call(&"get_stacks", uid)), 1, "pega o unico")
	assert_false(bool(l.call(&"add_item", uid)), "unico nao entra duas vezes")
	assert_eq(int(l.call(&"get_stacks", uid)), 1, "continua 1")


func test_item_no_maximo_sai_do_sorteio() -> void:
	var id: String = "pedra_de_amolar"
	var m: Node = await _mode({"enemies": [], "unlocked_items": [id, "concha_vital"]})
	var l: Node = _loot(m)
	if l == null:
		return
	var mx: int = int((_params().call(&"get_item", id) as Resource).get("max_stacks"))
	for k: int in mx:
		assert_true(bool(l.call(&"add_item", id)), "pilha %d entra" % (k + 1))
	assert_false(bool(l.call(&"add_item", id)), "acima de max_stacks nao entra")
	assert_eq(int(l.call(&"get_stacks", id)), mx, "fica no maximo")
	assert_false(bool(l.call(&"is_in_pool", id)), "no maximo: fora do sorteio")
	for got: Variant in _open_free(m, l, 4):
		assert_eq(str(got), "concha_vital", "so sai o que ainda cabe")


func test_so_sorteia_itens_liberados() -> void:
	var m: Node = await _mode({"enemies": [], "unlocked_items": null})
	var l: Node = _loot(m)
	if l == null:
		return
	var start: PackedStringArray = I.starting_ids()
	for id: String in I.ids():
		assert_eq(bool(l.call(&"is_in_pool", id)), start.has(id),
			"save novo: %s %s do sorteio" % [id, "dentro" if start.has(id) else "fora"])
	for got: Variant in _open_free(m, l, 10):
		assert_true(start.has(str(got)), "save novo: so itens liberados no comeco (%s)" % got)


func test_raridade_sem_item_cai_para_a_mais_perto() -> void:
	var m: Node = await _mode({"enemies": [], "unlocked_items": ["concha_vital", "botas_de_junco"]})
	var l: Node = _loot(m)
	if l == null:
		return
	for got: Variant in _open_free(m, l, 4, "lendario"):
		assert_true(["concha_vital", "botas_de_junco"].has(str(got)), "sem lendario liberado: da o melhor que houver")
	var m2: Node = await _mode({"enemies": [], "unlocked_items": ["lagrima_da_lua", "tridente_partido"]})
	var l2: Node = _loot(m2)
	if l2 == null:
		return
	var got2: Array = _open_free(m2, l2, 2)
	got2.sort()
	assert_eq(got2, ["lagrima_da_lua", "tridente_partido"], "so lendarios liberados: o comum sorteado cai nos lendarios")


func test_sorteio_deterministico_com_a_semente() -> void:
	var seqs: Dictionary = {}
	for sd: int in [MAP_SEED, MAP_SEED] + OTHER_SEEDS:
		var m: Node = await _mode({"enemies": [], "map_seed": sd})
		var l: Node = _loot(m)
		if l == null:
			return
		var s: Array = _open_free(m, l, 6)
		if seqs.has(sd):
			assert_eq(s, seqs[sd], "mesma semente, mesmos itens")
		seqs[sd] = s
		m.queue_free()
		await _step(2)
	var differs: bool = false
	for sd: int in OTHER_SEEDS:
		if seqs.get(sd, []) != seqs.get(MAP_SEED, []):
			differs = true
	assert_true(differs, "outra semente, outra sequencia (em pelo menos uma de 3)")


# === partida ===================================================================================

func test_reinicio_de_fase_mantem_ouro_itens_e_baus() -> void:
	var m: Node = await _mode({"chest_count": -1})
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var at: Vector3 = p.global_position
	l.call(&"add_gold", 200.0)
	var i: int = int(l.call(&"spawn_chest", at.x + 0.6, at.z, false, "comum"))
	l.call(&"open_chest", i)
	l.call(&"add_item", "concha_vital")
	var gold: int = int(l.call(&"get_gold"))
	var items: Array = (l.call(&"get_items") as Array).duplicate(true)
	var price: int = int(l.call(&"get_chest_price"))
	var nchests: int = (l.call(&"get_chests") as Array).size()
	p.call(&"take_hit", 1.0, "teste", "auto")
	await _step(3)
	assert_gte(int((m.call(&"get_run") as Object).get("phase_restarts")), 1, "o acerto reiniciou a fase")
	assert_eq(int(l.call(&"get_gold")), gold, "reinicio mantem o ouro")
	assert_eq(l.call(&"get_items") as Array, items, "reinicio mantem os itens")
	assert_eq(int(l.call(&"get_chest_price")), price, "reinicio mantem o preco")
	assert_eq((l.call(&"get_chests") as Array).size(), nchests, "reinicio mantem os baus")
	assert_true(bool(_chest(l, i).get("open", false)), "bau aberto continua aberto")


func test_partida_nova_comeca_sem_ouro_e_sem_itens() -> void:
	var m1: Node = await _mode({"enemies": []})
	var l1: Node = _loot(m1)
	if l1 == null:
		return
	l1.call(&"add_gold", 50.0)
	l1.call(&"add_item", "pedra_de_amolar")
	m1.queue_free()
	await _step(2)
	var m2: Node = await _mode({"enemies": []})
	var l2: Node = _loot(m2)
	if l2 == null:
		return
	assert_eq(int(l2.call(&"get_gold")), 0, "partida nova: 0 de ouro")
	assert_eq((l2.call(&"get_items") as Array).size(), 0, "partida nova: sem itens")
	assert_eq(int(l2.call(&"get_chest_price")), _price(0), "partida nova: preco base")
	assert_almost_eq(float(l2.call(&"get_bonus", "dano")), 0.0, EPS, "partida nova: sem bonus")


func test_abertura_automatica_do_robo() -> void:
	var pts: Array = await _points_or_fail(2)
	var m: Node = await _mode({"enemies": [{"pos": [pts[0].x, 0.0, pts[0].z], "type": "melee", "elite": true}],
		"chest_count": -1, "loot_auto_collect": true, "loot_auto_open": true, "elite_chest_chance": 1.0})
	var l: Node = _loot(m)
	if l == null:
		return
	_kill_all(m)
	await _step(3)
	var free_open: int = 0
	for c: Variant in l.call(&"get_chests") as Array:
		if bool((c as Dictionary)["free"]) and bool((c as Dictionary)["open"]):
			free_open += 1
	assert_eq(free_open, 1, "loot_auto_open: o bau gratis da elite abre sozinho")
	l.call(&"add_gold", float(_price(0) + _price(1)))
	await _step(3)
	assert_eq(int(l.call(&"get_chests_opened")), 2, "loot_auto_open: abre baus pagos enquanto houver ouro")
	assert_eq(int(l.call(&"get_gold")) < _price(2), true, "para quando o ouro nao paga o proximo")


func test_pressao_conta_os_itens() -> void:
	var m: Node = await _mode({"enemies": [], "pickups": false, "leveling": false})
	var l: Node = _loot(m)
	if l == null or not need_method(m, "get_power") or not need_method(m, "get_pressure"):
		return
	assert_almost_eq(float(m.call(&"get_power")), 0.0, EPS, "sem itens: poder 0")
	assert_eq(m.call(&"get_pressure") as Vector2, Vector2.ONE, "sem itens: sem pressao")
	l.call(&"add_item", "pedra_de_amolar")
	l.call(&"add_item", "pedra_de_amolar")
	l.call(&"add_item", "lagrima_da_lua")
	var w: Dictionary = _pv("pressure_weight_by_rarity") as Dictionary
	var lv: Resource = load(LEVELING)
	var mult: float = float((lv.get("pressure_submode_mult") as Dictionary).get("misto", 1.0))
	mult *= float((lv.get("pressure_level_mult") as Dictionary).get(str(m.call(&"get_level")), 1.0))
	var want: float = (2.0 * float(w["comum"]) + float(w["lendario"])) * mult
	assert_almost_eq(float(m.call(&"get_power")), want, 0.001, "poder = pilhas x peso da raridade x multiplicadores")
	var pr: Vector2 = m.call(&"get_pressure") as Vector2
	assert_gt(pr.x, 1.0, "com itens os inimigos que entram tem mais vida (D-158 pressao)")
