extends "res://tests/_support/arsenal.gd"
## D-116 etapa A: as 2 armas da montagem se trocam com as teclas 1 e 2, sem recarga; as armas
## so caem no mapa se ja estiverem liberadas (D-127 refina a D-116; os aprimoramentos continuam).
## Com o save novo so o padrao esta liberado: passar pelos itens nao troca a arma.
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Troca de arma".

const PICKUPS_DATA: String = "res://data/coletaveis_kiting.tres"
const BUFF_IDS: PackedStringArray = ["velocidade", "recarga", "ataque"]


func _two(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"weapons": ["arco_longo", "besta_rapida"]}
	full.merge(cfg, true)
	return await arsenal_mode(full)


func test_comeca_com_a_arma_1() -> void:
	var m: Node = await _two()
	var p: Node3D = hero(m)
	if p == null:
		return
	assert_eq(p.call(&"get_weapon_ids") as Array, ["arco_longo", "besta_rapida"])
	assert_eq(int(p.call(&"get_weapon_slot")), 0, "arma 1 na mao")
	assert_eq(str(p.call(&"get_weapon_id")), "arco_longo")
	assert_almost_eq(float(p.call(&"get_attack_range")), num(p, "attack_range") * 1.4, EPS, "numeros do Arco Longo")


func test_teclas_1_e_2_trocam_sem_recarga() -> void:
	var m: Node = await _two()
	var p: Node3D = hero(m)
	if p == null:
		return
	await press_key(KEY_2)
	assert_eq(str(p.call(&"get_weapon_id")), "besta_rapida", "tecla 2 = arma 2")
	assert_eq(int(p.call(&"get_weapon_slot")), 1)
	assert_almost_eq(float(p.call(&"get_attack_interval")), num(p, "attack_cooldown") / 1.5, EPS, "numeros da Besta")
	await press_key(KEY_1)
	assert_eq(str(p.call(&"get_weapon_id")), "arco_longo", "tecla 1 logo em seguida: sem recarga de troca")
	await press_key(KEY_2)
	assert_eq(str(p.call(&"get_weapon_id")), "besta_rapida", "troca de novo no frame seguinte")
	var ev: Array[Dictionary] = Log.find("weapon", "switch")
	assert_eq(ev.size(), 3, "log weapon/switch a cada troca")
	if ev.size() >= 1:
		var d: Dictionary = ev[0]["data"] as Dictionary
		assert_eq(str(d.get("from", "")), "arco_longo")
		assert_eq(str(d.get("to", "")), "besta_rapida")
		assert_eq(int(d.get("slot", -1)), 1)
	await press_key(KEY_2)
	assert_eq(Log.find("weapon", "switch").size(), 3, "apertar a tecla da arma que ja esta na mao nao troca")


func test_select_weapon_direto() -> void:
	var m: Node = await _two()
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"select_weapon", 1)
	assert_eq(str(p.call(&"get_weapon_id")), "besta_rapida")
	p.call(&"select_weapon", 5)
	assert_eq(str(p.call(&"get_weapon_id")), "besta_rapida", "slot inexistente: nada muda")


func test_com_uma_arma_a_tecla_2_nao_faz_nada() -> void:
	var m: Node = await arsenal_mode({"weapons": ["canhao_mare"]})
	var p: Node3D = hero(m)
	if p == null:
		return
	await press_key(KEY_2)
	assert_eq(str(p.call(&"get_weapon_id")), "canhao_mare", "so uma arma: continua com ela")
	assert_eq(int(p.call(&"get_weapon_slot")), 0)


