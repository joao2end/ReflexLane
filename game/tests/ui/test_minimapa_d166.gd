extends "res://tests/_support/contract_test.gd"
## D-166: minimapa no canto superior direito do Kiting, no estilo do HUD verde da D-137.
## Mundo inteiro (D-115) com o relevo simplificado (andavel, agua, bloqueio), nevoa da D-075 (o
## nunca visto fica escuro; inimigos so quando visiveis), marcadores (heroina com a direcao,
## inimigos visiveis, chefe, eventos disponiveis da D-161, baus fechados conhecidos da D-158 f3),
## retangulo da camera; imagem do terreno gerada uma vez por partida e marcadores a no maximo
## update_hz (<= 10 Hz), sem alocacao por quadro (D-002). Chave de cenario `minimap` (desligada por
## padrao, ligada pelo Flow.play_extra no jogo real).
## Contrato: tests/CONTRATO_minimapa_d166.md.

const MM := preload("res://tests/_support/minimapa_d166.gd")
const H := preload("res://tests/_support/hud_d137.gd")
const DN := preload("res://tests/_support/dia_noite.gd")
const IH := preload("res://tests/_support/itens_d158.gd")
const MAP_SEED: int = 1001
## Janelas (pixels de tela) da D-137 / test_ui_escala.
const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0), Vector2(1440.0, 900.0)]
## Lado minimo do minimapa em pixels de TELA na menor janela (1280x720).
const MIN_SCREEN_SIDE: float = 150.0
## Distancia "perto" (m) para por uma unidade a vista e "longe" (m) para fora de toda visao.
const NEAR_M: float = 5.0
const FAR_M: float = 70.0


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _cfg(extra: Dictionary = {}) -> Dictionary:
	var full: Dictionary = {"level": "facil", "player_pos": [0, 0, 0], "map_seed": MAP_SEED,
		"day_night_start": 0.0, "enemies": [[-14, 0, -14]], "enemies_passive": true, "pickups": false,
		MM.KEY: true}
	full.merge(extra, true)
	return full


func _mode(extra: Dictionary = {}) -> Node:
	var m: Node = spawn_mode(MM.SCENE, _cfg(extra))
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await _step(3)
	return m


## O minimapa do modo (get_minimap() e o Control "Minimapa"), com a API do contrato.
func _mm(m: Node) -> Control:
	if m == null or not need_method(m, "get_minimap"):
		return null
	var c: Control = m.call(&"get_minimap") as Control
	var by_name: Node = m.find_child(MM.NODE_NAME, true, false)
	if c == null or by_name == null:
		fail_test("contrato D-166: Control '%s' no HUD do modo, devolvido por get_minimap() com '%s' = true" % [MM.NODE_NAME, MM.KEY])
		return null
	assert_eq(c, by_name, "get_minimap() e o no '%s'" % MM.NODE_NAME)
	for meth: String in ["world_to_minimap", "minimap_to_world", "get_markers", "get_camera_rect",
			"get_terrain_texture", "get_build_count", "get_marker_update_count", "is_explored",
			"get_ground_class", "get_color_at", "get_params"]:
		if not need_method(c, meth):
			return null
	return c


func _p(mm: Control) -> Resource:
	var p: Resource = mm.call(&"get_params") as Resource
	if p == null:
		fail_test("contrato D-166: get_params() devolve o MinimapParams da partida")
	return p


## Quadros para os marcadores refletirem uma mudanca (um periodo de update_hz + folga da nevoa).
func _refresh_frames(mm: Control) -> int:
	var p: Resource = _p(mm)
	var hz: float = float(p.get(&"update_hz")) if p != null else 4.0
	return int(ceil(60.0 / maxf(hz, 1.0))) + 6


