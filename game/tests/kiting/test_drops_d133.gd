extends "res://tests/_support/contract_test.gd"
## D-133: itens e aprimoramentos caem dos inimigos destruidos (substitui o espalhamento da D-093/D-115
## e o reaparecimento por tempo da D-127). Nada surge sozinho; chance por inimigo em dados; no maximo
## max_items no chao; somem apos lifetime_seconds piscando nos ultimos blink_seconds; em pool; pequeno
## impulso ao cair. Contrato: tests/CONTRATO_coletaveis_kiting.md (secao D-133).

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/coletaveis_kiting.tres"
const ARSENAL: String = "res://data/arsenal.tres"
const PICKUPS_SCRIPT: String = "res://src/modes/kiting/kiting_pickups.gd"
const LOG_CAT: String = "pickup"
const MAP_SEED: int = 1001
const FRAME: float = 1.0 / 60.0
const DEFAULT_WEAPON: String = "jato_agua"
const BUFF_IDS: PackedStringArray = ["velocidade", "recarga", "ataque"]
const OTHER_WEAPONS: PackedStringArray = ["arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const ALL_UNLOCKED: Array = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const ENEMY_TYPES: PackedStringArray = ["melee", "ranged", "goo", "stunner"]
const DROP_API: PackedStringArray = ["get_count", "get_item_id", "get_point", "is_available",
	"get_visual", "get_active_count", "get_lifetime_left", "drop_item"]
## Dados (D-133 + D-127).
const MAX_ITEMS_MIN: int = 4
const MAX_ITEMS_MAX: int = 6
const CHANCE_MIN: float = 0.05
const CHANCE_MAX: float = 0.35
const LIFETIME_MIN: float = 15.0
const LIFETIME_MAX: float = 30.0
const BLINK_MIN: float = 2.0
const BLINK_MAX: float = 4.0
## Folgas.
const SNAP_MAX: float = 4.0
const SNAP_NEAR: float = 1.5
const CLEARANCE: float = 0.4
const POP_MIN_TOP: float = 1.35
const POP_MAX_TOP: float = 2.2
const SETTLED_LOW: float = 0.85
const SETTLED_HIGH: float = 1.35
const BLINK_MAX_OFF_FRAMES: int = 20
## Campos de dados que morrem com a D-133 (nada espalha, volta ou reaparece).
const DEAD_FIELDS: PackedStringArray = ["respawn_seconds", "scatter_distance", "scatter_spacing", "recall_distance"]


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _data() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("falta %s" % DATA)
		return null
	return load(DATA)


## Pontos andaveis com folga em volta de (0, 0), `n` pontos entre `lo` e `hi` m, afastados 2 m entre si.
func _open_points(m: Node, n: int, lo: float, hi: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var k: int = 0
	while out.size() < n and k < n * 40:
		var a: float = float(k) * 2.399963
		var d: float = lo + fposmod(float(k) * 1.7, hi - lo)
		var x: float = cos(a) * d
		var z: float = sin(a) * d
		k += 1
		if not _roomy(m, x, z, 0.6):
			continue
		var ok: bool = true
		for q: Vector3 in out:
			if Vector2(q.x - x, q.z - z).length() < 2.0:
				ok = false
		if ok:
			out.append(Vector3(x, float(m.call(&"get_ground_height", x, z)), z))
	return out


func _roomy(m: Node, x: float, z: float, room: float) -> bool:
	if not bool(m.call(&"is_walkable", x, z)):
		return false
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		if not bool(m.call(&"is_walkable", x + cos(a) * room, z + sin(a) * room)):
			return false
	return true


## Modo com `n` inimigos passivos (mais 1 de reserva, para a fase nao acabar) em pontos abertos.
## `cfg` entra por cima (pickup_drop_chance, pickup_lifetime_seconds, unlocked_weapons, ...).
## A heroina fica invulneravel em (0, 0). Devolve {mode, pk, hero, enemies}.
func _scene(n: int, cfg: Dictionary = {}) -> Dictionary:
	var probe: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [],
		"enemies_passive": true, "map_seed": MAP_SEED, "pickups": true})
	if probe == null:
		return {}
	await _step(3)
	var pts: Array[Vector3] = _open_points(probe, n + 1, 9.0, 34.0)
	probe.queue_free()
	await _step(2)
	var list: Array = []
	for q: Vector3 in pts:
		list.append({"pos": [q.x, 0.0, q.z], "type": "melee"})
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": list,
		"enemies_passive": true, "map_seed": MAP_SEED}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return {}
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_pickups", "get_player", "get_enemies", "is_walkable", "get_ground_height",
			"get_fog", "get_map_bounds", "get_terrain_map"]:
		if not need_method(m, meth):
			return {}
	await _step(3)
	var pk: Node = m.call(&"get_pickups") as Node
	if pk == null:
		fail_test("get_pickups() devolveu null com os itens ligados")
		return {}
	for meth: String in DROP_API:
		if not need_method(pk, meth):
			return {}
	var hero: Node3D = m.call(&"get_player") as Node3D
	hero.call(&"grant_invulnerability", 36000.0)
	var enemies: Array = (m.call(&"get_enemies") as Array).duplicate()
	return {"mode": m, "pk": pk, "hero": hero, "enemies": enemies}


