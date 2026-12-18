extends "res://tests/_support/luz_dinamica_d144.gd"
## D-144: luz dinamica nos efeitos (pool fixo de pontos de luz que acendem com habilidades e
## projeteis) e a consulta LightField que a D-141 consome. Headless: objetos, nunca pixels.
## Contrato: tests/CONTRATO_luz_dinamica_d144.md.


# --- dados -------------------------------------------------------------------------------

func test_dados_do_pool() -> void:
	assert_true(ResourceLoader.exists(DATA_PATH), "contrato D-144: falta %s" % DATA_PATH)
	var p: Resource = params()
	if p == null:
		return
	for prop: String in ["max_lights", "min_graphics_max_lights", "min_graphics_energy_scale",
			"sun_weight", "light_height", "kinds"]:
		if not need_prop(p, prop):
			return
	var cap: int = int(p.get("max_lights"))
	assert_between(cap, 4, 8, "pool pequeno e fixo (D-002): 4..8 luzes simultaneas")
	var low: int = int(p.get("min_graphics_max_lights"))
	assert_between(low, 0, cap / 2, "graficos no minimo: no maximo metade do pool (0 = sem luz desenhada)")
	var sc: float = float(p.get("min_graphics_energy_scale"))
	assert_true(sc > 0.0 and sc <= 1.0, "escala de energia no minimo em (0, 1]")
	assert_gt(float(p.get("sun_weight")), 0.0, "o sol de dia conta na consulta de luz")
	assert_between(float(p.get("light_height")), 0.5, 3.0, "altura das luzes (m)")


func test_tipos_de_luz_completos_e_legiveis() -> void:
	var p: Resource = params()
	if p == null:
		return
	for id: String in all_kind_ids():
		var k: Resource = kind_res(p, id)
		if k == null:
			return
		for prop: String in ["color", "energy", "light_range", "hold_seconds", "fade_seconds", "follow"]:
			if not need_prop(k, prop):
				return
		assert_between(float(k.get("energy")), 0.2, 4.0, "%s: energia" % id)
		assert_between(float(k.get("light_range")), 1.5, 8.0, "%s: alcance (m)" % id)
		assert_between(float(k.get("fade_seconds")), 0.05, 0.6, "%s: esvanece" % id)
		var follow: bool = bool(k.get("follow"))
		assert_eq(follow, PROJECTILE_KINDS.has(id), "%s: so os projeteis seguem o alvo" % id)
		if not follow:
			var total: float = float(k.get("hold_seconds")) + float(k.get("fade_seconds"))
			assert_true(total <= 1.2, "%s: curta duracao (<= 1.2 s no total), veio %s" % [id, total])
			assert_gt(float(k.get("hold_seconds")), 0.0, "%s: fica acesa um instante" % id)
	var hero: Color = (kind_res(p, "projectile_hero") as Resource).get("color")
	var foe: Color = (kind_res(p, "projectile_enemy") as Resource).get("color")
	assert_gte(hue_gap_deg(hero, foe), OWNER_MIN_HUE_DEG, "luz do tiro da heroina x inimigo: matizes distintos (D-126)")
	var hi: Color = (kind_res(p, "impact_hero") as Resource).get("color")
	var fi: Color = (kind_res(p, "impact_enemy") as Resource).get("color")
	assert_gte(hue_gap_deg(hi, fi), OWNER_MIN_HUE_DEG, "luz do impacto heroina x inimigo")


# --- pool --------------------------------------------------------------------------------

