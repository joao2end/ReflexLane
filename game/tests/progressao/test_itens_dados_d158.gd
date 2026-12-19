extends "res://tests/_support/contract_test.gd"
## D-158 fase 3: dados dos itens passivos com raridade (res://data/itens_partida.tres, LootParams):
## 4 raridades com cores proprias da paleta (D-137, nada neon, D-013 nada copiado), 20 itens com
## efeitos variados, unicos e tetos por atributo, itens liberados no comeco e os outros na loja da
## fase 1 (missao libera, Perolas compram), ouro da partida, elites, baus com preco crescente e o
## sorteio de raridade com pesos e sorte (deterministico com a semente).
## Contrato: tests/CONTRATO_progressao_d158_f3.md (§2-§4).

const I := preload("res://tests/_support/itens_d158.gd")
const H := preload("res://tests/_support/hud_d137.gd")
const ARSENAL: String = "res://data/arsenal.tres"
const LEVELING: String = "res://data/nivel_partida.tres"
const PICKUPS: String = "res://data/coletaveis_kiting.tres"
const EPS: float = 0.0005
const ROLLS: int = 4000
const FREQ_TOL: float = 0.03


func _p() -> Resource:
	if not ResourceLoader.exists(I.PARAMS_SCRIPT):
		fail_test("contrato D-158 f3: falta o script %s (LootParams)" % I.PARAMS_SCRIPT)
		return null
	if not ResourceLoader.exists(I.PARAMS):
		fail_test("contrato D-158 f3: falta %s" % I.PARAMS)
		return null
	var r: Resource = load(I.PARAMS)
	if r == null:
		fail_test("contrato D-158 f3: %s nao carregou" % I.PARAMS)
	return r


func _v(name: String) -> Variant:
	var p: Resource = _p()
	if p == null or not need_prop(p, name):
		return null
	return p.get(name)


func _f(name: String) -> float:
	var v: Variant = _v(name)
	return float(v) if (v is float or v is int) else NAN


func _i(name: String) -> int:
	var v: Variant = _v(name)
	return int(v) if (v is float or v is int) else -999999


func _dict(name: String) -> Dictionary:
	var v: Variant = _v(name)
	return v if v is Dictionary else {}


func _item(id: String) -> Resource:
	var p: Resource = _p()
	if p == null or not need_method(p, "get_item"):
		return null
	var it: Resource = p.call(&"get_item", id) as Resource
	if it == null:
		fail_test("contrato D-158 f3: get_item('%s') nulo" % id)
	return it


func _caps() -> Dictionary:
	var c: Variant = _v("stat_caps")
	return c as Dictionary if c is Dictionary else {}


# === estrutura =================================================================================

func test_classes_e_api() -> void:
	var s: GDScript = need_script(I.PARAMS_SCRIPT)
	var si: GDScript = need_script(I.ITEM_SCRIPT)
	if s == null or si == null:
		return
	assert_eq(s.get_global_name(), &"LootParams", "class_name LootParams")
	assert_eq(si.get_global_name(), &"PassiveItemDef", "class_name PassiveItemDef")
	var p: Resource = _p()
	if p == null:
		return
	for m: String in ["get_item", "item_ids", "items_of", "rarity_weights_for", "roll_rarity", "chest_price",
			"rarity_name", "rarity_color"]:
		need_method(p, m)
	assert_true(p.get_script() == s, "itens_partida.tres usa loot_params.gd")
	assert_true(s.get_script_method_list().any(func(d: Dictionary) -> bool: return d["name"] == "get_default"),
		"static func get_default()")


