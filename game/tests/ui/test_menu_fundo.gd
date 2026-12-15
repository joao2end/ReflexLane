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
const PANEL_ALPHA_MIN: float = 0.8
const PANEL_ALPHA_MAX: float = 0.97
const CONTRAST_TEXT: float = 4.5
const CONTRAST_MUTED: float = 3.0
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


func _collect_labels(n: Node, out: Array[Label]) -> void:
	if n is Label and n.is_visible_in_tree():
		out.append(n as Label)
	for c: Node in n.get_children():
		_collect_labels(c, out)


func _collect_buttons(n: Node, out: Array[Button]) -> void:
	if n is Button and n.is_visible_in_tree():
		out.append(n as Button)
	for c: Node in n.get_children():
		_collect_buttons(c, out)


func _lum(c: Color) -> float:
	var out: Array[float] = []
	for v: float in [c.r, c.g, c.b]:
		out.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * out[0] + 0.7152 * out[1] + 0.0722 * out[2]


func _contrast(a: Color, b: Color) -> float:
	var la: float = _lum(a)
	var lb: float = _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func test_titulo_e_botoes_legiveis_sobre_o_fundo() -> void:
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(3)
	var panel: PanelContainer = m.call(&"get_content_panel") as PanelContainer
	assert_not_null(panel, "get_content_panel() e um PanelContainer")
	if panel == null:
		return
	var sb: StyleBox = panel.get_theme_stylebox(&"panel")
	assert_true(sb is StyleBoxFlat, "o painel usa StyleBoxFlat")
	if not (sb is StyleBoxFlat):
		return
	var bg: Color = (sb as StyleBoxFlat).bg_color
	assert_true(bg.a >= PANEL_ALPHA_MIN and bg.a <= PANEL_ALPHA_MAX,
		"alfa do painel em [%.2f, %.2f] (%.2f)" % [PANEL_ALPHA_MIN, PANEL_ALPHA_MAX, bg.a])
	var rect: Rect2 = panel.get_global_rect().grow(1.0)
	var buttons: Array[Button] = []
	_collect_buttons(m, buttons)
	assert_gt(buttons.size(), 4, "botoes visiveis do menu")
	for b: Button in buttons:
		assert_true(rect.encloses(b.get_global_rect()), "o painel cobre o botao \"%s\"" % b.text)
	var labels: Array[Label] = []
	_collect_labels(m, labels)
	var title: Label = null
	for l: Label in labels:
		if l.text.strip_edges().to_upper() == "REFLEX LANE":
			title = l
	assert_not_null(title, "o titulo REFLEX LANE esta visivel")
	if title != null:
		assert_true(rect.encloses(title.get_global_rect()), "o painel cobre o titulo")
	# pior caso: fundo 3D branco ou preto por tras do painel
	for behind: Color in [Color.WHITE, Color.BLACK]:
		var comp: Color = behind.lerp(Color(bg.r, bg.g, bg.b), bg.a)
		for l: Label in labels:
			if l.text.strip_edges() == "" or not rect.encloses(l.get_global_rect()):
				continue
			var fc: Color = l.get_theme_color(&"font_color")
			var eff: Color = comp.lerp(Color(fc.r, fc.g, fc.b), fc.a)
			var need: float = CONTRAST_TEXT if fc.a >= 0.99 else CONTRAST_MUTED
			if l.get_theme_font_size(&"font_size") >= 48 and fc.a >= 0.99:
				need = CONTRAST_MUTED  # texto grande (titulo): 3,0 como no WCAG
			assert_gte(_contrast(eff, comp), need, "contraste de \"%s\" com fundo %s por tras" % [l.text.left(24), behind])