func _kill(e: Node3D, by_player: bool = true) -> void:
	e.call(&"take_damage", 999999.0, by_player)


func _place(m: Node, p: Node3D, x: float, z: float) -> void:
	p.call(&"stop")
	p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	p.reset_physics_interpolation()


## Pega o item do slot i (heroina em cima, ate 3 frames).
func _collect(m: Node, pk: Node, p: Node3D, i: int) -> bool:
	var q: Vector3 = pk.call(&"get_point", i) as Vector3
	_place(m, p, q.x, q.z)
	for k: int in 3:
		await get_tree().physics_frame
		if not bool(pk.call(&"is_available", i)):
			return true
	return false


func _first_free_item(pk: Node) -> int:
	for i: int in int(pk.call(&"get_count")):
		if bool(pk.call(&"is_available", i)):
			return i
	return -1


func _on_ground(pk: Node) -> Array[int]:
	var out: Array[int] = []
	for i: int in int(pk.call(&"get_count")):
		if bool(pk.call(&"is_available", i)):
			out.append(i)
	return out


static func _ground(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _all_nodes(pk: Node) -> Dictionary:
	var ids: Dictionary = {}
	for n: Node in pk.find_children("*", "", true, false):
		ids[n.get_instance_id()] = true
	return ids


## Mata os inimigos `from`..`to-1` um a um (heroina na origem, longe deles), recolhendo cada item que cair
## (heroina em cima dele) e volta para (0, 0). Devolve os ids dos itens caidos, na ordem.
func _kill_and_collect(sc: Dictionary, from: int, to: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var m: Node = sc["mode"]
	var pk: Node = sc["pk"]
	var hero: Node3D = sc["hero"]
	for k: int in range(from, to):
		_place(m, hero, 0.0, 0.0)
		var before: int = Log.find(LOG_CAT, "dropped").size()
		_kill((sc["enemies"] as Array)[k] as Node3D)
		await _step(2)
		if Log.find(LOG_CAT, "dropped").size() > before:
			var i: int = _first_free_item(pk)
			if i < 0:
				fail_test("caiu um item (log dropped) mas nenhum slot esta disponivel")
				return out
			out.append(str(pk.call(&"get_item_id", i)))
			await _collect(m, pk, hero, i)
	return out


# === dados ======================================================================================

func test_dados_da_d133() -> void:
	var d: Resource = _data()
	if d == null:
		return
	for prop: String in ["max_items", "drop_chance", "drop_chance_by_type", "lifetime_seconds", "blink_seconds"]:
		if not need_prop(d, prop):
			return
	assert_between(int(d.get("max_items")), MAX_ITEMS_MIN, MAX_ITEMS_MAX, "max_items em [%d, %d] (D-127: <= 6)" % [MAX_ITEMS_MIN, MAX_ITEMS_MAX])
	assert_between(float(d.get("drop_chance")), CHANCE_MIN, CHANCE_MAX, "drop_chance baixa (D-127: frequencia reduzida)")
	assert_between(float(d.get("lifetime_seconds")), LIFETIME_MIN, LIFETIME_MAX, "lifetime_seconds em [%s, %s]" % [LIFETIME_MIN, LIFETIME_MAX])
	assert_between(float(d.get("blink_seconds")), BLINK_MIN, BLINK_MAX, "pisca nos ultimos 2-4 s (3 s)")
	assert_lt(float(d.get("blink_seconds")), float(d.get("lifetime_seconds")), "pisca so no fim da vida")
	var by_type: Dictionary = d.get("drop_chance_by_type") as Dictionary
	for k: Variant in by_type:
		assert_true(ENEMY_TYPES.has(str(k)), "chance por tipo so para tipos de inimigo existentes (%s)" % k)
		assert_between(float(by_type[k]), 0.0, 0.5, "chance do tipo %s em [0, 0.5]" % k)


func test_dados_sem_espalhamento_nem_reaparecimento() -> void:
	var d: Resource = _data()
	if d == null:
		return
	for f: String in DEAD_FIELDS:
		assert_false(f in d, "D-133: o campo '%s' morreu (nada espalha, volta ou reaparece por tempo)" % f)
	assert_true("spawns" in d, "spawns continua existindo (so pode ficar vazio)")
	if "spawns" in d:
		assert_eq((d.get("spawns") as Array).size(), 0, "D-133: nao ha pontos fixos de itens")


func test_dados_tem_todos_os_itens_que_podem_cair() -> void:
	var d: Resource = _data()
	if d == null:
		return
	var ids: Dictionary = {}
	for v: Variant in d.get("items") as Array:
		ids[str((v as Resource).get("id"))] = true
	for id: String in BUFF_IDS:
		assert_true(ids.has(id), "o aprimoramento %s pode cair" % id)
	for id: String in OTHER_WEAPONS:
		assert_true(ids.has(id), "a arma %s pode cair quando liberada (D-127)" % id)


# === nada surge sozinho ==========================================================================

func test_nada_no_mapa_no_inicio_nem_depois_de_um_tempo() -> void:
	var sc: Dictionary = await _scene(2)
	if sc.is_empty():
		return
	var pk: Node = sc["pk"]
	assert_eq(int(pk.call(&"get_active_count")), 0, "D-133: nenhum item no inicio da partida")
	assert_eq(_on_ground(pk).size(), 0, "nenhum slot disponivel")
	for i: int in int(pk.call(&"get_count")):
		assert_false((pk.call(&"get_visual", i) as Node3D).is_visible_in_tree(), "slot %d nao desenhado" % i)
	await _step(600)  # 10 s
	assert_eq(int(pk.call(&"get_active_count")), 0, "D-133: nada reaparece nem surge por tempo")
	assert_eq(Log.find(LOG_CAT).size(), 0, "nenhum evento pickup sem inimigo morto")


func test_andar_pelo_mundo_nao_espalha_nem_chama_itens() -> void:
	var sc: Dictionary = await _scene(2)
	if sc.is_empty():
		return
	var m: Node = sc["mode"]
	var pk: Node = sc["pk"]
	var hero: Node3D = sc["hero"]
	var spots: Array[Vector3] = _open_points(m, 6, 20.0, 60.0)
	for q: Vector3 in spots:
		_place(m, hero, q.x, q.z)
		await _step(40)
	assert_eq(int(pk.call(&"get_active_count")), 0, "D-133: andar nao faz surgir/recolocar item (sem recall)")
	assert_eq(Log.find(LOG_CAT).size(), 0, "nenhum evento pickup")


func test_sem_itens_com_pickups_false_matar_inimigo_nao_cria_nada() -> void:
	var probe: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12], [12, 0, 12]],
		"enemies_passive": true, "map_seed": MAP_SEED, "pickups": false, "pickup_drop_chance": 1.0})
	if probe == null:
		return
	await _step(3)
	_kill((probe.call(&"get_enemies") as Array)[0] as Node3D)
	await _step(5)
	assert_null(probe.call(&"get_pickups"), "pickups=false: nada montado (o BalanceRunner joga assim)")
	assert_null(probe.find_child("Pickups", true, false), "pickups=false: nenhum no Pickups")
	assert_eq(Log.find(LOG_CAT).size(), 0, "pickups=false: nenhum evento pickup")


