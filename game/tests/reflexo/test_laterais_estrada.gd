extends "res://tests/_support/terreno_reflexo.gd"
## D-101 (Reflexo): laterais da estrada com vegetacao (Ultimate Nature, D-084) e estruturas
## futuristas (postes de luz, placas) dos dois lados, alem dos trilhos (D-090), passando junto
## com a estrada (mesma velocidade: o parallax e o da propria perspectiva, D-091). Uma faixa de
## periodo fixo (dados: res://data/terreno/decoracao/reflexo_laterais.json) montada uma vez em
## MultiMesh e deslocada pelo deslocamento da estrada: nada nasce/some na frente da camera,
## nenhum buffer e reescrito durante a partida. Nada dentro das faixas, nada tapando a estrada
## na tela entre a linha da heroina e a de nascimento, cores calmas (D-019, D-088).
## Contrato: tests/CONTRATO_cenario_detalhes.md.

const Deco = preload("res://tests/_support/decoracao.gd")

const DATA_SIDES: String = "res://data/terreno/decoracao/reflexo_laterais.json"
const LIBRARY: String = "res://data/terreno/modulos.tres"
## No da faixa lateral (filho de TerrenoDinamico).
const SIDES_NODE: String = "Laterais"
## Borda de fora dos trilhos: meia estrada + RAIL_OFFSET (0,12) + RAIL_WIDTH (0,3).
const RAIL_OUT: float = 0.42
const ELOS: PackedStringArray = ["bronze", "desafiante"]
const FIXED_ROAD: float = 3.0
## Janela vista pela camera ao longo da estrada: do nascimento (s = -spawn_distance) ate a
## camera (s = hero_line + BACK da ReflexoRoadCamera, 9 m).
const CAM_BACK: float = 9.0
## Por lado, dentro da janela.
const MIN_PER_SIDE: int = 12
const MIN_PROPS_PER_SIDE: int = 2
const MIN_NATURE_MODELS: int = 4
## Maior trecho da janela sem nenhuma instancia num lado (m).
const MAX_GAP: float = 6.0
const MIN_PERIOD: float = 8.0
const MIN_SCALE_SPREAD: float = 1.2
const MIN_Y: float = -0.2
const MAX_Y: float = 1.0
## Movimento: quadros medidos e folga (1 passo da estrada + 5 cm).
const MOVE_FRAMES: PackedInt32Array = [30, 47]
const MATCH_EPS: float = 0.05
## Tela: area total das instancias por cima do trapezio da estrada (fracao do trapezio).
const MAX_ROAD_OVERLAP: float = 0.01
## Orcamento (D-002).
const MAX_NODES: int = 24
const MAX_MMI: int = 16
const MAX_DRAWS: int = 24
const MAX_TRIS: int = 80000
const POOL_FRAMES: int = 120
## Legibilidade.
const MAX_LUMA: float = 0.8
const MAX_SAT: float = 0.85
const MIN_RED_GAP: float = 0.1
const MAX_EMISSION: float = 1.0


## Modo com a estrada a velocidade fixa. `keep` = false: o chamador libera com drop() (laços
## por elo nao deixam dois modos com camera ao mesmo tempo).
func _road_mode(elo: String, keep: bool = true) -> Node:
	return await mode({"elo": elo, "road_speed": FIXED_ROAD}, keep)


func _terrain(m: Node) -> Node:
	return m.get_node_or_null(NODE_NAME) if m != null else null


func _sides(m: Node) -> Node3D:
	var t: Node = _terrain(m)
	if t == null:
		fail_test("contrato: sem %s no Reflexo com a estrada" % NODE_NAME)
		return null
	var n: Node = t.get_node_or_null(SIDES_NODE)
	if n == null or not (n is Node3D):
		fail_test("contrato: %s nao tem o filho Node3D %s (laterais da estrada, D-101)" % [NODE_NAME, SIDES_NODE])
		return null
	return n as Node3D


func _half(m: Node) -> float:
	return float(_terrain(m).call(&"half_road"))


func _window(m: Node) -> Vector2:
	var hero: float = g_opt("hero_line")
	if is_nan(hero):
		hero = 0.0
	return Vector2(-g("spawn_distance"), hero + CAM_BACK)


