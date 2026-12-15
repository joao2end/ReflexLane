extends "res://tests/_support/contract_test.gd"
## D-117 (relevo e realismo do mundo do Kiting), parte 2: o jogo sobre o relevo.
## - O chao (Chao3D) segue o relevo e leva as mascaras de altura, declive e umidade; a decoracao
##   aparece assentada no chao.
## - Heroina, inimigos e coletaveis ficam no chao em qualquer altura; a heroina sobe e desce uma
##   encosta andando, sem saltos; projeteis seguem o chao; a camera acompanha a altura.
## - Colinas nao tapam a visao (nevoa); penhascos tapam.
## Construido em cima da D-115; com a D-115 pronta e plana falha pelo motivo da D-117 (nenhum
## ponto andavel fora do chao 0, chao sem relevo...).
## Contrato: tests/CONTRATO_relevo.md.

const Deco = preload("res://tests/_support/decoracao.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const DIFFICULTY: String = "res://src/core/difficulty.gd"
const MAP_SEED: int = 1001
const ELO: String = "bronze"
const RANGED: String = "ranged"
const MODE_API: PackedStringArray = ["get_map_bounds", "is_walkable", "get_ground_height", "get_player",
	"get_enemies", "get_fog", "get_terrain_map", "get_terrain_field", "get_run", "get_projectiles", "get_pickups"]

const SEARCH_MAX: float = 110.0
const SEARCH_STEP: float = 4.0
const HIGH_SPOT: float = 2.0
const CAMERA_SPOT: float = 3.0
const SPOT_MAX_SLOPE: float = 15.0
const Y_TOL: float = 0.1
const ENEMY_Y_TOL: float = 0.15
const PICK_Y_TOL: float = 0.05
const SLOPE_LEN: float = 12.0
const SLOPE_MIN_DH: float = 2.0
const SLOPE_STEP: float = 0.5
const SLOPE_TOL: float = 2.0
const ARRIVE: float = 0.5
const TRIP_FACTOR: float = 1.6
const TRIP_EXTRA_S: float = 1.0
const SETTLE_S: float = 2.5
const CAM_TOL: float = 1.5
const CAM_HEIGHT_TOL: float = 0.5
const PROJ_MIN_DH: float = 1.0
const PROJ_RANGE_FRAC: float = 0.8
const PROJ_CLEAR_DEV: float = 0.35
const PROJ_MIN_CLEAR: float = 0.05
const PROJ_MIN_SAMPLES: int = 5
const EYE: float = 1.5
const HILL_RISE: float = 0.3
const VIS_MARGIN: float = 2.0
const FOG_HEROES: int = 60
const FOG_DIRS: int = 16
const CLIFF_EXTRA: float = 10.0
const GROUND_WIN: float = 60.0
const GROUND_Y_TOL: float = 0.12
const GROUND_SAMPLES: int = 300
const MASK_H_TOL: float = 0.05
const MASK_S_TOL: float = 0.12
const MASK_W_TOL: float = 0.1
const MASK_SLOPE_FULL: float = 45.0
const MIN_RELIEF_SHARE: float = 0.8
const DECO_Y_SINK: float = 0.3
const DECO_Y_FLOAT: float = 0.05


# === helpers =====================================================================================

func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": ELO, "player_pos": [0, 0, 0], "enemies_passive": true, "map_seed": MAP_SEED, "enemies": []}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in MODE_API:
		if not need_method(m, meth):
			return null
	var map: Object = m.call(&"get_terrain_map") as Object
	if map == null or not need_method(map, "get_slope_deg") or not need_method(map, "get_water_level"):
		return null
	await wait_physics_frames(3)
	return m


func _rules() -> Resource:
	return load(RULES_DATA) if ResourceLoader.exists(RULES_DATA) else null


func _num(name: String, fallback: float) -> float:
	var r: Resource = _rules()
	if r == null or not (name in r):
		fail_test("contrato D-117: %s sem %s" % [RULES_DATA, name])
		return fallback
	return float(r.get(name))


func _player(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _map(m: Node) -> Object:
	return m.call(&"get_terrain_map") as Object


func _walk(m: Node, x: float, z: float) -> bool:
	return bool(m.call(&"is_walkable", x, z))


func _h(m: Node, x: float, z: float) -> float:
	return float(m.call(&"get_ground_height", x, z))


func _slope(m: Node, x: float, z: float) -> float:
	return float(_map(m).call(&"get_slope_deg", x, z))


## Andavel com folga de 0,6 m em 4 direcoes.
func _roomy(m: Node, x: float, z: float) -> bool:
	return _walk(m, x, z) and _walk(m, x + 0.6, z) and _walk(m, x - 0.6, z) and _walk(m, x, z + 0.6) and _walk(m, x, z - 0.6)


## Pontos andaveis (grade de SEARCH_STEP m, do inicio para fora) com |altura| >= min_abs e declive
## <= SPOT_MAX_SLOPE; ate `count`.
func _high_spots(m: Node, min_abs: float, count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var r: float = SEARCH_STEP
	while r <= SEARCH_MAX and out.size() < count:
		var n: int = int(ceil(TAU * r / SEARCH_STEP))
		for k: int in n:
			var a: float = TAU * float(k) / float(n)
			var x: float = cos(a) * r
			var z: float = sin(a) * r
			if not _roomy(m, x, z):
				continue
			var hh: float = _h(m, x, z)
			if absf(hh) >= min_abs and _slope(m, x, z) <= SPOT_MAX_SLOPE:
				out.append(Vector3(x, hh, z))
				if out.size() >= count:
					break
		r += SEARCH_STEP
	return out


func _camera(m: Node) -> Camera3D:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
	return cam


func _focus(cam: Camera3D, y: float) -> Vector2:
	var fwd: Vector3 = -cam.global_transform.basis.z
	var hit: Variant = Plane(Vector3.UP, y).intersects_ray(cam.global_position, fwd)
	return Vector2((hit as Vector3).x, (hit as Vector3).z) if hit != null else Vector2(INF, INF)


static func _ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Reta a -> b andavel (folga) a cada SLOPE_STEP, sem degrau acima do declive limite.
func _straight_walkable(m: Node, a: Vector3, b: Vector3, max_s: float) -> bool:
	var n: int = maxi(int(ceil(_ground_dist(a, b) / SLOPE_STEP)), 1)
	var lim: float = tan(deg_to_rad(max_s)) * _ground_dist(a, b) / float(n) + 0.02
	var prev: float = _h(m, a.x, a.z)
	for i: int in range(1, n + 1):
		var q: Vector3 = a.lerp(b, float(i) / float(n))
		if not _roomy(m, q.x, q.z):
			return false
		var hh: float = _h(m, q.x, q.z)
		if absf(hh - prev) > lim:
			return false
		prev = hh
	return bool(_map(m).call(&"is_clear", a, b))


## Encosta reta: {a (baixo), b (alto)} com |dh| >= SLOPE_MIN_DH em SLOPE_LEN m, ou {}.
func _slope_segment(m: Node) -> Dictionary:
	var max_s: float = _num("max_walk_slope_deg", 28.0)
	var r: float = SEARCH_STEP * 6.0
	while r <= SEARCH_MAX:
		var n: int = int(ceil(TAU * r / SEARCH_STEP))
		for k: int in n:
			var ang: float = TAU * float(k) / float(n)
			var a: Vector3 = Vector3(cos(ang) * r, 0.0, sin(ang) * r)
			if not _roomy(m, a.x, a.z):
				continue
			a.y = _h(m, a.x, a.z)
			for d: int in 8:
				var dir: Vector3 = Vector3(cos(TAU * float(d) / 8.0), 0.0, sin(TAU * float(d) / 8.0))
				var b: Vector3 = a + dir * SLOPE_LEN
				if not _roomy(m, b.x, b.z):
					continue
				b.y = _h(m, b.x, b.z)
				if b.y - a.y >= SLOPE_MIN_DH and _straight_walkable(m, a, b, max_s + SLOPE_TOL):
					return {"a": a, "b": b}
		r += SEARCH_STEP
	return {}


## Anda ate `target` checando chao e saltos por frame. "" ou o problema.
func _trip(m: Node, p: Node3D, target: Vector3, max_s: float) -> String:
	p.call(&"command_move", target)
	var speed: float = maxf(float(p.get("move_speed")), 0.5)
	if p.has_method(&"current_move_speed"):
		speed = maxf(float(p.call(&"current_move_speed")), 0.5)
	var dist: float = _ground_dist(p.global_position, target)
	var frames: int = int((dist / speed * TRIP_FACTOR + TRIP_EXTRA_S) * 60.0)
	var max_dy: float = speed / 60.0 * tan(deg_to_rad(max_s + SLOPE_TOL)) + 0.02
	var prev_y: float = p.global_position.y
	for f: int in frames:
		await get_tree().physics_frame
		var q: Vector3 = p.global_position
		if not _walk(m, q.x, q.z):
			return "saiu do andavel em %s" % q
		if absf(q.y - _h(m, q.x, q.z)) > Y_TOL:
			return "fora do chao em %s (chao %.2f)" % [q, _h(m, q.x, q.z)]
		if absf(q.y - prev_y) > max_dy:
			return "saltou %.2f m de altura num frame em %s" % [absf(q.y - prev_y), q]
		prev_y = q.y
		if _ground_dist(q, target) <= ARRIVE:
			return ""
	return "nao chegou a %s em %.1f s (parou em %s)" % [target, float(frames) / 60.0, p.global_position]


## Distancia (m) ate a agua mais perto (aneis de 0,5 m, 24 direcoes) ate `max_r`; INF se nao achar.
func _water_dist(field: Object, x: float, z: float, max_r: float) -> float:
	if str(field.call(&"type_at", x, z)) == "agua":
		return 0.0
	var r: float = 0.5
	while r <= max_r:
		for k: int in 24:
			var a: float = TAU * float(k) / 24.0
			if str(field.call(&"type_at", x + cos(a) * r, z + sin(a) * r)) == "agua":
				return r
		r += 0.5
	return INF


# === chao e decoracao ============================================================================

func test_chao_segue_o_relevo_e_leva_mascaras() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var ground: Node3D = m.get_node_or_null("Chao3D") as Node3D
	if ground == null:
		fail_test("contrato: o modo tem o filho Chao3D")
		return
	var gen: GDScript = need_script(GENERATOR)
	if gen == null:
		return
	var w: Dictionary = gen.call(&"generate_world", load(RULES_DATA), load(LIBRARY), MAP_SEED)
	if not w.has("relief"):
		fail_test("contrato D-117: generate_world sem 'relief'")
		return
	var rel: Vector2 = w["relief"]
	var span: float = maxf(rel.y - rel.x, 0.001)
	var wet_d: float = _num("wet_distance", 6.0)
	var rr: Vector2 = (_rules().get("relief_range") as Vector2) if _rules() != null and "relief_range" in _rules() else Vector2(8, 12)
	var field: Object = m.call(&"get_terrain_field") as Object
	var lo: float = INF
	var hi: float = -INF
	var bad_y: PackedStringArray = []
	var bad_mask: PackedStringArray = []
	var no_color: int = 0
	var checked: int = 0
	var uses_color: bool = false
	for mi: MeshInstance3D in ground.find_children("*", "MeshInstance3D", true, false):
		var mat: Material = mi.material_override if mi.material_override != null else (mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null)
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and (mat as ShaderMaterial).shader.code.contains("COLOR"):
			uses_color = true
		if mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var cols: Variant = arr[Mesh.ARRAY_COLOR]
			var every: int = maxi(verts.size() / GROUND_SAMPLES, 1)
			for i: int in verts.size():
				var v: Vector3 = mi.global_transform * verts[i]
				lo = minf(lo, v.y)
				hi = maxf(hi, v.y)
				if i % every != 0 or absf(v.x) > GROUND_WIN or absf(v.z) > GROUND_WIN:
					continue
				if not _walk(m, v.x, v.z):
					continue
				checked += 1
				var gh: float = _h(m, v.x, v.z)
				if absf(v.y - gh) > GROUND_Y_TOL and bad_y.size() < 5:
					bad_y.append("vertice %s, chao %.2f" % [v, gh])
				if not (cols is PackedColorArray) or (cols as PackedColorArray).size() != verts.size():
					no_color += 1
					continue
				var c: Color = (cols as PackedColorArray)[i]
				var want_r: float = (gh - rel.x) / span
				var want_g: float = clampf(_slope(m, v.x, v.z) / MASK_SLOPE_FULL, 0.0, 1.0)
				var want_b: float = clampf(1.0 - _water_dist(field, v.x, v.z, wet_d + 1.0) / wet_d, 0.0, 1.0)
				if (absf(c.r - want_r) > MASK_H_TOL or absf(c.g - want_g) > MASK_S_TOL or absf(c.b - want_b) > MASK_W_TOL) and bad_mask.size() < 5:
					bad_mask.append("%s: cor %s, esperado (%.2f, %.2f, %.2f)" % [v, c, want_r, want_g, want_b])
	assert_gt(checked, 50, "vertices do chao andavel na janela de %.0f m" % GROUND_WIN)
	assert_gte(hi - lo, rr.x * MIN_RELIEF_SHARE, "D-117: o chao (Chao3D) tem relevo: vertices de %.2f a %.2f m" % [lo, hi])
	assert_eq(bad_y.size(), 0, "D-117: vertices do chao na altura do chao logico:\n%s" % "\n".join(bad_y))
	assert_eq(no_color, 0, "D-117: o chao leva as mascaras em COLOR por vertice (%d vertices sem cor)" % no_color)
	assert_eq(bad_mask.size(), 0, "D-117: mascaras do chao (R altura, G declive, B umidade):\n%s" % "\n".join(bad_mask))
	assert_true(uses_color, "D-117: o ShaderMaterial do chao le as mascaras (COLOR)")


func test_decoracao_assentada_no_chao_do_relevo() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var deco: Node3D = m.get_node_or_null("Decoracao3D") as Node3D
	if deco == null:
		fail_test("contrato: o modo tem o filho Decoracao3D")
		return
	var bad: PackedStringArray = []
	var high: int = 0
	for inst: Dictionary in Deco.instances(deco):
		var o: Vector3 = (inst["xf"] as Transform3D).origin
		var gh: float = _h(m, o.x, o.z)
		if absf(gh) >= 1.0:
			high += 1
		if (o.y < gh - DECO_Y_SINK or o.y > gh + DECO_Y_FLOAT) and bad.size() < 5 and str(inst["m"]).find("ponte") < 0:
			bad.append("'%s' em %s, chao %.2f" % [inst["m"], o, gh])
	assert_eq(bad.size(), 0, "D-117: decoracao assentada no chao:\n%s" % "\n".join(bad))
	assert_gt(high, 0, "D-117: ha decoracao em chao com altura != 0 nos blocos ativos")


# === unidades e coletaveis no chao ===============================================================

func test_heroina_fica_no_chao_em_qualquer_altura() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var spots: Array[Vector3] = _high_spots(m, HIGH_SPOT, 2)
	assert_gte(spots.size(), 1, "D-117: ha chao andavel a >= %.1f m de altura (relevo)" % HIGH_SPOT)
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	for s: Vector3 in spots:
		p.call(&"reset_to", Vector3(s.x, 0.0, s.z))
		await wait_physics_frames(3)
		assert_almost_eq(p.global_position.y, s.y, Y_TOL, "D-117: reset_to em (%.1f, %.1f) poe a heroina no chao (%.2f)" % [s.x, s.z, s.y])
	# Comecando num ponto alto pelo cenario (player_pos com y = 0).
	if spots.is_empty():
		return
	var m2: Node = await _mode({"player_pos": [spots[0].x, 0.0, spots[0].z]})
	if m2 == null:
		return
	assert_almost_eq(_player(m2).global_position.y, spots[0].y, Y_TOL, "D-117: player_pos do cenario fica no chao")


func test_heroina_sobe_e_desce_encosta_andando() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var seg: Dictionary = _slope_segment(m)
	if seg.is_empty():
		fail_test("D-117: nenhuma encosta andavel reta de %.0f m subindo >= %.1f m perto do inicio" % [SLOPE_LEN, SLOPE_MIN_DH])
		return
	var a: Vector3 = seg["a"]
	var b: Vector3 = seg["b"]
	var max_s: float = _num("max_walk_slope_deg", 28.0)
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	p.call(&"reset_to", a)
	await wait_physics_frames(3)
	var up: String = await _trip(m, p, b, max_s)
	assert_eq(up, "", "D-117: sobe a encosta %s -> %s: %s" % [a, b, up])
	assert_almost_eq(p.global_position.y, b.y, Y_TOL, "D-117: no alto da encosta")
	var down: String = await _trip(m, p, a, max_s)
	assert_eq(down, "", "D-117: desce a encosta %s -> %s: %s" % [b, a, down])
	assert_almost_eq(p.global_position.y, a.y, Y_TOL, "D-117: no pe da encosta")


func test_inimigos_ficam_no_chao_do_relevo() -> void:
	var probe: Node = await _mode()
	if probe == null:
		return
	var spots: Array[Vector3] = _high_spots(probe, CAMERA_SPOT, 2)
	if spots.size() < 2:
		fail_test("D-117: poucos pontos andaveis a >= %.0f m de altura" % CAMERA_SPOT)
		return
	var hero: Vector3 = spots[0]
	var e_pos: Vector3 = spots[1]
	# Inimigo do cenario num ponto alto (y = 0 no cenario) e fases surgindo em volta dela.
	var m: Node = await _mode({"player_pos": [hero.x, 0.0, hero.z], "phase": 3, "enemies_passive": false,
		"enemies": [[e_pos.x, 0.0, e_pos.z]]})
	if m == null:
		return
	_player(m).call(&"grant_invulnerability", 999.0)
	var es: Array = m.call(&"get_enemies")
	assert_gt(es.size(), 0, "tem inimigos")
	if not es.is_empty():
		var first: Node3D = es[0] as Node3D
		assert_almost_eq(first.global_position.y, _h(m, first.global_position.x, first.global_position.z), ENEMY_Y_TOL,
			"D-117: inimigo do cenario em (%.1f, %.1f) nasce no chao" % [e_pos.x, e_pos.z])
	var bad: String = ""
	var off_zero: int = 0
	for f: int in 120:
		await get_tree().physics_frame
		for e: Node in m.call(&"get_enemies"):
			var q: Vector3 = (e as Node3D).global_position
			var gh: float = _h(m, q.x, q.z)
			if absf(q.y - gh) > ENEMY_Y_TOL and bad == "":
				bad = "%s (chao %.2f)" % [q, gh]
			if absf(q.y) >= 0.5:
				off_zero += 1
	assert_eq(bad, "", "D-117: inimigos andando ficam no chao: %s" % bad)
	assert_gt(off_zero, 0, "D-117: inimigos em alturas diferentes de 0")


func test_coletaveis_ficam_no_chao_longe_da_origem() -> void:
	var probe: Node = await _mode()
	if probe == null:
		return
	var spots: Array[Vector3] = _high_spots(probe, CAMERA_SPOT, 1)
	if spots.is_empty():
		fail_test("D-117: sem ponto andavel a >= %.0f m de altura" % CAMERA_SPOT)
		return
	var m: Node = await _mode({"player_pos": [spots[0].x, 0.0, spots[0].z]})
	if m == null:
		return
	_player(m).call(&"grant_invulnerability", 999.0)
	await wait_seconds(1.2)
	var pk: Object = m.call(&"get_pickups") as Object
	if pk == null:
		fail_test("sem coletaveis")
		return
	var bad: String = ""
	var off_zero: int = 0
	for i: int in int(pk.call(&"get_count")):
		if not bool(pk.call(&"is_available", i)):
			continue
		var q: Vector3 = pk.call(&"get_point", i)
		if absf(q.y - _h(m, q.x, q.z)) > PICK_Y_TOL and bad == "":
			bad = "%s (chao %.2f)" % [q, _h(m, q.x, q.z)]
		if absf(q.y) >= 0.5:
			off_zero += 1
	assert_eq(bad, "", "D-117: coletaveis no chao do relevo: %s" % bad)
	assert_gt(off_zero, 0, "D-117: coletaveis em alturas diferentes de 0 perto dela (%s)" % spots[0])


# === projeteis ===================================================================================

func test_projetil_segue_o_chao_entre_alturas_diferentes() -> void:
	var diff: GDScript = need_script(DIFFICULTY)
	var probe: Node = await _mode()
	if diff == null or probe == null:
		return
	var params: Object = diff.call(&"params", ELO) as Object
	var reach: float = float(params.get("ranged_attack_range")) * PROJ_RANGE_FRAC
	# Heroina e atirador em alturas diferentes (>= PROJ_MIN_DH), com a reta livre.
	var pair: Array = []
	for hero: Vector3 in _high_spots(probe, 0.5, 30):
		for k: int in 16:
			var a: float = TAU * float(k) / 16.0
			var s: Vector3 = hero + Vector3(cos(a), 0.0, sin(a)) * reach
			if not _roomy(probe, s.x, s.z):
				continue
			s.y = _h(probe, s.x, s.z)
			if absf(s.y - hero.y) >= PROJ_MIN_DH and bool(_map(probe).call(&"is_clear", hero, s)):
				pair = [hero, s]
				break
		if not pair.is_empty():
			break
	if pair.is_empty():
		fail_test("D-117: sem par heroina/atirador a %.1f m com desnivel >= %.1f m" % [reach, PROJ_MIN_DH])
		return
	var h: Vector3 = pair[0]
	var s2: Vector3 = pair[1]
	var m: Node = await _mode({"player_pos": [h.x, 0.0, h.z], "enemies_passive": false,
		"enemies": [{"pos": [s2.x, 0.0, s2.z], "type": RANGED}]})
	if m == null:
		return
	var run: Object = m.call(&"get_run") as Object
	var first_clear: Dictionary = {}
	var samples: int = 0
	var bad: String = ""
	for f: int in 600:
		await get_tree().physics_frame
		for pr: Variant in m.call(&"get_projectiles"):
			var n: Node3D = pr as Node3D
			if n == null or not is_instance_valid(n):
				continue
			var q: Vector3 = n.global_position
			var clear: float = q.y - _h(m, q.x, q.z)
			var id: int = n.get_instance_id()
			if not first_clear.has(id):
				first_clear[id] = clear
			samples += 1
			if bad == "" and (absf(clear - float(first_clear[id])) > PROJ_CLEAR_DEV or clear < PROJ_MIN_CLEAR):
				bad = "projetil em %s a %.2f m do chao (comecou a %.2f)" % [q, clear, first_clear[id]]
		if int(run.get("hits_taken")) >= 1:
			break
	assert_gte(samples, PROJ_MIN_SAMPLES, "o atirador disparou")
	assert_eq(bad, "", "D-117: projetil segue o chao (altura sobre o chao constante +-%.2f): %s" % [PROJ_CLEAR_DEV, bad])
	assert_gte(int(run.get("hits_taken")), 1, "D-117: o projetil acerta a heroina %.1f m acima/abaixo do atirador" % absf(s2.y - h.y))


# === camera ======================================================================================

func test_camera_acompanha_a_altura() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var cam: Camera3D = _camera(m)
	if cam == null:
		return
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	await wait_seconds(SETTLE_S)
	var off0: float = cam.global_position.y - p.global_position.y
	var spots: Array[Vector3] = _high_spots(m, CAMERA_SPOT, 1)
	if spots.is_empty():
		fail_test("D-117: sem ponto andavel a >= %.0f m de altura" % CAMERA_SPOT)
		return
	var s: Vector3 = spots[0]
	p.call(&"reset_to", Vector3(s.x, 0.0, s.z))
	await wait_seconds(SETTLE_S)
	var off: float = cam.global_position.y - p.global_position.y
	assert_almost_eq(p.global_position.y, s.y, Y_TOL, "heroina no chao em %s" % s)
	assert_almost_eq(off, off0, CAM_HEIGHT_TOL, "D-117: a camera sobe/desce com ela (altura sobre ela %.2f; no inicio %.2f)" % [off, off0])
	var f: Vector2 = _focus(cam, p.global_position.y)
	assert_lt(f.distance_to(Vector2(s.x, s.z)), CAM_TOL, "D-117: foco na heroina em %s (foco %s)" % [s, f])


# === nevoa =======================================================================================

func test_colina_nao_tapa_a_visao() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var fog: Object = m.call(&"get_fog") as Object
	var map: Object = _map(m)
	var cs: float = float(map.call(&"get_cell_size"))
	var r: float = float(fog.get("vision_radius"))
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	var cases: int = 0
	var bad: String = ""
	for hero: Vector3 in _high_spots(m, 0.5, FOG_HEROES):
		var hits: Array[Vector3] = []
		for k: int in FOG_DIRS:
			var a: float = TAU * float(k) / float(FOG_DIRS)
			var t: Vector3 = hero + Vector3(cos(a), 0.0, sin(a)) * (r - VIS_MARGIN)
			if not _walk(m, t.x, t.z):
				continue
			t.y = _h(m, t.x, t.z)
			# Reta sem celula que tape e so com chao andavel, mas o relevo sobe acima da linha do olhar.
			var n: int = int(ceil((r - VIS_MARGIN) / 0.25))
			var open: bool = true
			var rise: float = -INF
			for sidx: int in range(1, n):
				var u: float = float(sidx) / float(n)
				var q: Vector3 = hero.lerp(t, u)
				if not _walk(m, q.x, q.z) or bool(map.call(&"is_cell_blocked", floori(q.x / cs), floori(q.z / cs))):
					open = false
					break
				var sight: float = lerpf(hero.y + EYE, t.y, u)
				rise = maxf(rise, _h(m, q.x, q.z) - sight)
			if open and rise >= HILL_RISE:
				hits.append(t)
		if hits.is_empty():
			continue
		p.call(&"reset_to", Vector3(hero.x, 0.0, hero.z))
		await wait_physics_frames(2)
		fog.call(&"refresh")
		for t: Vector3 in hits:
			cases += 1
			if not bool(fog.call(&"is_point_visible", t.x, t.z)) and bad == "":
				bad = "de %s nao ve %s atras da colina" % [hero, t]
		if cases >= 6:
			break
	assert_gt(cases, 0, "D-117: achou colina entre a heroina e um ponto dentro do raio de visao")
	assert_eq(bad, "", "D-117: colina nao tapa a visao (nevoa): %s" % bad)


func test_penhasco_tapa_a_visao() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var fog: Object = m.call(&"get_fog") as Object
	var field: Object = m.call(&"get_terrain_field") as Object
	var r: float = float(fog.get("vision_radius"))
	var max_s: float = _num("max_walk_slope_deg", 28.0)
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	var cases: int = 0
	var bad: String = ""
	for hero: Vector3 in _high_spots(m, 0.0, FOG_HEROES):
		var hits: Array[Vector3] = []
		for k: int in FOG_DIRS:
			var a: float = TAU * float(k) / float(FOG_DIRS)
			var t: Vector3 = hero + Vector3(cos(a), 0.0, sin(a)) * (r - VIS_MARGIN)
			if not _walk(m, t.x, t.z):
				continue
			var n: int = int(ceil((r - VIS_MARGIN) / 0.25))
			var cliff: bool = false
			for sidx: int in range(1, n):
				var q: Vector3 = hero.lerp(t, float(sidx) / float(n))
				if not _walk(m, q.x, q.z) and str(field.call(&"type_at", q.x, q.z)) != "agua" \
						and _slope(m, q.x, q.z) >= max_s + CLIFF_EXTRA:
					cliff = true
					break
			if cliff:
				hits.append(t)
		if hits.is_empty():
			continue
		p.call(&"reset_to", Vector3(hero.x, 0.0, hero.z))
		await wait_physics_frames(2)
		fog.call(&"refresh")
		for t: Vector3 in hits:
			cases += 1
			if bool(fog.call(&"is_point_visible", t.x, t.z)) and bad == "":
				bad = "de %s ve %s atras do penhasco" % [hero, t]
		if cases >= 6:
			break
	assert_gt(cases, 0, "D-117: achou penhasco entre a heroina e um ponto dentro do raio de visao")
	assert_eq(bad, "", "D-117: penhasco tapa a visao (nevoa): %s" % bad)
