extends "res://tests/_support/contract_test.gd"
## D-152 (vegetacao realista do mundo aberto): a cena do Kiting. Bosques, borda de floresta, canteiros
## (Arena3D) e a decoracao de grama, plantas e arvores (Decoracao3D) usam a vegetacao realista do
## manifesto res://assets/vegetacao_realista/ e nenhum modelo de vegetacao low-poly; a vegetacao nova
## gasta menos que a antiga (sub-orcamento dentro dos limites travados da D-119/test_mundo_aberto_jogo,
## sobrando para as rochas da D-154); grama densa e barata; sombra so nas arvores e tocos.
## As regras de leitura da D-119 (pegadas fora do andavel, cobertura, nada tapa a heroina) continuam nos
## testes travados (test_obstaculos_modelos, test_decoracao_kiting), que valem para os modelos novos.
## Contrato: tests/CONTRATO_vegetacao_d152.md.

const Veg = preload("res://tests/_support/vegetacao_d152.gd")
const Deco = preload("res://tests/_support/decoracao.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const ARENA_NODE: String = "Arena3D"
const DECO_NODE: String = "Decoracao3D"
const SEEDS: Array[int] = [1001, 7001]
const SETTLE_S: float = 2.5
const SEARCH_R: int = 30
## Paradas (as de test_mundo_aberto_jogo): inicio + pontos andaveis a ~80 m.
const FAR_DIST: float = 80.0
const FAR_DIRS: Array[Vector2] = [Vector2(1, 0.3), Vector2(-0.4, 1)]

## Limites travados (D-119 + ajuste da D-117; test_mundo_aberto_jogo/test_obstaculos_modelos).
const ARENA_MAX_DRAWS: int = 64
const ARENA_MAX_TRIS: int = 120000
const DECO_MAX_DRAWS: int = 48
const DECO_MAX_TRIS: int = 150000
## Sub-orcamento da vegetacao realista nos blocos ativos (medido no 42c5a36 com a low-poly: Arena3D
## 38-60 mil triangulos de arbustos, Decoracao3D 100-145 mil de arvores, flores, plantas e grama). A
## realista fica abaixo, e o resto do limite travado sobra para as rochas (D-154).
const ARENA_VEG_MAX_TRIS: int = 40000
const DECO_VEG_MAX_TRIS: int = 80000
## Draws da vegetacao na tela (sombra em dobro), medidos no 42c5a36 com a low-poly: Arena3D <= 5,
## Decoracao3D <= 24. A realista nao desenha mais que isso.
const ARENA_VEG_MAX_DRAWS: int = 6
const DECO_VEG_MAX_DRAWS: int = 24
## Os totais travados valem na semente do teste travado (test_mundo_aberto_jogo usa a 1001). Na 7001 o
## Arena3D do 42c5a36 ja passa de 64 draws numa parada longe (66, por causa das rochas): fica com a D-154.
const TOTALS_SEED: int = 1001
## Presenca no inicio (blocos ativos): vegetacao realista nos bosques/bordas e na decoracao; grama densa
## e barata (no 42c5a36 a low-poly tinha ~90-100 tufos de 192 triangulos no inicio).
const MIN_ARENA_VEG: int = 100
const MIN_DECO_VEG: int = 100
const MIN_GRASS: int = 120
const MIN_TREES: int = 15


func _mode(seed: int) -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": seed})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_map_bounds", "is_walkable", "get_ground_height", "get_player"]:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	return m


func _layer(m: Node, name: String) -> Node3D:
	var n: Node3D = m.get_node_or_null(name) as Node3D
	if n == null:
		fail_test("contrato: o modo tem o filho %s" % name)
	return n


func _walk(m: Node, x: float, z: float) -> bool:
	return bool(m.call(&"is_walkable", x, z))


func _walkable_near(m: Node, q: Vector2) -> Variant:
	for r: int in SEARCH_R:
		for i: int in range(-r, r + 1):
			for j: int in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var x: float = q.x + float(i)
				var z: float = q.y + float(j)
				if _walk(m, x, z) and _walk(m, x + 0.6, z) and _walk(m, x - 0.6, z) and _walk(m, x, z + 0.6) and _walk(m, x, z - 0.6):
					return Vector3(x, 0.0, z)
	return null