func test_raridades_nomes_e_pesos() -> void:
	var rs: Variant = _v("rarities")
	if rs == null:
		return
	assert_eq(Array(rs as PackedStringArray) if rs is PackedStringArray else rs as Array, Array(I.RARITIES),
		"4 raridades, da mais comum para a mais rara")
	var p: Resource = _p()
	for r: String in I.RARITIES:
		assert_eq(str(p.call(&"rarity_name", r)), str(I.RARITY_NAMES[r]), "nome da raridade %s" % r)
	var w: Dictionary = _dict("rarity_weights")
	var total: float = 0.0
	var prev: float = INF
	for r: String in I.RARITIES:
		var x: float = float(w.get(r, 0.0))
		assert_gt(x, 0.0, "peso de %s > 0" % r)
		assert_lt(x, prev, "pesos estritamente decrescentes (%s)" % r)
		prev = x
		total += x
	assert_gte(float(w.get("comum", 0.0)) / total, 0.5, "comum e pelo menos metade do sorteio sem sorte")
	assert_between(float(w.get("lendario", 0.0)) / total, 0.01, 0.04, "lendario entre 1% e 4% sem sorte")


func test_cores_das_raridades_proprias_e_na_linguagem_d137() -> void:
	var p: Resource = _p()
	if p == null or not need_method(p, "rarity_color"):
		return
	var cols: Array[Color] = []
	for r: String in I.RARITIES:
		var c: Color = p.call(&"rarity_color", r) as Color
		assert_true(c.a > 0.99, "%s: cor opaca" % r)
		assert_false(H.is_neon(c), "%s: sem neon (D-137) %s" % [r, H.hex(c)])
		assert_lte(c.s, 0.65, "%s: cor fosca da paleta, sem saturado (%s)" % [r, H.hex(c)])
		assert_gte(H.contrast(c, H.MUSGO), 3.0, "%s: legivel sobre o painel musgo (%s)" % [r, H.hex(c)])
		# D-013: nada das cores puras de outro jogo (branco puro, verde/azul/roxo/laranja saturados).
		assert_false(c.s > 0.8 and c.v > 0.8, "%s: nao e cor pura/saturada" % r)
		cols.append(c)
	for i: int in cols.size():
		for j: int in range(i + 1, cols.size()):
			var d: float = Vector3(cols[i].r, cols[i].g, cols[i].b).distance_to(Vector3(cols[j].r, cols[j].g, cols[j].b))
			assert_gte(d, 0.2, "%s e %s distinguiveis" % [I.RARITIES[i], I.RARITIES[j]])


# === itens =====================================================================================

func test_vinte_itens_na_ordem_com_raridade_unicos_e_liberacao() -> void:
	var p: Resource = _p()
	if p == null or not need_method(p, "item_ids"):
		return
	var got: Array = Array(p.call(&"item_ids") as PackedStringArray)
	assert_eq(got, Array(I.ids()), "os 20 itens do contrato, nesta ordem")
	var names: Dictionary = {}
	for e: Array in I.ITEMS:
		var it: Resource = _item(str(e[0]))
		if it == null:
			continue
		var id: String = str(e[0])
		for prop: String in ["id", "name", "description", "rarity", "effects", "max_stacks", "unique",
				"starts_unlocked", "unlock_mission", "price", "icon"]:
			need_prop(it, prop)
		assert_eq(str(it.get("id")), id, "id")
		assert_eq(str(it.get("rarity")), str(e[1]), "%s: raridade" % id)
		assert_eq(bool(it.get("unique")), bool(e[4]), "%s: unico" % id)
		assert_eq(bool(it.get("starts_unlocked")), bool(e[5]), "%s: comeca liberado" % id)
		var nm: String = str(it.get("name")).strip_edges()
		assert_ne(nm, "", "%s: nome" % id)
		assert_false(names.has(nm), "%s: nome unico" % id)
		names[nm] = true
		assert_ne(str(it.get("description")).strip_edges(), "", "%s: descricao" % id)
		assert_ne(str(it.get("icon")).strip_edges(), "", "%s: icone" % id)
		var mx: int = int(it.get("max_stacks"))
		if bool(e[4]):
			assert_eq(mx, 1, "%s: unico = 1 pilha" % id)
		else:
			assert_between(mx, 2, 6, "%s: max_stacks em [2, 6]" % id)
	for r: String in I.RARITIES:
		var of: Array = p.call(&"items_of", r) as Array
		assert_gt(of.size(), 0, "ha itens %s" % r)
	assert_eq((p.call(&"items_of", "comum") as Array).size(), 6, "6 comuns")
	assert_eq((p.call(&"items_of", "lendario") as Array).size(), 4, "4 lendarios")
	assert_null(p.call(&"get_item", "nao_existe"), "get_item de id desconhecido = null")


