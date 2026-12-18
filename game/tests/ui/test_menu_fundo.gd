extends "res://tests/_support/contract_test.gd"
## D-122: fundo vivo do menu (vinheta 3D do mundo do jogo, no estilo ativo) e painel legivel
## por tras do titulo e dos botoes. Contrato: tests/CONTRATO_menu_d122.md.
## Nada aqui fixa hora do dia nem cores de um estilo: so a Palette ativa e medidas.

const Deco = preload("res://tests/_support/decoracao.gd")

const FUNDO: String = "res://src/ui/menu_fundo.tscn"
const MENU: String = "res://src/ui/menu.tscn"
const HERO_MODEL: String = "res://assets/models/heroina.glb"
const MAX_DRAWS: int = 120
const MAX_TRIS: int = 60000
const MAX_ORBIT_SPEED: float = 0.15
const MIN_PROPS: int = 20
const MIN_FIREFLIES: int = 12
const MAX_FIREFLIES: int = 64
const MAX_HERO_DIST: float = 15.0
const API: PackedStringArray = [
	"get_camera", "get_center", "get_orbit_speed", "advance", "get_hero", "get_hero_animation",
	"get_firefly_count", "get_prop_count", "get_layout_signature",
]


func _fundo() -> Node3D:
	var packed: PackedScene = need_scene(FUNDO)
	if packed == null:
		return null
	var n: Node = packed.instantiate()
	if not (n is Node3D):
		fail_test("contrato: a raiz de menu_fundo.tscn deve ser Node3D")
		n.free()
		return null
	for m: String in API:
		if not need_method(n, m):
			n.free()
			return null
	add_child_autofree(n)
	return n as Node3D


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# --- a vinheta ----------------------------------------------------------------------

func test_vinheta_tem_conteudo_vivo() -> void:
	var f: Node3D = _fundo()
	if f == null:
		return
	await wait_physics_frames(3)
	assert_not_null(f.call(&"get_camera"), "tem camera")
	assert_gte(int(f.call(&"get_prop_count")), MIN_PROPS, "pecas de cenario")
	var ff: int = int(f.call(&"get_firefly_count"))
	assert_true(ff >= MIN_FIREFLIES and ff <= MAX_FIREFLIES, "vaga-lumes entre %d e %d (%d)" % [MIN_FIREFLIES, MAX_FIREFLIES, ff])
	assert_gt(f.find_children("*", "DirectionalLight3D", true, false).size(), 0, "tem luz direcional")
	var envs: Array[Node] = f.find_children("*", "WorldEnvironment", true, false)
	assert_gt(envs.size(), 0, "tem WorldEnvironment")
	if not envs.is_empty():
		assert_not_null((envs[0] as WorldEnvironment).environment, "com Environment")


func test_heroina_parada_ou_andando_devagar() -> void:
	var f: Node3D = _fundo()
	if f == null:
		return
	await wait_physics_frames(3)
	var hero: Node3D = f.call(&"get_hero") as Node3D
	assert_not_null(hero, "get_hero()")
	if hero == null:
		return
	var model: Node = hero if hero.scene_file_path == HERO_MODEL else null
	if model == null:
		for n: Node in hero.find_children("*", "Node3D", true, false):
			if n.scene_file_path == HERO_MODEL:
				model = n
				break
	assert_not_null(model, "a heroina usa %s" % HERO_MODEL)
	var anim: StringName = f.call(&"get_hero_animation") as StringName
	assert_true(anim == &"idle" or anim == &"walk", "animacao idle ou walk (%s)" % anim)
	var aps: Array[Node] = hero.find_children("*", "AnimationPlayer", true, false)
	assert_gt(aps.size(), 0, "tem AnimationPlayer")
	if not aps.is_empty():
		var ap: AnimationPlayer = aps[0] as AnimationPlayer
		assert_true(ap.has_animation(anim), "o AnimationPlayer tem o clipe %s" % anim)
		assert_true(ap.is_playing(), "o clipe esta tocando")
	var center: Vector3 = f.call(&"get_center")
	assert_lte(_flat(hero.global_position).distance_to(_flat(center)), MAX_HERO_DIST, "a heroina esta perto do centro")


