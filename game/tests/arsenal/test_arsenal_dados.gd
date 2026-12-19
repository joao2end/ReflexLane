extends "res://tests/_support/arsenal.gd"
## D-116 etapa A: dados do arsenal (res://data/arsenal.tres): as 7 armas, as 4 armaduras e as
## 10 missoes, com os padroes (Traje da Mare + Jato d'Agua) e as regras gerais.
## Numeros das armas novas: tests/arsenal/test_armas_novas.gd (etapa B); das armaduras novas:
## tests/arsenal/test_armadura_*.gd (etapa C). Contrato: tests/CONTRATO_arsenal_d116.md.

const NAMES_W: Dictionary = {
	"jato_agua": "Jato d'Água", "arco_longo": "Arco Longo", "besta_rapida": "Besta Rápida",
	"canhao_mare": "Canhão da Maré",
}
const NAMES_A: Dictionary = {"traje_mare": "Traje da Maré"}
## Numeros das armas que ja existiam (D-093), [alcance, vel. de ataque, dano].
const OLD_WEAPONS: Dictionary = {
	"jato_agua": [1.0, 1.0, 1.0],
	"arco_longo": [1.4, 0.85, 1.0],
	"besta_rapida": [1.0, 1.5, 0.7],
	"canhao_mare": [1.0, 0.8, 1.4],
}
const WEAPON_PROPS: PackedStringArray = ["id", "name", "icon", "color", "range_mult", "attack_speed_mult",
	"damage_mult", "projectile_speed_mult", "aoe_radius", "pierce", "returns", "pierce_width", "bounces",
	"bounce_radius", "bounce_damage_mult", "bounce_bonus_per_level", "slow_factor", "slow_seconds"]
const ARMOR_PROPS: PackedStringArray = ["id", "name", "color", "slot_names", "params", "kit"]
const MISSION_PROPS: PackedStringArray = ["id", "name", "description", "stat", "target", "reward", "reward_kind"]
const SLOT_KEYS: PackedStringArray = ["q", "w", "e", "r", "passive"]


func test_arsenal_existe_com_os_padroes() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	assert_eq(str(a.get("default_armor")), DEFAULT_ARMOR, "D-116: armadura inicial = Traje da Mare")
	assert_eq(str(a.get("default_weapon")), DEFAULT_WEAPON, "D-116: arma inicial = Jato d'Agua")
	# D-158: ate 3 espacos de arma (a montagem comeca com 1; os outros vem da loja). Antes (D-116): 2.
	assert_eq(int(a.get("max_weapons")), 3, "D-158: ate 3 armas na montagem")
	assert_almost_eq(float(a.get("near_miss_distance")), 1.0, EPS, "D-116: quase-acerto = passar a 1 m")
	assert_between(float(a.get("toast_seconds")), 2.0, 6.0, "toast de missao visivel por 2-6 s")


func test_sete_armas_com_ids_nomes_e_campos() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	var got: Array = []
	var names: Dictionary = {}
	for v: Variant in (a.get("weapons") as Array):
		var w: Resource = v as Resource
		if w == null:
			fail_test("arma nula em weapons")
			continue
		for prop: String in WEAPON_PROPS:
			if not need_prop(w, prop):
				return
		got.append(str(w.get("id")))
		var nm: String = str(w.get("name")).strip_edges()
		assert_ne(nm, "", "%s: nome" % w.get("id"))
		assert_false(names.has(nm), "nome de arma repetido '%s'" % nm)
		names[nm] = true
		var icon: Variant = w.get("icon")
		assert_true((icon is Texture2D) or (icon is String and str(icon) != ""), "%s: icone" % w.get("id"))
		assert_true(w.get("color") is Color, "%s: cor" % w.get("id"))
	assert_eq(got, Array(WEAPON_IDS), "D-116: as 7 armas, nesta ordem")
	for id: String in NAMES_W:
		var w: Resource = weapon(id)
		if w != null:
			assert_eq(str(w.get("name")), str(NAMES_W[id]), "nome de %s" % id)


func test_armas_antigas_mantem_os_numeros() -> void:
	for id: String in OLD_WEAPONS:
		var w: Resource = weapon(id)
		if w == null:
			continue
		var n: Array = OLD_WEAPONS[id]
		assert_almost_eq(num(w, "range_mult"), float(n[0]), EPS, "%s: alcance" % id)
		assert_almost_eq(num(w, "attack_speed_mult"), float(n[1]), EPS, "%s: velocidade de ataque" % id)
		assert_almost_eq(num(w, "damage_mult"), float(n[2]), EPS, "%s: dano" % id)
		assert_false(bool(w.get("pierce")), "%s nao atravessa" % id)
		assert_eq(int(w.get("bounces")), 0, "%s nao ricocheteia" % id)
		assert_almost_eq(num(w, "slow_factor"), 1.0, EPS, "%s nao deixa lento" % id)
		if id == "canhao_mare":
			assert_between(num(w, "projectile_speed_mult"), 0.4, 0.8, "canhao: projetil lento")
			assert_between(num(w, "aoe_radius"), 1.5, 3.0, "canhao: area pequena")
		else:
			assert_almost_eq(num(w, "projectile_speed_mult"), 1.0, EPS, "%s: projetil normal" % id)
			assert_almost_eq(num(w, "aoe_radius"), 0.0, EPS, "%s: sem area" % id)