# === queda ao destruir ===========================================================================

func test_chance_um_todo_inimigo_destruido_solta_um_item_no_lugar_dele() -> void:
	var sc: Dictionary = await _scene(4, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 600.0})
	if sc.is_empty():
		return
	var m: Node = sc["mode"]
	var pk: Node = sc["pk"]
	var enemies: Array = sc["enemies"]
	var e: Node3D = enemies[0] as Node3D
	var death: Vector3 = e.global_position
	_kill(e)
	await _step(2)
	assert_eq(int(pk.call(&"get_active_count")), 1, "D-133: o inimigo destruido soltou 1 item")
	var i: int = _first_free_item(pk)
	if i < 0:
		fail_test("nenhum slot ficou disponivel")
		return
	var q: Vector3 = pk.call(&"get_point", i) as Vector3
	assert_lte(_ground(q, death), SNAP_NEAR, "o item aparece onde o inimigo morreu (%.2f m)" % _ground(q, death))
	assert_true(bool(m.call(&"is_walkable", q.x, q.z)), "em chao andavel")
	assert_almost_eq(q.y, float(m.call(&"get_ground_height", q.x, q.z)), 0.05, "no chao")
	var vis: Node3D = pk.call(&"get_visual", i) as Node3D
	assert_almost_eq(vis.global_position.x, q.x, 0.01, "o visual esta no ponto (x)")
	assert_almost_eq(vis.global_position.z, q.z, 0.01, "o visual esta no ponto (z)")
	var ev: Array[Dictionary] = Log.find(LOG_CAT, "dropped")
	assert_eq(ev.size(), 1, "log pickup/dropped uma vez")
	if ev.size() == 1:
		var data: Dictionary = ev[0]["data"] as Dictionary
		assert_eq(str(data.get("id", "")), str(pk.call(&"get_item_id", i)), "dropped.id")
		assert_eq(int(data.get("index", -1)), i, "dropped.index")
		assert_almost_eq(float(data.get("x", 0.0)), q.x, 0.01, "dropped.x")
		assert_almost_eq(float(data.get("z", 0.0)), q.z, 0.01, "dropped.z")
		assert_true(["arma", "aprimoramento"].has(str(data.get("kind", ""))), "dropped.kind")
	# O item e coletavel como antes.
	assert_true(await _collect(m, pk, sc["hero"], i), "a heroina coleta o item que caiu")
	assert_eq(int(pk.call(&"get_active_count")), 0, "coletado: libera a vaga")
	assert_eq(Log.find(LOG_CAT, "collected").size(), 1, "log pickup/collected")