func test_troca_nao_mexe_no_tempo_do_ataque() -> void:
	var m: Node = await _two({"enemies": [[3, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"command_attack", enemy(m, 0))
	await until(func() -> bool: return float(p.call(&"attack_cooldown_remaining")) > 0.0, 30)
	var before: float = float(p.call(&"attack_cooldown_remaining"))
	p.call(&"select_weapon", 1)
	assert_almost_eq(float(p.call(&"attack_cooldown_remaining")), before, EPS,
		"trocar nao zera nem reinicia o tempo do ataque (sem truque de reset)")


## D-157: as melhorias sao permanentes na partida; o reinicio de fase as mantem (antes, D-037: acabavam).
func test_reinicio_de_fase_mantem_a_arma_e_as_melhorias() -> void:
	var m: Node = await _two({"pickups": true})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"select_weapon", 1)
	var d: Resource = load(PICKUPS_DATA)
	var vel: Resource = d.call(&"get_item", "velocidade") as Resource if d != null else null
	if not need_method(p, "add_upgrade") or not need_method(p, "get_upgrade_stacks"):
		return
	if vel != null:
		p.call(&"add_upgrade", vel)
	p.call(&"take_hit", 1.0, "teste", "auto")
	await step(2)
	assert_gte(int((m.call(&"get_run") as Object).get("phase_restarts")), 1, "a fase reiniciou")
	assert_eq(p.call(&"get_weapon_ids") as Array, ["arco_longo", "besta_rapida"], "montagem continua")
	assert_eq(str(p.call(&"get_weapon_id")), "besta_rapida", "D-116: a arma na mao continua")
	assert_eq(int(p.call(&"get_upgrade_stacks", "velocidade")), 1 if vel != null else 0, "D-157: a melhoria continua no reinicio")


func test_hud_mostra_as_duas_armas_e_a_da_mao() -> void:
	var m: Node = await _two()
	var p: Node3D = hero(m)
	var arco: Resource = weapon("arco_longo")
	var besta: Resource = weapon("besta_rapida")
	if p == null or arco == null or besta == null:
		return
	var label: Label = m.find_child("WeaponLabel", true, false) as Label
	var slots: Control = m.find_child("WeaponSlots", true, false) as Control
	assert_not_null(label, "WeaponLabel")
	assert_not_null(slots, "WeaponSlots (Control) no HUD")
	if label == null or slots == null:
		return
	assert_true(label.text.contains(str(arco.get("name"))), "WeaponLabel mostra a arma da mao")
	var txt: String = visible_text(slots)
	assert_true(txt.contains(str(arco.get("name"))) and txt.contains(str(besta.get("name"))),
		"WeaponSlots mostra as duas armas (veio '%s')" % txt)
	assert_true(txt.contains("1") and txt.contains("2"), "WeaponSlots mostra as teclas 1 e 2")
	p.call(&"select_weapon", 1)
	await step(2)
	assert_true(label.text.contains(str(besta.get("name"))), "WeaponLabel acompanha a troca")


func test_hud_com_uma_arma_mostra_um_slot() -> void:
	var m: Node = await arsenal_mode({})
	var jato: Resource = weapon(DEFAULT_WEAPON)
	if m == null or jato == null:
		return
	var slots: Control = m.find_child("WeaponSlots", true, false) as Control
	if slots == null:
		fail_test("WeaponSlots no HUD")
		return
	var txt: String = visible_text(slots)
	assert_true(txt.contains(str(jato.get("name"))), "mostra o Jato d'Agua")
	assert_false(txt.contains("2"), "sem segunda arma: sem tecla 2 (veio '%s')" % txt)


# --- armas fora do mapa -------------------------------------------------------------------

func test_coletaveis_do_mapa_so_tem_armas_do_arsenal_e_os_aprimoramentos() -> void:
	# D-127 (refina a D-116): as armas podem cair no mapa, mas so as liberadas (ver test_coletaveis_d127.gd);
	# nos dados, so ids de arma do arsenal e os 3 aprimoramentos continuam.
	var d: Resource = load(PICKUPS_DATA)
	if d == null:
		fail_test("falta %s" % PICKUPS_DATA)
		return
	var got: Array = []
	for v: Variant in (d.get("items") as Array):
		var it: Resource = v as Resource
		var id: String = str(it.get("id"))
		got.append(id)
		if not BUFF_IDS.has(id):
			assert_eq(str(it.get("kind")), "arma", "D-127: o que nao e aprimoramento e arma (%s)" % id)
			assert_true(WEAPON_IDS.has(id), "D-127: a arma '%s' e do arsenal" % id)
	for id: String in BUFF_IDS:
		assert_true(got.has(id), "D-116: o aprimoramento %s continua no mapa" % id)
	assert_eq((d.get("spawns") as Array).size(), 0, "D-133: sem pontos fixos (os itens caem dos inimigos)")


func test_passar_pelos_itens_nunca_troca_a_arma() -> void:
	var m: Node = await _two({"pickups": true, "pickup_lifetime_seconds": 9999.0})
	var p: Node3D = hero(m)
	if p == null or not need_method(m, "get_pickups"):
		return
	var pk: Object = m.call(&"get_pickups") as Object
	if pk == null:
		fail_test("os aprimoramentos continuam no mapa (get_pickups)")
		return
	p.call(&"grant_invulnerability", 3600.0)
	# D-133: nada cai sozinho; solta os 3 aprimoramentos (e tenta uma arma travada, que nao pode cair).
	var k: int = 0
	for id: String in BUFF_IDS:
		var a: float = TAU * float(k) / 3.0
		k += 1
		assert_gte(int(pk.call(&"drop_item", id, cos(a) * 7.0, sin(a) * 7.0)), 0, "caiu %s" % id)
	for i: int in int(pk.call(&"get_count")):
		if not bool(pk.call(&"is_available", i)):
			continue
		assert_true(BUFF_IDS.has(str(pk.call(&"get_item_id", i))), "item %d e aprimoramento" % i)
		var q: Vector3 = pk.call(&"get_point", i) as Vector3
		place(p, q.x, q.z)
		await step(3)
	assert_eq(str(p.call(&"get_weapon_id")), "arco_longo", "nenhum item troca a arma")
	assert_eq(Log.find("pickup", "weapon_change").size(), 0, "sem troca de arma por coleta")