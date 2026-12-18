extends "res://tests/_support/contract_test.gd"
## D-117 (relevo e realismo do mundo do Kiting), parte 2: o jogo sobre o relevo.
## - O chao (Chao3D) segue o relevo e leva as mascaras de altura, declive e umidade; a decoracao
##   aparece assentada no chao.
## - Heroina, inimigos e coletaveis ficam no chao em qualquer altura; a heroina sobe e desce uma
##   encosta andando, sem saltos; projeteis seguem o chao; a camera acompanha a altura.
## - O relevo tapa a visao (nevoa) pela linha de visao 3D: crista acima da linha esconde; encosta
##   aberta e vale visto de cima continuam visiveis.
## Construido em cima da D-115; com a D-115 pronta e plana falha pelo motivo da D-117 (nenhum
## ponto andavel fora do chao 0, chao sem relevo...).
## D-133: coletaveis so existem depois de cair de inimigos; o teste de coletaveis solta com drop_item.
## Contrato: tests/CONTRATO_relevo.md.

const Deco = preload("res://tests/_support/decoracao.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const DIFFICULTY: String = "res://src/core/difficulty.gd"
const MAP_SEED: int = 1001
## Busca robusta de geometria (D-117): se a semente da vez nao tiver o caso (encosta, ponto alto,
## crista...), tenta as seguintes; o teste nao depende da sorte de uma semente so.
const SEARCH_SEEDS: Array[int] = [1001, 1002, 1003, 1004, 1005]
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
const FOG_DATA: String = "res://data/nevoa.tres"
const HILL_RISE: float = 0.3
const VALLEY_DROP: float = 2.0
const FOG_MAX_CASES: int = 6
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
## Marcador de alcance: desnivel minimo do chao no anel para o teste valer; folgas do anel no chao.
const MARKER_MIN_DH: float = 0.8
const MARKER_SINK: float = 0.02
const MARKER_MAX_ABOVE: float = 0.3


## Semente de mapa da partida da vez (_mode usa; _mode_finding troca).
var _seed: int = MAP_SEED


func before_each() -> void:
	super.before_each()
	_seed = MAP_SEED


## Tira um modo da arvore (so um modo e uma camera por vez).
func _drop(m: Node) -> void:
	if m != null and is_instance_valid(m):
		m.queue_free()
		await wait_physics_frames(1)


## Cria o modo em cada semente de SEARCH_SEEDS ate `find.call(m)` devolver algo nao vazio.
## [modo, achado] (achado vazio se nenhuma semente tiver o caso). _seed fica na semente achada.
func _mode_finding(find: Callable, cfg: Dictionary = {}) -> Array:
	var m: Node = null
	var got: Variant = null
	for sd: int in SEARCH_SEEDS:
		if m != null:
			await _drop(m)
		_seed = sd
		m = await _mode(cfg)
		if m == null:
			return [null, null]
		got = find.call(m)
		if (got is Array and not (got as Array).is_empty()) or (got is Dictionary and not (got as Dictionary).is_empty()):
			return [m, got]
	return [m, got]


# === helpers =====================================================================================

func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": ELO, "player_pos": [0, 0, 0], "enemies_passive": true, "map_seed": _seed, "enemies": []}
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


## Pontos andaveis (grade de SEARCH_STEP m, do inicio para fora) a >= min_abs m acima ou abaixo do
## chao do inicio (D-117: o inicio nao e y = 0) e declive
## <= SPOT_MAX_SLOPE; ate `count`.
func _high_spots(m: Node, min_abs: float, count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h0: float = _h(m, 0.0, 0.0)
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
			if absf(hh - h0) >= min_abs and _slope(m, x, z) <= SPOT_MAX_SLOPE:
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
	var w: Dictionary = gen.call(&"generate_world", load(RULES_DATA), load(LIBRARY), _seed)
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
		if absf(gh - _h(m, 0.0, 0.0)) >= 1.0:
			high += 1
		if (o.y < gh - DECO_Y_SINK or o.y > gh + DECO_Y_FLOAT) and bad.size() < 5 and str(inst["m"]).find("ponte") < 0:
			bad.append("'%s' em %s, chao %.2f" % [inst["m"], o, gh])
	assert_eq(bad.size(), 0, "D-117: decoracao assentada no chao:\n%s" % "\n".join(bad))
	assert_gt(high, 0, "D-117: ha decoracao em chao >= 1 m acima/abaixo do inicio nos blocos ativos")


# === unidades e coletaveis no chao ===============================================================

func test_heroina_fica_no_chao_em_qualquer_altura() -> void:
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _high_spots(mm, HIGH_SPOT, 2))
	var m: Node = found[0]
	if m == null:
		return
	var spots: Array[Vector3] = []
	if found[1] is Array:
		spots.assign(found[1])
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
	await _drop(m)
	var m2: Node = await _mode({"player_pos": [spots[0].x, 0.0, spots[0].z]})
	if m2 == null:
		return
	assert_almost_eq(_player(m2).global_position.y, spots[0].y, Y_TOL, "D-117: player_pos do cenario fica no chao")


func test_heroina_sobe_e_desce_encosta_andando() -> void:
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _slope_segment(mm))
	var m: Node = found[0]
	if m == null:
		return
	var seg: Dictionary = found[1] if found[1] is Dictionary else {}
	if seg.is_empty():
		fail_test("D-117: nenhuma encosta andavel reta de %.0f m subindo >= %.1f m em %s (mundo plano)" % [SLOPE_LEN, SLOPE_MIN_DH, SEARCH_SEEDS])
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
	var found: Array = await _mode_finding(func(mm: Node) -> Variant:
		var sp: Array[Vector3] = _high_spots(mm, CAMERA_SPOT, 2)
		return sp if sp.size() >= 2 else [])
	if found[0] == null:
		return
	var spots: Array[Vector3] = []
	if found[1] is Array:
		spots.assign(found[1])
	if spots.size() < 2:
		fail_test("D-117: poucos pontos andaveis a >= %.0f m de altura" % CAMERA_SPOT)
		return
	var hero: Vector3 = spots[0]
	var e_pos: Vector3 = spots[1]
	await _drop(found[0])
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
			if absf(q.y - _h(m, 0.0, 0.0)) >= 0.5:
				off_zero += 1
	assert_eq(bad, "", "D-117: inimigos andando ficam no chao: %s" % bad)
	assert_gt(off_zero, 0, "D-117: inimigos em alturas diferentes da do inicio")


