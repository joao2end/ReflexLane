extends "res://tests/_support/contract_test.gd"
## D-123 (artefato dos modelos ao andar): a interpolacao de fisica esta ligada no projeto. Os blocos do
## mundo aberto (WorldChunks, no "Blocos") reordenam o buffer dos MultiMesh ao trocar o conjunto ativo; com a
## interpolacao ligada cada instancia e desenhada entre a posicao antiga de OUTRA instancia e a nova, e
## rochas/arvores "voam" em chao vazio. Contrato: os modelos parados (todo MultiMeshInstance3D de Arena3D e
## Decoracao3D) nao sao interpolados, tambem depois de trocas de blocos.
## Contrato: tests/CONTRATO_artefato_blocos_d123.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const LAYERS: Array[String] = ["Arena3D", "Decoracao3D"]
const CHUNKS_NODE: String = "Blocos"
const MAP_SEED: int = 7
## Focos que trocam o conjunto ativo de blocos (longe do inicio e entre si).
const FOCI: Array[Vector2] = [Vector2(40, 40), Vector2(-40, 10)]


func _mmis(layer: Node) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	var stack: Array[Node] = [layer]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiMeshInstance3D:
			out.append(n)
		stack.append_array(n.get_children())
	return out


## Confere que todas as MultiMeshInstance3D das duas camadas existem e nao sao interpoladas.
func _check_layers(mode: Node, etapa: String) -> void:
	for name: String in LAYERS:
		var layer: Node = mode.get_node_or_null(name)
		assert_not_null(layer, "%s: falta o no %s" % [etapa, name])
		if layer == null:
			continue
		var mmis: Array[MultiMeshInstance3D] = _mmis(layer)
		assert_gt(mmis.size(), 0, "%s: %s sem nenhuma MultiMeshInstance3D" % [etapa, name])
		var ligadas: int = 0
		var primeira: String = ""
		for m: MultiMeshInstance3D in mmis:
			var on: bool = m.is_physics_interpolated() \
				or m.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF
			if on:
				ligadas += 1
				if primeira == "":
					primeira = str(m.get_path())
		assert_eq(ligadas, 0, "%s: %d de %d MultiMeshInstance3D de %s com interpolacao de fisica ligada (ex.: %s)"
			% [etapa, ligadas, mmis.size(), name, primeira])


func test_modelos_dos_blocos_nao_sao_interpolados() -> void:
	var mode: Node = spawn_mode(SCENE, {"map_seed": MAP_SEED, "enemies_passive": true})
	if mode == null:
		return
	await get_tree().process_frame
	_check_layers(mode, "inicio")

	var chunks: Node = mode.get_node_or_null(CHUNKS_NODE)
	assert_not_null(chunks, "falta o no %s no modo" % CHUNKS_NODE)
	if chunks == null or not need_method(chunks, "update_focus") or not need_method(chunks, "get_active_chunks"):
		return
	for f: Vector2 in FOCI:
		var antes: Array = chunks.call(&"get_active_chunks")
		chunks.call(&"update_focus", f)
		var depois: Array = chunks.call(&"get_active_chunks")
		assert_ne(depois, antes, "update_focus(%s) devia trocar o conjunto de blocos ativos" % f)
		_check_layers(mode, "apos foco %s" % f)
