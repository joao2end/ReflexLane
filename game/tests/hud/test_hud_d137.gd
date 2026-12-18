extends "res://tests/_support/contract_test.gd"
## D-137: HUD da partida mais moderno e limpo, na estética do estilo A (prévia aprovada pelo
## usuário em 2026-12-18, versão com os ícones verdes da heroína; branch d137/hud-previa, fbe5776).
## Trava o que se vê no HUD do jogo REAL (cena do modo Kiting), não a prévia:
##  - paleta em dados (game/data/hud_tema.tres) e nos nós: painéis musgo translúcidos com contorno
##    terra e cantos arredondados, texto creme, slots redondos musgo, anel de "pronto" creme,
##    ícones das habilidades em tons de verde, sem neon nem ciano/roxo saturado;
##  - topo só com o essencial (fase, tempo, nível) e a barra do chefe integrada no mesmo painel;
##  - dock embaixo no centro com a vida da heroína e a barra compacta (recarga em varredura);
##  - arma num painel pequeno no canto de baixo à esquerda; dica de controles some depois do início;
##  - tudo cabe e nada se sobrepõe em 1280x720 e 1920x1080.
## Contrato: tests/CONTRATO_hud_d137.md.

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const THEME_DATA: String = "res://data/hud_tema.tres"
const ICONS_DATA: String = "res://data/icones_habilidades.tres"
const PICKUPS_DATA: String = "res://data/coletaveis_kiting.tres"
const H := preload("res://tests/_support/hud_d137.gd")
const CHEFE := preload("res://tests/_support/chefe_d134.gd")

const MAP_SEED: int = 1001
const PHASE: int = 2
const LEVEL: String = "medio"
const SLOT_IDS: Dictionary = {
	"q": "deslize", "w": "correnteza", "e": "escudo_mare", "r": "hora_cheia", "d": "flash", "f": "curar",
}
## Nós do contrato (procurados por nome dentro do modo).
const TOP: String = "HudTopo"
const DOCK: String = "HudDock"
const WEAPON: String = "HudArma"
const HP_BAR: String = "VidaHeroina"
const HINT: String = "ControlsHint"

## Painel: alfa do musgo (0.70 na prévia) e raio mínimo dos cantos (px lógicos a 1080).
const PANEL_ALPHA_MIN: float = 0.62
const PANEL_ALPHA_MAX: float = 0.78
const MIN_CORNER: int = 8
## Slot: fundo musgo quase opaco; lado (fração da altura da tela): prévia 54 px a 720 = 0.075.
const SLOT_ALPHA_MIN: float = 0.85
const SLOT_MIN_FRAC: float = 0.059
const SLOT_MAX_FRAC: float = 0.093
const RING_MIN_WIDTH: int = 2
const RING_MIN_ALPHA: float = 0.75
## Barra compacta: o dock ocupa no máximo esta fração da largura (prévia: 0.32; hoje: ~0.5).
const DOCK_MAX_W_FRAC: float = 0.40
## Topo sem chefe: pílula curta.
const TOP_MAX_W_FRAC: float = 0.45
## Centro horizontal (fração da largura) e margens (fração da altura).
const CENTER_TOL_FRAC: float = 0.02
const TOP_MAX_Y_FRAC: float = 0.05
const BOTTOM_MAX_GAP_FRAC: float = 0.06
## Ícone verde: fração dos pixels opacos perto da rampa, faixa de luminância (detalhe interno)
## e semelhança da silhueta com o ícone dos dados (D-121).
const GREEN_MIN_FRAC: float = 0.90
const GREEN_MIN_SPAN: float = 0.25
const SILHOUETTE_MIN: float = 0.90
## Fundo da cena para o contraste (dia claro e noite escura, D-125).
const BG_DAY: Color = Color("#d8e0c0")
const BG_NIGHT: Color = Color("#0a0f14")
const MIN_CONTRAST: float = 4.5
## Dica de controles: some até este tempo de partida.
const HINT_GONE_S: float = 8.0
## Legibilidade (mesma régua do CONTRATO_ui_escala).
const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0)]
const MIN_FONT_SCREEN_PX: float = 12.0
const MIN_SLOT_SCREEN_PX: float = 40.0
const EPS: float = 1.0
## Superfície grande o bastante para contar como "painel" (px lógicos).
const BIG_SURFACE: float = 48.0
const RATIO_EPS: float = 0.03
const LOGICAL: Vector2 = Vector2(1920.0, 1080.0)
## Contraste minimo: texto principal (creme) e texto secundario (creme suave, rotulos pequenos).
const MIN_CONTRAST_SOFT: float = 3.0


# --- apoio ----------------------------------------------------------------------------------