func test_coletaveis_ficam_no_chao_longe_da_origem() -> void:
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _high_spots(mm, CAMERA_SPOT, 1))
	if found[0] == null:
		return
	var spots: Array[Vector3] = []
	if found[1] is Array:
		spots.assign(found[1])
	if spots.is_empty():
		fail_test("D-117: sem ponto andavel a >= %.0f m de altura" % CAMERA_SPOT)
		return
	await _drop(found[0])
	# D-133: nada existe no mapa no inicio (itens so caem de inimigos); a heroina fica na origem e os
	# aprimoramentos sao soltos com drop_item no ponto alto achado (vida longa), onde se confere a altura.
	var m: Node = await _mode({"pickup_lifetime_seconds": 9999.0})
	if m == null:
		return
	_player(m).call(&"grant_invulnerability", 999.0)
	await wait_seconds(0.5)
	var pk: Object = m.call(&"get_pickups") as Object
	if pk == null or not need_method(pk, "drop_item"):
		fail_test("sem coletaveis")
		return
	var dropped: int = 0
	for id: String in ["velocidade", "recarga", "ataque"]:
		var off: float = 2.0 * float(dropped)
		if int(pk.call(&"drop_item", id, spots[0].x + off, spots[0].z)) >= 0:
			dropped += 1
	assert_gt(dropped, 0, "D-133: ao menos um item caiu no ponto alto do relevo")
	await wait_physics_frames(3)
	var bad: String = ""
	var off_zero: int = 0
	for i: int in int(pk.call(&"get_count")):
		if not bool(pk.call(&"is_available", i)):
			continue
		var q: Vector3 = pk.call(&"get_point", i)
		if absf(q.y - _h(m, q.x, q.z)) > PICK_Y_TOL and bad == "":
			bad = "%s (chao %.2f)" % [q, _h(m, q.x, q.z)]
		if absf(q.y - _h(m, 0.0, 0.0)) >= 0.5:
			off_zero += 1
	assert_eq(bad, "", "D-117: coletaveis no chao do relevo: %s" % bad)
	assert_gt(off_zero, 0, "D-117: coletaveis em alturas diferentes da do inicio perto dela (%s)" % spots[0])