## Instancias da faixa em coordenadas da estrada: [{m, s, c, k (escala), corners, xf}].
func _snap(m: Node, sides: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: Dictionary in Deco.instances(sides):
		var xf: Transform3D = i["xf"]
		var p: Vector2 = Vector2(xf.origin.x, xf.origin.z)
		out.append({"m": str(i["m"]), "s": along_of(m, p), "c": cross_of(m, p), "k": Deco.scale_of(xf),
			"corners": Deco.corners(i), "xf": xf})
	return out


func _in_window(e: Dictionary, w: Vector2) -> bool:
	return float(e["s"]) >= w.x and float(e["s"]) <= w.y


func _prop_ids() -> Dictionary:
	var out: Dictionary = {}
	if not ResourceLoader.exists(LIBRARY):
		return out
	for mod: Resource in load(LIBRARY).get("modules"):
		if mod == null:
			continue
		var tags: PackedStringArray = mod.get("tags")
		if (tags.has("decoracao") or tags.has("luz")) and not tags.has("natureza"):
			out[str(mod.get("id"))] = true
	return out


# --- dados ---------------------------------------------------------------------------------------

func test_dados_das_laterais() -> void:
	if not FileAccess.file_exists(DATA_SIDES):
		fail_test("contrato: falta %s (faixa das laterais da estrada, D-101)" % DATA_SIDES)
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_SIDES))
	if not (d is Dictionary):
		fail_test("%s invalido" % DATA_SIDES)
		return
	var data: Dictionary = d
	var period: float = float(data.get("period", 0.0))
	assert_gte(period, MIN_PERIOD, "period (m, comprimento da faixa que se repete) >= %.0f" % MIN_PERIOD)
	var nm: Dictionary = Deco.nature_models()
	var props: Dictionary = _prop_ids()
	var sides: Dictionary = {}
	var bad: PackedStringArray = []
	var items: Variant = data.get("items", [])
	if not (items is Array) or (items as Array).is_empty():
		fail_test("%s sem items" % DATA_SIDES)
		return
	for v: Variant in items:
		var it: Dictionary = v if v is Dictionary else {}
		var mid: String = str(it.get("m", ""))
		if not nm.has(mid) and not props.has(mid):
			bad.append("modelo desconhecido %s" % mid)
		var side: int = int(it.get("side", 0))
		if side != -1 and side != 1:
			bad.append("%s: side %s (use -1 ou 1)" % [mid, it.get("side")])
		sides[side] = true
		var s: float = float(it.get("s", -1.0))
		if s < 0.0 or s >= period:
			bad.append("%s: s %.2f fora de [0, period)" % [mid, s])
		if float(it.get("d", -1.0)) < 0.0:
			bad.append("%s: d (distancia alem dos trilhos) < 0" % mid)
		for f: String in ["rot", "scale"]:
			if not it.has(f):
				bad.append("%s sem %s" % [mid, f])
	assert_true(sides.has(-1) and sides.has(1), "itens nos dois lados da estrada")
	assert_eq(bad.size(), 0, "\n".join(bad.slice(0, 10)))


# --- cobertura e variedade -------------------------------------------------------------------------

func test_laterais_cobrem_os_dois_lados_na_janela_da_camera() -> void:
	var m: Node = await _road_mode("ouro")
	var sides: Node3D = _sides(m)
	if sides == null:
		return
	var w: Vector2 = _window(m)
	var nm: Dictionary = Deco.nature_models()
	var props: Dictionary = _prop_ids()
	var snap: Array[Dictionary] = _snap(m, sides)
	for side: float in [-1.0, 1.0]:
		var n: int = 0
		var np: int = 0
		var models: Dictionary = {}
		var ss: Array[float] = []
		var smin: float = INF
		var smax: float = 0.0
		for e: Dictionary in snap:
			if signf(float(e["c"])) != side or not _in_window(e, w):
				continue
			n += 1
			ss.append(float(e["s"]))
			if props.has(e["m"]):
				np += 1
			if nm.has(e["m"]):
				models[e["m"]] = true
				smin = minf(smin, float(e["k"]))
				smax = maxf(smax, float(e["k"]))
			var y: float = (e["xf"] as Transform3D).origin.y
			assert_between(y, MIN_Y, MAX_Y, "%s no chao ao lado da estrada (y = %.2f)" % [e["m"], y])
		var label: String = "lado %s" % ("esquerdo" if side < 0.0 else "direito")
		assert_gte(n, MIN_PER_SIDE, "%s: >= %d instancias entre o nascimento e a camera" % [label, MIN_PER_SIDE])
		assert_gte(np, MIN_PROPS_PER_SIDE, "%s: >= %d estruturas futuristas (postes, placas)" % [label, MIN_PROPS_PER_SIDE])
		assert_gte(models.size(), MIN_NATURE_MODELS, "%s: >= %d modelos de natureza" % [label, MIN_NATURE_MODELS])
		if smin < INF:
			assert_gte(smax / maxf(smin, 0.0001), MIN_SCALE_SPREAD, "%s: variacao de escala" % label)
		ss.sort()
		var gap: float = 0.0
		var prev: float = w.x
		for s: float in ss:
			gap = maxf(gap, s - prev)
			prev = s
		gap = maxf(gap, w.y - prev)
		assert_lte(gap, MAX_GAP, "%s: trecho de %.1f m sem nada (> %.0f): faixa continua" % [label, gap, MAX_GAP])