func _player(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _place_player(m: Node, at: Vector3) -> void:
	var p: Node3D = _player(m)
	p.call(&"stop")
	p.global_position = Vector3(at.x, float(m.call(&"get_ground_height", at.x, at.z)), at.z)
	p.reset_physics_interpolation()


func _place_unit(m: Node, u: Node3D, at: Vector3) -> void:
	u.global_position = Vector3(at.x, float(m.call(&"get_ground_height", at.x, at.z)), at.z)
	u.reset_physics_interpolation()


## Ponto andavel a ~dist m de `center` (varrendo angulos); `visible`: 1 = a nevoa ve, 0 = nao ve, -1 = tanto faz.
func _walkable_at(m: Node, center: Vector3, dist: float, visible: int = -1) -> Variant:
	var fog: Object = m.call(&"get_fog") as Object
	for k: int in 72:
		var a: float = TAU * float(k) / 72.0 + 0.2
		var x: float = center.x + cos(a) * dist
		var z: float = center.z + sin(a) * dist
		if not bool(m.call(&"is_walkable", x, z)):
			continue
		if visible >= 0 and fog != null:
			var vis: bool = bool(fog.call(&"is_point_visible", x, z))
			if vis != (visible == 1):
				continue
		return Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	return null


func _regulars(m: Node) -> Array:
	var out: Array = []
	for e: Variant in m.call(&"get_enemies") as Array:
		var o: Object = e as Object
		if o != null and is_instance_valid(o) and not (o.has_meta(&"chefe") and bool(o.get_meta(&"chefe"))):
			out.append(o)
	return out


func _boss_in_list(m: Node) -> Node3D:
	for e: Variant in m.call(&"get_enemies") as Array:
		var o: Object = e as Object
		if o != null and is_instance_valid(o) and o.has_meta(&"chefe") and bool(o.get_meta(&"chefe")):
			return o as Node3D
	return null


func _markers(mm: Control) -> Array:
	var v: Variant = mm.call(&"get_markers")
	if not (v is Array):
		fail_test("contrato D-166: get_markers() devolve um Array de Dictionary")
		return []
	return v as Array


func _w2m(mm: Control, p: Vector3) -> Vector2:
	return mm.call(&"world_to_minimap", p) as Vector2


func _side(mm: Control) -> float:
	return minf(mm.size.x, mm.size.y)


# === dados =====================================================================================

func test_dados_do_minimapa() -> void:
	var s: GDScript = need_script(MM.PARAMS_SCRIPT)
	if s == null:
		return
	if not ResourceLoader.exists(MM.PARAMS):
		fail_test("contrato D-166: falta %s" % MM.PARAMS)
		return
	var p: Resource = MM.params()
	assert_not_null(p, "%s carrega" % MM.PARAMS)
	if p == null:
		return
	assert_eq(p.get_script(), s, "%s usa %s" % [MM.PARAMS, MM.PARAMS_SCRIPT])
	var d: Variant = s.call(&"get_default") if s.has_method(&"get_default") else null
	assert_not_null(d, "MinimapParams.get_default()")
	var size_px: float = num(p, "size_px")
	assert_between(size_px, MM.SIZE_RANGE.x, MM.SIZE_RANGE.y, "size_px (lado do quadrado, unidades logicas de 1920x1080)")
	assert_between(num(p, "margin_px"), MM.MARGIN_RANGE.x, MM.MARGIN_RANGE.y, "margin_px (distancia ao canto)")
	assert_between(num(p, "update_hz"), MM.HZ_RANGE.x, MM.HZ_RANGE.y, "update_hz dos marcadores (<= 10, D-166)")
	assert_between(int(num(p, "image_px")), MM.IMAGE_RANGE.x, MM.IMAGE_RANGE.y, "image_px (lado da imagem do terreno)")
	for f: String in MM.MARKER_FIELDS:
		assert_between(num(p, f), MM.MARKER_RANGE.x, MM.MARKER_RANGE.y, "%s (tamanho do marcador)" % f)
	assert_gt(num(p, "boss_px"), num(p, "enemy_px"), "o chefe tem marcador maior que o inimigo comum")
	var cols: Dictionary = {}
	for f: String in MM.COLOR_FIELDS:
		if not need_prop(p, f):
			return
		var c: Color = p.get(f) as Color
		cols[f] = c
		assert_false(H.is_neon(c), "%s sem neon (%s, D-137)" % [f, H.hex(c)])
	assert_lt((cols["color_unexplored"] as Color).get_luminance(), MM.DARK_LUM, "nunca visto e escuro")
	for trio: Array in [["color_walkable", "color_water"], ["color_walkable", "color_blocked"],
			["color_water", "color_blocked"], ["color_walkable", "color_unexplored"]]:
		assert_gt(MM.rgb_dist(cols[trio[0]], cols[trio[1]]), MM.MIN_COLOR_DIST, "%s distinta de %s" % trio)
	assert_gt((cols["color_walkable"] as Color).get_luminance(), (cols["color_unexplored"] as Color).get_luminance() + 0.08,
		"andavel visto mais claro que o nunca visto")
	var marks: PackedStringArray = ["color_hero", "color_enemy", "color_boss", "color_event", "color_chest"]
	for i: int in marks.size():
		for j: int in range(i + 1, marks.size()):
			assert_gt(MM.rgb_dist(cols[marks[i]], cols[marks[j]]), MM.MIN_COLOR_DIST,
				"%s distinta de %s" % [marks[i], marks[j]])


# === chaves ====================================================================================

func test_desligado_por_padrao() -> void:
	var cfg: Dictionary = _cfg()
	cfg.erase(MM.KEY)
	var m: Node = spawn_mode(MM.SCENE, cfg)
	if m == null:
		return
	await _step(3)
	var n: Node = m.find_child(MM.NODE_NAME, true, false)
	assert_true(n == null or not (n as CanvasItem).is_visible_in_tree(), "sem a chave '%s': nenhum minimapa visivel (suites antigas iguais)" % MM.KEY)
	if need_method(m, "get_minimap"):
		assert_null(m.call(&"get_minimap"), "sem a chave: get_minimap() = null")


func test_flow_liga_o_minimapa_no_jogo_real() -> void:
	for sub: String in ["", "misto", "range", "melee", "survivor"]:
		var extra: Dictionary = Flow.play_extra("kiting", 0.0, sub)
		assert_true(bool(extra.get(MM.KEY, false)), "Flow.play_extra('kiting', submodo '%s') liga '%s'" % [sub, MM.KEY])


func test_minimapa_existe_em_todo_submodo() -> void:
	for sub: String in ["misto", "survivor"]:
		var m: Node = await _mode({"submode": sub})
		var mm: Control = _mm(m)
		if mm == null:
			return
		assert_true(mm.is_visible_in_tree(), "%s: minimapa visivel" % sub)
		var layer: CanvasLayer = null
		var n: Node = mm.get_parent()
		while n != null and n != m:
			if n is CanvasLayer:
				layer = n as CanvasLayer
				break
			n = n.get_parent()
		assert_not_null(layer, "%s: o minimapa fica num CanvasLayer do HUD (desenhado por cima do mundo)" % sub)
		m.queue_free()
		await _step(2)


# === layout ====================================================================================

## {"logical": area visivel em unidades da UI, "scale": pixels de tela por unidade} (modelo do test_ui_escala).
func _view(win: Vector2) -> Dictionary:
	var base: Vector2 = Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 648)))
	var s: float = minf(win.x / base.x, win.y / base.y)
	var logical: Vector2 = win / s
	return {"logical": logical, "scale": minf(win.x / logical.x, win.y / logical.y)}


