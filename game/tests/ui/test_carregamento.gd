extends "res://tests/_support/contract_test.gd"
## D-122: tela de carregamento entre o menu/montagem/"Jogar de novo" e a partida Kiting.
## Contrato: tests/CONTRATO_menu_d122.md. Nenhuma cor do estilo e fixa aqui: tudo vem da Palette ativa.

const CARREGAMENTO: String = "res://src/ui/carregamento.tscn"
const FLOW: String = "res://src/ui/flow.gd"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const MENU: String = "res://src/ui/menu.tscn"
const DICAS: String = "res://data/dicas_carregamento.tres"
const SEED: int = 4242
## Quadro mais longo aceito durante o carregamento (ms de parede).
const FRAME_BUDGET_MS: float = 50.0
const STEP_BUDGET_MS: float = 40.0
const MAX_FRAMES: int = 4000
const MIN_STAGES: int = 4


# --- apoio --------------------------------------------------------------------

func _mode() -> Node:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return null
	var m: Node = flow.call(&"build_mode", "kiting", "bronze", {"map_seed": SEED, "submode": "misto"}) as Node
	if m == null:
		fail_test("contrato: Flow.build_mode(kiting) devolveu null")
	return m


func _screen(mode: Node) -> Node:
	var packed: PackedScene = need_scene(CARREGAMENTO)
	if packed == null:
		return null
	var s: Node = packed.instantiate()
	if not s.has_signal(&"scene_requested"):
		fail_test("contrato: carregamento.tscn nao tem o sinal scene_requested")
		s.free()
		return null
	for meth: String in ["setup", "get_target", "get_progress_bar", "get_progress", "is_done", "get_tip_label", "get_tip_text"]:
		if not need_method(s, meth):
			s.free()
			return null
	if not need_prop(s, "auto_navigate"):
		s.free()
		return null
	s.set("auto_navigate", false)
	s.call(&"setup", mode)
	return s


func _need_mode_api(m: Node) -> bool:
	for meth: String in ["prepare_step", "get_prepare_progress", "is_prepared", "get_prepare_stage_names",
			"get_world_generation_count", "get_terrain_map", "get_map_seed"]:
		if not need_method(m, meth):
			return false
	return true


func _lum(c: Color) -> float:
	var out: Array[float] = []
	for v: float in [c.r, c.g, c.b]:
		out.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * out[0] + 0.7152 * out[1] + 0.0722 * out[2]


func _contrast(a: Color, b: Color) -> float:
	var la: float = _lum(a)
	var lb: float = _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _in_palette(c: Color) -> bool:
	for k: Variant in Palette.ALL:
		var p: Color = Palette.ALL[k]
		if absf(p.r - c.r) + absf(p.g - c.g) + absf(p.b - c.b) <= Palette.TOLERANCE * 3.0:
			return true
	return false


# --- dados --------------------------------------------------------------------

func test_dicas_em_dados() -> void:
	if not ResourceLoader.exists(DICAS):
		fail_test("contrato: falta %s" % DICAS)
		return
	var r: Resource = load(DICAS)
	if r == null or not need_prop(r, "tips"):
		return
	var tips: Array = r.get("tips")
	assert_gte(tips.size(), 8, "pelo menos 8 dicas")
	var seen: Dictionary = {}
	for t: Variant in tips:
		var s: String = str(t)
		assert_true(s.length() >= 12 and s.length() <= 140, "dica com 12 a 140 caracteres: \"%s\"" % s)
		assert_false(seen.has(s), "dica repetida: \"%s\"" % s)
		seen[s] = true


# --- API do modo ----------------------------------------------------------------

