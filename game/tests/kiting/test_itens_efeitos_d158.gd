extends "res://tests/_support/contract_test.gd"
## D-158 fase 3: efeito de cada atributo dos itens passivos na heroina e na partida, a regra de
## acumulo (soma linear das pilhas, com teto por atributo nos dados) e os limites de sanidade da D-157
## somados com as quedas, os tomos e as cartas da fase 2.
## Contrato: tests/CONTRATO_progressao_d158_f3.md (§3, §6).

const I := preload("res://tests/_support/itens_d158.gd")
const PICKUPS: String = "res://data/coletaveis_kiting.tres"
const LEVELING: String = "res://data/nivel_partida.tres"
const MAP_SEED: int = 1001
const EPS: float = 0.0005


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


func _cap(stat: String) -> float:
	var c: Variant = _pv("stat_caps")
	return float((c as Dictionary).get(stat, 0.0)) if c is Dictionary else 0.0


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "loot": true, "pickup_drop_chance": 0.0,
		"item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0, "chest_count": 0,
		"unlocked_items": Array(I.ids())}
	full.merge(cfg, true)
	var m: Node = spawn_mode(I.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	if not need_method(m, "get_loot") or not need_method(m, "get_player"):
		return null
	await _step(3)
	return m


func _loot(m: Node) -> Node:
	if m == null:
		return null
	var l: Node = m.call(&"get_loot") as Node
	if l == null:
		fail_test("contrato D-158 f3: get_loot() com 'loot' = true")
		return null
	for meth: String in ["add_item", "get_bonus", "get_stacks", "get_luck", "get_magnet_radius", "add_gold", "get_gold"]:
		if not need_method(l, meth):
			return null
	return l


## Poe `n` pilhas de `id` (todas tem que entrar).
func _give(l: Node, id: String, n: int = 1) -> void:
	for k: int in n:
		if not bool(l.call(&"add_item", id)):
			fail_test("add_item(%s) pilha %d recusada" % [id, k + 1])
			return


## Bonus esperado de `stat` com as pilhas `stacks` ({id: n}), pela regra do contrato: soma linear
## (por pilha x pilhas) de todos os itens, com o teto do atributo.
func _expected(stat: String, stacks: Dictionary) -> float:
	var s: float = 0.0
	for id: String in stacks:
		var eff: Dictionary = I.row(id)[2] as Dictionary
		if eff.has(stat):
			var it: Resource = (_params().call(&"get_item", id) as Resource)
			s += float((it.get("effects") as Dictionary)[stat]) * float(stacks[id])
	return minf(s, _cap(stat))


# === regra de acumulo ==========================================================================

func test_bonus_soma_as_pilhas_com_teto_por_atributo() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Resource = _params()
	var stacks: Dictionary = {}
	for id: String in I.ids():
		var mx: int = int((p.call(&"get_item", id) as Resource).get("max_stacks"))
		_give(l, id, mx)
		stacks[id] = mx
	for st: String in I.STATS:
		assert_almost_eq(float(l.call(&"get_bonus", st)), _expected(st, stacks), EPS,
			"tudo no maximo: %s = min(teto, soma das pilhas)" % st)
	# Os que passam do teto ficam nele.
	for st: String in ["velocidade", "ataque", "sorte", "ouro"]:
		assert_almost_eq(float(l.call(&"get_bonus", st)), _cap(st), EPS, "%s trava no teto" % st)
	assert_almost_eq(float(l.call(&"get_bonus", "nao_existe")), 0.0, EPS, "atributo desconhecido = 0")
	var items: Array = l.call(&"get_items") as Array
	assert_eq(items.size(), I.ids().size(), "get_items: um registro por item")
	for e: Variant in items:
		var d: Dictionary = e as Dictionary
		for k: String in ["id", "stacks", "rarity", "name"]:
			assert_true(d.has(k), "get_items traz '%s'" % k)
	assert_eq(str((items[0] as Dictionary).get("id", "")), I.ids()[0], "get_items na ordem em que entraram")
	assert_gt(Log.find(I.LOG_CAT, "item_added").size(), 0, "log item_added por pilha")


# === atributos =================================================================================

func test_dano() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	var d0: float = float(pl.call(&"attack_damage"))
	_give(l, "pedra_de_amolar", 2)
	var b: float = float(l.call(&"get_bonus", "dano"))
	assert_almost_eq(b, _expected("dano", {"pedra_de_amolar": 2}), EPS, "2 pilhas de dano")
	assert_almost_eq(float(pl.call(&"attack_damage")), d0 * (1.0 + b), 0.001, "attack_damage x (1 + bonus)")


func test_velocidade_de_movimento() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	var v0: float = float(pl.call(&"current_move_speed"))
	_give(l, "botas_de_junco", 2)
	var b: float = float(l.call(&"get_bonus", "velocidade"))
	assert_gt(b, 0.0, "bonus de velocidade")
	assert_almost_eq(float(pl.call(&"current_move_speed")), v0 * (1.0 + b), 0.001, "velocidade x (1 + bonus)")


func test_velocidade_de_ataque_e_trava_de_1_5x() -> void:
	var m: Node = await _mode({"enemies": [], "leveling": true})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	var i0: float = float(pl.call(&"get_attack_interval"))
	_give(l, "corda_tensa", 2)
	var b: float = float(l.call(&"get_bonus", "ataque"))
	assert_almost_eq(float(pl.call(&"get_attack_interval")), i0 / (1.0 + b), 0.0005, "intervalo / (1 + bonus)")
	# Tudo no maximo: queda/tomo (D-157), carta de cadencia (fase 2) e itens: nunca mais que 1,5x.
	var pset: Resource = load(PICKUPS)
	for k: int in 40:
		pl.call(&"add_upgrade", pset.call(&"get_item", "ataque"))
	var lv: Node = m.call(&"get_leveling") as Node
	if lv != null:
		for k: int in 8:
			lv.call(&"apply_card", {"kind": "melhoria_arma", "id": "jato_agua", "stat": "cadencia"})
	_give(l, "corda_tensa", 1)
	l.call(&"add_item", "coracao_do_rio")
	assert_gte(float(pl.call(&"get_attack_interval")), i0 / I.ATTACK_FACTOR_MAX - 0.0005,
		"velocidade de ataque somada (queda + tomo + carta + itens) <= 1,5x (D-157)")


func test_recarga_e_limite_de_0_6x() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	var c0: float = float(pl.call(&"cooldown_duration", "q"))
	_give(l, "ampulheta_de_areia", 2)
	var b: float = float(l.call(&"get_bonus", "recarga"))
	assert_almost_eq(float(pl.call(&"cooldown_duration", "q")), c0 * (1.0 - b), 0.001, "recarga x (1 - bonus)")
	var pset: Resource = load(PICKUPS)
	for k: int in 40:
		pl.call(&"add_upgrade", pset.call(&"get_item", "recarga"))
	_give(l, "ampulheta_de_areia", 1)
	assert_gte(float(pl.call(&"cooldown_duration", "q")), c0 * I.COOLDOWN_FACTOR_MIN - 0.001, "recarga >= 0,6x (D-157)")


func test_vida_maxima() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	var mx0: float = num(pl, "max_hp")
	var hp0: float = num(pl, "hp")
	_give(l, "concha_vital", 2)
	var b: float = float(l.call(&"get_bonus", "vida"))
	assert_almost_eq(num(pl, "max_hp"), mx0 * (1.0 + b), 0.01, "vida maxima x (1 + bonus)")
	assert_almost_eq(num(pl, "hp"), hp0 + mx0 * b, 0.01, "a vida atual sobe o mesmo tanto")


func test_vida_por_abate() -> void:
	var m: Node = await _mode({"enemies": [[-14, 0, -14], [14, 0, 14]], "submode": "survivor"})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	_give(l, "seiva_de_salgueiro", 2)
	var b: float = float(l.call(&"get_bonus", "cura_abate"))
	var mx: float = num(pl, "max_hp")
	pl.set(&"hp", mx * 0.5)
	var en: Array = (m.call(&"get_enemies") as Array).duplicate()
	if en.size() < 2:
		fail_test("pre-condicao: 2 inimigos")
		return
	(en[0] as Node).call(&"take_damage", 1.0e9, true)
	await _step(2)
	assert_almost_eq(num(pl, "hp"), mx * 0.5 + b * mx, 0.01, "abate da heroina cura bonus x vida maxima")
	var hp1: float = num(pl, "hp")
	(en[1] as Node).call(&"take_damage", 1.0e9, false)
	await _step(2)
	assert_almost_eq(num(pl, "hp"), hp1, 0.01, "morte que nao e dela nao cura")
	pl.set(&"hp", mx - 0.001)
	var en2: Array = (m.call(&"get_enemies") as Array).duplicate()
	for e: Variant in en2:
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _step(2)
	assert_lte(num(pl, "hp"), mx + EPS, "nunca passa da vida maxima")


func test_coleta_aumenta_o_ima_das_moedas_e_dos_orbes() -> void:
	var m: Node = await _mode({"enemies": [], "leveling": true})
	var l: Node = _loot(m)
	if l == null:
		return
	var lv: Node = m.call(&"get_leveling") as Node
	var r0: float = float(l.call(&"get_magnet_radius"))
	var o0: float = float(lv.call(&"get_magnet_radius")) if lv != null else 0.0
	_give(l, "rede_de_pesca", 2)
	var b: float = float(l.call(&"get_bonus", "coleta"))
	assert_almost_eq(float(l.call(&"get_magnet_radius")), r0 * (1.0 + b), 0.001, "ima das moedas x (1 + bonus)")
	if lv != null:
		assert_almost_eq(float(lv.call(&"get_magnet_radius")), o0 * (1.0 + b), 0.001, "ima dos orbes x (1 + bonus)")


func test_ouro() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	_give(l, "bolsa_de_couro", 2)
	var b: float = float(l.call(&"get_bonus", "ouro"))
	l.call(&"add_gold", 10.0)
	assert_eq(int(l.call(&"get_gold")), floori(10.0 * (1.0 + b) + 1.0e-6), "ouro x (1 + bonus), saldo inteiro arredondado para baixo")
	l.call(&"add_gold", 10.0)
	assert_eq(int(l.call(&"get_gold")), floori(20.0 * (1.0 + b) + 1.0e-6), "as fracoes acumulam")


func test_critico_e_dano_critico() -> void:
	var m: Node = await _mode({"enemies": [[3, 0, 1]]})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	for meth: String in ["get_crit_chance", "get_crit_mult"]:
		if not need_method(pl, meth):
			return
	assert_almost_eq(float(pl.call(&"get_crit_chance")), 0.0, EPS, "sem item: sem critico")
	assert_almost_eq(float(pl.call(&"get_crit_mult")), float(_pv("crit_mult_base")), EPS, "multiplicador base")
	_give(l, "olho_de_coral", 3)
	_give(l, "lasca_de_vidro_marinho", 2)
	assert_almost_eq(float(pl.call(&"get_crit_chance")), float(l.call(&"get_bonus", "critico")), EPS, "chance = bonus critico")
	assert_almost_eq(float(pl.call(&"get_crit_mult")), float(_pv("crit_mult_base")) + float(l.call(&"get_bonus", "dano_critico")),
		EPS, "multiplicador = base + dano_critico")
	var e: Node = (m.call(&"get_enemies") as Array)[0] as Node
	var base_dmg: float = float(pl.call(&"attack_damage"))
	pl.call(&"command_attack", e)
	await wait_until(func() -> bool: return Log.find("combat", "player_attack_landed").size() >= 1, 5.0)
	var ev: Array = Log.find("combat", "player_attack_landed")
	assert_gt(ev.size(), 0, "o ataque acertou")
	if ev.is_empty():
		return
	var d: Dictionary = ev[0]["data"] as Dictionary
	assert_true(d.has("crit"), "player_attack_landed traz 'crit'")
	var want: float = base_dmg * (float(pl.call(&"get_crit_mult")) if bool(d.get("crit", false)) else 1.0)
	assert_almost_eq(float(d.get("dmg", 0.0)), want, 0.01, "dano = attack_damage x (mult se critico)")


func test_sorte_entra_no_sorteio() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	assert_almost_eq(float(l.call(&"get_luck")), 0.0, EPS, "sem item: sorte 0")
	_give(l, "trevo_do_brejo", 2)
	assert_almost_eq(float(l.call(&"get_luck")), float(l.call(&"get_bonus", "sorte")), EPS, "sorte = bonus dos itens")
	assert_gt(float(l.call(&"get_luck")), 0.0, "com trevo a sorte sobe")


func test_experiencia() -> void:
	var m: Node = await _mode({"enemies": [], "leveling": true})
	var l: Node = _loot(m)
	if l == null:
		return
	var lv: Node = m.call(&"get_leveling") as Node
	if lv == null:
		fail_test("pre-condicao: leveling ligado")
		return
	_give(l, "bussola_de_cobre", 2)
	var b: float = float(l.call(&"get_bonus", "experiencia"))
	lv.call(&"add_xp", 1.0)
	assert_almost_eq(float(lv.call(&"get_total_xp")), 1.0 + b, 0.001, "experiencia x (1 + bonus) (sem tomo)")


func test_escudo_ao_subir_de_nivel() -> void:
	var m: Node = await _mode({"enemies": [], "leveling": true})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	var lv: Node = m.call(&"get_leveling") as Node
	if lv == null or not need_method(pl, "get_shield_charges"):
		return
	_give(l, "escama_reativa", 2)
	var n: int = int(l.call(&"get_bonus", "escudo_nivel"))
	assert_eq(n, 2, "2 pilhas = 2 cargas por subida")
	var s0: int = int(pl.call(&"get_shield_charges"))
	lv.call(&"add_xp", float(lv.call(&"get_xp_to_next")) + 0.01)
	await _step(2)
	assert_eq(int(pl.call(&"get_shield_charges")), mini(s0 + n, int(_pv("item_shield_max"))), "subir de nivel da as cargas")
	for k: int in 3:
		while bool(lv.call(&"is_choosing")):
			lv.call(&"choose_card", 0)
		lv.call(&"add_xp", float(lv.call(&"get_xp_to_next")) + 0.01)
		await _step(2)
	assert_lte(int(pl.call(&"get_shield_charges")), int(_pv("item_shield_max")), "nunca passa de item_shield_max")
	var run: Object = m.call(&"get_run") as Object
	var r0: int = int(run.get("phase_restarts"))
	while bool(lv.call(&"is_choosing")):
		lv.call(&"choose_card", 0)
	await _step(1)
	pl.call(&"take_hit", 1.0, "teste", "auto")
	await _step(2)
	assert_eq(int(run.get("phase_restarts")), r0, "a carga bloqueia o acerto (sem reiniciar a fase)")


func test_escudo_no_comeco_de_cada_fase() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	if not need_method(pl, "get_shield_charges"):
		return
	_give(l, "casco_de_tartaruga")
	await _step(1)
	assert_eq(int(pl.call(&"get_shield_charges")), 1, "ao pegar: 1 carga")
	var run: Object = m.call(&"get_run") as Object
	pl.call(&"take_hit", 1.0, "teste", "auto")
	await _step(2)
	assert_eq(int(run.get("phase_restarts")), 0, "a carga bloqueia o primeiro acerto")
	assert_eq(int(pl.call(&"get_shield_charges")), 0, "carga gasta")
	pl.call(&"take_hit", 1.0, "teste", "auto")
	await _step(3)
	assert_eq(int(run.get("phase_restarts")), 1, "sem carga o acerto reinicia a fase")
	assert_eq(int(pl.call(&"get_shield_charges")), 1, "a fase recomecou: 1 carga de novo")


func test_ricochete_extra() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	assert_eq(int(pl.call(&"get_attack_bounces")), 0, "Jato sem saltos")
	_give(l, "seixo_saltitante", 2)
	assert_eq(int(pl.call(&"get_attack_bounces")), int(l.call(&"get_bonus", "ricochete")), "Jato + itens: os saltos do item")
	var m2: Node = await _mode({"enemies": [], "weapons": ["orbe_ricochete"]})
	var l2: Node = _loot(m2)
	if l2 == null:
		return
	var p2: Node = m2.call(&"get_player") as Node
	var b0: int = int(p2.call(&"get_attack_bounces"))
	_give(l2, "seixo_saltitante", 1)
	assert_eq(int(p2.call(&"get_attack_bounces")), b0 + 1, "Orbe: saltos da arma + 1 do item")


func test_esquiva() -> void:
	var m: Node = await _mode({"enemies": [], "submode": "survivor"})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	if not need_method(pl, "get_dodge_chance"):
		return
	_give(l, "veu_de_nevoa", 3)
	var b: float = float(l.call(&"get_bonus", "esquiva"))
	assert_almost_eq(float(pl.call(&"get_dodge_chance")), b, EPS, "chance de esquiva = bonus")
	pl.set(&"max_hp", 1.0e6)
	pl.set(&"hp", 1.0e6)
	var h0: int = int(pl.call(&"get_hits_taken"))
	var n: int = 200
	for k: int in n:
		pl.call(&"take_hit", 0.001, "teste", "auto")
	var dodged: int = Log.find("combat", "hit_dodged").size()
	var took: int = int(pl.call(&"get_hits_taken")) - h0
	assert_eq(dodged + took, n, "cada acerto ou e esquivado (log hit_dodged) ou conta")
	assert_between(dodged, int(float(n) * b * 0.35), int(float(n) * b * 2.0) + 2, "esquivas perto da chance (%d de %d)" % [dodged, n])


func test_segunda_chance_uma_vez_por_partida() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	var run: Object = m.call(&"get_run") as Object
	_give(l, "lagrima_da_lua")
	pl.call(&"take_hit", 1.0, "teste", "auto")
	await _step(2)
	assert_eq(int(run.get("phase_restarts")), 0, "a segunda chance anula o acerto")
	assert_true(bool(pl.call(&"is_invulnerable")), "e da invulnerabilidade curta")
	assert_gt(Log.find(I.LOG_CAT, "second_chance").size(), 0, "log second_chance")
	await _step(ceili((float(_pv("second_chance_seconds")) + 0.3) * 60.0))
	assert_false(bool(pl.call(&"is_invulnerable")), "a invulnerabilidade acaba")
	pl.call(&"take_hit", 1.0, "teste", "auto")
	await _step(3)
	assert_eq(int(run.get("phase_restarts")), 1, "uma vez por partida: o segundo acerto reinicia")


func test_tiro_extra_acerta_outro_inimigo() -> void:
	for with_item: bool in [false, true]:
		var m: Node = await _mode({"enemies": [[3, 0, 1], [1, 0, 3]]})
		var l: Node = _loot(m)
		if l == null:
			return
		var pl: Node = m.call(&"get_player") as Node
		if not need_method(pl, "get_extra_shots"):
			return
		if with_item:
			_give(l, "tridente_partido")
		assert_eq(int(pl.call(&"get_extra_shots")), 1 if with_item else 0, "tiros extras = bonus")
		var en: Array = (m.call(&"get_enemies") as Array).duplicate()
		var hits: Array = [0, 0]
		for i: int in 2:
			var idx: int = i
			(en[i] as Node).connect(&"damaged", func(_a: float, by_player: bool) -> void:
				if by_player:
					hits[idx] += 1)
		pl.call(&"command_attack", en[0])
		await wait_until(func() -> bool: return int(hits[0]) >= 1, 5.0)
		await _step(90)
		assert_gte(int(hits[0]), 1, "o alvo foi acertado")
		if with_item:
			assert_gte(int(hits[1]), 1, "com o tridente o outro inimigo no alcance tambem leva o tiro extra")
		else:
			assert_eq(int(hits[1]), 0, "sem o item o outro inimigo nao e acertado")
		m.queue_free()
		await _step(2)


func test_movimento_somado_fica_abaixo_de_1_5x() -> void:
	var m: Node = await _mode({"enemies": []})
	var l: Node = _loot(m)
	if l == null:
		return
	var pl: Node = m.call(&"get_player") as Node
	var v0: float = float(pl.call(&"current_move_speed"))
	var pset: Resource = load(PICKUPS)
	for k: int in 40:
		pl.call(&"add_upgrade", pset.call(&"get_item", "velocidade"))
	_give(l, "botas_de_junco", 4)
	l.call(&"add_item", "coracao_do_rio")
	assert_lt(float(pl.call(&"current_move_speed")), v0 * I.MOVE_FACTOR_MAX, "velocidade somada < 1,5x (D-157)")