func test_chance_zero_nao_cai_nada() -> void:
	var sc: Dictionary = await _scene(8, {"pickup_drop_chance": 0.0})
	if sc.is_empty():
		return
	for k: int in 8:
		_kill((sc["enemies"] as Array)[k] as Node3D)
		await _step(2)
	assert_eq(int(sc["pk"].call(&"get_active_count")), 0, "chance 0: nenhum item")
	assert_eq(Log.find(LOG_CAT, "dropped").size(), 0, "nenhum evento dropped")


func test_chance_dos_dados_cai_de_vez_em_quando() -> void:
	var sc: Dictionary = await _scene(40)
	if sc.is_empty():
		return
	var ids: PackedStringArray = await _kill_and_collect(sc, 0, 40)
	assert_gte(ids.size(), 1, "com a chance dos dados, 40 mortes soltam pelo menos 1 item")
	assert_lte(ids.size(), 32, "e nao quase todas (a chance e baixa; soltou %d de 40)" % ids.size())


func test_so_o_jogador_destruindo_solta() -> void:
	var sc: Dictionary = await _scene(3, {"pickup_drop_chance": 1.0})
	if sc.is_empty():
		return
	_kill((sc["enemies"] as Array)[0] as Node3D, false)
	await _step(3)
	assert_eq(int(sc["pk"].call(&"get_active_count")), 0, "leitura do testador: so morte causada pela heroina solta item")


func test_deterministico_mesmos_itens_nos_mesmos_pontos() -> void:
	var runs: Array = []
	for r: int in 2:
		Log.clear_buffer()
		var sc: Dictionary = await _scene(12, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 600.0})
		if sc.is_empty():
			return
		var seq: Array = []
		var pk: Node = sc["pk"]
		for k: int in 5:
			_kill((sc["enemies"] as Array)[k] as Node3D)
			await _step(2)
		for i: int in int(pk.call(&"get_count")):
			if bool(pk.call(&"is_available", i)):
				seq.append([str(pk.call(&"get_item_id", i)), pk.call(&"get_point", i)])
		var logged: Array = []
		for ev: Dictionary in Log.find(LOG_CAT, "dropped"):
			logged.append(str((ev["data"] as Dictionary).get("id", "")))
		runs.append([seq, logged])
		(sc["mode"] as Node).queue_free()
		await _step(2)
	assert_gt((runs[0][0] as Array).size(), 0, "houve itens para comparar")
	assert_eq(runs[0], runs[1], "D-133: mesma semente e mesmas mortes = mesmos itens nos mesmos pontos")


# === que itens caem (D-127: buffs + armas liberadas) =======================================================

func test_save_novo_so_cai_aprimoramento() -> void:
	var sc: Dictionary = await _scene(26, {"pickup_drop_chance": 1.0})
	if sc.is_empty():
		return
	var ids: PackedStringArray = await _kill_and_collect(sc, 0, 25)
	assert_eq(ids.size(), 25, "chance 1: um item por morte")
	for id: String in ids:
		assert_true(BUFF_IDS.has(id) or id == DEFAULT_WEAPON,
				"D-127/D-116: com o save novo so cai aprimoramento (ou a arma padrao); veio '%s'" % id)
	for b: String in BUFF_IDS:
		assert_true(ids.has(b), "o aprimoramento %s cai (%s)" % [b, ids])