func test_pool_pre_aquecido_e_apagado() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	assert_eq(pool.name, POOL_NODE)
	var cap: int = int(p.get("max_lights"))
	assert_eq(int(pool.call(&"get_capacity")), cap)
	var lights: Array = pool.call(&"get_lights")
	assert_eq(lights.size(), cap, "todas as luzes ja existem antes do primeiro uso")
	for l: Variant in lights:
		var o: OmniLight3D = l as OmniLight3D
		if o == null:
			fail_test("get_lights() so tem OmniLight3D")
			return
		assert_true(pool.is_ancestor_of(o), "luz filha do pool")
		assert_false(o.visible, "apagada ate usar")
		assert_false(o.shadow_enabled, "luz de efeito nunca projeta sombra (D-002)")
	assert_eq(int(pool.call(&"get_active_count")), 0)
	assert_eq(int(pool.call(&"get_visible_count")), 0)
	pool.call(&"warm_up")
	assert_eq(int(pool.call(&"get_visible_count")), 0, "depois do warm_up tudo volta apagado")
	assert_eq(int(pool.call(&"get_active_count")), 0)


func test_flash_acende_com_cor_e_energia_dos_dados() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var k: Resource = kind_res(p, "ability_r")
	if k == null:
		return
	var at: Vector3 = Vector3(3.0, 0.0, 2.0)
	var l: OmniLight3D = pool.call(&"flash", &"ability_r", at) as OmniLight3D
	assert_not_null(l, "flash devolve a luz usada")
	if l == null:
		return
	assert_true(l.visible)
	assert_eq(int(pool.call(&"get_active_count")), 1)
	assert_eq(int(pool.call(&"count_kind", &"ability_r")), 1)
	assert_eq(pool.call(&"light_for", &"ability_r"), l)
	assert_true(l.light_color.is_equal_approx(k.get("color")), "cor do efeito")
	assert_almost_eq(l.light_energy, float(k.get("energy")), 0.01)
	assert_almost_eq(l.omni_range, float(k.get("light_range")), 0.01)
	assert_false(l.shadow_enabled)
	assert_almost_eq(l.global_position.x, at.x, 0.01)
	assert_almost_eq(l.global_position.z, at.z, 0.01)
	assert_almost_eq(l.global_position.y, float(p.get("light_height")), 0.01, "acima do chao")


func test_flash_com_cor_propria_e_tipo_desconhecido() -> void:
	var pool: Node3D = make_pool()
	if pool == null:
		return
	var c: Color = Color(0.9, 0.1, 0.8)
	var l: OmniLight3D = pool.call(&"flash", &"ability_q", Vector3.ZERO, c) as OmniLight3D
	assert_not_null(l)
	if l != null:
		assert_true(l.light_color.is_equal_approx(c), "a cor opcional substitui a dos dados")
	var before: int = int(pool.call(&"get_active_count"))
	assert_null(pool.call(&"flash", &"nao_existe", Vector3.ZERO), "tipo desconhecido: null")
	assert_eq(int(pool.call(&"get_active_count")), before, "e nada muda")


func test_flash_segura_esvanece_e_apaga() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var k: Resource = kind_res(p, "ability_w")
	if k == null:
		return
	var l: OmniLight3D = pool.call(&"flash", &"ability_w", Vector3.ZERO) as OmniLight3D
	if l == null:
		fail_test("flash devolveu null")
		return
	var e0: float = l.light_energy
	var hold: float = float(k.get("hold_seconds"))
	var fade: float = float(k.get("fade_seconds"))
	step(pool, hold * 0.5)
	assert_almost_eq(l.light_energy, e0, e0 * 0.02, "firme enquanto segura")
	step(pool, hold * 0.5 + fade * 0.5 + FRAME)
	assert_true(l.visible, "ainda esvanecendo")
	assert_lt(l.light_energy, e0 * 0.9, "esvanece")
	assert_gt(l.light_energy, 0.0)
	var mid: float = l.light_energy
	step(pool, FRAME * 4.0)
	assert_lte(l.light_energy, mid, "nunca volta a subir")
	step(pool, fade + 0.2)
	assert_false(l.visible, "apaga no fim")
	assert_eq(int(pool.call(&"get_active_count")), 0)
	assert_almost_eq(float(pool.call(&"light_at", Vector3.ZERO)), 0.0, EPS)