# === projeteis ===================================================================================

## Heroina e atirador a `reach` m, desnivel >= PROJ_MIN_DH, reta livre: [heroi, atirador] ou [].
func _shooter_pair(m: Node, reach: float) -> Array:
	for hero: Vector3 in _high_spots(m, 0.5, 60):
		for k: int in 16:
			var a: float = TAU * float(k) / 16.0
			var s: Vector3 = hero + Vector3(cos(a), 0.0, sin(a)) * reach
			if not _roomy(m, s.x, s.z):
				continue
			s.y = _h(m, s.x, s.z)
			if absf(s.y - hero.y) >= PROJ_MIN_DH and bool(_map(m).call(&"is_clear", hero, s)):
				return [hero, s]
	return []


func test_projetil_segue_o_chao_entre_alturas_diferentes() -> void:
	var diff: GDScript = need_script(DIFFICULTY)
	if diff == null:
		return
	var params: Object = diff.call(&"params", ELO) as Object
	var reach: float = float(params.get("ranged_attack_range")) * PROJ_RANGE_FRAC
	# Heroina e atirador em alturas diferentes (>= PROJ_MIN_DH), com a reta livre.
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _shooter_pair(mm, reach))
	if found[0] == null:
		return
	var pair: Array = found[1] if found[1] is Array else []
	if pair.is_empty():
		fail_test("D-117: sem par heroina/atirador a %.1f m com desnivel >= %.1f m em %s (mundo plano)" % [reach, PROJ_MIN_DH, SEARCH_SEEDS])
		return
	var h: Vector3 = pair[0]
	var s2: Vector3 = pair[1]
	await _drop(found[0])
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
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _high_spots(mm, CAMERA_SPOT, 1))
	var m: Node = found[0]
	if m == null:
		return
	var cam: Camera3D = _camera(m)
	if cam == null:
		return
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	await wait_seconds(SETTLE_S)
	var off0: float = cam.global_position.y - p.global_position.y
	var spots: Array[Vector3] = []
	if found[1] is Array:
		spots.assign(found[1])
	if spots.is_empty():
		fail_test("D-117: sem ponto andavel a >= %.0f m da altura do inicio em %s (mundo plano)" % [CAMERA_SPOT, SEARCH_SEEDS])
		return
	var s: Vector3 = spots[0]
	p.call(&"reset_to", Vector3(s.x, 0.0, s.z))
	await wait_seconds(SETTLE_S)
	var off: float = cam.global_position.y - p.global_position.y
	assert_almost_eq(p.global_position.y, s.y, Y_TOL, "heroina no chao em %s" % s)
	assert_almost_eq(off, off0, CAM_HEIGHT_TOL, "D-117: a camera sobe/desce com ela (altura sobre ela %.2f; no inicio %.2f)" % [off, off0])
	var f: Vector2 = _focus(cam, p.global_position.y)
	assert_lt(f.distance_to(Vector2(s.x, s.z)), CAM_TOL, "D-117: foco na heroina em %s (foco %s)" % [s, f])


# === nevoa: linha de visao 3D sobre o relevo (D-117) ==============================================

func _sight_heights() -> Vector2:
	if not ResourceLoader.exists(FOG_DATA):
		fail_test("falta %s" % FOG_DATA)
		return Vector2(1.5, 0.5)
	var f: Resource = load(FOG_DATA)
	for k: String in ["eye_height", "target_height"]:
		if not (k in f):
			fail_test("contrato D-117: %s sem %s" % [FOG_DATA, k])
			return Vector2(1.5, 0.5)
	return Vector2(float(f.get("eye_height")), float(f.get("target_height")))