func test_canto_superior_direito_quadrado_sem_cobrir_o_hud() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = _view(win)
		var logical: Vector2 = view["logical"]
		var vp: SubViewport = SubViewport.new()
		vp.size = Vector2i(roundi(logical.x), roundi(logical.y))
		vp.own_world_3d = true
		add_child_autofree(vp)
		var packed: PackedScene = need_scene(MM.SCENE)
		if packed == null:
			return
		var m: Node = packed.instantiate()
		var cfg: Dictionary = _cfg({"leveling": true, "loot": true, "events": true, "chest_count": 0,
			"item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0, "full_moon": false})
		m.call(&"scenario_setup", cfg)
		m.set("auto_navigate", false)
		vp.add_child(m)
		await _step(4)
		var mm: Control = _mm(m)
		if mm == null:
			return
		var p: Resource = _p(mm)
		if p == null:
			return
		var tag: String = "%dx%d" % [int(win.x), int(win.y)]
		# Tudo o que pode estar na tela ao mesmo tempo.
		var loot: Object = m.call(&"get_loot") as Object
		if loot != null:
			var ids: PackedStringArray = IH.ids()
			for i: int in mini(ids.size(), 10):
				loot.call(&"add_item", ids[i])
		var forced: Array[Control] = []
		for meth: String in ["get_boss_bar", "get_boss_banner", "get_mission_toast"]:
			if m.has_method(meth):
				var c: Control = m.call(StringName(meth)) as Control
				if c != null and not c.visible:
					c.visible = true
					forced.append(c)
		var merchant: Control = m.find_child("MerchantPanel", true, false) as Control
		if merchant != null and not merchant.visible:
			merchant.visible = true
			forced.append(merchant)
		await _step(3)
		var r: Rect2 = MM.screen_rect(mm)
		var size_px: float = float(p.get(&"size_px"))
		var margin: float = float(p.get(&"margin_px"))
		assert_almost_eq(r.size.x, r.size.y, 1.0, "%s: quadrado (%s)" % [tag, r])
		assert_almost_eq(r.size.x, size_px, 1.5, "%s: lado = size_px dos dados" % tag)
		assert_almost_eq(r.position.y, margin, 2.0, "%s: no topo, a margin_px da borda" % tag)
		assert_almost_eq(logical.x - r.end.x, margin, 2.0, "%s: na direita, a margin_px da borda" % tag)
		assert_true(Rect2(Vector2.ZERO, logical).grow(0.5).encloses(r), "%s: inteiro na tela (%s em %s)" % [tag, r, logical])
		assert_gte(r.size.x * float(view["scale"]), MIN_SCREEN_SIDE if win.x <= 1280.0 else 0.0,
			"%s: lado na tela >= %d px" % [tag, int(MIN_SCREEN_SIDE)])
		for nm: String in ["HudTopo", "HudDock", "HudArma", "XpBar", "GoldCounter", "LootItems", "EventAlert",
				"BarraChefe", "AvisoChefe", "MissaoToast", "MerchantPanel", "ControlsHint"]:
			for o: Node in m.find_children(nm, "Control", true, false):
				var oc: Control = o as Control
				if oc == mm or mm.is_ancestor_of(oc) or not oc.is_visible_in_tree():
					continue
				var orr: Rect2 = MM.screen_rect(oc)
				if orr.size.x <= 0.0 or orr.size.y <= 0.0:
					continue
				assert_false(orr.grow(-1.0).intersects(r), "%s: minimapa nao cobre %s (%s x %s)" % [tag, nm, r, orr])
		for c: Control in forced:
			c.visible = false
		m.queue_free()
		await _step(2)


func test_estilo_do_hud_d137() -> void:
	var m: Node = await _mode()
	var mm: Control = _mm(m)
	if mm == null:
		return
	var greens: int = 0
	var nodes: Array[Node] = [mm]
	nodes.append_array(mm.find_children("*", "Control", true, false))
	for n: Node in nodes:
		var c: Control = n as Control
		for sbn: StringName in [&"panel"]:
			if not c.has_theme_stylebox(sbn):
				continue
			var sb: StyleBox = c.get_theme_stylebox(sbn)
			if sb is StyleBoxFlat:
				var f: StyleBoxFlat = sb as StyleBoxFlat
				assert_false(H.is_neon(f.bg_color), "fundo sem neon (%s)" % H.hex(f.bg_color))
				assert_false(H.is_neon(f.border_color), "contorno sem neon (%s)" % H.hex(f.border_color))
				if H.same_rgb(f.bg_color, H.MUSGO) or H.same_rgb(f.bg_color, H.MUSGO_SLOT):
					greens += 1
		if c is Label and (c as Label).is_visible_in_tree() and (c as Label).text.strip_edges() != "":
			var fc: Color = (c as Label).get_theme_color(&"font_color")
			assert_true(H.same_rgb(fc, H.CREME) or H.same_rgb(fc, H.CREME_SUAVE), "texto creme da D-137 (%s)" % H.hex(fc))
	assert_gt(greens, 0, "moldura/fundo do minimapa no musgo da D-137 (StyleBoxFlat 'panel')")


# === mapeamento ================================================================================

func test_o_mundo_inteiro_cabe_no_quadrado() -> void:
	var m: Node = await _mode()
	var mm: Control = _mm(m)
	if mm == null:
		return
	var b: Rect2 = m.call(&"get_map_bounds") as Rect2
	var side: float = _side(mm)
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for c: Vector2 in [b.position, Vector2(b.end.x, b.position.y), Vector2(b.position.x, b.end.y), b.end]:
		var q: Vector2 = _w2m(mm, Vector3(c.x, 0.0, c.y))
		assert_true(Rect2(Vector2.ZERO, mm.size).grow(1.0).has_point(q), "canto do mundo %s dentro do minimapa (%s)" % [c, q])
		lo = lo.min(q)
		hi = hi.max(q)
	assert_gte(maxf(hi.x - lo.x, hi.y - lo.y), side * 0.9, "o mundo ocupa o quadrado (sem sobrar borda grande)")
	var mid: Vector2 = _w2m(mm, Vector3(b.get_center().x, 0.0, b.get_center().y))
	assert_lt(mid.distance_to(mm.size * 0.5), 2.0, "centro do mundo no centro do minimapa (%s)" % mid)
	# Ida e volta.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 166
	var px_per_m: float = side / maxf(b.size.x, b.size.y)
	for i: int in 12:
		var w: Vector3 = Vector3(rng.randf_range(b.position.x + 5.0, b.end.x - 5.0), 0.0,
			rng.randf_range(b.position.y + 5.0, b.end.y - 5.0))
		var q: Vector2 = _w2m(mm, w)
		var back: Vector3 = mm.call(&"minimap_to_world", q) as Vector3
		assert_lt(Vector2(back.x - w.x, back.z - w.z).length(), 0.5, "minimap_to_world(world_to_minimap(p)) = p (%s)" % w)
		# Afim: dobrar a distancia no mundo dobra no minimapa.
		var q2: Vector2 = _w2m(mm, w + Vector3(4.0, 0.0, 0.0))
		var q4: Vector2 = _w2m(mm, w + Vector3(8.0, 0.0, 0.0))
		assert_lt((q4 - q).distance_to((q2 - q) * 2.0), 0.05, "afim: dobrar a distancia no mundo dobra no minimapa")
		assert_almost_eq(q.distance_to(q2), 4.0 * px_per_m, 4.0 * px_per_m * 0.45,
			"escala: o mundo inteiro no lado do quadrado (4 m ~ %.2f px)" % (4.0 * px_per_m))


func test_orientacao_igual_a_da_tela() -> void:
	var m: Node = await _mode()
	var mm: Control = _mm(m)
	if mm == null:
		return
	var cam: Camera3D = MM.camera_of(m)
	if cam == null:
		fail_test("pre-condicao: camera do modo")
		return
	var vs: Vector2 = cam.get_viewport().get_visible_rect().size
	var y: float = _player(m).global_position.y
	var c: Vector3 = MM.ground_under(cam, vs * 0.5, y)
	var up: Vector3 = MM.ground_under(cam, vs * Vector2(0.5, 0.25), y)
	var right: Vector3 = MM.ground_under(cam, vs * Vector2(0.75, 0.5), y)
	var du: Vector2 = (_w2m(mm, up) - _w2m(mm, c)).normalized()
	var dr: Vector2 = (_w2m(mm, right) - _w2m(mm, c)).normalized()
	assert_lt(du.y, -0.95, "subir na tela = subir no minimapa (%s)" % du)
	assert_gt(dr.x, 0.95, "direita na tela = direita no minimapa (%s)" % dr)


# === terreno ===================================================================================

func test_imagem_do_terreno_uma_vez_por_partida() -> void:
	var m: Node = await _mode()
	var mm: Control = _mm(m)
	if mm == null:
		return
	var p: Resource = _p(mm)
	var tex: Texture2D = mm.call(&"get_terrain_texture") as Texture2D
	assert_not_null(tex, "textura do terreno pronta ao comecar")
	if tex != null and p != null:
		assert_lte(maxi(tex.get_width(), tex.get_height()), int(p.get(&"image_px")), "textura <= image_px")
		assert_gte(mini(tex.get_width(), tex.get_height()), MM.IMAGE_RANGE.x / 2, "textura com resolucao util")
	assert_eq(int(mm.call(&"get_build_count")), 1, "terreno montado uma vez")
	var hero: Node3D = _player(m)
	hero.call(&"command_move", hero.global_position + Vector3(30.0, 0.0, 0.0))
	await _step(180)
	assert_eq(int(mm.call(&"get_build_count")), 1, "depois de 180 quadros andando: ainda uma montagem")
	assert_same(mm.call(&"get_terrain_texture"), tex, "a mesma textura (nao recriada)")


## Classe pela regra do contrato: agua onde a superficie da agua fica acima do chao; senao andavel/bloqueio.
func _rule_class(m: Node, x: float, z: float) -> String:
	var tm: Object = m.call(&"get_terrain_map") as Object
	var wl: float = float(tm.call(&"get_water_level", x, z))
	if wl > float(m.call(&"get_ground_height", x, z)) + 0.05:
		return "agua"
	return "andavel" if bool(m.call(&"is_walkable", x, z)) else "bloqueio"


## Classe estavel num raio de 3 m (longe das bordas entre classes).
func _stable_class(m: Node, x: float, z: float) -> String:
	var c: String = _rule_class(m, x, z)
	for d: Vector2 in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2(2, 2), Vector2(-2, -2)]:
		if _rule_class(m, x + d.x, z + d.y) != c:
			return ""
	return c


func test_relevo_simplificado_andavel_agua_bloqueio() -> void:
	var m: Node = await _mode({MM.KEY_REVEALED: true})
	var mm: Control = _mm(m)
	if mm == null:
		return
	var p: Resource = _p(mm)
	if p == null:
		return
	var b: Rect2 = m.call(&"get_map_bounds") as Rect2
	var found: Dictionary = {}
	var checked: int = 0
	var x: float = b.position.x + 4.0
	while x < b.end.x - 4.0:
		var z: float = b.position.y + 4.0
		while z < b.end.y - 4.0:
			var c: String = _stable_class(m, x, z)
			if c != "":
				var pos: Vector3 = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
				var got: String = str(mm.call(&"get_ground_class", pos))
				assert_true(MM.GROUND_CLASSES.has(got), "get_ground_class em %s e uma das classes (%s)" % [pos, got])
				assert_eq(got, c, "classe do chao em %s" % pos)
				checked += 1
				if not found.has(c):
					found[c] = mm.call(&"get_color_at", pos)
			z += 9.0
		x += 9.0
	assert_gt(checked, 100, "amostras checadas")
	for c: String in MM.GROUND_CLASSES:
		assert_true(found.has(c), "pre-condicao: o mundo %d tem '%s'" % [MAP_SEED, c])
	if found.size() < 3:
		return
	assert_gt(MM.rgb_dist(found["andavel"], found["agua"]), MM.MIN_COLOR_DIST, "andavel e agua em tons distintos no minimapa")
	assert_gt(MM.rgb_dist(found["andavel"], found["bloqueio"]), MM.MIN_COLOR_DIST, "andavel e bloqueio distintos")
	assert_gt(MM.rgb_dist(found["agua"], found["bloqueio"]), MM.MIN_COLOR_DIST, "agua e bloqueio distintos")
	for c: String in found:
		assert_false(H.is_neon(found[c] as Color), "%s sem neon" % c)
		assert_gt((found[c] as Color).get_luminance(), (p.get(&"color_unexplored") as Color).get_luminance(),
			"%s visto mais claro que o nunca visto" % c)


func test_area_nunca_vista_fica_escura_e_a_vista_fica_lembrada() -> void:
	var m: Node = await _mode()
	var mm: Control = _mm(m)
	if mm == null:
		return
	await _step(_refresh_frames(mm))
	var hero: Vector3 = _player(m).global_position
	assert_true(bool(mm.call(&"is_explored", hero)), "onde a heroina esta ja foi visto")
	assert_true(bool(mm.call(&"is_explored", hero + Vector3(3.0, 0.0, 0.0))), "perto dela tambem")
	var far: Variant = _walkable_at(m, hero, FAR_M, 0)
	if far == null:
		fail_test("pre-condicao: ponto andavel a %d m" % int(FAR_M))
		return
	var fp: Vector3 = far as Vector3
	assert_false(bool(mm.call(&"is_explored", fp)), "a %d m, nunca visto" % int(FAR_M))
	var dark: Color = mm.call(&"get_color_at", fp) as Color
	assert_lt(dark.get_luminance(), MM.DARK_LUM, "nunca visto: escuro (%s)" % H.hex(dark))
	var seen: Color = mm.call(&"get_color_at", hero) as Color
	assert_gt(seen.get_luminance(), dark.get_luminance() + 0.05, "visto: mais claro que o nunca visto")
	_place_player(m, fp)
	await _step(_refresh_frames(mm) + 6)
	assert_true(bool(mm.call(&"is_explored", fp)), "depois de ir la: visto")
	_place_player(m, hero)
	await _step(_refresh_frames(mm) + 6)
	assert_true(bool(mm.call(&"is_explored", fp)), "voltou: o lugar continua lembrado como visto")
	assert_gt((mm.call(&"get_color_at", fp) as Color).get_luminance(), dark.get_luminance() + 0.05,
		"o lugar visto continua claro no minimapa (nao volta a escurecer)")


# === marcadores ================================================================================

func _check_marker_shape(mm: Control, markers: Array) -> void:
	for v: Variant in markers:
		if not (v is Dictionary):
			fail_test("marcador nao e Dictionary: %s" % v)
			continue
		var d: Dictionary = v
		assert_true(MM.KINDS.has(str(d.get("kind", ""))), "kind valido (%s)" % d.get("kind"))
		if not (d.get("pos") is Vector2) or not (d.get("world") is Vector3):
			fail_test("marcador com 'pos' (Vector2, minimapa) e 'world' (Vector3): %s" % d)
			continue
		assert_lt((d["pos"] as Vector2).distance_to(_w2m(mm, d["world"] as Vector3)), 1.5,
			"pos = world_to_minimap(world) (%s)" % d.get("kind"))


func test_heroina_sempre_marcada_com_a_direcao() -> void:
	var m: Node = await _mode()
	var mm: Control = _mm(m)
	if mm == null:
		return
	var hero: Node3D = _player(m)
	for dir: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)]:
		hero.call(&"command_move", hero.global_position + dir * 20.0)
		await _step(_refresh_frames(mm) + 4)
		var ms: Array = _markers(mm)
		_check_marker_shape(mm, ms)
		var hs: Array = MM.of_kind(ms, MM.K_HERO)
		assert_eq(hs.size(), 1, "exatamente um marcador da heroina")
		if hs.size() != 1:
			return
		var h: Dictionary = hs[0]
		var w: Vector3 = h["world"] as Vector3
		assert_lt(Vector2(w.x - hero.global_position.x, w.z - hero.global_position.z).length(), 1.5,
			"marcador na posicao dela (atraso <= 1 periodo de update_hz)")
		if not (h.get("dir") is Vector2):
			fail_test("contrato D-166: marcador da heroina com 'dir' (Vector2 unitario, direcao dela no minimapa)")
			return
		var want: Vector2 = (_w2m(mm, w + dir * 5.0) - _w2m(mm, w)).normalized()
		assert_gt((h["dir"] as Vector2).normalized().dot(want), 0.9, "seta na direcao em que ela anda (%s vs %s)" % [h["dir"], want])
	hero.call(&"stop")