func test_so_caem_armas_liberadas() -> void:
	var unlocked: Array = ["jato_agua", "arco_longo", "canhao_mare"]
	var sc: Dictionary = await _scene(31, {"pickup_drop_chance": 1.0, "unlocked_weapons": unlocked})
	if sc.is_empty():
		return
	var ids: PackedStringArray = await _kill_and_collect(sc, 0, 30)
	for id: String in ids:
		assert_true(BUFF_IDS.has(id) or unlocked.has(id), "so buff ou arma liberada; veio '%s'" % id)
	assert_true(ids.has("arco_longo") or ids.has("canhao_mare"), "alguma arma liberada cai (%s)" % ids)
	for b: String in BUFF_IDS:
		assert_true(ids.has(b), "as armas nao tiram os aprimoramentos (%s)" % b)


func test_tudo_liberado_cai_arma_e_aprimoramento() -> void:
	var sc: Dictionary = await _scene(41, {"pickup_drop_chance": 1.0, "unlocked_weapons": ALL_UNLOCKED})
	if sc.is_empty():
		return
	var ids: PackedStringArray = await _kill_and_collect(sc, 0, 40)
	var weapons: int = 0
	var buffs: int = 0
	for id: String in ids:
		assert_true(BUFF_IDS.has(id) or ALL_UNLOCKED.has(id), "id valido: %s" % id)
		if BUFF_IDS.has(id):
			buffs += 1
		else:
			weapons += 1
	assert_gt(weapons, 0, "cai arma (%s)" % ids)
	assert_gt(buffs, 0, "cai aprimoramento (%s)" % ids)


func test_drop_item_recusa_arma_travada_e_item_desconhecido() -> void:
	var sc: Dictionary = await _scene(2)
	if sc.is_empty():
		return
	var pk: Node = sc["pk"]
	assert_eq(int(pk.call(&"drop_item", "besta_rapida", 5.0, 5.0)), -1, "arma nao liberada nao cai (save novo)")
	assert_eq(int(pk.call(&"drop_item", "nao_existe", 5.0, 5.0)), -1, "item desconhecido nao cai")
	assert_eq(int(pk.call(&"get_active_count")), 0, "nada foi solto")
	assert_gte(int(pk.call(&"drop_item", "velocidade", 6.0, 6.0)), 0, "aprimoramento sempre pode cair")


# === ponto andavel e alcancavel ================================================================================

func test_inimigo_sobre_ponto_nao_andavel_solta_em_ponto_andavel_perto() -> void:
	var sc: Dictionary = await _scene(3, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 600.0})
	if sc.is_empty():
		return
	var m: Node = sc["mode"]
	var pk: Node = sc["pk"]
	# Procura um ponto nao andavel colado a um andavel.
	var bad: Variant = null
	var d: float = 8.0
	while d < 50.0 and bad == null:
		for k: int in 48:
			var a: float = TAU * float(k) / 48.0
			var x: float = cos(a) * d
			var z: float = sin(a) * d
			if bool(m.call(&"is_walkable", x, z)):
				continue
			for j: int in 8:
				var b: float = TAU * float(j) / 8.0
				if bool(m.call(&"is_walkable", x + cos(b) * 1.5, z + sin(b) * 1.5)):
					bad = Vector3(x, 0.0, z)
					break
			if bad != null:
				break
		d += 1.0
	if bad == null:
		fail_test("sem ponto nao andavel perto de um andavel para o teste")
		return
	var spot: Vector3 = bad as Vector3
	var e: Node3D = (sc["enemies"] as Array)[0] as Node3D
	e.global_position = Vector3(spot.x, 0.0, spot.z)
	_kill(e)
	await _step(2)
	var i: int = _first_free_item(pk)
	assert_gte(i, 0, "o item caiu mesmo com o inimigo sobre ponto nao andavel")
	if i < 0:
		return
	var q: Vector3 = pk.call(&"get_point", i) as Vector3
	assert_true(bool(m.call(&"is_walkable", q.x, q.z)), "D-133: o item e colocado em ponto andavel")
	assert_lte(_ground(q, spot), SNAP_MAX, "perto de onde o inimigo morreu (%.2f m)" % _ground(q, spot))