## Casos de visao em volta de pontos andaveis: {crest: [[heroi, alvo]], open: [...], valley: [...]}.
## crest = o chao sobe >= LOS_MARGIN acima da linha olho -> alvo; open = a linha passa >= LOS_MARGIN
## acima do chao e sem celula que tape; valley = open com o alvo >= VALLEY_DROP abaixo dela.
func _sight_cases(m: Node, want: String) -> Array:
	var out: Array = []
	var fog: Object = m.call(&"get_fog") as Object
	var map: Object = _map(m)
	var cs: float = float(map.call(&"get_cell_size"))
	var r: float = float(fog.get("vision_radius"))
	var sh: Vector2 = _sight_heights()
	for hero: Vector3 in _spread_spots(m, FOG_HEROES):
		for k: int in FOG_DIRS:
			for frac: float in [0.5, 0.75, 1.0]:
				var a: float = TAU * float(k) / float(FOG_DIRS)
				var dist: float = (r - VIS_MARGIN) * frac
				var t: Vector3 = hero + Vector3(cos(a), 0.0, sin(a)) * dist
				if not _walk(m, t.x, t.z):
					continue
				t.y = _h(m, t.x, t.z)
				var eye: Vector3 = Vector3(hero.x, hero.y + sh.x, hero.z)
				var tgt: Vector3 = Vector3(t.x, t.y + sh.y, t.z)
				var n: int = int(ceil(dist / 0.25))
				var rise: float = -INF
				var cells_open: bool = true
				for sidx: int in range(1, n):
					var q: Vector3 = eye.lerp(tgt, float(sidx) / float(n))
					rise = maxf(rise, _h(m, q.x, q.z) - q.y)
					if bool(map.call(&"is_cell_blocked", floori(q.x / cs), floori(q.z / cs))):
						cells_open = false
				var kind: String = ""
				if rise >= HILL_RISE:
					kind = "crest"
				elif rise <= -HILL_RISE and cells_open:
					kind = "valley" if hero.y - t.y >= VALLEY_DROP else "open"
				if kind == want:
					out.append([hero, t])
					if out.size() >= FOG_MAX_CASES:
						return out
	return out


## Pontos andaveis (com folga) espalhados em aneis de 12 m a partir de 24 m da origem, ate `count`.
func _spread_spots(m: Node, count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var r: float = 24.0
	while r <= SEARCH_MAX and out.size() < count:
		for k: int in 12:
			var a: float = TAU * (float(k) + 0.5 * fmod(r / 12.0, 2.0)) / 12.0
			var x: float = cos(a) * r
			var z: float = sin(a) * r
			if _roomy(m, x, z):
				out.append(Vector3(x, _h(m, x, z), z))
				if out.size() >= count:
					break
		r += 12.0
	return out


## Poe a heroina em cada caso e confere fog.is_point_visible(alvo) == `visible`. "" ou o problema.
func _check_sight(m: Node, cases: Array, visible: bool) -> String:
	var fog: Object = m.call(&"get_fog") as Object
	var p: Node3D = _player(m)
	for c: Array in cases:
		var hero: Vector3 = c[0]
		var t: Vector3 = c[1]
		p.call(&"reset_to", Vector3(hero.x, 0.0, hero.z))
		await wait_physics_frames(2)
		fog.call(&"refresh")
		if bool(fog.call(&"is_point_visible", t.x, t.z)) != visible:
			return "de %s %s %s" % [hero, "nao ve" if visible else "ve", t]
	return ""


func test_crista_mais_alta_que_a_linha_de_visao_esconde_o_que_esta_atras() -> void:
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _sight_cases(mm, "crest"))
	var m: Node = found[0]
	if m == null:
		return
	_player(m).call(&"grant_invulnerability", 999.0)
	var cases: Array = found[1] if found[1] is Array else []
	assert_gt(cases.size(), 0, "D-117: achou topo/crista/penhasco acima da linha de visao dentro do raio")
	var bad: String = await _check_sight(m, cases, false)
	assert_eq(bad, "", "D-117: o relevo acima da linha de visao esconde o ponto (nevoa): %s" % bad)


func test_ponto_em_encosta_aberta_continua_visivel() -> void:
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _sight_cases(mm, "open"))
	var m: Node = found[0]
	if m == null:
		return
	_player(m).call(&"grant_invulnerability", 999.0)
	var cases: Array = found[1] if found[1] is Array else []
	assert_gt(cases.size(), 0, "achou linha de visao livre sobre o relevo")
	var bad: String = await _check_sight(m, cases, true)
	assert_eq(bad, "", "D-117: com a linha de visao livre o ponto e visivel: %s" % bad)


func test_vale_visto_de_cima_continua_visivel() -> void:
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _sight_cases(mm, "valley"))
	var m: Node = found[0]
	if m == null:
		return
	_player(m).call(&"grant_invulnerability", 999.0)
	var cases: Array = found[1] if found[1] is Array else []
	assert_gt(cases.size(), 0, "D-117: achou ponto >= %.0f m abaixo da heroina com a linha de visao livre" % VALLEY_DROP)
	var bad: String = await _check_sight(m, cases, true)
	assert_eq(bad, "", "D-117: o vale visto de cima continua visivel: %s" % bad)