func test_inimigos_so_quando_visiveis() -> void:
	var m: Node = await _mode({"enemies": [[-14, 0, -14], [14, 0, 14]]})
	var mm: Control = _mm(m)
	if mm == null:
		return
	var regs: Array = _regulars(m)
	if regs.size() < 2:
		fail_test("pre-condicao: 2 inimigos")
		return
	var hero: Vector3 = _player(m).global_position
	var near: Variant = _walkable_at(m, hero, NEAR_M, 1)
	var far: Variant = _walkable_at(m, hero, FAR_M, 0)
	if near == null or far == null:
		fail_test("pre-condicao: pontos perto (visivel) e longe")
		return
	var a: Node3D = regs[0] as Node3D
	var b: Node3D = regs[1] as Node3D
	_place_unit(m, a, near)
	_place_unit(m, b, far)
	await _step(_refresh_frames(mm) + 6)
	assert_true(a.is_visible_in_tree(), "pre-condicao: o inimigo perto esta a vista")
	assert_false(b.is_visible_in_tree(), "pre-condicao: o inimigo longe esta na nevoa")
	var ms: Array = _markers(mm)
	_check_marker_shape(mm, ms)
	assert_not_null(MM.near_world(ms, MM.K_ENEMY, a.global_position, 1.5), "inimigo visivel: marcado")
	assert_null(MM.near_world(ms, MM.K_ENEMY, b.global_position, 3.0), "inimigo na nevoa: sem marcador")
	assert_eq(MM.of_kind(ms, MM.K_ENEMY).size(), 1, "so um inimigo marcado")
	# O de longe chega perto: aparece. O de perto morre: some.
	var near2: Variant = _walkable_at(m, hero, NEAR_M + 1.5, 1)
	if near2 != null:
		_place_unit(m, b, near2)
	a.call(&"take_damage", 1.0e9, true)
	await _step(_refresh_frames(mm) + 6)
	ms = _markers(mm)
	if near2 != null:
		assert_not_null(MM.near_world(ms, MM.K_ENEMY, b.global_position, 1.5), "entrou na visao: marcado")
	assert_null(MM.near_world(ms, MM.K_ENEMY, a.global_position, 0.5), "morto: sem marcador")


