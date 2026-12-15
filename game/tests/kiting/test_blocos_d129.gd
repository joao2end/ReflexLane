extends "res://tests/_support/contract_test.gd"
## D-129 (pedacos do mapa sem travada ao andar; refina D-115/D-122/D-123). Os blocos do mundo aberto
## (Arena3D, Decoracao3D, no "Blocos") ficam montados por inteiro na tela de carregamento; ao andar,
## ativar/desativar um bloco so troca visibilidade/lista ativa: nenhum no criado ou liberado, nenhum buffer
## de MultiMesh enviado de novo (o buffer reordenado tambem e a causa medida das "piscadas" com modelos em
## lugar errado: vetores de movimento/interpolacao por indice), nenhum material novo, e o trabalho da troca
## cabe em 1 ms na thread principal. Contrato: tests/CONTRATO_blocos_d129.md.
##
## Testes escritos so contra a API publica (o thread do relevo D-117 reescreve world_chunks.gd e
## blended_ground.gd): KitingMode (prepare_step/is_prepared/get_prewarm_list/get_active_chunks/
## get_chunk_size/get_map_bounds), os filhos Arena3D/Decoracao3D/Chao3D/Blocos e Blocos.update_focus/
## get_active_chunks/get_stats.

const Deco = preload("res://tests/_support/decoracao.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const MAP_SEED: int = 7
const CHUNK_LAYERS: Dictionary = {"Arena3D": "blockers", "Decoracao3D": "items"}
const STATIC_LAYERS: Array[String] = ["Arena3D", "Decoracao3D", "Chao3D"]
const CHUNKS_NODE: String = "Blocos"
## D-122: cada prepare_step() <= 40 ms de parede (a montagem extra entra espalhada nas etapas).
const STEP_BUDGET_MS: float = 40.0
const MAX_PREPARE_STEPS: int = 4000
## Posicao (x, z) de uma instancia = a do item do generate_world (buffer float32).
const POS_EPS: float = 0.05
## Instancia visivel fica dentro de um bloco ativo (+ folga, a mesma de test_mundo_aberto_jogo).
const CHUNK_SLACK: float = 2.0
## Caminhada sintetica do foco: 8 direcoes, ida e volta, passos de 4 m ate 72 m da origem.
const WALK_DIRS: int = 8
const WALK_DIST: float = 72.0
const WALK_STEP: float = 4.0
const MIN_CROSSINGS: int = 30
## D-129: trabalho da thread principal numa troca de blocos (update_focus que muda o conjunto ativo).
const CROSS_BUDGET_MS: float = 1.0
## Cada troca e medida 3 vezes (ida A->B; volta B->A entre elas); vale o menor tempo (tira a
## preempcao do sistema, nao o custo da troca).
const CROSS_REPEATS: int = 3
## API de contadores do no Blocos (cumulativos desde a criacao do no).
const STATS_KEYS: Array[String] = ["activations", "deactivations", "nodes_created", "nodes_freed",
	"buffer_uploads", "instances_uploaded"]

var _worlds: Dictionary = {}


# --- apoio ---------------------------------------------------------------------------------------

## Instancia o modo, chama scenario_setup e prepara o mundo FORA da arvore, uma etapa por vez (como a
## tela de carregamento). Devolve {mode, worst_ms, steps}; o modo ja vai para a arvore com autofree
## quando `enter` (entrega), senao o chamador libera.
func _prepared(enter: bool) -> Dictionary:
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return {}
	var m: Node = packed.instantiate()
	for meth: String in ["scenario_setup", "prepare_step", "is_prepared", "get_prewarm_list",
			"get_active_chunks", "get_chunk_size", "get_map_bounds"]:
		if not need_method(m, meth):
			m.free()
			return {}
	m.call(&"scenario_setup", {"elo": "bronze", "player_pos": [0, 0, 0], "enemies_passive": true,
		"map_seed": MAP_SEED, "enemies": [[-12, 0, 12]]})
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	var worst: float = 0.0
	var steps: int = 0
	var more: bool = true
	while more and steps < MAX_PREPARE_STEPS:
		var t0: int = Time.get_ticks_usec()
		more = bool(m.call(&"prepare_step"))
		worst = maxf(worst, float(Time.get_ticks_usec() - t0) / 1000.0)
		steps += 1
		if more:
			await get_tree().process_frame
	if enter:
		add_child_autofree(m)
		await wait_physics_frames(3)
	return {"mode": m, "worst_ms": worst, "steps": steps, "done": not more}


func _world(seed: int) -> Dictionary:
	if _worlds.has(seed):
		return _worlds[seed]
	var gen: GDScript = need_script(GENERATOR)
	if gen == null or not need_method(gen, "generate_world"):
		return {}
	var w: Variant = gen.call(&"generate_world", load(RULES_DATA), load(LIBRARY), seed)
	if not (w is Dictionary) or not (w as Dictionary).has("map"):
		fail_test("contrato: generate_world devolve {map, items, blockers, ...}")
		return {}
	_worlds[seed] = w
	return w


func _mmis(root: Node) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		out.append(n as MultiMeshInstance3D)
	return out


## Transform de `n` relativo ao modo (vale fora da arvore, antes da entrega).
func _rel_xf(n: Node, mode: Node) -> Transform3D:
	var xf: Transform3D = Transform3D()
	var cur: Node = n
	while cur != null and cur != mode:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Toda instancia montada sob `root` (visivel ou nao): {modelo: PackedVector2Array de (x, z)}.
func _all_instances(root: Node, mode: Node) -> Dictionary:
	var out: Dictionary = {}
	for mmi: MultiMeshInstance3D in _mmis(root):
		var mm: MultiMesh = mmi.multimesh
		if mm == null:
			continue
		var xf: Transform3D = _rel_xf(mmi, mode)
		var id: String = Deco.model_of(mmi)
		var arr: PackedVector2Array = out.get(id, PackedVector2Array())
		for i: int in mm.instance_count:
			var o: Vector3 = (xf * Deco.mm_xform(mm, i)).origin
			arr.append(Vector2(o.x, o.z))
		out[id] = arr
	return out


## Itens do mundo por modelo: {modelo: PackedVector2Array de (x, z)}, opcionalmente so os de blocos ativos.
func _expected(items: Array, mode: Node = null, active: Array[Vector2i] = []) -> Dictionary:
	var out: Dictionary = {}
	for v: Variant in items:
		var it: Dictionary = v
		var p: Vector2 = Vector2(float(it["x"]), float(it["z"]))
		if mode != null and not _in_active(mode, active, p, 0.0):
			continue
		var id: String = str(it["m"])
		var arr: PackedVector2Array = out.get(id, PackedVector2Array())
		arr.append(p)
		out[id] = arr
	return out


## Problemas ao casar `got` com `want` (mesmo modelo, mesma posicao +-POS_EPS, um a um).
func _match(got: Dictionary, want: Dictionary, label: String) -> PackedStringArray:
	var problems: PackedStringArray = []
	var ids: Dictionary = {}
	for k: Variant in got:
		ids[k] = true
	for k: Variant in want:
		ids[k] = true
	for id: Variant in ids:
		var g: PackedVector2Array = got.get(id, PackedVector2Array())
		var w: PackedVector2Array = want.get(id, PackedVector2Array())
		if g.size() != w.size():
			problems.append("%s: '%s' tem %d instancias (esperado %d)" % [label, id, g.size(), w.size()])
			continue
		var bins: Dictionary = {}
		for i: int in w.size():
			var key: Vector2i = Vector2i(floori(w[i].x), floori(w[i].y))
			if not bins.has(key):
				bins[key] = []
			(bins[key] as Array).append(i)
		var used: PackedByteArray = PackedByteArray()
		used.resize(w.size())
		used.fill(0)
		var miss: int = 0
		var first: Vector2 = Vector2.INF
		for p: Vector2 in g:
			var found: bool = false
			for dx: int in [-1, 0, 1]:
				for dz: int in [-1, 0, 1]:
					if found:
						break
					for i: Variant in bins.get(Vector2i(floori(p.x) + dx, floori(p.y) + dz), []):
						if used[int(i)] == 0 and w[int(i)].distance_to(p) <= POS_EPS:
							used[int(i)] = 1
							found = true
							break
			if not found:
				miss += 1
				if first == Vector2.INF:
					first = p
		if miss > 0:
			problems.append("%s: %d instancias de '%s' fora do lugar do item (ex.: %s)" % [label, miss, id, first])
	return problems


func _chunk_rect(m: Node, c: Vector2i) -> Rect2:
	var b: Rect2 = m.call(&"get_map_bounds")
	var cs: float = float(m.call(&"get_chunk_size"))
	return Rect2(b.position + Vector2(c) * cs, Vector2(cs, cs))


func _in_active(m: Node, act: Array[Vector2i], p: Vector2, grow: float) -> bool:
	for c: Vector2i in act:
		if _chunk_rect(m, c).grow(grow).has_point(p):
			return true
	return false


func _active_of(chunks: Node) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for v: Variant in chunks.call(&"get_active_chunks"):
		out.append(v as Vector2i)
	return out


## {id da MultiMeshInstance3D: [instance_count, visible_instance_count, hash(buffer)]} das camadas.
func _mm_state(m: Node) -> Dictionary:
	var out: Dictionary = {}
	for layer: String in CHUNK_LAYERS:
		var root: Node = m.get_node_or_null(layer)
		if root == null:
			continue
		for mmi: MultiMeshInstance3D in _mmis(root):
			var mm: MultiMesh = mmi.multimesh
			out[mmi.get_instance_id()] = [mm.instance_count, mm.visible_instance_count, hash(mm.buffer)] if mm != null else []
	return out


func _node_ids(m: Node) -> Dictionary:
	var out: Dictionary = {}
	for layer: String in STATIC_LAYERS:
		var root: Node = m.get_node_or_null(layer)
		if root == null:
			continue
		out[root.get_instance_id()] = true
		for n: Node in root.find_children("*", "", true, false):
			out[n.get_instance_id()] = true
	return out


## Focos da caminhada: da origem ate WALK_DIST e de volta, em WALK_DIRS direcoes.
static func _walk_foci() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k: int in WALK_DIRS:
		var a: float = TAU * float(k) / float(WALK_DIRS) + 0.2
		var d: Vector2 = Vector2(cos(a), sin(a))
		var r: float = 0.0
		while r <= WALK_DIST:
			out.append(d * r)
			r += WALK_STEP
		r = WALK_DIST - WALK_STEP
		while r >= 0.0:
			out.append(d * r)
			r -= WALK_STEP
	return out


func _chunks_node(m: Node) -> Node:
	var c: Node = m.get_node_or_null(CHUNKS_NODE)
	assert_not_null(c, "contrato: o modo tem o filho %s (WorldChunks)" % CHUNKS_NODE)
	if c == null or not need_method(c, "update_focus") or not need_method(c, "get_active_chunks"):
		return null
	return c


# --- 1. tudo montado no carregamento -------------------------------------------------------------

func test_todos_os_blocos_montados_no_carregamento() -> void:
	var r: Dictionary = await _prepared(false)
	if r.is_empty():
		return
	var m: Node = r["mode"]
	var w: Dictionary = _world(MAP_SEED)
	assert_true(bool(r["done"]) and bool(m.call(&"is_prepared")), "prepare_step terminou (is_prepared)")
	assert_lte(float(r["worst_ms"]), STEP_BUDGET_MS,
		"D-122: cada prepare_step() <= %.0f ms tambem com os blocos todos montados (pior %.1f ms em %d etapas)"
		% [STEP_BUDGET_MS, float(r["worst_ms"]), int(r["steps"])])
	if w.is_empty():
		m.free()
		return
	var problems: PackedStringArray = []
	for layer: String in CHUNK_LAYERS:
		var root: Node = m.get_node_or_null(layer)
		if root == null:
			problems.append("antes da entrega falta %s" % layer)
			continue
		var mmis: Array[MultiMeshInstance3D] = _mmis(root)
		var empty: int = 0
		var short: int = 0
		for mmi: MultiMeshInstance3D in mmis:
			var mm: MultiMesh = mmi.multimesh
			if mm == null or mm.mesh == null or mm.instance_count == 0:
				empty += 1
				continue
			var stride: int = 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
			if mm.buffer.size() != mm.instance_count * stride:
				short += 1
		if empty > 0:
			problems.append("%s: %d MultiMeshInstance3D vazias (montagem adiada para quando o bloco ativar)" % [layer, empty])
		if short > 0:
			problems.append("%s: %d MultiMesh sem o buffer inteiro enviado" % [layer, short])
		# Mundo inteiro: toda instancia de todo bloco (ativo ou nao) ja existe, no lugar do item.
		problems.append_array(_match(_all_instances(root, m), _expected(w[CHUNK_LAYERS[layer]]),
			"antes da entrega, %s (mundo inteiro)" % layer))
	m.free()
	assert_eq(problems.size(), 0, "D-129: no carregamento os blocos sao montados por inteiro:\n" + "\n".join(problems.slice(0, 20)))


func test_materiais_dos_blocos_preaquecidos() -> void:
	var r: Dictionary = await _prepared(true)
	if r.is_empty():
		return
	var m: Node = r["mode"]
	var warm: Array = m.call(&"get_prewarm_list")
	var missing: Dictionary = {}
	var total: int = 0
	for layer: String in CHUNK_LAYERS:
		var root: Node = m.get_node_or_null(layer)
		if root == null:
			fail_test("falta %s" % layer)
			return
		for mmi: MultiMeshInstance3D in _mmis(root):
			var mats: Array[Material] = []
			if mmi.material_override != null:
				mats.append(mmi.material_override)
			if mmi.material_overlay != null:
				mats.append(mmi.material_overlay)
			if mmi.multimesh != null and mmi.multimesh.mesh != null:
				var mesh: Mesh = mmi.multimesh.mesh
				for si: int in mesh.get_surface_count():
					var mat: Material = mesh.surface_get_material(si)
					if mat != null:
						mats.append(mat)
			for mat: Material in mats:
				total += 1
				if not warm.has(mat):
					missing["%s/%s" % [Deco.model_of(mmi), mat.resource_name if mat.resource_name != "" else str(mat)]] = true
	assert_gt(total, 0, "as camadas dos blocos tem materiais")
	assert_eq(missing.size(), 0, "D-129: material de bloco fora de get_prewarm_list() (compila na primeira vez que o bloco aparece, andando): %s" % str(missing.keys().slice(0, 12)))


# --- 2. trocar de bloco nao cria, nao libera, nao envia nada ----------------------------------------

func test_trocar_blocos_nao_cria_nos_nem_envia_buffers() -> void:
	var r: Dictionary = await _prepared(true)
	if r.is_empty():
		return
	var m: Node = r["mode"]
	var chunks: Node = _chunks_node(m)
	if chunks == null:
		return
	var has_stats: bool = need_method(chunks, "get_stats")
	var stats0: Dictionary = chunks.call(&"get_stats") if has_stats else {}
	for k: String in STATS_KEYS:
		assert_true(stats0.has(k), "contrato: Blocos.get_stats() tem a chave '%s'" % k)
	var ids0: Dictionary = _node_ids(m)
	var mm0: Dictionary = _mm_state(m)
	var crossings: int = 0
	var on: int = 0
	var off: int = 0
	var obj_problems: PackedStringArray = []
	var buf_problems: PackedStringArray = []
	var prev: Array[Vector2i] = _active_of(chunks)
	for f: Vector2 in _walk_foci():
		var o0: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		chunks.call(&"update_focus", f)
		var o1: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var act: Array[Vector2i] = _active_of(chunks)
		if act == prev:
			continue
		crossings += 1
		for c: Vector2i in act:
			if not prev.has(c):
				on += 1
		for c: Vector2i in prev:
			if not act.has(c):
				off += 1
		prev = act
		if o1 != o0:
			obj_problems.append("foco %s: OBJECT_COUNT %+d" % [f, o1 - o0])
		var mm1: Dictionary = _mm_state(m)
		var changed: int = 0
		for k: Variant in mm1:
			if not mm0.has(k) or mm0[k] != mm1[k]:
				changed += 1
		if changed > 0 or mm1.size() != mm0.size():
			buf_problems.append("foco %s: %d MultiMesh com instance_count/visible_instance_count/buffer mudados (de %d)" % [f, changed, mm1.size()])
	assert_gte(crossings, MIN_CROSSINGS, "a caminhada troca o conjunto ativo >= %d vezes (trocou %d)" % [MIN_CROSSINGS, crossings])
	assert_eq(obj_problems.size(), 0, "D-129: trocar blocos cria/libera objetos (nos, recursos, materiais):\n" + "\n".join(obj_problems.slice(0, 8)))
	assert_eq(buf_problems.size(), 0, "D-129: trocar blocos envia buffers de MultiMesh de novo (e reordena instancias: piscadas/modelos fora do lugar):\n"
		+ "\n".join(buf_problems.slice(0, 8)))
	var ids1: Dictionary = _node_ids(m)
	var born: int = 0
	for k: Variant in ids1:
		if not ids0.has(k):
			born += 1
	var gone: int = 0
	for k: Variant in ids0:
		if not ids1.has(k):
			gone += 1
	assert_eq(born + gone, 0, "D-129: nos criados (%d) ou liberados (%d) em Arena3D/Decoracao3D/Chao3D ao trocar blocos" % [born, gone])
	if has_stats:
		var s1: Dictionary = chunks.call(&"get_stats")
		for k: String in ["nodes_created", "nodes_freed", "buffer_uploads", "instances_uploaded"]:
			assert_eq(int(s1.get(k, -1)) - int(stats0.get(k, 0)), 0, "Blocos.get_stats()['%s'] mudou na caminhada" % k)
		assert_eq(int(s1.get("activations", 0)) - int(stats0.get("activations", 0)), on,
			"Blocos.get_stats()['activations'] conta os blocos que ativaram (%d)" % on)
		assert_eq(int(s1.get("deactivations", 0)) - int(stats0.get("deactivations", 0)), off,
			"Blocos.get_stats()['deactivations'] conta os blocos que desativaram (%d)" % off)


# --- 2b. no quadro da troca, so o que e do bloco ativo aparece, no lugar certo ------------------------

func test_no_quadro_da_troca_so_instancias_dos_blocos_ativos_no_lugar() -> void:
	var r: Dictionary = await _prepared(true)
	if r.is_empty():
		return
	var m: Node = r["mode"]
	var w: Dictionary = _world(MAP_SEED)
	var chunks: Node = _chunks_node(m)
	if chunks == null or w.is_empty():
		return
	var problems: PackedStringArray = []
	var prev: Array[Vector2i] = _active_of(chunks)
	var checked: int = 0
	var n: int = 0
	for f: Vector2 in _walk_foci():
		chunks.call(&"update_focus", f)
		var act: Array[Vector2i] = _active_of(chunks)
		if act == prev:
			continue
		prev = act
		n += 1
		if n % 2 == 0:
			continue  # metade das trocas (tempo do teste); ida e volta de cada direcao entram
		checked += 1
		for layer: String in CHUNK_LAYERS:
			var root: Node = m.get_node_or_null(layer)
			var got: Dictionary = {}
			var stale: int = 0
			for inst: Dictionary in Deco.instances(root):
				var o: Vector3 = (inst["xf"] as Transform3D).origin
				var p: Vector2 = Vector2(o.x, o.z)
				if not _in_active(m, act, p, CHUNK_SLACK):
					stale += 1
				var arr: PackedVector2Array = got.get(inst["m"], PackedVector2Array())
				arr.append(p)
				got[inst["m"]] = arr
			if stale > 0:
				problems.append("foco %s: %d instancias visiveis de %s fora dos blocos ativos (resto do bloco anterior)" % [f, stale, layer])
			problems.append_array(_match(got, _expected(w[CHUNK_LAYERS[layer]], m, act), "foco %s, %s" % [f, layer]))
	assert_gte(checked, MIN_CROSSINGS / 2, "trocas conferidas: %d" % checked)
	assert_eq(problems.size(), 0, "D-129: no quadro da troca, cada instancia visivel esta no lugar final dela e so nos blocos ativos:\n"
		+ "\n".join(problems.slice(0, 12)))


# --- 2c. camadas paradas nao sao interpoladas -------------------------------------------------------

func test_camadas_paradas_sem_interpolacao_de_fisica() -> void:
	var r: Dictionary = await _prepared(true)
	if r.is_empty():
		return
	var m: Node = r["mode"]
	var chunks: Node = _chunks_node(m)
	if chunks == null:
		return
	for f: Vector2 in [Vector2(60, 10), Vector2(-50, -50)]:
		chunks.call(&"update_focus", f)
		for layer: String in STATIC_LAYERS:
			var root: Node = m.get_node_or_null(layer)
			assert_not_null(root, "falta %s" % layer)
			if root == null:
				continue
			var on: PackedStringArray = []
			for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
				if n.is_physics_interpolated() or (n as Node).physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF:
					on.append(str(root.get_path_to(n)))
			assert_eq(on.size(), 0, "foco %s: %s tem %d GeometryInstance3D interpoladas (camada parada; ex.: %s)" % [f, layer, on.size(), on.slice(0, 3)])


# --- 3. custo de uma troca na thread principal ------------------------------------------------------

func test_troca_de_bloco_custa_no_maximo_1_ms() -> void:
	var r: Dictionary = await _prepared(true)
	if r.is_empty():
		return
	var m: Node = r["mode"]
	var chunks: Node = _chunks_node(m)
	if chunks == null:
		return
	chunks.set_process(false)  # so as chamadas do teste mexem no foco
	var foci: Array[Vector2] = _walk_foci()
	var worst: float = 0.0
	var worst_at: Vector2 = Vector2.ZERO
	var n: int = 0
	chunks.call(&"update_focus", foci[0])
	for i: int in range(1, foci.size()):
		var a: Vector2 = foci[i - 1]
		var b: Vector2 = foci[i]
		var before: Array[Vector2i] = _active_of(chunks)
		var best: float = INF
		var crossed: bool = false
		for k: int in CROSS_REPEATS:
			if k > 0:
				chunks.call(&"update_focus", a)
			var t0: int = Time.get_ticks_usec()
			chunks.call(&"update_focus", b)
			var dt: float = float(Time.get_ticks_usec() - t0) / 1000.0
			if k == 0:
				crossed = _active_of(chunks) != before
				if not crossed:
					break
			best = minf(best, dt)
		if not crossed:
			continue
		n += 1
		if best > worst:
			worst = best
			worst_at = b
	chunks.set_process(true)
	assert_gte(n, MIN_CROSSINGS, "trocas medidas: %d" % n)
	assert_lte(worst, CROSS_BUDGET_MS, "D-129: troca de bloco mais cara %.2f ms em %s (> %.1f ms na thread principal)" % [worst, worst_at, CROSS_BUDGET_MS])


# --- 4/5. cenario renderizado e carregamento -------------------------------------------------------

func test_cenario_de_perf_da_caminhada_existe() -> void:
	assert_true(ResourceLoader.exists("res://tests/perf/perf_blocos_d129.tscn"),
		"cenario de perf (passo do gerente): perf.ps1 -Name blocos_d129 -Scene res://tests/perf/perf_blocos_d129.tscn -Seconds 40")