func test_limite_de_luzes_reusa_o_pool_sem_criar_no() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var cap: int = int(p.get("max_lights"))
	var nodes_before: int = pool.get_child_count()
	var lights_before: Array = pool.call(&"get_lights").duplicate()
	var seen: Dictionary = {}
	for i: int in cap:
		var l: OmniLight3D = pool.call(&"flash", &"ability_q", Vector3(float(i), 0.0, 0.0)) as OmniLight3D
		assert_not_null(l)
		seen[l] = true
	assert_eq(seen.size(), cap, "cada flash pegou uma luz livre")
	assert_eq(int(pool.call(&"get_active_count")), cap)
	for i: int in 5:
		var extra: OmniLight3D = pool.call(&"flash", &"ability_q", Vector3(0.0, 0.0, 9.0)) as OmniLight3D
		assert_not_null(extra, "cheio: reusa uma luz em vez de recusar")
		assert_true(seen.has(extra), "a luz reusada e do pool")
	assert_eq(int(pool.call(&"get_active_count")), cap, "nunca passa do limite")
	assert_eq(pool.get_child_count(), nodes_before, "nenhum no criado")
	assert_eq(pool.call(&"get_lights"), lights_before, "mesmas luzes")


func test_cheio_reusa_a_mais_antiga_quando_iguais() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var cap: int = int(p.get("max_lights"))
	var first: OmniLight3D = null
	for i: int in cap:
		var l: OmniLight3D = pool.call(&"flash", &"ability_q", Vector3(float(i), 0.0, 0.0)) as OmniLight3D
		if i == 0:
			first = l
	var again: OmniLight3D = pool.call(&"flash", &"ability_q", Vector3(0.0, 0.0, 7.0)) as OmniLight3D
	assert_eq(again, first, "empate de intensidade: a mais antiga e reusada")
	assert_almost_eq(again.global_position.z, 7.0, 0.01)


func test_cheio_reusa_a_mais_fraca_e_poupa_a_forte() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var strong: String = ""
	var weak: String = ""
	for id: String in ABILITY_KINDS:
		var k: Resource = kind_res(p, id)
		if k == null:
			return
		if strong == "" or float(k.get("energy")) > float((kind_res(p, strong) as Resource).get("energy")):
			strong = id
		if weak == "" or float(k.get("energy")) < float((kind_res(p, weak) as Resource).get("energy")):
			weak = id
	assert_gt(float((kind_res(p, strong) as Resource).get("energy")),
		float((kind_res(p, weak) as Resource).get("energy")) * 1.1,
		"os dados precisam ter habilidades de energias diferentes para a regra da mais fraca")
	var cap: int = int(p.get("max_lights"))
	var s_light: OmniLight3D = pool.call(&"flash", StringName(strong), Vector3.ZERO) as OmniLight3D
	var w_first: OmniLight3D = null
	for i: int in cap - 1:
		var l: OmniLight3D = pool.call(&"flash", StringName(weak), Vector3(1.0, 0.0, float(i))) as OmniLight3D
		if i == 0:
			w_first = l
	var newcomer: OmniLight3D = pool.call(&"flash", StringName(weak), Vector3(5.0, 0.0, 5.0)) as OmniLight3D
	assert_ne(newcomer, s_light, "a luz forte e a mais antiga, mas nao e a mais fraca: fica")
	assert_eq(newcomer, w_first, "reusa a mais fraca (e entre as fracas, a mais antiga)")
	assert_eq(int(pool.call(&"count_kind", StringName(strong))), 1)