func test_modo_prepara_o_mundo_em_etapas_curtas() -> void:
	var m: Node = _mode()
	if m == null:
		return
	autofree(m)
	if not _need_mode_api(m):
		return
	assert_false(bool(m.call(&"is_prepared")), "antes das etapas o modo nao esta pronto")
	assert_almost_eq(float(m.call(&"get_prepare_progress")), 0.0, 0.0001, "progresso inicial 0")
	var names: Array = m.call(&"get_prepare_stage_names")
	assert_gte(names.size(), MIN_STAGES, "pelo menos %d etapas reais" % MIN_STAGES)
	var uniq: Dictionary = {}
	for n: Variant in names:
		uniq[str(n)] = true
	assert_eq(uniq.size(), names.size(), "nomes de etapa unicos")
	var last: float = 0.0
	var worst_ms: float = 0.0
	var distinct: Dictionary = {}
	var frames: int = 0
	var more: bool = true
	while more and frames < MAX_FRAMES:
		var t0: int = Time.get_ticks_usec()
		more = bool(m.call(&"prepare_step"))
		worst_ms = maxf(worst_ms, float(Time.get_ticks_usec() - t0) / 1000.0)
		var p: float = float(m.call(&"get_prepare_progress"))
		assert_gte(p, last - 0.00001, "o progresso nunca desce")
		if more:
			assert_lt(p, 1.0, "1.0 so quando pronto")
			assert_false(bool(m.call(&"is_prepared")), "ainda nao pronto enquanto ha etapas")
		last = p
		distinct[snappedf(p, 0.001)] = true
		frames += 1
		await get_tree().process_frame
	assert_false(more, "terminou dentro de %d quadros" % MAX_FRAMES)
	assert_true(bool(m.call(&"is_prepared")), "pronto no fim")
	assert_almost_eq(float(m.call(&"get_prepare_progress")), 1.0, 0.0001, "progresso final 1.0")
	assert_gte(distinct.size(), MIN_STAGES, "o progresso passa por varios valores (etapas reais)")
	assert_lte(worst_ms, STEP_BUDGET_MS, "cada prepare_step() <= %d ms (pior %.1f ms)" % [int(STEP_BUDGET_MS), worst_ms])
	assert_not_null(m.call(&"get_terrain_map"), "o mapa ja existe fora da arvore")
	assert_false(bool(m.call(&"prepare_step")), "depois de pronto prepare_step() nao faz nada")
	assert_eq(int(m.call(&"get_world_generation_count")), 1, "mundo gerado uma vez")


func test_modo_sem_preparo_gera_sozinho_no_ready() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "bronze", "map_seed": SEED})
	if m == null:
		return
	await wait_physics_frames(2)
	if need_method(m, "get_world_generation_count"):
		assert_eq(int(m.call(&"get_world_generation_count")), 1, "sem carregamento previo o _ready gera uma vez")


# --- a tela ---------------------------------------------------------------------

