extends "res://tests/_support/kits_d169.gd"
## D-169: o que vale para todos os kits. Cada armadura troca Q, W, E, R e a passiva inteiros, com
## nomes, icones e efeitos proprios; o Traje da Mare continua com o kit de hoje; D Flash e F Curar sao
## iguais em todas; numeros em dados; a barra mostra nome e icone da armadura vestida; cada efeito
## visual de kit ja existe (pool, D-002) e esta coberto pelo pre-aquecimento (D-160).
## Contrato: tests/CONTRATO_kits_d169.md.

const D160 = preload("res://tests/perf/test_engasgo_d160.gd")
const ALL_ARMORS: PackedStringArray = ["traje_mare", "armadura_vento", "armadura_pedra", "armadura_relampago"]
## Ponto de mira de cada slot no teste de efeitos (inimigos em volta de (4, 0, 0)).
const AIM: Vector3 = Vector3(4.0, 0.0, 0.0)
const GAP: int = 45
const LONG_GAP: int = 90


# --- dados ---------------------------------------------------------------------------------------

func test_nomes_e_icones_da_d169_por_armadura() -> void:
	for id: String in NEW_ARMORS:
		var r: Resource = armor(id)
		if r == null:
			return
		var sn: Dictionary = r.get("slot_names") as Dictionary
		var si: Dictionary = r.get("slot_icons") as Dictionary
		for k: String in ["q", "w", "e", "r", "passive"]:
			assert_eq(str(sn.get(k, "")), str(NAMES[id][k]), "D-169 %s: nome do %s" % [id, k])
		for k: String in SLOTS:
			assert_eq(str(si.get(k, "")), str(ICON_IDS[id][k]), "D-169 %s: icone do %s" % [id, k])


func test_traje_mantem_o_kit_de_hoje() -> void:
	var r: Resource = armor(TRAJE)
	if r == null:
		return
	var sn: Dictionary = r.get("slot_names") as Dictionary
	var si: Dictionary = r.get("slot_icons") as Dictionary
	for k: String in TRAJE_NAMES:
		assert_eq(str(sn.get(k, "")), str(TRAJE_NAMES[k]), "Traje: nome do %s de hoje" % k)
	for k: String in TRAJE_ICONS:
		assert_eq(str(si.get(k, "")), str(TRAJE_ICONS[k]), "Traje: icone do %s de hoje" % k)
	assert_eq((r.get("params") as Dictionary).size(), 0, "Traje: sem params (usa kit_jogavel.tres)")
	assert_not_null(r.get("kit"), "Traje: kit = kit_jogavel.tres")


func test_nomes_e_icones_diferentes_entre_todas_as_armaduras() -> void:
	var names: Dictionary = {}
	var icons: Dictionary = {}
	for id: String in ALL_ARMORS:
		var r: Resource = armor(id)
		if r == null:
			return
		var sn: Dictionary = r.get("slot_names") as Dictionary
		var si: Dictionary = r.get("slot_icons") as Dictionary
		for k: String in ["q", "w", "e", "r", "passive"]:
			var n: String = str(sn.get(k, ""))
			assert_ne(n, "", "%s: nome do %s" % [id, k])
			assert_false(names.has(n), "D-169: nome '%s' (%s %s) repetido em %s" % [n, id, k, names.get(n, "")])
			names[n] = "%s %s" % [id, k]
		for k: String in SLOTS:
			var ic: String = str(si.get(k, ""))
			assert_ne(ic, "", "%s: icone do %s" % [id, k])
			assert_false(icons.has(ic), "D-169: icone '%s' (%s %s) repetido em %s" % [ic, id, k, icons.get(ic, "")])
			icons[ic] = "%s %s" % [id, k]


func test_icones_dos_kits_tem_arquivo_proprio() -> void:
	if not ResourceLoader.exists(ICONS_PATH):
		fail_test("falta %s" % ICONS_PATH)
		return
	var res: Resource = load(ICONS_PATH)
	var map: Dictionary = res.get("icons") as Dictionary
	var fallback: String = str(res.get("fallback"))
	var files: Dictionary = {}
	for id: String in NEW_ARMORS:
		for k: String in SLOTS:
			var ic: String = str(ICON_IDS[id][k])
			assert_true(map.has(ic), "D-121/D-169: %s tem o icone '%s' (%s %s)" % [ICONS_PATH, ic, id, k])
			var path: String = str(map.get(ic, fallback))
			assert_ne(path, fallback, "'%s' nao cai no generico" % ic)
			assert_true(ResourceLoader.exists(path), "arquivo do icone '%s': %s" % [ic, path])
			assert_false(files.has(path), "D-169: icone '%s' com arquivo proprio (%s ja e de '%s')" % [ic, path, files.get(path, "")])
			files[path] = ic


func test_numeros_dos_kits_em_dados() -> void:
	for id: String in NEW_ARMORS:
		check_params(id)


func test_descricao_das_armaduras_fala_do_kit_novo() -> void:
	for id: String in NEW_ARMORS:
		var r: Resource = armor(id)
		if r == null:
			return
		var d: String = str(r.get("description"))
		for k: String in SLOTS:
			assert_true(d.contains(str(NAMES[id][k])), "D-168/D-169: a descricao de %s cita '%s'" % [id, NAMES[id][k]])


# --- D e F iguais ---------------------------------------------------------------------------------