func test_efeitos_validos_e_tetos_por_atributo() -> void:
	var caps: Dictionary = _caps()
	if caps.is_empty():
		fail_test("stat_caps vazio")
		return
	for st: String in I.STATS:
		assert_true(caps.has(st), "stat_caps tem %s" % st)
		assert_gt(float(caps.get(st, 0.0)), 0.0, "teto de %s > 0" % st)
	var seen: Dictionary = {}
	for e: Array in I.ITEMS:
		var it: Resource = _item(str(e[0]))
		if it == null:
			continue
		var eff: Dictionary = it.get("effects") as Dictionary
		assert_false(eff.is_empty(), "%s: tem efeito" % e[0])
		var got_k: Array = eff.keys().map(func(k: Variant) -> String: return str(k))
		var want_k: Array = (e[2] as Dictionary).keys().map(func(k: Variant) -> String: return str(k))
		got_k.sort()
		want_k.sort()
		assert_eq(got_k, want_k, "%s: atributos do contrato" % e[0])
		for k: Variant in eff:
			var st: String = str(k)
			seen[st] = true
			assert_true(I.STATS.has(st), "%s: atributo valido (%s)" % [e[0], st])
			var per: float = float(eff[k])
			assert_gt(per, 0.0, "%s: %s por pilha > 0" % [e[0], st])
			if I.INT_STATS.has(st):
				assert_almost_eq(per, roundf(per), EPS, "%s: %s conta unidades inteiras" % [e[0], st])
			assert_lte(per * float(it.get("max_stacks")), float(caps.get(st, 0.0)) + EPS,
				"%s: sozinho nao passa do teto de %s" % [e[0], st])
	for st: String in I.STATS:
		assert_true(seen.has(st), "algum item tem o efeito %s" % st)
	# Faixas dos tetos (proposta no contrato).
	var rng: Dictionary = {"dano": [0.2, 0.4], "velocidade": [0.1, 0.25], "ataque": [0.1, 0.25],
		"recarga": [0.1, 0.2], "vida": [0.2, 0.6], "cura_abate": [0.03, 0.1], "coleta": [0.5, 1.5],
		"ouro": [0.5, 1.5], "critico": [0.15, 0.35], "dano_critico": [0.3, 1.0], "sorte": [0.3, 0.8],
		"experiencia": [0.15, 0.4], "esquiva": [0.05, 0.15]}
	for st: String in rng:
		assert_between(float(caps.get(st, -1.0)), float(rng[st][0]), float(rng[st][1]), "teto de %s na faixa" % st)
	for st: String in ["escudo_nivel", "ricochete"]:
		assert_between(int(caps.get(st, 0)), 1, 3, "teto de %s em [1, 3]" % st)
	for st: String in ["escudo_fase", "segunda_chance", "tiro_extra"]:
		assert_eq(int(caps.get(st, 0)), 1, "teto de %s = 1" % st)


func test_numeros_dos_efeitos_especiais() -> void:
	assert_between(_f("crit_mult_base"), 1.3, 2.0, "crit_mult_base em [1,3, 2,0]")
	assert_between(_f("bounce_damage_mult"), 0.3, 0.8, "bounce_damage_mult em [0,3, 0,8]")
	assert_between(_f("extra_shot_damage_mult"), 0.3, 0.8, "extra_shot_damage_mult em [0,3, 0,8]")
	assert_between(_f("second_chance_seconds"), 1.0, 3.0, "second_chance_seconds em [1, 3]")
	assert_between(_i("item_shield_max"), 2, 4, "item_shield_max em [2, 4]")