func _step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _cfg(extra: Dictionary = {}) -> Dictionary:
	var c: Dictionary = {"level": LEVEL, "phase": PHASE, "player_pos": [0, 0, 0], "map_seed": MAP_SEED,
		"enemies": [[-10, 0, -10]], "enemies_passive": true}
	c.merge(extra, true)
	return c


## O modo Kiting real montado numa tela logica de 1920x1080 (o tamanho logico do projeto em
## qualquer janela 16:9, stretch canvas_items/expand): a janela headless do GUT e minuscula.
func _mode(extra: Dictionary = {}) -> Node:
	var packed: PackedScene = need_scene(KITING)
	if packed == null:
		return null
	var m: Node = packed.instantiate()
	if not need_method(m, "scenario_setup"):
		m.free()
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	m.call(&"scenario_setup", _cfg(extra))
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(LOGICAL)
	vp.own_world_3d = true
	add_child_autofree(vp)
	vp.add_child(m)
	await _step(3)
	await get_tree().process_frame
	return m


func _node(m: Node, node_name: String) -> Control:
	var c: Control = m.find_child(node_name, true, false) as Control
	if c == null:
		fail_test("contrato D-137: falta o Control '%s' no HUD do modo Kiting" % node_name)
	return c


func _slot(m: Node, s: String) -> Control:
	if not need_method(m, "get_hud"):
		return null
	var h: Node = m.call(&"get_hud") as Node
	if h == null or not need_method(h, "get_slot"):
		return null
	var n: Control = h.call(&"get_slot", s) as Control
	if n == null:
		fail_test("falta o slot %s" % s)
	return n


func _box(c: Control, what: String) -> StyleBoxFlat:
	var sb: StyleBoxFlat = c.get_theme_stylebox(&"panel") as StyleBoxFlat
	if sb == null:
		fail_test("contrato D-137: %s ('%s') sem StyleBoxFlat 'panel' (Panel/PanelContainer)" % [what, c.name])
	return sb


func _labels(root: Node, visible_only: bool = true) -> Array[Label]:
	var out: Array[Label] = []
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "Label", true, false))
	for n: Node in nodes:
		var l: Label = n as Label
		if l == null or l.text.strip_edges() == "":
			continue
		if visible_only and not l.is_visible_in_tree():
			continue
		out.append(l)
	return out