func test_carregamento_completo_barra_quadros_e_entrega() -> void:
	var m: Node = _mode()
	if m == null:
		return
	autofree(m)
	if not _need_mode_api(m):
		return
	var s: Node = _screen(m)
	if s == null:
		return
	var got: Array[Node] = []
	s.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	var bar: ProgressBar = s.call(&"get_progress_bar") as ProgressBar
	assert_not_null(bar, "get_progress_bar() devolve a ProgressBar")
	assert_eq(s.call(&"get_target"), m, "get_target() e o modo recebido")
	var t0: int = Time.get_ticks_usec()
	add_child_autofree(s)
	var worst_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if bar != null:
		assert_almost_eq(bar.min_value, 0.0, 0.0001, "barra min 0")
		assert_almost_eq(bar.max_value, 100.0, 0.0001, "barra max 100")
		assert_lt(bar.value, 100.0, "a barra nao comeca cheia")
	assert_false(m.is_inside_tree(), "o modo fica fora da arvore durante o carregamento")
	var last: float = 0.0
	var values: Dictionary = {}
	var frames: int = 0
	var prev: int = Time.get_ticks_usec()
	while got.is_empty() and frames < MAX_FRAMES:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = float(now - prev) / 1000.0
		prev = now
		if got.is_empty():
			worst_ms = maxf(worst_ms, ms)  # o quadro da entrega (_ready do modo) nao conta
			# D-160: depois de gerado (is_prepared), o modo pode entrar na arvore ATRAS da tela para
			# aquecer os pipelines antes de ser mostrado; enquanto gera o mundo, fica fora (D-122).
			if not bool(m.call(&"is_prepared")):
				assert_false(m.is_inside_tree(), "o modo segue fora da arvore enquanto gera o mundo")
		if bar != null:
			assert_gte(bar.value, last - 0.0001, "a barra nunca desce")
			last = bar.value
			values[snappedf(bar.value, 0.5)] = true
		frames += 1
	assert_eq(got.size(), 1, "scene_requested emitido uma vez ao terminar")
	assert_lte(worst_ms, FRAME_BUDGET_MS, "nenhum quadro do carregamento passa de %d ms (pior %.1f ms)" % [int(FRAME_BUDGET_MS), worst_ms])
	assert_gte(values.size(), MIN_STAGES, "a barra mostra varios valores (progresso real, nao salto)")
	if bar != null:
		assert_almost_eq(bar.value, 100.0, 0.0001, "a barra termina em 100%")
	assert_true(bool(s.call(&"is_done")), "is_done() no fim")
	assert_almost_eq(float(s.call(&"get_progress")), 1.0, 0.0001, "get_progress() 1.0")
	if got.size() != 1:
		return
	assert_eq(got[0], m, "entrega o mesmo no do modo (nao um novo)")
	assert_true(bool(m.call(&"is_prepared")), "o modo chega pronto")
	var map_before: Object = m.call(&"get_terrain_map") as Object
	if m.get_parent() != null:  # D-160: aquecido atras da tela, so troca de pai
		m.get_parent().remove_child(m)
	add_child(m)  # o que Flow.go_to faz; autofree ja cuida dele
	await wait_physics_frames(3)
	assert_eq(int(m.call(&"get_world_generation_count")), 1, "o modo nao regenera o mundo")
	assert_eq(int(m.call(&"get_map_seed")), SEED, "a semente pedida foi a usada")
	assert_eq(m.call(&"get_terrain_map"), map_before, "o mapa e o gerado durante o carregamento")


func test_dica_vem_dos_dados() -> void:
	var m: Node = _mode()
	if m == null:
		return
	autofree(m)
	var s: Node = _screen(m)
	if s == null or not ResourceLoader.exists(DICAS):
		fail_test("contrato: falta a tela ou %s" % DICAS)
		return
	add_child_autofree(s)
	var tips: Array = (load(DICAS) as Resource).get("tips")
	var text: String = str(s.call(&"get_tip_text"))
	assert_true(tips.has(text), "a dica mostrada esta nos dados: \"%s\"" % text)
	var label: Label = s.call(&"get_tip_label") as Label
	assert_not_null(label)
	if label != null:
		assert_true(label.is_visible_in_tree(), "a dica esta visivel")
		assert_true(label.text.contains(text), "o Label mostra a dica")