func test_follow_segue_o_alvo_e_release_esvanece() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var k: Resource = kind_res(p, "projectile_hero")
	if k == null:
		return
	var target: Node3D = Node3D.new()
	add_child_autofree(target)
	target.global_position = Vector3(1.0, 0.0, 1.0)
	var l: OmniLight3D = pool.call(&"follow", &"projectile_hero", target) as OmniLight3D
	assert_not_null(l)
	if l == null:
		return
	target.global_position = Vector3(6.0, 0.0, -3.0)
	step(pool, FRAME)
	assert_almost_eq(l.global_position.x, 6.0, 0.01, "acompanha o alvo")
	assert_almost_eq(l.global_position.z, -3.0, 0.01)
	step(pool, 3.0)
	assert_true(l.visible, "segue aceso enquanto o alvo existe (sem prazo)")
	assert_almost_eq(l.light_energy, float(k.get("energy")), 0.05)
	pool.call(&"release", l)
	step(pool, float(k.get("fade_seconds")) + 0.2)
	assert_false(l.visible, "release esvanece e apaga")
	assert_eq(int(pool.call(&"get_active_count")), 0)


func test_follow_solta_quando_o_alvo_some() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var fade: float = float((kind_res(p, "projectile_enemy") as Resource).get("fade_seconds"))
	var a: Node3D = Node3D.new()
	add_child_autofree(a)
	var la: OmniLight3D = pool.call(&"follow", &"projectile_enemy", a) as OmniLight3D
	a.visible = false
	step(pool, fade + 0.3)
	assert_false(la.visible, "alvo escondido (projetil devolvido ao pool): a luz solta")
	var b: Node3D = Node3D.new()
	add_child(b)
	var lb: OmniLight3D = pool.call(&"follow", &"projectile_enemy", b) as OmniLight3D
	b.free()
	step(pool, fade + 0.3)
	assert_false(lb.visible, "alvo liberado: a luz solta, sem erro")
	assert_eq(int(pool.call(&"get_active_count")), 0)


# --- graficos no minimo -------------------------------------------------------------------

func test_graficos_no_minimo_reduzem_as_luzes_desenhadas() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var cap: int = int(p.get("max_lights"))
	var low: int = int(p.get("min_graphics_max_lights"))
	assert_eq(int(pool.call(&"get_render_capacity")), cap, "padrao: tudo ligado")
	for i: int in cap:
		pool.call(&"flash", &"ability_q", Vector3(float(i) * 0.5, 0.0, 0.0))
	assert_eq(int(pool.call(&"get_visible_count")), cap)
	set_graphics_minimal(true)
	assert_eq(int(pool.call(&"get_render_capacity")), low, "reage na mesma chamada (sem esperar quadro)")
	assert_lte(int(pool.call(&"get_visible_count")), low)
	var e_full: float = float((kind_res(p, "ability_q") as Resource).get("energy"))
	for l: Variant in pool.call(&"get_lights"):
		var o: OmniLight3D = l as OmniLight3D
		if o.visible:
			assert_lte(o.light_energy, e_full * float(p.get("min_graphics_energy_scale")) + 0.01, "energia reduzida")
	pool.call(&"flash", &"ability_w", Vector3.ZERO)
	assert_lte(int(pool.call(&"get_visible_count")), low, "novos flashes tambem respeitam")
	set_graphics_minimal(false)
	assert_eq(int(pool.call(&"get_render_capacity")), cap, "voltou ao normal")


func test_consulta_de_luz_nao_depende_dos_graficos() -> void:
	var pool: Node3D = make_pool()
	if pool == null:
		return
	var f: RefCounted = make_field(pool)
	if f == null:
		return
	pool.call(&"flash", &"ability_q", Vector3(2.0, 0.0, 0.0))
	pool.call(&"flash", &"ability_w", Vector3(-1.0, 0.0, 1.0))
	var pts: Array[Vector3] = [Vector3.ZERO, Vector3(2.0, 0.0, 0.0), Vector3(-1.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.5)]
	var full: Array[float] = []
	for q: Vector3 in pts:
		full.append(field_light_at(q))
	assert_gt(full[1], 0.0)
	set_graphics_minimal(true)
	for i: int in pts.size():
		assert_almost_eq(field_light_at(pts[i]), full[i], EPS,
			"a jogabilidade (D-141) nao muda com a qualidade grafica")
	set_graphics_minimal(false)