func _text(root: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for l: Label in _labels(root):
		parts.append(l.text)
	return " ".join(parts)


## Todos os Controls visíveis das CanvasLayers do modo (o HUD inteiro na tela).
func _hud_controls(m: Node) -> Array[Control]:
	var out: Array[Control] = []
	for layer: Node in m.find_children("*", "CanvasLayer", true, false):
		if not (layer as CanvasLayer).visible:
			continue
		for n: Node in layer.find_children("*", "Control", true, false):
			var c: Control = n as Control
			if c.is_visible_in_tree():
				out.append(c)
	return out


func _ratio(r: Range) -> float:
	return (r.value - r.min_value) / maxf(r.max_value - r.min_value, 1e-6)


func _range_in(c: Node) -> Range:
	if c is Range:
		return c as Range
	for n: Node in c.find_children("*", "Range", true, false):
		return n as Range
	return null


func _theme() -> Resource:
	if not ResourceLoader.exists(THEME_DATA):
		fail_test("contrato D-137: falta %s (paleta do HUD em dados)" % THEME_DATA)
		return null
	return load(THEME_DATA) as Resource


func _item(id: String) -> Resource:
	var d: Resource = load(PICKUPS_DATA) as Resource
	for it: Resource in d.get(&"items") as Array:
		if str(it.get(&"id")) == id:
			return it
	fail_test("item %s nao encontrado em %s" % [id, PICKUPS_DATA])
	return null


func _assert_panel(c: Control, what: String) -> void:
	var sb: StyleBoxFlat = _box(c, what)
	if sb == null:
		return
	assert_true(H.same_rgb(sb.bg_color, H.MUSGO), "%s: fundo musgo %s (veio %s)" % [what, H.hex(H.MUSGO), H.hex(sb.bg_color)])
	assert_between(sb.bg_color.a, PANEL_ALPHA_MIN, PANEL_ALPHA_MAX, "%s: painel translucido (~0.70)" % what)
	var bw: int = maxi(maxi(sb.border_width_left, sb.border_width_right), maxi(sb.border_width_top, sb.border_width_bottom))
	assert_gte(bw, 1, "%s: contorno fino" % what)
	assert_true(H.same_rgb(sb.border_color, H.TERRA), "%s: contorno terra %s (veio %s)" % [what, H.hex(H.TERRA), H.hex(sb.border_color)])
	assert_false(H.is_neon(sb.border_color), "%s: contorno sem neon" % what)
	for r: int in [sb.corner_radius_top_left, sb.corner_radius_top_right, sb.corner_radius_bottom_left,
			sb.corner_radius_bottom_right]:
		assert_gte(r, MIN_CORNER, "%s: cantos arredondados suaves (>= %d)" % [what, MIN_CORNER])


# === dados ===================================================================================

func test_paleta_do_hud_em_dados() -> void:
	var t: Resource = _theme()
	if t == null:
		return
	var expect: Dictionary = {
		"painel": H.MUSGO, "slot": H.MUSGO_SLOT, "texto": H.CREME, "texto_suave": H.CREME_SUAVE,
		"contorno": H.TERRA, "destaque": H.FOLHA, "sombra": H.SOMBRA, "anel_pronto": H.CREME,
	}
	for prop: String in expect:
		if not need_prop(t, prop):
			return
		var c: Color = t.get(prop) as Color
		assert_true(H.same_rgb(c, expect[prop] as Color, 0.01), "%s = %s (veio %s)" % [prop, H.hex(expect[prop]), H.hex(c)])
	if need_prop(t, "painel_alpha"):
		assert_almost_eq(float(t.get(&"painel_alpha")), H.MUSGO_ALPHA, 0.01, "painel musgo a 70%")
	if need_prop(t, "icone_rampa"):
		var ramp: Array = t.get(&"icone_rampa") as Array
		assert_eq(ramp.size(), H.RAMPA.size(), "rampa dos icones com 4 tons (sombra, base, luz, brilho)")
		for i: int in mini(ramp.size(), H.RAMPA.size()):
			assert_true(H.same_rgb(ramp[i] as Color, H.RAMPA[i], 0.01), "rampa[%d] = %s" % [i, H.hex(H.RAMPA[i])])
	if need_prop(t, "raio_canto"):
		assert_gte(int(t.get(&"raio_canto")), MIN_CORNER, "cantos arredondados suaves")


func test_paleta_legivel_de_dia_e_de_noite() -> void:
	# Texto dos dados sobre o painel dos dados (com o alfa dele) por cima de um chao claro (dia) e
	# escuro (noite, D-125).
	var t: Resource = _theme()
	if t == null:
		return
	for prop: String in ["painel", "painel_alpha", "texto", "texto_suave", "contorno", "destaque", "slot", "icone_rampa"]:
		if not need_prop(t, prop):
			return
	var painel: Color = t.get(&"painel") as Color
	painel.a = float(t.get(&"painel_alpha"))
	for bg: Color in [BG_DAY, BG_NIGHT]:
		var panel: Color = H.over(painel, bg)
		assert_gte(H.contrast(t.get(&"texto") as Color, panel), MIN_CONTRAST, "texto sobre o painel (fundo %s)" % H.hex(bg))
		assert_gte(H.contrast(t.get(&"texto_suave") as Color, panel), MIN_CONTRAST_SOFT,
			"texto suave sobre o painel (fundo %s)" % H.hex(bg))
	var cols: Array = [t.get(&"painel"), t.get(&"slot"), t.get(&"texto"), t.get(&"texto_suave"), t.get(&"contorno"),
		t.get(&"destaque")]
	cols.append_array(t.get(&"icone_rampa") as Array)
	for c: Variant in cols:
		assert_false(H.is_neon(c as Color), "paleta do HUD sem neon (%s)" % H.hex(c as Color))


# === topo ====================================================================================

func test_topo_so_com_fase_tempo_e_nivel() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var top: Control = _node(m, TOP)
	if top == null:
		return
	assert_true(top.is_visible_in_tree(), "topo visivel")
	var txt: String = _text(top)
	var last: int = int((load("res://src/modes/kiting/kiting_run.gd") as GDScript).get_script_constant_map().get("LAST_PHASE", 0))
	assert_string_contains(txt, "Fase %d/%d" % [PHASE, last], false)
	assert_string_contains(txt, Flow.level_name(LEVEL), false)
	var re: RegEx = RegEx.create_from_string("\\b\\d{1,2}:\\d\\d\\b")
	assert_not_null(re.search(txt), "topo mostra o tempo m:ss (veio '%s')" % txt)
	for gone: String in ["Acertos", "Reinicios", "|"]:
		assert_false(txt.contains(gone), "topo so com o essencial: sem '%s' (veio '%s')" % [gone, txt])
	var vp: Rect2 = top.get_viewport_rect()
	var r: Rect2 = top.get_global_rect()
	assert_almost_eq(r.get_center().x, vp.size.x * 0.5, vp.size.x * CENTER_TOL_FRAC, "topo centralizado")
	assert_lt(r.position.y, vp.size.y * TOP_MAX_Y_FRAC, "topo colado no alto da tela")
	assert_lt(r.size.x, vp.size.x * TOP_MAX_W_FRAC, "topo compacto sem chefe")


func test_tempo_do_topo_anda() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var top: Control = _node(m, TOP)
	if top == null:
		return
	var re: RegEx = RegEx.create_from_string("\\b\\d{1,2}:\\d\\d\\b")
	var a: RegExMatch = re.search(_text(top))
	assert_not_null(a, "tempo m:ss no topo")
	if a == null:
		return
	await wait_seconds(2.2)
	var b: RegExMatch = re.search(_text(top))
	assert_not_null(b, "tempo continua no topo")
	if b != null:
		assert_ne(b.get_string(), a.get_string(), "o tempo do topo anda (%s -> %s)" % [a.get_string(), b.get_string()])


func test_topo_do_survivor_tem_tempo_e_nao_tem_nivel() -> void:
	var m: Node = await _mode({"submode": "survivor", "level": "expert"})
	if m == null:
		return
	var top: Control = _node(m, TOP)
	if top == null:
		return
	var txt: String = _text(top)
	var re: RegEx = RegEx.create_from_string("\\b\\d{1,2}:\\d\\d\\b")
	assert_not_null(re.search(txt), "Survivor: topo com o tempo sobrevivido (veio '%s')" % txt)
	assert_false(txt.contains("Expert"), "Survivor independe do nivel (D-096)")
	assert_false(txt.contains("|"), "sem a linha de texto antiga")


# === paineis =================================================================================

func test_paineis_musgo_translucidos_com_contorno_terra() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	for pair: Array in [[TOP, "topo"], [DOCK, "dock"], [WEAPON, "arma"]]:
		var c: Control = _node(m, str(pair[0]))
		if c == null:
			return
		assert_true(c.is_visible_in_tree(), "%s visivel" % pair[1])
		_assert_panel(c, str(pair[1]))


func test_sem_neon_nas_bordas_e_superficies_do_hud() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	if _node(m, DOCK) == null:
		return
	var bad: PackedStringArray = PackedStringArray()
	for c: Control in _hud_controls(m):
		for sname: StringName in [&"panel", &"background", &"fill", &"normal"]:
			if not c.has_theme_stylebox(sname):
				continue
			var sb: StyleBoxFlat = c.get_theme_stylebox(sname) as StyleBoxFlat
			if sb == null:
				continue
			var bw: int = maxi(sb.border_width_left, sb.border_width_top)
			if bw > 0 and H.is_neon(sb.border_color):
				bad.append("%s.%s borda %s" % [c.name, sname, H.hex(sb.border_color)])
			var sz: Vector2 = c.get_global_rect().size
			if sz.x >= BIG_SURFACE and sz.y >= BIG_SURFACE and sb.draw_center and H.is_neon(sb.bg_color):
				bad.append("%s.%s fundo %s" % [c.name, sname, H.hex(sb.bg_color)])
		var cr: ColorRect = c as ColorRect
		if cr != null and cr.size.x >= BIG_SURFACE and cr.size.y >= BIG_SURFACE and H.is_neon(cr.color):
			bad.append("%s ColorRect %s" % [c.name, H.hex(cr.color)])
	assert_true(bad.is_empty(), "D-137: sem neon/ciano/roxo saturado no HUD: %s" % ", ".join(bad))


func test_textos_do_hud_em_creme_sem_neon() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	if _node(m, DOCK) == null:
		return
	var p: Node = m.call(&"get_player") as Node
	# Arma e aprimoramentos com as cores mais saturadas dos itens (canhao magenta, velocidade ciano,
	# recarga roxo): o texto continua creme; a cor do item fica so num ponto/icone pequeno.
	var canhao: Resource = _item("canhao_mare")
	var vel: Resource = _item("velocidade")
	var rec: Resource = _item("recarga")
	if p == null or canhao == null or vel == null or rec == null:
		return
	p.call(&"equip_weapon", canhao)
	# D-157: as melhorias viraram pilhas permanentes (antes start_buff com tempo).
	if not need_method(p, "add_upgrade"):
		return
	p.call(&"add_upgrade", vel)
	p.call(&"add_upgrade", rec)
	await _step(3)
	# Cores de texto permitidas: creme e creme suave; numeros de vida/escudo/dano/inimigo com as
	# cores semanticas da paleta do projeto. O aviso "Chefe!" fica fora (so a regra do neon).
	var allowed: Array[Color] = [H.CREME, H.CREME_SUAVE, Palette.VIDA, Palette.AGUA_ACENTO, Palette.TIME_INIMIGO,
		Palette.DANO]
	var banner: Node = m.call(&"get_boss_banner") as Node if m.has_method(&"get_boss_banner") else null
	var bad_color: PackedStringArray = PackedStringArray()
	var bad_neon: PackedStringArray = PackedStringArray()
	var bad_outline: PackedStringArray = PackedStringArray()
	var n: int = 0
	for c: Control in _hud_controls(m):
		var l: Label = c as Label
		if l == null or l.text.strip_edges() == "":
			continue
		n += 1
		var fc: Color = l.get_theme_color(&"font_color")
		if H.is_neon(fc):
			bad_neon.append("'%s' %s" % [l.text.left(24), H.hex(fc)])
		var is_banner: bool = banner != null and (l == banner or banner.is_ancestor_of(l))
		if not is_banner:
			var ok: bool = false
			for a: Color in allowed:
				ok = ok or H.same_rgb(fc, a)
			if not ok:
				bad_color.append("'%s' %s" % [l.text.left(24), H.hex(fc)])
		if l.get_theme_constant(&"outline_size") > 0:
			var oc: Color = l.get_theme_color(&"font_outline_color")
			if oc.get_luminance() > 0.2:
				bad_outline.append("'%s' %s" % [l.text.left(24), H.hex(oc)])
	assert_gt(n, 6, "pre-condicao: o HUD mostra textos (veio %d)" % n)
	assert_true(bad_neon.is_empty(), "texto neon no HUD: %s" % ", ".join(bad_neon))
	assert_true(bad_color.is_empty(), "texto do HUD em creme (%s/%s): %s" % [H.hex(H.CREME), H.hex(H.CREME_SUAVE),
		", ".join(bad_color)])
	assert_true(bad_outline.is_empty(), "contorno do texto escuro (sombra/musgo): %s" % ", ".join(bad_outline))


func test_sem_a_linha_de_texto_antiga() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var bad: PackedStringArray = PackedStringArray()
	for c: Control in _hud_controls(m):
		var l: Label = c as Label
		if l != null and l.name != HINT and (l.text.contains("  |  ") or l.text.contains("Acertos") or l.text.contains("Reinicios")):
			bad.append("'%s'" % l.text.left(60))
	assert_true(bad.is_empty(), "D-137 menos texto: a linha 'Kiting ... | Fase | Acertos | Reinicios' sai da tela: %s"
		% ", ".join(bad))


# === dock ====================================================================================

func test_dock_embaixo_no_centro_com_a_barra_compacta() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var dock: Control = _node(m, DOCK)
	if dock == null:
		return
	var vp: Rect2 = dock.get_viewport_rect()
	var r: Rect2 = dock.get_global_rect()
	assert_almost_eq(r.get_center().x, vp.size.x * 0.5, vp.size.x * CENTER_TOL_FRAC, "dock centralizado")
	assert_between(vp.size.y - r.end.y, 0.0, vp.size.y * BOTTOM_MAX_GAP_FRAC, "dock colado embaixo")
	assert_lt(r.size.x, vp.size.x * DOCK_MAX_W_FRAC, "barra compacta (< %d%% da largura)" % int(DOCK_MAX_W_FRAC * 100))
	for s: String in SLOT_IDS:
		var slot: Control = _slot(m, s)
		if slot == null:
			return
		assert_true(dock.is_ancestor_of(slot), "slot %s dentro do dock" % s)
		assert_true(r.grow(EPS).encloses(slot.get_global_rect()), "slot %s dentro do retangulo do dock" % s)


func test_vida_da_heroina_no_dock_acompanha_o_hp() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var dock: Control = _node(m, DOCK)
	var p: Node = m.call(&"get_player") as Node
	if dock == null or p == null:
		return
	var bar: Control = m.find_child(HP_BAR, true, false) as Control
	assert_not_null(bar, "contrato D-137: falta '%s' (vida da heroina)" % HP_BAR)
	if bar == null:
		return
	assert_true(dock.is_ancestor_of(bar), "vida junto da barra de habilidades (dentro do dock)")
	assert_true(bar.is_visible_in_tree(), "vida visivel")
	var rg: Range = _range_in(bar)
	assert_not_null(rg, "vida e um Range (ProgressBar/TextureProgressBar)")
	if rg == null:
		return
	var q: Control = _slot(m, "q")
	if q != null:
		assert_lte(bar.get_global_rect().end.y, q.get_global_rect().position.y + EPS, "vida em cima dos slots")
	var max_hp: float = num(p, "max_hp")
	assert_almost_eq(_ratio(rg), num(p, "hp") / max_hp, RATIO_EPS, "vida cheia no inicio")
	p.set(&"hp", max_hp * 0.4)
	await _step(2)
	assert_almost_eq(_ratio(rg), num(p, "hp") / max_hp, RATIO_EPS, "a barra segue o hp da heroina")


# === slots ===================================================================================

func test_slots_redondos_musgo_e_compactos() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	for s: String in SLOT_IDS:
		var slot: Control = _slot(m, s)
		if slot == null:
			return
		var vp: Rect2 = slot.get_viewport_rect()
		var sz: Vector2 = slot.get_global_rect().size
		assert_almost_eq(sz.x, sz.y, EPS, "slot %s quadrado (redondo)" % s)
		assert_between(sz.y / vp.size.y, SLOT_MIN_FRAC, SLOT_MAX_FRAC, "slot %s compacto (lado %.0f px)" % [s, sz.y])
		var sb: StyleBoxFlat = _box(slot, "slot %s" % s)
		if sb == null:
			return
		var half: int = int(floor(minf(sz.x, sz.y) * 0.5)) - 1
		for r: int in [sb.corner_radius_top_left, sb.corner_radius_top_right, sb.corner_radius_bottom_left,
				sb.corner_radius_bottom_right]:
			assert_gte(r, half, "slot %s redondo (raio >= metade do lado)" % s)
		assert_true(H.same_rgb(sb.bg_color, H.MUSGO_SLOT), "slot %s fundo %s (veio %s)" % [s, H.hex(H.MUSGO_SLOT),
			H.hex(sb.bg_color)])
		assert_gte(sb.bg_color.a, SLOT_ALPHA_MIN, "slot %s fundo quase opaco" % s)


func test_anel_de_pronto_creme() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node = m.call(&"get_player") as Node
	var r_slot: Control = _slot(m, "r")
	var q_slot: Control = _slot(m, "q")
	if p == null or r_slot == null or q_slot == null:
		return
	for s: String in SLOT_IDS:
		var slot: Control = _slot(m, s)
		var sb: StyleBoxFlat = _box(slot, "slot %s" % s) if slot != null else null
		if sb == null:
			return
		var bw: int = mini(mini(sb.border_width_left, sb.border_width_right), mini(sb.border_width_top, sb.border_width_bottom))
		assert_gte(bw, RING_MIN_WIDTH, "slot %s pronto: anel visivel" % s)
		assert_true(H.same_rgb(sb.border_color, H.CREME), "slot %s pronto: anel creme %s (veio %s)" % [s, H.hex(H.CREME),
			H.hex(sb.border_color)])
		assert_gte(sb.border_color.a, RING_MIN_ALPHA, "slot %s: anel de pronto forte" % s)
	p.call(&"cast_r")
	await _step(3)
	assert_false(bool(r_slot.call(&"is_ready")), "pre-condicao: R em recarga")
	var rb: StyleBoxFlat = _box(r_slot, "slot r")
	if rb != null:
		var bright: bool = H.same_rgb(rb.border_color, H.CREME, 0.15) and rb.border_color.a >= 0.6
		assert_false(bright, "em recarga o anel cheio creme apaga (veio %s)" % H.hex(rb.border_color))
	var qb: StyleBoxFlat = _box(q_slot, "slot q")
	if qb != null:
		assert_true(H.same_rgb(qb.border_color, H.CREME), "Q continua pronta com o anel creme")


func test_recarga_em_varredura_por_cima_do_icone() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node = m.call(&"get_player") as Node
	var slot: Control = _slot(m, "r")
	if p == null or slot == null:
		return
	var ic: Control = slot.get_node_or_null("Icone") as Control
	var sweep: TextureProgressBar = slot.get_node_or_null("Recarga") as TextureProgressBar
	assert_not_null(ic, "slot com o 'Icone'")
	assert_not_null(sweep, "contrato D-137: 'Recarga' e um TextureProgressBar radial (varredura)")
	if ic == null or sweep == null:
		return
	var radial: Array[int] = [TextureProgressBar.FILL_CLOCKWISE, TextureProgressBar.FILL_COUNTER_CLOCKWISE,
		TextureProgressBar.FILL_CLOCKWISE_AND_COUNTER_CLOCKWISE]
	assert_has(radial, sweep.fill_mode, "recarga em anel/varredura (fill_mode radial)")
	assert_eq(sweep.get_parent(), ic.get_parent(), "Recarga ao lado do Icone")
	assert_gt(sweep.get_index(), ic.get_index(), "Recarga desenha por cima do Icone")
	assert_eq(sweep.mouse_filter, Control.MOUSE_FILTER_IGNORE, "nao toma o mouse")
	assert_true(not sweep.is_visible_in_tree() or _ratio(sweep) < 0.01, "pronta: sem varredura")
	p.call(&"cast_r")
	await _step(3)
	var cd: float = float(slot.call(&"get_cooldown_ratio"))
	assert_gt(cd, 0.5, "pre-condicao: R em recarga")
	assert_true(sweep.is_visible_in_tree(), "varredura visivel na recarga")
	assert_almost_eq(_ratio(sweep), cd, 0.05, "varredura segue a recarga")
	assert_true(sweep.get_global_rect().has_point(ic.get_global_rect().get_center()), "varredura cobre o icone")
	await wait_seconds(1.0)
	assert_almost_eq(_ratio(sweep), float(slot.call(&"get_cooldown_ratio")), 0.05, "varredura diminui com a recarga")


func test_icones_verdes_da_heroina_com_a_silhueta_dos_dados() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var d: Resource = load(ICONS_DATA) as Resource
	for s: String in SLOT_IDS:
		var slot: Control = _slot(m, s)
		if slot == null:
			return
		var ic: TextureRect = slot.get_node_or_null("Icone") as TextureRect
		if ic == null:
			fail_test("slot %s sem o TextureRect 'Icone'" % s)
			return
		var tint: Color = ic.modulate * ic.self_modulate
		var rep: Dictionary = H.green_report(ic.texture, tint)
		assert_true(bool(rep["ok"]), "slot %s: icone legivel (get_image)" % s)
		assert_gte(float(rep["green_frac"]), GREEN_MIN_FRAC,
			"slot %s: icone em tons de verde da heroina (%.0f%% dos pixels na rampa)" % [s, float(rep["green_frac"]) * 100.0])
		assert_gte(float(rep["lum_span"]), GREEN_MIN_SPAN, "slot %s: o verde mantem os detalhes (claro/escuro)" % s)
		var iou: float = H.silhouette_iou(ic.texture, d.call(&"get_texture", SLOT_IDS[s]) as Texture2D)
		assert_gte(iou, SILHOUETTE_MIN, "slot %s: mesma silhueta do icone dos dados (D-121), IoU %.2f" % [s, iou])


func test_tecla_em_creme_e_nome_fora_da_tela() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var names: Dictionary = {"q": "Deslize", "w": "Correnteza", "r": "Hora da Cheia", "d": "Flash", "f": "Curar"}
	for s: String in SLOT_IDS:
		var slot: Control = _slot(m, s)
		if slot == null:
			return
		var key: String = str(slot.call(&"get_key_label"))
		var key_label: Label = null
		for l: Label in _labels(slot, false):
			if l.text == key:
				key_label = l
		assert_not_null(key_label, "slot %s mostra a tecla '%s'" % [s, key])
		if key_label != null:
			assert_true(key_label.is_visible_in_tree(), "tecla %s visivel" % key)
			assert_true(H.same_rgb(key_label.get_theme_color(&"font_color"), H.CREME), "tecla %s em creme" % key)
		if names.has(s):
			for l: Label in _labels(slot, false):
				if l.text == str(names[s]):
					assert_false(l.is_visible_in_tree(), "D-137 menos texto: o nome '%s' nao aparece no slot" % l.text)


# === arma, dica, chefe =======================================================================

func test_arma_no_painel_pequeno_embaixo_a_esquerda() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var pill: Control = _node(m, WEAPON)
	var dock: Control = _node(m, DOCK)
	if pill == null or dock == null:
		return
	var label: Label = m.find_child("WeaponLabel", true, false) as Label
	assert_not_null(label, "WeaponLabel continua (D-116)")
	if label == null:
		return
	assert_true(pill.is_ancestor_of(label), "nome da arma dentro do painel da arma")
	assert_true(label.is_visible_in_tree(), "nome da arma visivel")
	var vp: Rect2 = pill.get_viewport_rect()
	var r: Rect2 = pill.get_global_rect()
	assert_lt(r.get_center().x, vp.size.x * 0.25, "painel da arma a esquerda")
	assert_between(vp.size.y - r.end.y, 0.0, vp.size.y * BOTTOM_MAX_GAP_FRAC, "painel da arma embaixo")
	assert_false(r.intersects(dock.get_global_rect()), "arma nao encosta no dock")


func test_dica_de_controles_some_depois_do_inicio() -> void:
	var m: Node = await _mode()
	if m == null or not need_method(m, "get_hud"):
		return
	var h: Node = m.call(&"get_hud") as Node
	if h == null or not need_method(h, "get_controls_hint"):
		return
	await wait_seconds(HINT_GONE_S)
	var hint: CanvasItem = m.find_child(HINT, true, false) as CanvasItem
	assert_true(hint == null or not hint.is_visible_in_tree(),
		"D-137: a dica de controles sai da tela principal depois do inicio (%.0f s)" % HINT_GONE_S)
	assert_string_contains(str(h.call(&"get_controls_hint")), "Clique direito", false)


func test_barra_do_chefe_integrada_ao_topo() -> void:
	var m: Node = await _mode({"pickups": false})
	if m == null or not need_method(m, "get_boss_bar"):
		return
	var top: Control = _node(m, TOP)
	var dock: Control = _node(m, DOCK)
	if top == null or dock == null:
		return
	CHEFE.kill_living(m)
	var boss: Node = null
	for i: int in 30:
		await _step(1)
		var bs: Array = CHEFE.bosses(m.call(&"get_enemies") as Array)
		if not bs.is_empty():
			boss = bs[0] as Node
			break
	if boss == null:
		fail_test("pre-condicao (D-134): limpos os comuns, entra um chefe")
		return
	await _step(3)
	var bar: Control = m.call(&"get_boss_bar") as Control
	assert_true(bar != null and bar.is_visible_in_tree(), "barra do chefe visivel")
	if bar == null:
		return
	assert_true(top.is_ancestor_of(bar), "D-137: a barra do chefe fica dentro do painel do topo")
	assert_true(top.get_global_rect().grow(EPS).encloses(bar.get_global_rect()), "barra do chefe dentro do topo")
	_assert_panel(top, "topo com chefe")
	var vp: Rect2 = top.get_viewport_rect()
	assert_true(Rect2(Vector2.ZERO, vp.size).grow(EPS).encloses(top.get_global_rect()), "topo com chefe cabe na tela")
	assert_false(top.get_global_rect().intersects(dock.get_global_rect()), "topo nao encosta no dock")
	var nm: String = str(boss.get(&"boss_name")) if "boss_name" in boss else ""
	if nm != "":
		assert_string_contains(_text(top), nm, false)


# === legibilidade 1280x720 e 1920x1080 =======================================================

## {"logical": Vector2, "scale": float}: mesma conta da janela do Godot (CONTRATO_ui_escala).
func _view(win: Vector2) -> Dictionary:
	var mode: String = str(ProjectSettings.get_setting("display/window/stretch/mode", "disabled"))
	var factor: float = maxf(float(ProjectSettings.get_setting("display/window/stretch/scale", 1.0)), 0.001)
	var base: Vector2 = Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 648)))
	var logical: Vector2 = win
	if mode != "disabled":
		var s: float = minf(win.x / base.x, win.y / base.y)
		logical = win / s
	var scale: float = minf(win.x / logical.x, win.y / logical.y)
	return {"logical": logical / factor, "scale": scale * factor}