func test_itens_com_folga_e_alcancaveis() -> void:
	var sc: Dictionary = await _scene(7, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 600.0})
	if sc.is_empty():
		return
	var m: Node = sc["mode"]
	var pk: Node = sc["pk"]
	var tm: Object = m.call(&"get_terrain_map") as Object
	var bounds: Rect2 = m.call(&"get_map_bounds") as Rect2
	for k: int in 6:
		_kill((sc["enemies"] as Array)[k] as Node3D)
		await _step(2)
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in _on_ground(pk):
		var q: Vector3 = pk.call(&"get_point", i) as Vector3
		assert_true(bounds.has_point(Vector2(q.x, q.z)), "item %d dentro do mapa" % i)
		assert_true(_roomy(m, q.x, q.z, CLEARANCE), "item %d em chao andavel e sem encostar em obstaculo" % i)
		var goal: Vector3 = tm.call(&"find_path", Vector3.ZERO, q, out) as Vector3
		assert_lte(_ground(goal, q), 0.2, "item %d alcancavel a pe a partir da heroina (o caminho chega nele)" % i)


# === teto ====================================================================================================

func test_teto_de_itens_no_chao() -> void:
	var d: Resource = _data()
	if d == null or not need_prop(d, "max_items"):
		return
	var cap: int = int(d.get("max_items"))
	var sc: Dictionary = await _scene(cap + 4, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 600.0})
	if sc.is_empty():
		return
	var pk: Node = sc["pk"]
	assert_lte(int(pk.call(&"get_count")), cap, "o pool nunca passa de max_items (%d)" % cap)
	for k: int in cap + 3:
		_kill((sc["enemies"] as Array)[k] as Node3D)
		await _step(2)
		assert_lte(int(pk.call(&"get_active_count")), cap, "no maximo %d itens no chao" % cap)
	assert_eq(int(pk.call(&"get_active_count")), cap, "o chao enche ate o teto")
	assert_eq(Log.find(LOG_CAT, "dropped").size(), cap, "alem do teto nenhum drop acontece")
	# Libera uma vaga: o proximo inimigo solta de novo.
	var i: int = _first_free_item(pk)
	assert_true(await _collect(sc["mode"], pk, sc["hero"], i), "coletou um item")
	_place(sc["mode"], sc["hero"], 0.0, 0.0)
	assert_eq(int(pk.call(&"get_active_count")), cap - 1, "uma vaga livre")
	_kill((sc["enemies"] as Array)[cap + 3] as Node3D)
	await _step(2)
	assert_eq(int(pk.call(&"get_active_count")), cap, "com vaga livre o drop volta")


# === vida do item ============================================================================================

func test_item_some_sozinho_apos_o_tempo_e_libera_a_vaga() -> void:
	var sc: Dictionary = await _scene(3, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 2.0})
	if sc.is_empty():
		return
	var pk: Node = sc["pk"]
	_kill((sc["enemies"] as Array)[0] as Node3D)
	await _step(2)
	var i: int = _first_free_item(pk)
	if i < 0:
		fail_test("nao caiu item")
		return
	assert_almost_eq(float(pk.call(&"get_lifetime_left", i)), 2.0, 4.0 * FRAME, "lifetime_left comeca em lifetime_seconds")
	await _step(60)
	assert_true(bool(pk.call(&"is_available", i)), "ainda no chao com 1 s")
	assert_almost_eq(float(pk.call(&"get_lifetime_left", i)), 1.0, 5.0 * FRAME, "lifetime_left desce")
	await _step(62)
	assert_false(bool(pk.call(&"is_available", i)), "sumiu apos 2 s")
	assert_eq(int(pk.call(&"get_active_count")), 0, "a vaga voltou")
	assert_false((pk.call(&"get_visual", i) as Node3D).is_visible_in_tree(), "visual escondido")
	assert_eq(Log.find(LOG_CAT, "expired").size(), 1, "log pickup/expired uma vez")
	assert_eq(Log.find(LOG_CAT, "collected").size(), 0, "nao foi coletado")
	await _step(180)
	assert_eq(int(pk.call(&"get_active_count")), 0, "nao reaparece")


func test_lifetime_padrao_vem_dos_dados() -> void:
	var d: Resource = _data()
	var sc: Dictionary = await _scene(2, {"pickup_drop_chance": 1.0})
	if sc.is_empty() or d == null or not need_prop(d, "lifetime_seconds"):
		return
	_kill((sc["enemies"] as Array)[0] as Node3D)
	await _step(2)
	var i: int = _first_free_item(sc["pk"])
	assert_gte(i, 0, "caiu")
	if i >= 0:
		assert_almost_eq(float(sc["pk"].call(&"get_lifetime_left", i)), float(d.get("lifetime_seconds")), 4.0 * FRAME,
				"sem override a vida vem de lifetime_seconds")