func test_cores_da_palette_e_contraste() -> void:
	var m: Node = _mode()
	if m == null:
		return
	autofree(m)
	var s: Node = _screen(m)
	if s == null:
		return
	add_child_autofree(s)
	await get_tree().process_frame
	var bg: Color = Color(-1, -1, -1)
	var bad: Array[String] = []
	var rects: Array[Node] = s.find_children("*", "ColorRect", true, false)
	for n: Node in rects:
		var r: ColorRect = n as ColorRect
		if not _in_palette(r.color):
			bad.append("ColorRect %s" % r.color)
		if r.anchor_left == 0.0 and r.anchor_top == 0.0 and r.anchor_right == 1.0 and r.anchor_bottom == 1.0 and r.color.a >= 0.99:
			bg = r.color
	assert_true(bg.r >= 0.0, "ha um ColorRect opaco de tela cheia como fundo")
	for n: Node in s.find_children("*", "Label", true, false):
		var l: Label = n as Label
		var fc: Color = l.get_theme_color(&"font_color")
		if l.text.strip_edges() != "" and not _in_palette(fc):
			bad.append("Label \"%s\" cor %s" % [l.text.left(20), fc])
		if bg.r >= 0.0 and l.text.strip_edges() != "":
			var need: float = 3.0 if l.get_theme_font_size(&"font_size") >= 48 else 4.5
			if l == s.call(&"get_tip_label"):
				need = 4.5
			if fc.a >= 0.99:
				assert_gte(_contrast(fc, bg), need, "contraste de \"%s\" contra o fundo" % l.text.left(20))
	var bar: ProgressBar = s.call(&"get_progress_bar") as ProgressBar
	if bar != null:
		for key: String in ["background", "fill"]:
			var sb: StyleBox = bar.get_theme_stylebox(key)
			if sb is StyleBoxFlat:
				if not _in_palette((sb as StyleBoxFlat).bg_color):
					bad.append("barra %s %s" % [key, (sb as StyleBoxFlat).bg_color])
			else:
				bad.append("barra sem StyleBoxFlat em %s" % key)
	assert_true(bad.is_empty(), "cores fora da Palette ativa: %s" % ", ".join(bad))


# --- ligacao com o Flow -----------------------------------------------------------

func test_flow_embrulha_so_partidas() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	for meth: String in ["needs_loading", "wrap_for_loading"]:
		if not flow.has_method(meth):
			fail_test("contrato: Flow.%s() nao existe" % meth)
			return
	var m: Node = _mode()
	if m == null:
		return
	autofree(m)
	assert_true(bool(flow.call(&"needs_loading", m)), "a partida Kiting precisa de carregamento")
	var menu: Node = (need_scene(MENU)).instantiate()
	autofree(menu)
	assert_false(bool(flow.call(&"needs_loading", menu)), "o menu nao precisa")
	assert_false(bool(flow.call(&"needs_loading", null)), "null nao precisa")
	assert_eq(flow.call(&"wrap_for_loading", menu), menu, "o menu passa direto")
	var w: Node = flow.call(&"wrap_for_loading", m) as Node
	if w == null:
		fail_test("contrato: wrap_for_loading(modo) devolveu null")
		return
	autofree(w)
	assert_eq(w.scene_file_path, CARREGAMENTO, "o modo vem embrulhado pela tela de carregamento")
	if need_method(w, "get_target"):
		assert_eq(w.call(&"get_target"), m, "a tela segura o mesmo modo")


func test_liberar_a_tela_libera_o_modo() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var s: Node = _screen(m)
	if s == null:
		m.free()
		return
	add_child(s)
	await get_tree().process_frame
	s.queue_free()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(m), "o modo nao entregue e liberado junto com a tela")


func test_go_to_mostra_o_carregamento_antes_da_partida() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	var m: Node = _mode()
	if m == null:
		return
	var tree: SceneTree = get_tree()
	var prev: Node = tree.current_scene
	var from: Node = Node.new()
	add_child_autofree(from)
	flow.call(&"go_to", from, m)
	await wait_physics_frames(2)
	var cur: Node = tree.current_scene
	var ok: bool = cur != null and cur.scene_file_path == CARREGAMENTO
	assert_true(ok, "go_to(modo) troca para a tela de carregamento, nao direto para a partida")
	assert_false(m.is_inside_tree() and not ok, "o modo nao entrou na arvore antes do carregamento")
	# limpeza: devolve a cena atual e libera o que o go_to criou
	tree.current_scene = prev
	if cur != null and is_instance_valid(cur) and cur != prev:
		cur.queue_free()
	await wait_physics_frames(3)
	if is_instance_valid(m) and m.get_parent() == null:
		m.free()