func _put(m: Node, p: Vector3) -> void:
	var pl: Node3D = m.call(&"get_player") as Node3D
	pl.call(&"reset_to", p)
	pl.global_position = Vector3(p.x, float(m.call(&"get_ground_height", p.x, p.z)), p.z)


func _stops(m: Node) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3.ZERO]
	for d: Vector2 in FAR_DIRS:
		var p: Variant = _walkable_near(m, d.normalized() * FAR_DIST)
		if p != null:
			out.append(p)
	return out


## Triangulos e draws (sombra em dobro, so o que toca o frustum) da vegetacao realista visivel sob `root`.
func _veg_cost(root: Node, cam: Camera3D) -> Vector2i:
	var veg: Dictionary = Veg.models()
	var tris: int = 0
	var draws: int = 0
	var planes: Array[Plane] = []
	if cam != null:
		planes = cam.get_frustum()
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
			continue
		if not veg.has(Deco.model_of(mmi)):
			continue
		tris += Deco.mesh_tris(mmi.multimesh.mesh) * mmi.multimesh.instance_count
		if cam != null and not Deco.outside_frustum(Deco.world_aabb(mmi), planes):
			var shadow: bool = mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			draws += mmi.multimesh.mesh.get_surface_count() * (2 if shadow else 1)
	return Vector2i(tris, draws)


func test_mundo_so_com_vegetacao_realista() -> void:
	if Veg.models().is_empty():
		fail_test("contrato D-152: falta %s" % Veg.MANIFEST)
	var problems: PackedStringArray = []
	for seed: int in SEEDS:
		var m: Node = await _mode(seed)
		if m == null:
			return
		var a: Node3D = _layer(m, ARENA_NODE)
		var d: Node3D = _layer(m, DECO_NODE)
		if a == null or d == null:
			return
		# Todos os blocos montados (D-129), visiveis ou nao: nenhum modelo de vegetacao low-poly.
		var low: Dictionary = {}
		for root: Node3D in [a, d]:
			for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
				var id: String = Deco.model_of(n)
				if Veg.is_lowpoly_veg(id):
					low["%s/%s" % [root.name, id]] = int(low.get("%s/%s" % [root.name, id], 0)) + (n as MultiMeshInstance3D).multimesh.instance_count
		for k: String in low:
			problems.append("semente %d: %s com %d instancias de vegetacao low-poly (D-152: so a realista)" % [seed, k, low[k]])
		# Presenca no inicio (blocos ativos).
		var av: Dictionary = Veg.veg_instances(a, true)
		var dv: Dictionary = Veg.veg_instances(d, true)
		var na: int = 0
		for id: String in av:
			na += int(av[id])
		var nd: int = 0
		var grass: int = 0
		var trees: int = 0
		for id: String in dv:
			nd += int(dv[id])
			match Veg.kind_of(id):
				"grama":
					grass += int(dv[id])
				"arvore":
					trees += int(dv[id])
		if na < MIN_ARENA_VEG:
			problems.append("semente %d: %d instancias de vegetacao realista no %s no inicio (>= %d: bosques, bordas, canteiros)" % [seed, na, ARENA_NODE, MIN_ARENA_VEG])
		if nd < MIN_DECO_VEG:
			problems.append("semente %d: %d instancias de vegetacao realista no %s no inicio (>= %d)" % [seed, nd, DECO_NODE, MIN_DECO_VEG])
		if grass < MIN_GRASS:
			problems.append("semente %d: %d tufos de grama realista no inicio (>= %d: cartas baratas, grama densa)" % [seed, grass, MIN_GRASS])
		if trees < MIN_TREES:
			problems.append("semente %d: %d arvores realistas no inicio (>= %d)" % [seed, trees, MIN_TREES])
		gut.p("semente %d: Arena3D %s | Decoracao3D %s" % [seed, av, dv])
		m.queue_free()
		await wait_physics_frames(2)
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 20)))