func test_pisca_nos_ultimos_segundos_sem_perder_a_leitura() -> void:
	var d: Resource = _data()
	var sc: Dictionary = await _scene(2, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 5.0})
	if sc.is_empty() or d == null or not need_prop(d, "blink_seconds"):
		return
	var m: Node = sc["mode"]
	var pk: Node = sc["pk"]
	var blink: float = float(d.get("blink_seconds"))
	_kill((sc["enemies"] as Array)[0] as Node3D)
	await _step(2)
	var i: int = _first_free_item(pk)
	if i < 0:
		fail_test("nao caiu item")
		return
	# A heroina fica a vista do item, mas fora do raio de coleta.
	var q: Vector3 = pk.call(&"get_point", i) as Vector3
	var stand: Variant = null
	for dist: float in [4.0, 5.0, 3.5]:
		for k: int in 16:
			var a: float = TAU * float(k) / 16.0
			var x: float = q.x + cos(a) * dist
			var z: float = q.z + sin(a) * dist
			if bool(m.call(&"is_walkable", x, z)) and stand == null:
				_place(m, sc["hero"], x, z)
				(m.call(&"get_fog") as Node).call(&"refresh")
				if bool((m.call(&"get_fog") as Node).call(&"is_point_visible", q.x, q.z)):
					stand = Vector3(x, 0, z)
	if stand == null:
		fail_test("sem ponto de onde ver o item")
		return
	var vis: Node3D = pk.call(&"get_visual", i) as Node3D
	var steady_hidden: int = 0
	var blink_hidden: int = 0
	var blink_frames: int = 0
	var transitions: int = 0
	var run_off: int = 0
	var longest_off: int = 0
	var last: bool = true
	for f: int in 320:
		await get_tree().physics_frame
		if not bool(pk.call(&"is_available", i)):
			break
		var left: float = float(pk.call(&"get_lifetime_left", i))
		var shown: bool = vis.is_visible_in_tree()
		if left > blink + 0.1:
			if not shown:
				steady_hidden += 1
		elif left < blink - 0.1:
			blink_frames += 1
			if not shown:
				blink_hidden += 1
				run_off += 1
				longest_off = maxi(longest_off, run_off)
			else:
				run_off = 0
			if shown != last:
				transitions += 1
		last = shown
	assert_eq(steady_hidden, 0, "antes dos ultimos %s s o item fica sempre desenhado" % blink)
	assert_gt(blink_frames, 120, "mediu os ultimos segundos")
	assert_gte(transitions, 4, "pisca: pelo menos 2 ciclos nos ultimos %s s (%d trocas)" % [blink, transitions])
	assert_between(float(blink_hidden) / maxf(blink_frames, 1.0), 0.2, 0.7, "pisca sem sumir (escondido numa fracao dos quadros)")
	assert_lte(longest_off, BLINK_MAX_OFF_FRAMES, "nunca escondido por muito tempo seguido (%d quadros)" % longest_off)


func test_item_que_pisca_ainda_pode_ser_coletado() -> void:
	var d: Resource = _data()
	var sc: Dictionary = await _scene(2, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 5.0})
	if sc.is_empty() or d == null:
		return
	var pk: Node = sc["pk"]
	_kill((sc["enemies"] as Array)[0] as Node3D)
	await _step(2)
	var i: int = _first_free_item(pk)
	if i < 0:
		fail_test("nao caiu item")
		return
	_place(sc["mode"], sc["hero"], 0.0, 0.0)
	await _step(int((5.0 - float(d.get("blink_seconds")) + 1.0) * 60.0))
	assert_true(bool(pk.call(&"is_available", i)), "ainda no chao, ja piscando")
	assert_true(await _collect(sc["mode"], pk, sc["hero"], i), "coleta piscando")


# === impulso ao cair =========================================================================================