func test_tetos_combinados_com_d157_e_fase_2() -> void:
	var caps: Dictionary = _caps()
	var pset: Resource = load(PICKUPS)
	var lv: Resource = load(LEVELING)
	if caps.is_empty() or pset == null or lv == null:
		return
	var mv: Resource = pset.call(&"get_item", "velocidade") as Resource
	var cd: Resource = pset.call(&"get_item", "recarga") as Resource
	var dmg_tome: Resource = lv.call(&"get_tome", "dano") as Resource
	var wdmg: float = 0.0
	for u: Variant in lv.get("weapon_upgrades") as Array:
		var d: Dictionary = u as Dictionary
		if str(d.get("stat", "")) == "dano":
			wdmg = float(d.get("per_level", 0.0)) * float(d.get("max_level", 0))
	assert_lt((1.0 + float(mv.get("stack_cap"))) * (1.0 + float(caps["velocidade"])), I.MOVE_FACTOR_MAX,
		"velocidade: (1 + teto D-157) x (1 + teto dos itens) < 1,5")
	assert_gte((1.0 - float(cd.get("stack_cap"))) * (1.0 - float(caps["recarga"])), I.COOLDOWN_FACTOR_MIN - EPS,
		"recarga: (1 - teto D-157) x (1 - teto dos itens) >= 0,6")
	assert_lte((1.0 + float(dmg_tome.get("stack_cap"))) * (1.0 + wdmg) * (1.0 + float(caps["dano"])),
		I.DAMAGE_FACTOR_MAX + EPS, "dano: tomo x arma x itens <= 2,7")


func test_liberacao_pela_loja_da_fase_1() -> void:
	var a: Resource = load(ARSENAL)
	if a == null:
		return
	var missions: Dictionary = {}
	for m: Variant in a.get("missions") as Array:
		var md: Resource = m as Resource
		missions[str(md.get("id"))] = str(md.get("reward_kind"))
	var used: Dictionary = {}
	var prices: Dictionary = {}
	for e: Array in I.ITEMS:
		var it: Resource = _item(str(e[0]))
		if it == null:
			continue
		var id: String = str(e[0])
		var mid: String = str(it.get("unlock_mission"))
		if bool(e[5]):
			assert_eq(mid, "", "%s comeca liberado: sem missao" % id)
			assert_eq(int(it.get("price")), 0, "%s comeca liberado: sem preco" % id)
			continue
		assert_eq(mid, str(e[6]), "%s: missao que libera" % id)
		assert_true(missions.has(mid), "%s: missao %s existe" % [id, mid])
		assert_eq(str(missions.get(mid, "")), "perolas", "%s: missao de Perolas (nao a de uma peca)" % id)
		assert_false(used.has(mid), "%s: uma missao por item" % id)
		used[mid] = true
		var pr: int = int(it.get("price"))
		assert_between(pr, 60, 600, "%s: preco em [60, 600] Perolas" % id)
		var r: String = str(e[1])
		if not prices.has(r):
			prices[r] = []
		(prices[r] as Array).append(pr)
	# Preco nao desce com a raridade (o pior de uma raridade >= o melhor da anterior).
	var prev_max: int = 0
	for r: String in I.RARITIES:
		if not prices.has(r):
			continue
		var arr: Array = prices[r] as Array
		assert_gte(int(arr.min()), prev_max, "itens %s custam pelo menos o das raridades abaixo" % r)
		prev_max = int(arr.max())
	assert_eq(I.starting_ids().size(), 10, "10 itens liberados no comeco")