# --- LightField --------------------------------------------------------------------------

func test_sem_campo_a_luz_e_zero() -> void:
	var s: GDScript = need_script(FIELD_SCRIPT)
	if s == null:
		return
	s.call(&"set_current", null)
	assert_null(s.call(&"current"))
	assert_eq(field_light_at(Vector3(3.0, 1.0, -2.0)), 0.0, "sem campo: 0, sem erro")


func test_luz_da_heroina_no_campo() -> void:
	var f: RefCounted = make_field()
	if f == null:
		return
	var l: OmniLight3D = make_omni(Vector3(0.0, 2.4, 0.0), 2.0, 10.0)
	f.call(&"bind_hero", l)
	assert_almost_eq(field_light_at(Vector3.ZERO), 2.0, EPS, "no centro = energia da luz")
	assert_almost_eq(field_light_at(Vector3(0.0, 5.0, 0.0)), 2.0, EPS, "a altura da consulta e ignorada")
	var prev: float = 2.0
	for d: float in [2.0, 4.0, 6.0, 8.0, 9.5]:
		var v: float = field_light_at(Vector3(d, 0.0, 0.0))
		assert_lt(v, prev, "cai com a distancia (%s m)" % d)
		assert_gt(v, 0.0)
		prev = v
	assert_eq(field_light_at(Vector3(10.0, 0.0, 0.0)), 0.0, "fora do alcance: 0")
	assert_eq(field_light_at(Vector3(30.0, 0.0, 0.0)), 0.0)
	assert_almost_eq(field_light_at(Vector3(0.0, 0.0, 4.0)), field_light_at(Vector3(4.0, 0.0, 0.0)), EPS, "simetrica")
	l.visible = false
	assert_eq(field_light_at(Vector3.ZERO), 0.0, "luz escondida (dia) nao conta")
	l.visible = true
	l.light_energy = 0.0
	assert_eq(field_light_at(Vector3.ZERO), 0.0, "energia 0 nao conta")


func test_luzes_de_efeito_no_campo_somam() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var f: RefCounted = make_field(pool)
	if f == null:
		return
	var hero: OmniLight3D = make_omni(Vector3(0.0, 2.4, 0.0), 2.0, 10.0)
	f.call(&"bind_hero", hero)
	var k: Resource = kind_res(p, "ability_q")
	if k == null:
		return
	var rng: float = float(k.get("light_range"))
	var at: Vector3 = Vector3(4.0, 0.0, 0.0)
	assert_eq(float(f.call(&"effects_light_at", at)), 0.0, "nenhum efeito aceso")
	pool.call(&"flash", &"ability_q", at)
	assert_almost_eq(float(f.call(&"effects_light_at", at)), float(k.get("energy")), 0.01, "no centro do efeito")
	var both: float = field_light_at(at)
	assert_almost_eq(both, float(f.call(&"hero_light_at", at)) + float(f.call(&"effects_light_at", at))
		+ float(f.call(&"sun_light")), EPS, "light_at = heroina + efeitos + sol")
	assert_gt(float(f.call(&"hero_light_at", at)), 0.0)
	assert_eq(float(f.call(&"effects_light_at", at + Vector3(rng + 0.5, 0.0, 0.0))), 0.0, "alem do alcance")
	pool.call(&"flash", &"ability_q", at)
	assert_gt(float(f.call(&"effects_light_at", at)), float(k.get("energy")), "duas luzes no mesmo ponto somam")
	step(pool, 3.0)
	assert_eq(float(f.call(&"effects_light_at", at)), 0.0, "apagou: some da consulta")
	assert_eq(float(f.call(&"sun_light")), 0.0, "sem relogio de dia e noite: sem sol")
	assert_almost_eq(float(f.call(&"sample", at)), field_light_at(at), EPS, "sample() = light_at()")


