extends "res://tests/_support/projeteis_vfx.gd"
## D-073: todo projetil (ataque basico e Q da heroina, tiro do atirador, projetil atordoante e gosma do Kiting,
## D-077 tirou as torres e a D-114 os projeteis do Reflexo) ganha (a) nucleo emissivo, (b) rastro e mantem a cor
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


## D-105: o E do Kiting virou escudo (sem projetil); entram o atordoante e a gosma
## (tests/visual/test_projeteis_vfx_d105.gd tem a gosma e a cor do atordoante).
func test_projetil_atordoante_do_kiting() -> void:
	await _check_kind("kiting_stun")


func test_tiro_do_atirador_do_kiting() -> void:
	await _check_kind("kiting_shot")


## Cor por dono (D-073, paleta D-019): a matiz da emissao do nucleo da heroina fica longe
## da de todo projetil inimigo.
func test_cor_por_dono_heroina_diferente_de_inimigo() -> void:
	var hero: Dictionary = {}
	for kind: String in ["hero_attack", "hero_q"]:
		hero[kind] = await _check_kind(kind)
	var enemy: Dictionary = {}
	for kind: String in ["kiting_shot", "kiting_stun"]:
		enemy[kind] = await _check_kind(kind)
	for h: String in hero:
		for e: String in enemy:
			var hc: Color = hero[h] as Color
			var ec: Color = enemy[e] as Color
			assert_gte(hue_gap_deg(hc, ec), OWNER_MIN_HUE_DEG,
				"cor por dono: %s (%s) x %s (%s)" % [h, hc.to_html(false), e, ec.to_html(false)])


## A paleta tem folga para a regra: agua (heroina) x vermelho/vazio (inimigos), aliado x inimigo.
func test_paleta_permite_cor_por_dono() -> void:
	for c: Color in [Palette.TIME_INIMIGO, Palette.VAZIO_BASE, Palette.VAZIO_ACENTO]:
		assert_gte(hue_gap_deg(Palette.AGUA_BASE, c), OWNER_MIN_HUE_DEG,
			"paleta: agua x %s" % c.to_html(false))
	assert_gte(hue_gap_deg(Palette.TIME_ALIADO, Palette.TIME_INIMIGO), OWNER_MIN_HUE_DEG, "paleta: aliado x inimigo")