# === bordas: material do chao (D-123) =============================================================

func test_shader_do_chao_sem_afiacao_forte_das_mascaras() -> void:
	# D-123: as bordas em degrau vinham de mascaras one-hot ampliadas e afiadas com pow 4 no shader.
	# A afiacao passa a ser o uniform edge_sharpness (dados, <= 2); nenhum pow com expoente fixo >= 3.
	var m: Node = await _mode()
	if m == null:
		return
	var ground: Node3D = m.get_node_or_null("Chao3D") as Node3D
	if ground == null:
		fail_test("contrato: o modo tem o filho Chao3D")
		return
	var want: float = _num("edge_sharpness", 1.0)
	var found: int = 0
	for mi: MeshInstance3D in ground.find_children("*", "MeshInstance3D", true, false):
		var mat: ShaderMaterial = mi.material_override as ShaderMaterial
		if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			mat = mi.mesh.surface_get_material(0) as ShaderMaterial
		if mat == null or mat.shader == null:
			continue
		found += 1
		var v: Variant = mat.get_shader_parameter(&"edge_sharpness")
		assert_true(v != null, "D-123: o shader do chao tem o uniform edge_sharpness")
		if v != null:
			assert_almost_eq(float(v), want, 0.001, "D-123: edge_sharpness do material = dados")
		var hard: RegEx = RegEx.create_from_string("pow\\s*\\([^;]*,\\s*[3-9](\\.0*)?\\s*\\)")
		var hit: RegExMatch = hard.search(mat.shader.code)
		assert_null(hit, "D-123: shader do chao sem afiacao fixa forte (%s)" % (hit.get_string() if hit != null else ""))
	assert_gt(found, 0, "o chao tem ShaderMaterial")


# === marcador de alcance sobre o relevo ===========================================================

## Ponto andavel onde o chao num circulo de raio `r` em volta varia >= MARKER_MIN_DH: [ponto] ou [].
func _marker_spot(m: Node, r: float) -> Array:
	var cands: Array[Vector3] = _spread_spots(m, 80)
	cands.append_array(_high_spots(m, 2.0, 40))
	for s: Vector3 in cands:
		var lo: float = INF
		var hi: float = -INF
		for k: int in 24:
			var a: float = TAU * float(k) / 24.0
			var hh: float = _h(m, s.x + cos(a) * r, s.z + sin(a) * r)
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
		if hi - lo >= MARKER_MIN_DH and absf(hi - s.y) >= MARKER_MIN_DH * 0.5:
			return [s]
	return []


static func _no_depth(mat: Material) -> bool:
	if mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).no_depth_test
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		return (mat as ShaderMaterial).shader.code.contains("depth_test_disabled")
	return false