func test_orbita_lenta_olhando_para_o_centro() -> void:
	var f: Node3D = _fundo()
	if f == null:
		return
	await get_tree().process_frame
	var cam: Camera3D = f.call(&"get_camera") as Camera3D
	if cam == null:
		fail_test("contrato: get_camera() devolveu null")
		return
	var speed: float = float(f.call(&"get_orbit_speed"))
	assert_true(speed > 0.005 and speed <= MAX_ORBIT_SPEED, "orbita lenta: %.3f rad/s em (0,005; %.2f]" % [speed, MAX_ORBIT_SPEED])
	var center: Vector3 = f.call(&"get_center")
	var p0: Vector3 = cam.global_position
	var r0: float = _flat(p0).distance_to(_flat(center))
	f.call(&"advance", 5.0)
	var p1: Vector3 = cam.global_position
	assert_gt(p0.distance_to(p1), 0.05, "a camera se move")
	assert_almost_eq(_flat(p1).distance_to(_flat(center)), r0, 0.03, "raio da orbita constante")
	assert_almost_eq(p1.y, p0.y, 0.01, "altura constante")
	var a0: float = (_flat(p0) - _flat(center)).angle()
	var a1: float = (_flat(p1) - _flat(center)).angle()
	var da: float = absf(wrapf(a1 - a0, -PI, PI))
	assert_lte(da, MAX_ORBIT_SPEED * 5.0 + 0.01, "em 5 s gira no maximo %.2f rad (girou %.3f)" % [MAX_ORBIT_SPEED * 5.0, da])
	var aim: Vector3 = (center - p1).normalized()
	assert_gte((-cam.global_transform.basis.z).dot(aim), 0.85, "a camera olha para o centro")


func test_layout_fixo_entre_instancias() -> void:
	var a: Node3D = _fundo()
	var b: Node3D = _fundo()
	if a == null or b == null:
		return
	await get_tree().process_frame
	assert_eq(int(a.call(&"get_layout_signature")), int(b.call(&"get_layout_signature")), "duas instancias, mesmo layout")
	assert_eq(int(a.call(&"get_prop_count")), int(b.call(&"get_prop_count")), "mesma contagem de pecas")
	var sig: int = int(a.call(&"get_layout_signature"))
	a.call(&"advance", 30.0)
	assert_eq(int(a.call(&"get_layout_signature")), sig, "a orbita nao mexe no layout")


func test_orcamento_leve() -> void:
	var f: Node3D = _fundo()
	if f == null:
		return
	await wait_physics_frames(3)
	assert_lte(Deco.draws(f), MAX_DRAWS, "draw calls estimados <= %d" % MAX_DRAWS)
	assert_lte(Deco.triangle_count(f), MAX_TRIS, "triangulos <= %d" % MAX_TRIS)
	assert_eq(f.find_children("*", "CollisionObject3D", true, false).size(), 0, "sem colisao (e so um fundo)")


func test_sem_alocacao_por_quadro() -> void:
	var f: Node3D = _fundo()
	if f == null:
		return
	await wait_physics_frames(10)
	for i: int in 20:
		f.call(&"advance", 1.0 / 60.0)
	var objs: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for i: int in 300:
		f.call(&"advance", 1.0 / 60.0)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_COUNT)), objs, "300 passos de advance() nao criam objetos")
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), nodes, "300 passos de advance() nao criam nos")
	var n0: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	await wait_physics_frames(30)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), n0, "30 quadros reais nao mudam o numero de nos")


# --- dentro do menu -----------------------------------------------------------------

func _menu() -> Node:
	var packed: PackedScene = need_scene(MENU)
	if packed == null:
		return null
	var m: Node = packed.instantiate()
	if need_prop(m, "auto_navigate"):
		m.set("auto_navigate", false)
	add_child_autofree(m)
	for meth: String in ["get_background", "get_content_panel"]:
		if not need_method(m, meth):
			return null
	return m


func test_menu_tem_o_fundo_vivo() -> void:
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(2)
	var bg: Node = m.call(&"get_background") as Node
	assert_not_null(bg, "get_background()")
	if bg != null:
		assert_eq(bg.scene_file_path, FUNDO, "o fundo e a cena menu_fundo.tscn")
		assert_true(m.is_ancestor_of(bg), "esta dentro do menu")
	for c: Node in m.get_children():
		if c is ColorRect:
			assert_lt((c as ColorRect).color.a, 0.99, "o menu nao tem mais fundo opaco de tela cheia por cima da cena 3D")


## D-145 (menu moderno, aprovado em 2026-12-18) substitui a regra da D-122 de "painel com alfa
## 0,8 a 0,97 atras do titulo e de todos os botoes": o painel de escolhas passa a ser musgo a ~70%,
## o titulo e os botoes secundarios ficam sobre a cena com sombra ou fundo escuro proprio.
## A legibilidade do menu agora e travada em tests/ui/test_menu_d145.gd
## (test_textos_legiveis_no_painel_e_sobre_a_cena e test_painel_de_escolhas_musgo_translucido_com_cantos_suaves).
