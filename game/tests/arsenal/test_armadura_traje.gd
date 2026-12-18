extends "res://tests/_support/arsenal.gd"
## D-116 etapa A (guarda): o Traje da Mare e exatamente o kit de hoje (D-031/D-038/D-056/D-069/D-105):
## Q Deslize 2,5 m que fortalece o proximo ataque, W Correnteza +40% por 2 s, E escudo de 2 s que
## bloqueia projeteis, R Hora da Cheia +30 de dano por 6 s com 1 s de invisibilidade no Q, passiva
## Ressaca a cada 3 acertos. Escolher o Traje explicitamente == nao escolher nada. Os testes travados
## de tests/kit/ continuam valendo sem mudanca (eles jogam sem montagem = Traje).
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Traje da Mare".

const SLOTS: PackedStringArray = ["q", "w", "e", "r", "d", "f"]


func _pair() -> Array:
	var a: Node = await arsenal_mode({"enemies": [[3, 0, 0]]})
	var b: Node = await arsenal_mode({"enemies": [[3, 0, 0]], "armor": DEFAULT_ARMOR, "weapons": [DEFAULT_WEAPON]})
	return [a, b]


func test_traje_explicito_igual_ao_padrao_nos_numeros() -> void:
	var ms: Array = await _pair()
	var pa: Node3D = hero(ms[0] as Node)
	var pb: Node3D = hero(ms[1] as Node)
	if pa == null or pb == null:
		return
	assert_eq(str(pb.call(&"get_armor_id")), DEFAULT_ARMOR)
	assert_eq(str(pa.call(&"get_armor_id")), DEFAULT_ARMOR, "sem montagem = Traje")
	for s: String in SLOTS:
		assert_almost_eq(float(pb.call(&"cooldown_duration", s)), float(pa.call(&"cooldown_duration", s)), EPS,
			"recarga de %s igual" % s)
	for meth: String in ["attack_damage", "get_attack_range", "get_attack_interval", "current_move_speed",
			"get_attack_projectile_speed", "get_attack_aoe_radius"]:
		assert_almost_eq(float(pb.call(meth)), float(pa.call(meth)), EPS, "%s igual" % meth)
	var kit: Resource = pb.get("kit") as Resource
	assert_not_null(kit)
	if kit != null:
		assert_eq(kit.resource_path, KIT_PATH, "o Traje usa res://data/kit_jogavel.tres")


func test_traje_numeros_do_kit_de_hoje() -> void:
	var m: Node = await arsenal_mode({"armor": DEFAULT_ARMOR, "enemies": [[3, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var kit: Resource = load(KIT_PATH)
	var start: Vector3 = p.global_position
	p.call(&"cast_q", start + Vector3(5.0, 0.0, 0.0))
	await step(30)
	assert_almost_eq(gdist(p.global_position, start), float(kit.get("q_dash_distance")), 0.1, "Q desliza 2,5 m")
	assert_true(bool(p.call(&"has_empowered_attack")), "Q fortalece o proximo ataque")
	p.call(&"cast_w")
	await step(1)
	assert_almost_eq(float(p.call(&"current_move_speed")), num(p, "move_speed") * (1.0 + float(kit.get("w_speed_bonus"))),
		EPS, "W +40%")
	p.call(&"cast_e")
	await step(1)
	assert_true(bool(p.call(&"is_e_shield_up")), "E escudo")
	p.call(&"cast_r")
	await step(1)
	assert_almost_eq(float(p.call(&"attack_damage")), num(p, "base_attack_damage") + float(kit.get("r_bonus_ad")), EPS,
		"R +30 de dano")


func test_traje_passiva_ressaca_no_3o_acerto() -> void:
	var m: Node = await arsenal_mode({"armor": DEFAULT_ARMOR, "enemies": [[3, 0, 0]]})
	var p: Node3D = hero(m)
	var e: Node3D = enemy(m, 0)
	if p == null or e == null:
		return
	var kit: Resource = load(KIT_PATH)
	var got: Array[float] = record(e)
	p.call(&"command_attack", e)
	await until(func() -> bool: return got.size() >= 3, 400)
	assert_gte(got.size(), 3, "tres acertos")
	if got.size() >= 3:
		assert_almost_eq(got[2] - got[0], float(kit.get("w_true_damage")), 0.01, "3o acerto + dano verdadeiro")


func test_hud_do_traje_com_os_nomes_de_hoje() -> void:
	var m: Node = await arsenal_mode({"armor": DEFAULT_ARMOR})
	if m == null:
		return
	var hud: Node = m.call(&"get_hud") as Node
	if hud == null:
		fail_test("get_hud")
		return
	# D-137: o nome sai da tela e fica no Label escondido do slot.
	var want: Dictionary = {"q": "Deslize", "w": "Correnteza", "e": "Escudo da Maré", "r": "Hora da Cheia", "d": "Flash"}
	for k: String in want:
		assert_true(slot_label_text(hud, k).contains(str(want[k])), "Label do slot %s do Traje tem '%s' (D-137: escondido)" % [k, want[k]])


func test_heroina_tem_detalhe_da_cor_da_armadura() -> void:
	var r: Resource = armor(DEFAULT_ARMOR)
	var m: Node = await arsenal_mode({"armor": DEFAULT_ARMOR})
	var p: Node3D = hero(m)
	if p == null or r == null:
		return
	assert_armor_detail(p, r.get("color") as Color)