func test_marcador_de_alcance_nao_fica_enterrado_no_relevo() -> void:
	# O anel de alcance (Player/RangeMarker) aparece inteiro com o chao em volta mais alto ou mais
	# baixo: ou cada ponto do anel fica no chao (entre o chao e chao + MARKER_MAX_ABOVE), ou o
	# material desenha por cima de tudo (sem teste de profundidade). Mudanca minima em player.gd/tscn.
	var probe: Node = await _mode()
	if probe == null:
		return
	var r: float = float(_player(probe).call(&"get_attack_range"))
	await _drop(probe)
	var found: Array = await _mode_finding(func(mm: Node) -> Variant: return _marker_spot(mm, r))
	if found[0] == null:
		return
	var spot: Array = found[1] if found[1] is Array else []
	if spot.is_empty():
		fail_test("D-117: sem ponto com o chao variando >= %.1f m no raio de alcance em %s (mundo plano)" % [MARKER_MIN_DH, SEARCH_SEEDS])
		return
	var s: Vector3 = spot[0]
	await _drop(found[0])
	var m: Node = await _mode({"player_pos": [s.x, 0.0, s.z]})
	if m == null:
		return
	await wait_physics_frames(3)
	# D-131: o circulo de alcance so aparece com o A armado.
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_A
		ev.keycode = KEY_A
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)
	await wait_physics_frames(1)
	var mk: MeshInstance3D = _player(m).get_node_or_null("RangeMarker") as MeshInstance3D
	if mk == null or mk.mesh == null:
		fail_test("contrato: Player/RangeMarker (MeshInstance3D com malha)")
		return
	assert_true(mk.is_visible_in_tree(), "marcador visivel com o A armado (D-131)")
	var on_top: bool = _no_depth(mk.material_override) or _no_depth(mk.get_active_material(0))
	var below: int = 0
	var above: int = 0
	var n: int = 0
	var ex: String = ""
	for si: int in mk.mesh.get_surface_count():
		var verts: PackedVector3Array = mk.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for v0: Vector3 in verts:
			var v: Vector3 = mk.global_transform * v0
			var gh: float = _h(m, v.x, v.z)
			n += 1
			if v.y < gh - MARKER_SINK:
				below += 1
				if ex == "":
					ex = "%s abaixo do chao %.2f" % [v, gh]
			elif v.y > gh + MARKER_MAX_ABOVE:
				above += 1
	assert_gt(n, 0, "o anel tem vertices")
	var conforms: bool = below == 0 and above == 0
	assert_true(conforms or on_top,
		"D-117: anel de alcance em %s enterrado/solto no relevo: %d de %d pontos abaixo do chao (ex.: %s), %d acima de chao + %.2f m, e o material tem teste de profundidade" % [s, below, n, ex, above, MARKER_MAX_ABOVE])


# === noite mais clara (D-117 ajuste 2026-12-17, D-125) ============================================

const DN = preload("res://tests/_support/dia_noite.gd")
## Amostragem do chao para a luz da noite: quadrado de NIGHT_HALF m em volta da origem, passo NIGHT_STEP.
const NIGHT_HALF: float = 60.0
const NIGHT_STEP: float = 2.0
const NIGHT_TIME_STEP: float = 1.0
const NIGHT_MIN_SHARE: float = 0.95
const NIGHT_SLOPE_MIN: float = 12.0
const NIGHT_ASPECT: float = 0.7
const NIGHT_GROUND_P: float = 0.95
## Faixas propostas para os dados novos de res://data/dia_noite.tres (luminancia linear).
const NIGHT_LUMA_RANGE: Vector2 = Vector2(0.015, 0.05)
const NIGHT_SLOPE_RANGE: Vector2 = Vector2(1.15, 1.8)
const NIGHT_MARKER_RANGE: Vector2 = Vector2(3.0, 10.0)


static func _lin_luma(c: Color) -> float:
	var l: Color = c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


## Tempo da partida (s) com o menor indice de luz (sol/lua + ambiente) do ciclo: a hora mais escura.
func _darkest_time(s: GDScript, p: Resource) -> float:
	var best: float = 0.0
	var lo: float = INF
	var t: float = 0.0
	var cyc: float = float(p.get(&"cycle_seconds"))
	while t < cyc:
		var i: float = DN.light_index(DN.lighting(s, p, t))
		if i < lo:
			lo = i
			best = t
		t += NIGHT_TIME_STEP
	return best