func test_chefe_marcado_enquanto_vivo_e_visivel() -> void:
	var m: Node = await _mode({"enemies": [[-6, 0, -6]]})
	var mm: Control = _mm(m)
	if mm == null:
		return
	for e: Variant in _regulars(m):
		(e as Node).call(&"take_damage", 1.0e9, true)
	var boss: Node3D = null
	for i: int in 30:
		await _step(1)
		boss = _boss_in_list(m)
		if boss != null:
			break
	if boss == null:
		fail_test("pre-condicao (D-134): limpos os comuns, o chefe surge")
		return
	var hero: Vector3 = _player(m).global_position
	var near: Variant = _walkable_at(m, hero, NEAR_M, 1)
	if near == null:
		fail_test("pre-condicao: ponto visivel perto")
		return
	_place_unit(m, boss, near)
	await _step(_refresh_frames(mm) + 6)
	if not boss.is_visible_in_tree():
		fail_test("pre-condicao: o chefe perto da heroina esta a vista")
		return
	var ms: Array = _markers(mm)
	_check_marker_shape(mm, ms)
	assert_not_null(MM.near_world(ms, MM.K_BOSS, boss.global_position, 1.5), "chefe vivo e visivel: marcador 'chefe'")
	assert_eq(MM.of_kind(ms, MM.K_BOSS).size(), 1, "um marcador de chefe")
	assert_null(MM.near_world(ms, MM.K_ENEMY, boss.global_position, 0.05), "o chefe nao conta tambem como 'inimigo'")
	boss.call(&"take_damage", 1.0e9, true)
	await _step(_refresh_frames(mm) + 6)
	assert_eq(MM.of_kind(_markers(mm), MM.K_BOSS).size(), 0, "chefe morto: sem marcador")