func test_hud_cabe_e_nao_se_sobrepoe_em_720p_e_1080p() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		var logical: Vector2 = view["logical"]
		var scale: float = view["scale"]
		var tag: String = "%dx%d" % [int(win.x), int(win.y)]
		var vp: SubViewport = SubViewport.new()
		vp.size = Vector2i(roundi(logical.x), roundi(logical.y))
		vp.own_world_3d = true
		add_child_autofree(vp)
		var packed: PackedScene = need_scene(KITING)
		if packed == null:
			return
		var m: Node = packed.instantiate()
		if "auto_navigate" in m:
			m.set("auto_navigate", false)
		m.call(&"scenario_setup", _cfg())
		vp.add_child(m)
		await _step(3)
		await get_tree().process_frame
		var area: Rect2 = Rect2(Vector2.ZERO, logical).grow(EPS)
		var boxes: Dictionary = {}
		for nm: String in [TOP, DOCK, WEAPON]:
			var c: Control = _node(m, nm)
			if c == null:
				return
			boxes[nm] = c.get_global_rect()
			assert_true(area.encloses(c.get_global_rect()), "%s: %s fora da tela (%s)" % [tag, nm, c.get_global_rect()])
		var keys: Array = boxes.keys()
		for i: int in keys.size():
			for j: int in range(i + 1, keys.size()):
				assert_false((boxes[keys[i]] as Rect2).intersects(boxes[keys[j]] as Rect2),
					"%s: %s e %s se sobrepoem" % [tag, keys[i], keys[j]])
		for s: String in SLOT_IDS:
			var slot: Control = _slot(m, s)
			if slot == null:
				return
			assert_true(area.encloses(slot.get_global_rect()), "%s: slot %s fora da tela" % [tag, s])
			assert_gte(slot.get_global_rect().size.y * scale, MIN_SLOT_SCREEN_PX, "%s: slot %s grande o bastante" % [tag, s])
		var small: PackedStringArray = PackedStringArray()
		var out: PackedStringArray = PackedStringArray()
		for c: Control in _hud_controls(m):
			var l: Label = c as Label
			if l == null or l.text.strip_edges() == "":
				continue
			if float(l.get_theme_font_size(&"font_size")) * scale + 0.01 < MIN_FONT_SCREEN_PX:
				small.append("'%s' %d" % [l.text.left(20), l.get_theme_font_size(&"font_size")])
			if not area.encloses(l.get_global_rect()):
				out.append("'%s' %s" % [l.text.left(20), l.get_global_rect()])
		assert_true(small.is_empty(), "%s: texto do HUD pequeno demais (< %d px na tela): %s" % [tag, int(MIN_FONT_SCREEN_PX),
			", ".join(small)])
		assert_true(out.is_empty(), "%s: texto do HUD fora da tela: %s" % [tag, ", ".join(out)])
		vp.queue_free()
		await get_tree().process_frame