func test_ouro_elites_e_baus() -> void:
	var bt: Variant = _v("gold_by_type")
	if not (bt is Dictionary):
		return
	var by_type: Dictionary = bt
	var top: float = 0.0
	for t: String in ["melee", "ranged", "goo", "stunner"]:
		assert_true(by_type.has(t), "gold_by_type tem %s" % t)
		assert_between(float(by_type.get(t, 0.0)), 1.0, 5.0, "ouro de %s em [1, 5]" % t)
		top = maxf(top, float(by_type.get(t, 0.0)))
	assert_between(_f("gold_elite_mult"), 2.0, 5.0, "gold_elite_mult em [2, 5]")
	var gb: float = _f("gold_boss")
	assert_between(gb, 5.0, 30.0, "gold_boss em [5, 30]")
	assert_gte(gb, 3.0 * top, "o chefe da pelo menos 3x o ouro do maior comum")
	var pick: float = _f("coin_pickup_radius")
	var mag: float = _f("coin_magnet_radius")
	assert_between(pick, 0.5, 1.5, "coin_pickup_radius em [0,5, 1,5]")
	assert_between(mag, 2.0, 5.0, "coin_magnet_radius em [2, 5]")
	assert_gt(mag, pick, "o ima das moedas alcanca mais que a coleta")
	assert_between(_f("coin_magnet_speed"), 6.0, 20.0, "coin_magnet_speed em [6, 20]")
	assert_between(_i("coin_max"), 24, 128, "coin_max em [24, 128]")
	assert_between(_f("item_drop_chance"), 0.005, 0.05, "item_drop_chance (comum) pequena: [0,5%, 5%]")
	assert_between(_f("item_pickup_radius"), 0.6, 2.0, "item_pickup_radius em [0,6, 2]")
	assert_between(_i("item_drop_max"), 4, 16, "item_drop_max em [4, 16]")
	assert_between(_f("elite_chance"), 0.02, 0.12, "elite_chance em [2%, 12%]")
	assert_between(_f("elite_hp_mult"), 1.5, 4.0, "elite_hp_mult em [1,5, 4]")
	assert_between(_f("elite_scale"), 1.1, 1.5, "elite_scale em [1,1, 1,5]")
	var ec: float = _f("elite_chest_chance")
	assert_between(ec, 0.25, 1.0, "elite_chest_chance em [25%, 100%]")
	assert_gt(ec, _f("item_drop_chance"), "elite tem mais chance que o comum")
	assert_true(_v("boss_chest") == true, "chefe solta bau gratis garantido")
	assert_true(I.RARITIES.has(str(_v("boss_chest_min_rarity"))), "boss_chest_min_rarity e uma raridade")
	assert_ne(str(_v("boss_chest_min_rarity")), "comum", "o bau do chefe comeca acima do comum")
	assert_between(_i("chest_count"), 4, 16, "chest_count em [4, 16]")
	assert_between(_f("chest_min_spacing"), 10.0, 60.0, "chest_min_spacing em [10, 60] m")
	assert_between(_f("chest_min_from_start"), 8.0, 40.0, "chest_min_from_start em [8, 40] m")
	assert_between(_i("chest_base_price"), 10, 40, "chest_base_price em [10, 40]")
	assert_between(_f("chest_price_mult"), 1.15, 1.6, "chest_price_mult em [1,15, 1,6]")
	assert_between(_f("chest_open_radius"), 1.5, 4.0, "chest_open_radius em [1,5, 4] m")
	assert_between(_i("free_chest_max"), 2, 12, "free_chest_max em [2, 12]")
	assert_between(_i("fallback_gold"), 1, 40, "fallback_gold em [1, 40]")


func test_preco_do_bau_cresce_a_cada_bau_aberto() -> void:
	var p: Resource = _p()
	if p == null or not need_method(p, "chest_price"):
		return
	var base: int = _i("chest_base_price")
	var mult: float = _f("chest_price_mult")
	var prev: int = -1
	for n: int in 12:
		var pr: int = int(p.call(&"chest_price", n))
		assert_eq(pr, roundi(float(base) * pow(mult, float(n))), "chest_price(%d) = round(base x mult^n)" % n)
		assert_gt(pr, prev, "preco estritamente crescente (%d)" % n)
		prev = pr
	assert_eq(int(p.call(&"chest_price", 0)), base, "o primeiro bau custa o preco base")