func test_consulta_acompanha_a_luz_reusada_e_o_esvanecer() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var f: RefCounted = make_field(pool)
	if f == null:
		return
	var k: Resource = kind_res(p, "ability_e")
	if k == null:
		return
	var at: Vector3 = Vector3(1.0, 0.0, 1.0)
	pool.call(&"flash", &"ability_e", at)
	var v0: float = float(f.call(&"effects_light_at", at))
	step(pool, float(k.get("hold_seconds")) + float(k.get("fade_seconds")) * 0.5)
	var v1: float = float(f.call(&"effects_light_at", at))
	assert_gt(v1, 0.0)
	assert_lt(v1, v0, "a consulta acompanha o esvanecer")


# --- no Kiting ---------------------------------------------------------------------------

func test_kiting_monta_pool_e_campo() -> void:
	var m: Node = await kiting_mode()
	if m == null:
		return
	await wait_physics_frames(3)
	var pool: Node = m.call(&"get_dynamic_lights") as Node
	assert_not_null(pool, "KitingMode.get_dynamic_lights()")
	if pool == null:
		return
	assert_eq(pool.name, POOL_NODE)
	assert_true(m.is_ancestor_of(pool))
	var s: GDScript = need_script(FIELD_SCRIPT)
	if s == null:
		return
	assert_not_null(s.call(&"current"), "o modo instala o campo de luz")
	assert_true(m.has_method(&"get_light_field"), "KitingMode.get_light_field()")
	m.queue_free()
	await wait_physics_frames(3)
	assert_null(s.call(&"current"), "ao sair, o campo e removido")
	assert_eq(field_light_at(Vector3.ZERO), 0.0)


func test_kiting_sol_de_dia_e_luz_da_heroina_a_noite() -> void:
	var m: Node = await kiting_mode()
	if m == null:
		return
	await wait_physics_frames(3)
	var p: Resource = params()
	if p == null:
		return
	var dn: Node = m.call(&"get_day_night") as Node
	var far: Vector3 = Vector3(100.0, 0.0, 100.0)
	dn.call(&"set_match_time", 0.0)
	assert_almost_eq(field_light_at(far), float(p.get("sun_weight")), 0.02, "de dia: so o sol, em todo lugar")
	assert_almost_eq(field_light_at(Vector3.ZERO), float(p.get("sun_weight")), 0.05, "de dia a luz da heroina esta apagada")
	dn.call(&"set_match_time", 180.0)
	assert_almost_eq(field_light_at(far), 0.0, 0.02, "a noite o sol nao conta (a lua nao ilumina a consulta)")
	var here: float = field_light_at((m.call(&"get_player") as Node3D).global_position)
	assert_gt(here, 1.5, "a noite a luz quente da heroina conta no ponto dela")


func test_kiting_habilidades_acendem_luz_no_lugar_da_heroina() -> void:
	var m: Node = await kiting_mode()
	if m == null:
		return
	await wait_physics_frames(3)
	var pool: Node = m.call(&"get_dynamic_lights") as Node
	var player: Node3D = m.call(&"get_player") as Node3D
	var f: Object = m.call(&"get_light_field") as Object
	if pool == null or f == null:
		fail_test("contrato: get_dynamic_lights() e get_light_field() do modo")
		return
	var casts: Dictionary = {}
	player.connect(&"ability_cast", func(slot: String) -> void: casts[slot] = true)
	var omni_before: int = count_omni(m)
	var order: Array = [["q", func() -> void: player.call(&"cast_q", Vector3(0.0, 0.0, 3.0))],
		["w", func() -> void: player.call(&"cast_w")], ["e", func() -> void: player.call(&"cast_e")],
		["r", func() -> void: player.call(&"cast_r")]]
	for entry: Array in order:
		var slot: String = entry[0]
		(entry[1] as Callable).call()
		await wait_physics_frames(2)
		assert_true(casts.has(slot), "a habilidade %s disparou (preparacao do teste)" % slot)
		assert_gte(int(pool.call(&"count_kind", StringName("ability_" + slot))), 1, "luz acesa pela habilidade %s" % slot)
		var l: OmniLight3D = pool.call(&"light_for", StringName("ability_" + slot)) as OmniLight3D
		if l != null:
			assert_lt(xz(l.global_position).distance_to(xz(player.global_position)), 6.0, "perto da heroina (%s)" % slot)
		if slot != "q":
			assert_gt(float(f.call(&"effects_light_at", player.global_position)), 0.0, "a luz de %s ilumina quem esta com ela" % slot)
	assert_eq(count_omni(m), omni_before, "nenhuma luz criada no meio da partida (tudo pre-aquecido)")
	assert_lte(int(pool.call(&"get_active_count")), int(pool.call(&"get_capacity")))