func test_d_e_f_iguais_em_todas_as_armaduras() -> void:
	var kit: Resource = load(KIT_PATH)
	for id: String in ALL_ARMORS:
		var m: Node = await survivor(id)
		var p: Node3D = hero(m)
		if p == null:
			return
		assert_almost_eq(float(p.call(&"cooldown_duration", "d")), float(kit.get("flash_cooldown")), EPS, "%s: recarga do Flash" % id)
		assert_almost_eq(float(p.call(&"cooldown_duration", "f")), float(kit.get("heal_cooldown")), EPS, "%s: recarga do Curar" % id)
		var a: Vector3 = p.global_position
		p.call(&"cast_flash", a + Vector3(10.0, 0.0, 0.0))
		await step(1)
		assert_almost_eq(gdist(p.global_position, a), float(kit.get("flash_distance")), 0.1, "%s: Flash de sempre" % id)
		p.call(&"command_move", p.global_position + Vector3(-3.0, 0.0, 0.0))
		await step(2)
		p.call(&"take_hit", 120.0, "teste", "auto")
		var hp0: float = num(p, "hp")
		p.call(&"cast_heal")
		await step(1)
		assert_almost_eq(num(p, "hp") - hp0, float(kit.get("heal_amount")), 0.5, "%s: Curar de sempre" % id)
		m.queue_free()
		await step(2)


# --- HUD --------------------------------------------------------------------------------------------

func test_hud_mostra_nomes_e_icones_de_cada_armadura() -> void:
	for id: String in ALL_ARMORS:
		await check_hud_names(id)


# --- efeitos visuais: proprios, em pool e pre-aquecidos --------------------------------------------

func _cover(m: Node) -> Dictionary:
	var covered: Dictionary = {}
	var initial: Dictionary = {}
	D160.collect(m, true, initial, m)
	for mat: Material in initial:
		covered[D160.shader_key(mat)] = true
	var items: Array = []
	if m.has_method(&"get_prewarm_list"):
		items.append_array(m.call(&"get_prewarm_list") as Array)
	var pl: Node = m.call(&"get_player") as Node
	if pl != null and pl.has_method(&"get_prewarmed_materials"):
		items.append_array(pl.call(&"get_prewarmed_materials") as Array)
	for item: Variant in items:
		var all: Dictionary = {}
		if item is Material:
			D160._add_mat(all, item as Material, "")
		elif item is PackedScene:
			var inst: Node = (item as PackedScene).instantiate()
			D160.collect(inst, false, all)
			inst.free()
		for mat: Material in all:
			covered[D160.shader_key(mat)] = true
	return covered


func _cast(p: Node3D, slot: String) -> void:
	match slot:
		"q":
			p.call(&"cast_q", AIM)
		"w":
			p.call(&"cast_w", AIM)
		"e":
			p.call(&"cast_e", AIM)
		"r":
			p.call(&"cast_r", AIM)


func _check_vfx(armor_id: String) -> void:
	var m: Node = await armored(armor_id, {"enemies": [[4, 0, 0], [5, 0, 1.5], [3, 0, -1.5], [6, 0, -1]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 120.0)
	var pool: Dictionary = {}
	for n: Node3D in kit_vfx(m):
		pool[n.get_instance_id()] = true
	for s: String in SLOTS:
		var ic: String = str(ICON_IDS[armor_id][s])
		assert_false(kit_vfx(m, ic).is_empty(),
			"D-169/D-002: o efeito de %s (%s) ja existe no inicio da partida (grupo kit_vfx, meta ability_id), escondido ate o uso" % [ic, s.to_upper()])
	var covered: Dictionary = _cover(m)
	var missing: PackedStringArray = []
	for s: String in SLOTS:
		var ic: String = str(ICON_IDS[armor_id][s])
		_cast(p, s)
		var seen_visible: bool = false
		for i: int in (LONG_GAP if s == "r" else GAP):
			await get_tree().physics_frame
			for n: Node3D in kit_vfx_visible(m, ic):
				seen_visible = true
				var mats: Dictionary = {}
				D160.collect(n, true, mats, m)
				for mat: Material in mats:
					if not covered.has(D160.shader_key(mat)):
						var line: String = "[%s %s] %s (em %s)" % [armor_id, ic, D160.describe(mat), mats[mat]]
						if not missing.has(line):
							missing.append(line)
		assert_true(seen_visible, "D-169: o %s de %s mostra o proprio efeito (%s visivel)" % [s.to_upper(), armor_id, ic])
	assert_eq(missing.size(), 0, "D-160: efeito de kit sem pre-aquecimento:\n  %s" % "\n  ".join(missing))
	var extra: int = 0
	for n: Node3D in kit_vfx(m):
		if not pool.has(n.get_instance_id()):
			extra += 1
	assert_eq(extra, 0, "D-002: usar as habilidades nao cria nos de efeito novos (pool montado no set_armor)")


func test_efeitos_do_vento_proprios_em_pool_e_preaquecidos() -> void:
	await _check_vfx(VENTO)


func test_efeitos_da_pedra_proprios_em_pool_e_preaquecidos() -> void:
	await _check_vfx(PEDRA)


func test_efeitos_do_relampago_proprios_em_pool_e_preaquecidos() -> void:
	await _check_vfx(RELAMPAGO)


func test_trocar_de_armadura_troca_o_kit() -> void:
	var m: Node = await armored(VENTO, {"enemies": [[2, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var pedra: Resource = armor(PEDRA)
	p.call(&"set_armor", pedra)
	await step(1)
	assert_eq(str(p.call(&"get_armor_id")), PEDRA)
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), aparam(PEDRA, "e_cooldown"), EPS, "recarga do E da Pedra")
	var e: Node3D = enemy(m, 0)
	p.call(&"cast_e")
	await step(2)
	assert_true(bool(e.call(&"is_stunned")), "depois do set_armor, o E e o Tremor da Pedra")
