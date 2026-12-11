extends "res://tests/_support/projeteis_vfx.gd"
## D-073: todo projetil (ataque basico, Q e E da heroina, tiro do atirador do Kiting, tiros
## das torres, projeteis do Reflexo) ganha (a) nucleo emissivo, (b) rastro e mantem a cor
## por dono legivel (heroina != inimigo). Contrato: tests/CONTRATO_projeteis_vfx.md.
## O impacto, o pool, o reuso do rastro e o pre-aquecimento ficam em
## test_projeteis_impacto.gd, test_projeteis_pool.gd e perf/test_projeteis_preaquecimento.gd.


func before_each() -> void:
	super()
	Log.clear_buffer()


## Dispara um projetil do tipo, espera ele voar TRAIL_GROW_FRAMES e confere nucleo e rastro.
func _check_kind(kind: String) -> Color:
	var ctx: Dictionary = {}
	var m: Node = await start_kind(kind, ctx)
	if m == null:
		return Color.BLACK
	var v: Node3D = await wait_vfx(m, str(ctx["team"]), kind)
	if v == null:
		return Color.BLACK
	await wait_physics_frames(TRAIL_GROW_FRAMES)
	if not is_instance_valid(v) or not v.is_visible_in_tree():
		fail_test("%s: o visual sumiu antes de %d frames de voo" % [kind, TRAIL_GROW_FRAMES])
		return Color.BLACK
	var col: Color = check_core_and_trail(v, kind)
	m.queue_free()
	await wait_physics_frames(1)
	return col


func test_ataque_basico_da_heroina() -> void:
	await _check_kind("hero_attack")


func test_ataque_fortalecido_pelo_q() -> void:
	await _check_kind("hero_q")


func test_lanca_da_mare_e() -> void:
	await _check_kind("hero_e")


func test_tiro_do_atirador_do_kiting() -> void:
	await _check_kind("kiting_shot")


func test_tiro_da_torre_inimiga() -> void:
	await _check_kind("tower_enemy")


func test_tiro_da_torre_aliada() -> void:
	await _check_kind("tower_ally")


func test_reflexo_skillshot() -> void:
	await _check_kind("reflexo_skillshot")


## Leque: cada dardo em voo tem o seu visual (um por dardo).
func test_reflexo_leque_um_visual_por_dardo() -> void:
	var ctx: Dictionary = {}
	var m: Node = await start_kind("reflexo_leque", ctx)
	if m == null:
		return
	var v: Node3D = await wait_vfx(m, TEAM_ENEMY, "reflexo_leque")
	if v == null:
		return
	await wait_physics_frames(TRAIL_GROW_FRAMES)
	var all: Array[Node3D] = vfx_in(m, TEAM_ENEMY)
	var params: Resource = m.call(&"get_params") as Resource if m.has_method(&"get_params") else null
	var count: int = int(params.get("leque_count")) if params != null else 3
	assert_eq(all.size(), count, "leque: um visual por dardo em voo (leque_count)")
	for d: Node3D in all:
		check_core_and_trail(d, "reflexo_leque")


func test_reflexo_orbe() -> void:
	await _check_kind("reflexo_orbe")


func test_reflexo_bolha() -> void:
	await _check_kind("reflexo_bolha")


## Cor por dono (D-073, paleta D-019): a matiz da emissao do nucleo da heroina fica longe
## da de todo projetil inimigo, e a torre aliada longe da inimiga.
## A Bolha de Lentidao fica de fora: hoje e agua/ciano de proposito (ver Duvidas no contrato).
func test_cor_por_dono_heroina_diferente_de_inimigo() -> void:
	var hero: Dictionary = {}
	for kind: String in ["hero_attack", "hero_q", "hero_e"]:
		hero[kind] = await _check_kind(kind)
	var enemy: Dictionary = {}
	for kind: String in ["kiting_shot", "tower_enemy", "reflexo_skillshot", "reflexo_leque", "reflexo_orbe"]:
		enemy[kind] = await _check_kind(kind)
	var ally: Color = await _check_kind("tower_ally")
	for h: String in hero:
		for e: String in enemy:
			var hc: Color = hero[h] as Color
			var ec: Color = enemy[e] as Color
			assert_gte(hue_gap_deg(hc, ec), OWNER_MIN_HUE_DEG,
				"cor por dono: %s (%s) x %s (%s)" % [h, hc.to_html(false), e, ec.to_html(false)])
	var te: Color = enemy["tower_enemy"] as Color
	assert_gte(hue_gap_deg(ally, te), OWNER_MIN_HUE_DEG,
		"cor por dono: torre aliada (%s) x torre inimiga (%s)" % [ally.to_html(false), te.to_html(false)])


## A paleta tem folga para a regra: agua (heroina) x vermelho/vazio (inimigos), aliado x inimigo.
func test_paleta_permite_cor_por_dono() -> void:
	for c: Color in [Palette.TIME_INIMIGO, Palette.VAZIO_BASE, Palette.VAZIO_ACENTO]:
		assert_gte(hue_gap_deg(Palette.AGUA_BASE, c), OWNER_MIN_HUE_DEG,
			"paleta: agua x %s" % c.to_html(false))
	assert_gte(hue_gap_deg(Palette.TIME_ALIADO, Palette.TIME_INIMIGO), OWNER_MIN_HUE_DEG, "paleta: aliado x inimigo")