func test_noite_mais_escura_chao_e_encostas_aparecem() -> void:
	# Na hora mais escura do ciclo, fora da luz da heroina, o chao andavel tem luminancia minima
	# (luar + ambiente sobre o albedo do chao), encostas de frente e de costas para a lua se
	# distinguem e marcadores/aneis (sem sombreamento) continuam bem mais claros que o chao.
	var p: Resource = DN.params()
	var s: GDScript = need_script(DN.SCRIPT_PATH)
	if p == null or s == null:
		fail_test("contrato D-125: falta %s / %s" % [DN.DATA_PATH, DN.SCRIPT_PATH])
		return
	var keys: Dictionary = {"night_min_ground_luma": NIGHT_LUMA_RANGE, "night_slope_contrast": NIGHT_SLOPE_RANGE,
		"night_marker_contrast": NIGHT_MARKER_RANGE}
	var vals: Dictionary = {}
	for k: String in keys:
		if not (k in p):
			fail_test("contrato D-117 (noite): %s sem %s" % [DN.DATA_PATH, k])
			return
		vals[k] = float(p.get(k))
		assert_between(float(vals[k]), (keys[k] as Vector2).x, (keys[k] as Vector2).y, "%s nos dados" % k)
	var m: Node = await _mode()
	var gen: GDScript = need_script(GENERATOR)
	if m == null or gen == null or not m.has_method(&"get_day_night"):
		if m != null:
			fail_test("contrato D-125: KitingMode.get_day_night()")
		return
	var dn: Node = m.call(&"get_day_night") as Node
	var t: float = _darkest_time(s, p)
	dn.call(&"set_match_time", t)
	await wait_physics_frames(2)
	var sun: DirectionalLight3D = DN.sun(m)
	var env: Environment = DN.environment(m)
	if sun == null or env == null:
		fail_test("contrato D-125: Sol e WorldEnvironment no modo")
		return
	var to_light: Vector3 = sun.global_transform.basis.z.normalized()
	var amb: float = env.ambient_light_energy * _lin_luma(env.ambient_light_color)
	var direct: float = sun.light_energy * _lin_luma(sun.light_color)
	var w: Dictionary = gen.call(&"generate_world", load(RULES_DATA), load(LIBRARY), _seed)
	var map: Object = _map(m)
	var lits: Array[float] = []
	var facing: Array[float] = []
	var away: Array[float] = []
	var dark: int = 0
	var ex: String = ""
	var x: float = -NIGHT_HALF
	while x <= NIGHT_HALF:
		var z: float = -NIGHT_HALF
		while z <= NIGHT_HALF:
			if _walk(m, x, z):
				var gx: float = (_h(m, x + 0.25, z) - _h(m, x - 0.25, z)) / 0.5
				var gz: float = (_h(m, x, z + 0.25) - _h(m, x, z - 0.25)) / 0.5
				var n: Vector3 = Vector3(-gx, 1.0, -gz).normalized()
				var albedo: float = _lin_luma(gen.call(&"ground_color", w, x, z))
				var lit: float = albedo * (amb + direct * maxf(n.dot(to_light), 0.0))
				lits.append(lit)
				if lit < float(vals["night_min_ground_luma"]):
					dark += 1
					if ex == "":
						ex = "(%.0f, %.0f) %.4f" % [x, z, lit]
				var slope: float = rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
				if slope >= NIGHT_SLOPE_MIN:
					var a: float = Vector2(n.x, n.z).normalized().dot(Vector2(to_light.x, to_light.z).normalized())
					if a >= NIGHT_ASPECT:
						facing.append(lit)
					elif a <= -NIGHT_ASPECT:
						away.append(lit)
			z += NIGHT_STEP
		x += NIGHT_STEP
	assert_gt(lits.size(), 100, "amostras de chao andavel")
	assert_gte(1.0 - float(dark) / float(maxi(lits.size(), 1)), NIGHT_MIN_SHARE,
		"D-117 (noite): na hora mais escura (t = %.0f s) o chao andavel aparece: luminancia linear >= %.3f em %.0f%% (ex.: %s; luar %.3f, ambiente %.3f)"
		% [t, float(vals["night_min_ground_luma"]), NIGHT_MIN_SHARE * 100.0, ex, direct, amb])
	if facing.size() > 10 and away.size() > 10:
		var ratio: float = _mean_f(facing) / maxf(_mean_f(away), 0.000001)
		assert_gte(ratio, float(vals["night_slope_contrast"]), "D-117 (noite): encostas de frente/costas para a lua se distinguem (%.2f)" % ratio)
	else:
		fail_test("D-117 (noite): poucas encostas de frente (%d) e de costas (%d) para a lua" % [facing.size(), away.size()])
	lits.sort()
	var ground_p: float = lits[int(float(lits.size() - 1) * NIGHT_GROUND_P)] if not lits.is_empty() else 1.0
	for c: Color in [Palette.ALCANCE, Palette.TIME_INIMIGO, Palette.TIME_ALIADO, Palette.DANO]:
		assert_gte(_lin_luma(c) / maxf(ground_p, 0.000001), float(vals["night_marker_contrast"]),
			"D-117 (noite): marcador %s continua %.1fx mais claro que o chao (p%.0f %.4f)" % [c.to_html(false), float(vals["night_marker_contrast"]), NIGHT_GROUND_P * 100.0, ground_p])


static func _mean_f(arr: Array[float]) -> float:
	var s: float = 0.0
	for v: float in arr:
		s += v
	return s / float(maxi(arr.size(), 1))