func test_pressao_por_raridade_nos_dados() -> void:
	var w: Variant = _v("pressure_weight_by_rarity")
	if w == null:
		return
	var prev: float = 0.0
	for r: String in I.RARITIES:
		var x: float = float((w as Dictionary).get(r, 0.0))
		assert_gt(x, prev, "o poder de uma pilha cresce com a raridade (%s)" % r)
		assert_lte(x, 4.0, "%s: peso de pressao <= 4" % r)
		prev = x


# === sorteio ===================================================================================

func test_pesos_com_sorte_seguem_a_formula() -> void:
	var p: Resource = _p()
	if p == null or not need_method(p, "rarity_weights_for"):
		return
	var base: Dictionary = _dict("rarity_weights")
	for luck: float in [0.0, 0.3, 0.5, -0.4]:
		var got: Dictionary = p.call(&"rarity_weights_for", luck) as Dictionary
		var want: Array[float] = I.weights_for(base, luck)
		for i: int in I.RARITIES.size():
			assert_almost_eq(float(got.get(I.RARITIES[i], -1.0)), want[i], EPS,
				"rarity_weights_for(%.1f)[%s] = w x (1 + sorte)^i" % [luck, I.RARITIES[i]])


func test_sorteio_deterministico_igual_ao_contrato() -> void:
	var p: Resource = _p()
	if p == null or not need_method(p, "roll_rarity"):
		return
	var base: Dictionary = _dict("rarity_weights")
	for luck: float in [0.0, 0.4]:
		for mn: String in ["comum", "incomum"]:
			var a: RandomNumberGenerator = RandomNumberGenerator.new()
			var b: RandomNumberGenerator = RandomNumberGenerator.new()
			a.seed = 158
			b.seed = 158
			for k: int in 200:
				var got: String = str(p.call(&"roll_rarity", a, luck, mn))
				var want: String = I.roll(b, base, luck, mn)
				if got != want:
					fail_test("roll_rarity(sorte %.1f, min %s) sorteio %d: %s, contrato %s" % [luck, mn, k, got, want])
					return
			assert_eq(a.state, b.state, "um randf() por sorteio (sorte %.1f, min %s)" % [luck, mn])


func test_frequencias_e_sorte_melhoram_a_raridade() -> void:
	var p: Resource = _p()
	if p == null or not need_method(p, "roll_rarity"):
		return
	var base: Dictionary = _dict("rarity_weights")
	var freq: Array = []
	for luck: float in [0.0, 0.5]:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 4242
		var n: Dictionary = {}
		for k: int in ROLLS:
			var r: String = str(p.call(&"roll_rarity", rng, luck, "comum"))
			n[r] = int(n.get(r, 0)) + 1
		var w: Array[float] = I.weights_for(base, luck)
		var tot: float = 0.0
		for x: float in w:
			tot += x
		for i: int in I.RARITIES.size():
			var f: float = float(n.get(I.RARITIES[i], 0)) / float(ROLLS)
			assert_almost_eq(f, w[i] / tot, FREQ_TOL, "sorte %.1f: frequencia de %s perto do peso" % [luck, I.RARITIES[i]])
		freq.append(n)
	for r: String in ["raro", "lendario"]:
		assert_gt(int((freq[1] as Dictionary).get(r, 0)), int((freq[0] as Dictionary).get(r, 0)),
			"mais sorte, mais %s" % r)
	var rng2: RandomNumberGenerator = RandomNumberGenerator.new()
	rng2.seed = 7
	var low: int = 0
	for k: int in 300:
		if str(p.call(&"roll_rarity", rng2, 0.0, "incomum")) == "comum":
			low += 1
	assert_eq(low, 0, "min_rarity incomum nunca da comum")