func test_kiting_tiro_da_heroina_leva_luz_e_revela_o_inimigo_no_impacto() -> void:
	var ctx: Dictionary = {}
	var m: Node = await start_kind("hero_attack", ctx)
	if m == null or not need_method(m, "get_dynamic_lights") or not need_method(m, "get_light_field"):
		return
	hook_hits("hero_attack", m, ctx)
	var pool: Node = m.call(&"get_dynamic_lights") as Node
	var f: Object = m.call(&"get_light_field") as Object
	var vfx: Node3D = await wait_vfx(m, TEAM_HERO, "hero_attack")
	if vfx == null:
		return
	await wait_physics_frames(1)
	assert_gte(int(pool.call(&"count_kind", &"projectile_hero")), 1, "luz acesa com o tiro em voo")
	var l: OmniLight3D = pool.call(&"light_for", &"projectile_hero") as OmniLight3D
	if l != null:
		assert_lt(xz(l.global_position).distance_to(xz(vfx.global_position)), 1.5, "a luz vai com o projetil")
	var target: Node3D = ctx["target"] as Node3D
	var lit: bool = false
	var got: bool = false
	for i: int in WAIT_FRAMES:
		if is_instance_valid(target) and float(f.call(&"effects_light_at", target.global_position)) > 0.0:
			lit = true
		if int(ctx["hits"]) >= 1:
			got = true
			break
		await wait_physics_frames(1)
	assert_true(got, "o tiro acertou (preparacao)")
	assert_true(lit, "o projetil ou o impacto revela o inimigo proximo (consulta de luz do alvo > 0)")
	await wait_physics_frames(3)
	assert_gte(int(pool.call(&"count_kind", &"impact_hero")), 1, "luz do impacto")
	await wait_physics_frames(90)
	assert_eq(int(pool.call(&"count_kind", &"projectile_hero")), 0, "luz do tiro apaga depois do impacto")
	assert_eq(int(pool.call(&"get_active_count")), 0, "tudo apagado depois de um tempo")


func test_kiting_tiros_inimigos_levam_luz() -> void:
	for kind: String in ["kiting_shot", "kiting_stun"]:
		var ctx: Dictionary = {}
		var m: Node = await start_kind(kind, ctx)
		if m == null or not need_method(m, "get_dynamic_lights"):
			return
		var pool: Node = m.call(&"get_dynamic_lights") as Node
		var vfx: Node3D = await wait_vfx(m, TEAM_ENEMY, kind)
		if vfx == null:
			return
		await wait_physics_frames(1)
		assert_gte(int(pool.call(&"count_kind", &"projectile_enemy")), 1, "%s: luz do tiro inimigo" % kind)
		var l: OmniLight3D = pool.call(&"light_for", &"projectile_enemy") as OmniLight3D
		if l != null:
			assert_lt(xz(l.global_position).distance_to(xz(vfx.global_position)), 1.5, "%s: acompanha" % kind)
		m.queue_free()
		await wait_physics_frames(2)