func test_nada_dentro_das_faixas_nem_dos_trilhos() -> void:
	for elo: String in ELOS:
		var m: Node = await _road_mode(elo, false)
		var sides: Node3D = _sides(m)
		if sides == null:
			drop(m)
			return
		var limit: float = _half(m) + RAIL_OUT
		var bad: PackedStringArray = []
		for e: Dictionary in _snap(m, sides):
			var sign0: float = signf(float(e["c"]))
			for p: Vector3 in e["corners"]:
				var c: float = cross_of(m, Vector2(p.x, p.z))
				if signf(c) != sign0 or absf(c) < limit - 0.01:
					if bad.size() < 6:
						bad.append("%s em s=%.1f c=%.2f: canto em c=%.2f (limite %.2f)" % [e["m"], e["s"], e["c"], c, limit])
					break
		assert_eq(bad.size(), 0, "%s (%d faixas): decoracao dentro da estrada/trilhos:\n%s" % [elo, int(_terrain(m).call(&"get_lane_count")), "\n".join(bad)])
		drop(m)


# --- movimento com a estrada ------------------------------------------------------------------------

func test_laterais_andam_com_a_estrada_sem_surgir_na_frente_da_camera() -> void:
	var m: Node = await _road_mode("ouro")
	var sides: Node3D = _sides(m)
	if sides == null:
		return
	var w: Vector2 = _window(m)
	var tol: float = FIXED_ROAD * dt() + MATCH_EPS
	for frames: int in MOVE_FRAMES:
		var o0: float = road_offset(m)
		var a: Array[Dictionary] = _snap(m, sides)
		await tick_frames(frames)
		var o1: float = road_offset(m)
		var b: Array[Dictionary] = _snap(m, sides)
		var delta: float = o1 - o0
		assert_gt(delta, 1.0, "a estrada andou (%.2f m em %d quadros)" % [delta, frames])
		var miss: PackedStringArray = []
		var seen: int = 0
		for e: Dictionary in b:
			if not _in_window(e, w):
				continue
			seen += 1
			var found: bool = false
			for f: Dictionary in a:
				if f["m"] == e["m"] and absf(float(f["c"]) - float(e["c"])) <= MATCH_EPS \
						and absf(float(f["k"]) - float(e["k"])) <= 0.01 \
						and absf(float(f["s"]) + delta - float(e["s"])) <= tol:
					found = true
					break
			if not found and miss.size() < 6:
				miss.append("%s em s=%.2f c=%.2f" % [e["m"], e["s"], e["c"]])
		assert_gt(seen, 0, "nenhuma instancia na janela")
		assert_eq(miss.size(), 0,
			"em %d quadros a estrada andou %.2f m; estas instancias nao vieram de %.2f m atras (surgiram na tela ou andam fora do ritmo):\n%s" % [frames, delta, delta, "\n".join(miss)])


func test_faixa_montada_uma_vez_sem_reescrever_buffers() -> void:
	var m: Node = await _road_mode("ouro")
	var sides: Node3D = _sides(m)
	if sides == null:
		return
	var ids: Dictionary = {}
	for n: Node in sides.find_children("*", "", true, false):
		ids[n.get_instance_id()] = true
	var bufs: Array = Deco.buffers(sides)
	var o0: float = road_offset(m)
	await tick_frames(POOL_FRAMES)
	assert_gt(road_offset(m) - o0, 5.0, "a estrada andou")
	var after: Array[Node] = sides.find_children("*", "", true, false)
	assert_eq(after.size(), ids.size(), "nos das laterais mudaram (pool fixo)")
	for n: Node in after:
		assert_true(ids.has(n.get_instance_id()), "no novo nas laterais: %s" % n.name)
	assert_eq(Deco.buffers(sides), bufs, "buffers de MultiMesh reescritos: a faixa se move pelo transform, nao por instancia")


func test_laterais_deterministicas() -> void:
	var keys: Array = []
	for k: int in 2:
		var m: Node = await _road_mode("ouro", false)
		var sides: Node3D = _sides(m)
		if sides == null:
			drop(m)
			return
		var list: PackedStringArray = []
		for e: Dictionary in _snap(m, sides):
			list.append("%s|%.2f|%.2f" % [e["m"], e["c"], e["k"]])
		list.sort()
		keys.append(list)
		drop(m)
	assert_eq(keys[0], keys[1], "mesmas laterais em duas partidas")


