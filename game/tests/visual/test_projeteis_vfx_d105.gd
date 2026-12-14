extends "res://tests/_support/projeteis_vfx.gd"
## D-073 + D-105: a gosma do Gosmento tem nucleo emissivo e rastro como os outros projeteis;
## o projetil atordoante tem cor propria, distinta do tiro de fogo do atirador (leitura:
## "esse atordoa"). Contrato: tests/CONTRATO_monstros_escudo.md.

## Distancia RGB minima entre o nucleo do atordoante e o do tiro de fogo.
const STUN_VS_FIRE_MIN_RGB: float = 0.25


func before_each() -> void:
	super()
	Log.clear_buffer()


func _core_color(kind: String) -> Color:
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


func test_gosma_tem_nucleo_e_rastro() -> void:
	await _core_color("kiting_goo")


func test_atordoante_tem_cor_distinta_do_tiro_de_fogo() -> void:
	var stun: Color = await _core_color("kiting_stun")
	var fire: Color = await _core_color("kiting_shot")
	var d: float = Vector3(stun.r - fire.r, stun.g - fire.g, stun.b - fire.b).length()
	assert_gte(d, STUN_VS_FIRE_MIN_RGB,
		"atordoante (%s) diferente do tiro de fogo (%s)" % [stun.to_html(false), fire.to_html(false)])