func test_drop_tem_um_pequeno_impulso_e_assenta() -> void:
	var sc: Dictionary = await _scene(2, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 600.0})
	if sc.is_empty():
		return
	var m: Node = sc["mode"]
	var pk: Node = sc["pk"]
	_kill((sc["enemies"] as Array)[0] as Node3D)
	await _step(1)
	var i: int = _first_free_item(pk)
	if i < 0:
		fail_test("nao caiu item")
		return
	var q: Vector3 = pk.call(&"get_point", i) as Vector3
	var vis: Node3D = pk.call(&"get_visual", i) as Node3D
	var piece: Node3D = vis.find_child("Piece", true, false) as Node3D
	if piece == null:
		fail_test("o visual do item tem o no 'Piece' (a peca que flutua)")
		return
	# Heroina de onde se ve o item, fora do raio.
	_place(m, sc["hero"], 0.0, 0.0)
	(m.call(&"get_fog") as Node).call(&"refresh")
	var top: float = 0.0
	var xz_drift: float = 0.0
	for f: int in 40:
		await get_tree().physics_frame
		top = maxf(top, piece.global_position.y - q.y)
		xz_drift = maxf(xz_drift, _ground(vis.global_position, q))
	assert_gte(top, POP_MIN_TOP, "o item da um pulinho ao cair, acima do flutuar normal (%.2f m)" % top)
	assert_lte(top, POP_MAX_TOP, "sem voar longe: a leitura continua (%.2f m)" % top)
	assert_lte(xz_drift, 0.05, "o impulso e so vertical: o item nao sai do ponto")
	await _step(60)
	var low: float = INF
	var high: float = -INF
	for f: int in 90:
		await get_tree().physics_frame
		var h: float = piece.global_position.y - q.y
		low = minf(low, h)
		high = maxf(high, h)
	assert_gte(low, SETTLED_LOW, "depois do impulso assenta no flutuar normal (min %.2f)" % low)
	assert_lte(high, SETTLED_HIGH, "depois do impulso assenta no flutuar normal (max %.2f)" % high)


# === pool (D-002) ============================================================================================

func test_drops_em_pool_sem_nos_novos() -> void:
	var sc: Dictionary = await _scene(14, {"pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 1.0,
		"unlocked_weapons": ALL_UNLOCKED})
	if sc.is_empty():
		return
	var pk: Node = sc["pk"]
	var m: Node = sc["mode"]
	var before: Dictionary = _all_nodes(pk)
	var objects0: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for k: int in 12:
		_kill((sc["enemies"] as Array)[k] as Node3D)
		await _step(3)
		if k % 3 == 0 and _on_ground(pk).size() > 0:
			await _collect(m, pk, sc["hero"], _on_ground(pk)[0])
			_place(m, sc["hero"], 0.0, 0.0)
	await _step(90)  # o resto expira
	assert_gt(Log.find(LOG_CAT, "dropped").size(), 6, "varios drops no teste")
	var after: Dictionary = _all_nodes(pk)
	assert_eq(after.size(), before.size(), "D-002: cair, coletar e expirar nao cria nem apaga nos sob Pickups")
	for id: int in before:
		assert_true(after.has(id), "os mesmos nos (pool)")
	assert_lte(int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects0, 40,
			"nenhum objeto novo por drop (tolerancia para sons/log)")


func test_codigo_do_drop_nao_cria_nos() -> void:
	var s: GDScript = need_script(PICKUPS_SCRIPT)
	if s == null:
		return
	var funcs: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("^(\\s*)(static\\s+)?func\\s+(\\w+)")
	var lines: PackedStringArray = s.source_code.split("\n")
	var cur: String = ""
	for l: String in lines:
		var mt: RegExMatch = re.search(l)
		if mt != null:
			cur = mt.get_string(3)
			funcs[cur] = ""
		elif cur != "":
			var hash_at: int = l.find("#")
			funcs[cur] = str(funcs[cur]) + "\n" + (l.substr(0, hash_at) if hash_at >= 0 else l)
	var bad: RegEx = RegEx.create_from_string("\\.new\\(|\\.instantiate\\(|\\.duplicate\\(|(?<!pre)load\\(|add_child\\(|queue_free\\(")
	var seen: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for fname: String in funcs:
		if not (fname.begins_with("drop") or fname.begins_with("_drop") or fname.begins_with("on_enemy")
				or fname.begins_with("_on_enemy") or fname.begins_with("_expire") or fname.begins_with("_snap")):
			continue
		seen += 1
		for hit: RegExMatch in bad.search_all(str(funcs[fname])):
			problems.append("%s(): '%s'" % [fname, hit.get_string()])
	assert_gt(seen, 1, "o caminho do drop vive em funcoes drop*/on_enemy*/_expire*/_snap* (D-133, pool)")
	assert_eq(problems.size(), 0, "o drop nao cria nos nem carrega recursos:\n  %s" % "\n  ".join(problems))