# --- tela e orcamento ---------------------------------------------------------------------------------

func _area(poly: PackedVector2Array) -> float:
	var a: float = 0.0
	for i: int in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return absf(a) * 0.5


func test_laterais_nao_tapam_a_estrada_na_tela() -> void:
	for elo: String in ELOS:
		var m: Node = await _road_mode(elo, false)
		var sides: Node3D = _sides(m)
		if sides == null:
			drop(m)
			return
		await tick_frames(20)
		var cam: Camera3D = m.get_viewport().get_camera_3d()
		if cam == null:
			fail_test("sem Camera3D")
			drop(m)
			return
		var half: float = _half(m)
		var hero: float = g_opt("hero_line")
		if is_nan(hero):
			hero = 0.0
		var far: float = -g("spawn_distance")
		var trap: PackedVector2Array = PackedVector2Array([
			cam.unproject_position(at(m, hero, -half)), cam.unproject_position(at(m, hero, half)),
			cam.unproject_position(at(m, far, half)), cam.unproject_position(at(m, far, -half))])
		var road_area: float = _area(trap)
		assert_gt(road_area, 1.0, "trapezio da estrada na tela")
		var over: float = 0.0
		var worst: String = ""
		var worst_a: float = 0.0
		for e: Dictionary in _snap(m, sides):
			if float(e["s"]) < far - 10.0 or float(e["s"]) > hero + CAM_BACK:
				continue
			var pts: PackedVector2Array = PackedVector2Array()
			var behind: bool = false
			for p: Vector3 in e["corners"]:
				if cam.is_position_behind(p):
					behind = true
					break
				pts.append(cam.unproject_position(p))
			if behind:
				continue
			var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(hull, trap):
				var a: float = _area(poly)
				over += a
				if a > worst_a:
					worst_a = a
					worst = "%s em s=%.1f c=%.1f (%.0f px2)" % [e["m"], e["s"], e["c"], a]
		assert_lte(over / road_area, MAX_ROAD_OVERLAP,
			"%s: laterais cobrem %.1f%% da estrada na tela (pior: %s); perto da estrada so coisas baixas" % [elo, 100.0 * over / road_area, worst])
		drop(m)


func test_laterais_dentro_do_orcamento() -> void:
	var m: Node = await _road_mode("desafiante")
	var sides: Node3D = _sides(m)
	if sides == null:
		return
	var nodes: int = sides.find_children("*", "", true, false).size()
	assert_lte(nodes, MAX_NODES, "%d nos nas laterais (> %d)" % [nodes, MAX_NODES])
	var mmis: int = sides.find_children("*", "MultiMeshInstance3D", true, false).size()
	assert_gt(mmis, 0, "laterais em MultiMeshInstance3D")
	assert_lte(mmis, MAX_MMI, "%d MultiMeshInstance3D (> %d)" % [mmis, MAX_MMI])
	assert_eq(sides.find_children("*", "MeshInstance3D", true, false).size(), 0, "instancias repetidas em MultiMesh")
	var draws: int = Deco.draws(sides)
	assert_lte(draws, MAX_DRAWS, "%d draw calls estimados (sombra conta em dobro) > %d" % [draws, MAX_DRAWS])
	var tris: int = Deco.triangle_count(sides)
	assert_lte(tris, MAX_TRIS, "%d triangulos nas laterais > %d" % [tris, MAX_TRIS])
	assert_eq(sides.find_children("*", "Light3D", true, false).size(), 0, "sem luzes que andam (postes brilham por emissao)")
	assert_eq(sides.find_children("*", "CollisionObject3D", true, false).size(), 0, "laterais sem colisao (fora da estrada nao se anda)")


func test_laterais_legiveis() -> void:
	var m: Node = await _road_mode("ouro")
	var sides: Node3D = _sides(m)
	if sides == null:
		return
	var seen: Dictionary = {}
	var problems: PackedStringArray = []
	for t: Dictionary in Deco.triangles(sides):
		var key: String = str(t["mat"].get_instance_id() if t["mat"] != null else 0)
		if t["mat"] is BaseMaterial3D:
			key += Deco.effective_color(t).to_html(false)
		if seen.has(key):
			continue
		seen[key] = true
		var p: String = Deco.readability_problem(t, "lateral", MAX_LUMA, MAX_SAT, MIN_RED_GAP, MAX_EMISSION)
		if p != "" and problems.size() < 12:
			problems.append(p)
	assert_gt(seen.size(), 0, "nenhum material nas laterais")
	assert_eq(problems.size(), 0, "\n".join(problems))