func test_orcamento_da_vegetacao_ao_atravessar_o_mundo() -> void:
	var problems: PackedStringArray = []
	for seed: int in SEEDS:
		var m: Node = await _mode(seed)
		if m == null:
			return
		for stop: Vector3 in _stops(m):
			_put(m, stop)
			await wait_seconds(SETTLE_S)
			var a: Node3D = _layer(m, ARENA_NODE)
			var d: Node3D = _layer(m, DECO_NODE)
			if a == null or d == null:
				return
			var cam: Camera3D = m.get_viewport().get_camera_3d()
			var where: String = "semente %d parada %s" % [seed, stop]
			var av: Vector2i = _veg_cost(a, cam)
			var dv: Vector2i = _veg_cost(d, cam)
			if av.x == 0 or dv.x == 0:
				problems.append("%s: sem vegetacao realista nos blocos ativos (Arena3D %d / Decoracao3D %d triangulos): o orcamento so vale medido" % [where, av.x, dv.x])
			gut.p("%s: vegetacao Arena3D %d tris %d draws | Decoracao3D %d tris %d draws; totais %d / %d tris" % [where, av.x, av.y, dv.x, dv.y, Deco.triangle_count(a), Deco.triangle_count(d)])
			if av.x > ARENA_VEG_MAX_TRIS:
				problems.append("%s: vegetacao do %s com %d triangulos (> %d)" % [where, ARENA_NODE, av.x, ARENA_VEG_MAX_TRIS])
			if dv.x > DECO_VEG_MAX_TRIS:
				problems.append("%s: vegetacao do %s com %d triangulos (> %d)" % [where, DECO_NODE, dv.x, DECO_VEG_MAX_TRIS])
			if av.y > ARENA_VEG_MAX_DRAWS:
				problems.append("%s: vegetacao do %s com %d draws na tela (> %d)" % [where, ARENA_NODE, av.y, ARENA_VEG_MAX_DRAWS])
			if dv.y > DECO_VEG_MAX_DRAWS:
				problems.append("%s: vegetacao do %s com %d draws na tela (> %d)" % [where, DECO_NODE, dv.y, DECO_VEG_MAX_DRAWS])
			if seed != TOTALS_SEED:
				continue
			if Deco.triangle_count(a) > ARENA_MAX_TRIS or Deco.draws_in_view(a, cam) > ARENA_MAX_DRAWS:
				problems.append("%s: %s com %d triangulos / %d draws (<= %d / %d, travados)" % [where, ARENA_NODE, Deco.triangle_count(a), Deco.draws_in_view(a, cam), ARENA_MAX_TRIS, ARENA_MAX_DRAWS])
			if Deco.triangle_count(d) > DECO_MAX_TRIS or Deco.draws_in_view(d, cam) > DECO_MAX_DRAWS:
				problems.append("%s: %s com %d triangulos / %d draws (<= %d / %d, travados)" % [where, DECO_NODE, Deco.triangle_count(d), Deco.draws_in_view(d, cam), DECO_MAX_TRIS, DECO_MAX_DRAWS])
		m.queue_free()
		await wait_physics_frames(2)
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_sombra_so_nas_arvores_e_tocos() -> void:
	var m: Node = await _mode(SEEDS[0])
	if m == null:
		return
	var veg: Dictionary = Veg.models()
	if veg.is_empty():
		fail_test("contrato D-152: falta %s" % Veg.MANIFEST)
		return
	var problems: Dictionary = {}
	var seen: int = 0
	for name: String in [ARENA_NODE, DECO_NODE]:
		var root: Node3D = _layer(m, name)
		if root == null:
			return
		for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
			var id: String = Deco.model_of(mmi)
			if not veg.has(id):
				continue
			seen += 1
			if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not (Veg.kind_of(id) in ["arvore", "toco"]):
				problems["%s/%s" % [name, id]] = "%s/%s (%s) projeta sombra: grama, plantas e arbustos sem sombra (dobra os draws)" % [name, id, Veg.kind_of(id)]
			if mmi.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF:
				problems["i" + id] = "%s/%s com interpolacao fisica (D-123: MultiMesh estatica sem interpolacao)" % [name, id]
	assert_gt(seen, 0, "a cena tem MultiMesh de vegetacao realista")
	assert_eq(problems.size(), 0, "\n".join(PackedStringArray(problems.values())))