func test_quatro_armaduras_com_nomes_cores_e_slots() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	var got: Array = []
	var cols: Array[Color] = []
	var names: Dictionary = {}
	for v: Variant in (a.get("armors") as Array):
		var r: Resource = v as Resource
		if r == null:
			fail_test("armadura nula em armors")
			continue
		for prop: String in ARMOR_PROPS:
			if not need_prop(r, prop):
				return
		var id: String = str(r.get("id"))
		got.append(id)
		var nm: String = str(r.get("name")).strip_edges()
		assert_ne(nm, "", "%s: nome" % id)
		assert_false(names.has(nm), "nome repetido '%s'" % nm)
		names[nm] = true
		var sn: Dictionary = r.get("slot_names") as Dictionary
		for k: String in SLOT_KEYS:
			assert_ne(str(sn.get(k, "")).strip_edges(), "", "%s: nome do slot %s" % [id, k])
		assert_true(r.get("params") is Dictionary, "%s: params e Dictionary" % id)
		cols.append(r.get("color") as Color)
	assert_eq(got, Array(ARMOR_IDS), "D-116: as 4 armaduras, nesta ordem")
	assert_eq(str(armor(DEFAULT_ARMOR).get("name")) if armor(DEFAULT_ARMOR) != null else "", "Traje da Maré")
	for i: int in cols.size():
		for j: int in range(i + 1, cols.size()):
			var d: float = Vector3(cols[i].r - cols[j].r, cols[i].g - cols[j].g, cols[i].b - cols[j].b).length()
			assert_gte(d, 0.25, "D-116: cor propria por armadura (%s x %s)" % [got[i], got[j]])


func test_traje_usa_o_kit_atual() -> void:
	var r: Resource = armor(DEFAULT_ARMOR)
	if r == null:
		return
	var kit: Resource = r.get("kit") as Resource
	assert_not_null(kit, "Traje da Mare aponta para o kit atual")
	if kit != null:
		assert_eq(kit.resource_path, KIT_PATH, "Traje da Mare = res://data/kit_jogavel.tres (comportamento identico)")
	var sn: Dictionary = r.get("slot_names") as Dictionary
	assert_eq(str(sn.get("q", "")), "Deslize")
	assert_eq(str(sn.get("w", "")), "Correnteza")
	assert_eq(str(sn.get("e", "")), "Escudo da Maré")
	assert_eq(str(sn.get("r", "")), "Hora da Cheia")
	assert_eq(str(sn.get("passive", "")), "Ressaca")


func test_dez_missoes_da_d116() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	var list: Array = a.get("missions") as Array
	# D-158: as 10 da D-116 continuam no comeco da lista, seguidas das novas (30 no total,
	# tests/progressao/test_progressao_dados_d158.gd). Antes: exatamente 10.
	assert_gte(list.size(), MISSIONS.size(), "D-116: as 10 missoes")
	var names: Dictionary = {}
	for i: int in mini(list.size(), MISSIONS.size()):
		var m: Resource = list[i] as Resource
		var want: Array = MISSIONS[i]
		if m == null:
			fail_test("missao nula")
			continue
		for prop: String in MISSION_PROPS:
			if not need_prop(m, prop):
				return
		assert_eq(str(m.get("id")), str(want[0]), "missao %d: id" % (i + 1))
		assert_eq(str(m.get("stat")), str(want[1]), "%s: contador" % want[0])
		assert_almost_eq(float(m.get("target")), float(want[2]), EPS, "%s: alvo" % want[0])
		assert_eq(str(m.get("reward")), str(want[3]), "%s: recompensa" % want[0])
		assert_eq(str(m.get("reward_kind")), str(want[4]), "%s: tipo da recompensa" % want[0])
		var nm: String = str(m.get("name")).strip_edges()
		assert_ne(nm, "", "%s: nome" % want[0])
		assert_ne(str(m.get("description")).strip_edges(), "", "%s: descricao" % want[0])
		assert_false(names.has(nm), "nome de missao repetido '%s'" % nm)
		names[nm] = true


func test_toda_arma_e_armadura_nova_tem_uma_missao() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	var rewarded: Dictionary = {}
	for v: Variant in (a.get("missions") as Array):
		var m: Resource = v as Resource
		if m != null and str(m.get("reward_kind")) != "melhoria":
			rewarded[str(m.get("reward"))] = true
	for id: String in WEAPON_IDS:
		if id != DEFAULT_WEAPON:
			assert_true(rewarded.has(id), "D-116: %s e liberada por uma missao" % id)
	for id: String in ARMOR_IDS:
		if id != DEFAULT_ARMOR:
			assert_true(rewarded.has(id), "D-116: %s e liberada por uma missao" % id)
	assert_false(rewarded.has(DEFAULT_WEAPON), "Jato d'Agua ja vem liberado")
	assert_false(rewarded.has(DEFAULT_ARMOR), "Traje da Mare ja vem liberado")


func test_teclas_1_e_2_trocam_de_arma() -> void:
	assert_eq(int(Rules.KEY_ACTIONS.get("weapon_1", -1)), KEY_1, "D-116: tecla 1 = arma 1")
	assert_eq(int(Rules.KEY_ACTIONS.get("weapon_2", -1)), KEY_2, "D-116: tecla 2 = arma 2")
	assert_true(InputMap.has_action(&"weapon_1"), "acao weapon_1 no Input Map")
	assert_true(InputMap.has_action(&"weapon_2"), "acao weapon_2 no Input Map")