func _event_cfg(kinds: Array) -> Dictionary:
	return {"events": true, "leveling": true, "loot": true, "event_kinds": kinds, "full_moon": false,
		"chest_count": 0, "item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0}


func test_eventos_disponiveis_marcados_mesmo_longe() -> void:
	var m: Node = await _mode(_event_cfg(["altar_cobica", "poco_calmo"]))
	var mm: Control = _mm(m)
	if mm == null:
		return
	var ev: Object = m.call(&"get_map_events") as Object
	if ev == null:
		fail_test("pre-condicao (D-161): get_map_events()")
		return
	await _step(_refresh_frames(mm))
	var evs: Array = ev.call(&"get_events") as Array
	assert_eq(evs.size(), 2, "pre-condicao: 2 eventos")
	var ms: Array = _markers(mm)
	_check_marker_shape(mm, ms)
	assert_eq(MM.of_kind(ms, MM.K_EVENT).size(), evs.size(), "um marcador por evento disponivel")
	for e: Variant in evs:
		var pos: Vector3 = (e as Dictionary)["pos"] as Vector3
		assert_false(bool(mm.call(&"is_explored", pos)), "pre-condicao: o evento fica longe, em area nunca vista")
		assert_not_null(MM.near_world(ms, MM.K_EVENT, pos, 0.75), "evento disponivel marcado mesmo nunca visto (%s)" % pos)
	# Usado: some.
	var at: Vector3 = (evs[0] as Dictionary)["pos"] as Vector3
	var stand: Variant = _walkable_at(m, at, 1.0)
	if stand == null:
		fail_test("pre-condicao: chao andavel perto do evento")
		return
	_place_player(m, stand)
	await _step(2)
	ev.call(&"interact")
	await _step(_refresh_frames(mm) + 4)
	var st: String = str(((ev.call(&"get_events") as Array)[0] as Dictionary)["state"])
	if st == "disponivel":
		fail_test("pre-condicao: o evento foi usado")
		return
	ms = _markers(mm)
	assert_null(MM.near_world(ms, MM.K_EVENT, at, 0.75), "evento usado: sem marcador")
	assert_eq(MM.of_kind(ms, MM.K_EVENT).size(), 1, "o outro continua marcado")


func test_mercador_so_marcado_quando_aparece() -> void:
	var m: Node = await _mode(_event_cfg(["mercador_nevoa"]))
	var mm: Control = _mm(m)
	if mm == null:
		return
	await _step(_refresh_frames(mm))
	assert_eq(MM.of_kind(_markers(mm), MM.K_EVENT).size(), 0, "de dia o mercador esta oculto: sem marcador")
	(m.call(&"get_day_night") as Object).call(&"set_match_time", DN.mid_of(DN.params(), &"noite"))
	await _step(_refresh_frames(mm) + 4)
	assert_eq(MM.of_kind(_markers(mm), MM.K_EVENT).size(), 1, "a noite o mercador aparece: marcado")


func test_baus_fechados_conhecidos() -> void:
	var m: Node = await _mode({"loot": true, "leveling": true, "chest_count": 0, "item_drop_chance": 0.0,
		"elite_chance": 0.0, "elite_chest_chance": 0.0})
	var mm: Control = _mm(m)
	if mm == null:
		return
	var loot: Object = m.call(&"get_loot") as Object
	if loot == null:
		fail_test("pre-condicao (D-158 f3): get_loot()")
		return
	var hero: Vector3 = _player(m).global_position
	var near: Variant = _walkable_at(m, hero, NEAR_M, 1)
	var far: Variant = _walkable_at(m, hero, FAR_M, 0)
	if near == null or far == null:
		fail_test("pre-condicao: pontos perto e longe")
		return
	var i_near: int = int(loot.call(&"spawn_chest", (near as Vector3).x, (near as Vector3).z, true))
	var i_far: int = int(loot.call(&"spawn_chest", (far as Vector3).x, (far as Vector3).z, false))
	var chests: Array = loot.call(&"get_chests") as Array
	var p_near: Vector3 = (chests[i_near] as Dictionary)["pos"] as Vector3
	var p_far: Vector3 = (chests[i_far] as Dictionary)["pos"] as Vector3
	await _step(_refresh_frames(mm) + 4)
	var ms: Array = _markers(mm)
	_check_marker_shape(mm, ms)
	assert_not_null(MM.near_world(ms, MM.K_CHEST, p_near, 0.75), "bau fechado a vista: marcado")
	assert_null(MM.near_world(ms, MM.K_CHEST, p_far, 0.75), "bau em area nunca vista: sem marcador")
	# Visto uma vez: fica marcado mesmo longe.
	_place_player(m, p_far + Vector3(1.5, 0.0, 0.0) if bool(m.call(&"is_walkable", p_far.x + 1.5, p_far.z)) else p_far)
	await _step(_refresh_frames(mm) + 6)
	_place_player(m, hero)
	await _step(_refresh_frames(mm) + 6)
	ms = _markers(mm)
	assert_not_null(MM.near_world(ms, MM.K_CHEST, p_far, 0.75), "bau ja visto e fechado: continua marcado de longe")
	# Aberto: some. Abrir exige a heroina no chest_open_radius (D-158 f3): ela vai ate o bau.
	var beside: Variant = _walkable_at(m, p_near, 1.2)
	_place_player(m, beside as Vector3 if beside != null else p_near)
	await _step(2)
	loot.call(&"open_chest", i_near)
	await _step(_refresh_frames(mm) + 30)
	assert_true(bool(((loot.call(&"get_chests") as Array)[i_near] as Dictionary)["open"]), "pre-condicao: bau gratis aberto")
	assert_null(MM.near_world(_markers(mm), MM.K_CHEST, p_near, 0.75), "bau aberto: sem marcador")


func test_retangulo_da_camera() -> void:
	var m: Node = await _mode()
	var mm: Control = _mm(m)
	if mm == null:
		return
	await _step(_refresh_frames(mm))
	var cam: Camera3D = MM.camera_of(m)
	if cam == null:
		fail_test("pre-condicao: camera")
		return
	var r: Rect2 = mm.call(&"get_camera_rect") as Rect2
	var hero: Vector3 = _player(m).global_position
	assert_true(r.has_point(_w2m(mm, hero)), "a camera presa nela: o retangulo contem a heroina")
	assert_gt(r.size.x, 2.0, "retangulo com largura")
	assert_gt(r.size.y, 2.0, "retangulo com altura")
	assert_lt(r.size.x, _side(mm) * 0.5, "retangulo bem menor que o mundo")
	var vs: Vector2 = cam.get_viewport().get_visible_rect().size
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]
	var tol: float = maxf(3.0, 0.15 * maxf(r.size.x, r.size.y))
	for px: Vector2 in [Vector2.ZERO, Vector2(vs.x, 0.0), Vector2(0.0, vs.y), vs]:
		var q: Vector2 = _w2m(mm, MM.ground_under(cam, px, hero.y))
		var best: float = INF
		for c: Vector2 in corners:
			best = minf(best, c.distance_to(q))
		assert_lt(best, tol, "canto da tela %s no chao cai num canto do retangulo (%s, %s)" % [px, q, r])
	# A camera acompanha: o retangulo anda com ela.
	var far: Variant = _walkable_at(m, hero, 40.0)
	if far == null:
		return
	_place_player(m, far)
	var cc: Object = m.call(&"get_camera_controller") as Object
	if cc != null and cc.has_method(&"snap"):
		cc.call(&"snap")
	await _step(_refresh_frames(mm) + 6)
	var r2: Rect2 = mm.call(&"get_camera_rect") as Rect2
	assert_true(r2.has_point(_w2m(mm, far as Vector3)), "o retangulo seguiu a camera")
	assert_gt(r2.get_center().distance_to(r.get_center()), 5.0, "o retangulo mudou de lugar")


# === custo (D-002) =============================================================================

func test_marcadores_no_maximo_update_hz() -> void:
	var m: Node = await _mode({"enemies": [[-4, 0, -4], [4, 0, 4]]})
	var mm: Control = _mm(m)
	if mm == null:
		return
	var p: Resource = _p(mm)
	if p == null:
		return
	var hz: float = float(p.get(&"update_hz"))
	_player(m).call(&"command_move", _player(m).global_position + Vector3(20.0, 0.0, 0.0))
	var c0: int = int(mm.call(&"get_marker_update_count"))
	await _step(120)
	var n: int = int(mm.call(&"get_marker_update_count")) - c0
	assert_lte(n, int(ceil(hz * 2.0)) + 1, "em 2 s: no maximo update_hz x 2 atualizacoes (%d, %.0f Hz)" % [n, hz])
	assert_gte(n, int(floor(hz * 2.0 * 0.5)), "e atualiza de verdade (%d em 2 s)" % n)
	assert_eq(int(mm.call(&"get_build_count")), 1, "atualizar marcadores nao remonta o terreno")


func _subtree_count(n: Node) -> int:
	var c: int = 1
	for ch: Node in n.get_children():
		c += _subtree_count(ch)
	return c


## Objetos criados em 120 quadros com a partida rodando (heroina andando, inimigos a vista).
func _object_growth(on: bool) -> Dictionary:
	var extra: Dictionary = {"enemies": [[-4, 0, -4], [4, 0, 4], [-30, 0, 30]]}
	if not on:
		extra[MM.KEY] = false
	var m: Node = await _mode(extra)
	if m == null:
		return {}
	await _step(60)
	var hero: Node3D = _player(m)
	hero.call(&"command_move", hero.global_position + Vector3(12.0, 0.0, 0.0))
	var mm: Control = m.call(&"get_minimap") as Control if on and m.has_method(&"get_minimap") else null
	var nodes0: int = _subtree_count(mm) if mm != null else 0
	var o0: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	await _step(120)
	var o1: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var nodes1: int = _subtree_count(mm) if mm != null else 0
	var had_mm: bool = mm != null  # antes do queue_free: o minimapa e liberado junto com o modo
	m.queue_free()
	await _step(3)
	return {"objects": o1 - o0, "nodes0": nodes0, "nodes1": nodes1, "mm": had_mm}


func test_sem_alocacao_por_quadro() -> void:
	var off: Dictionary = await _object_growth(false)
	var on: Dictionary = await _object_growth(true)
	if not bool(on.get("mm", false)):
		fail_test("contrato D-166: get_minimap() com '%s' = true" % MM.KEY)
		return
	assert_eq(int(on["nodes1"]), int(on["nodes0"]), "nenhum no criado no minimapa durante a partida (pool)")
	assert_lte(float(on["objects"]) - float(off["objects"]), 10.0,
		"o minimapa nao cria objetos por quadro nem por atualizacao (com %d, sem %d em 120 quadros)" % [int(on["objects"]), int(off["objects"])])
