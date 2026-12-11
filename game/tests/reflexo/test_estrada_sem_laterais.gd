extends "res://tests/_support/terreno_reflexo.gd"
## D-103 (corrige a D-101): a natureza e as estruturas das laterais da estrada saem do Reflexo.
## A estrada fica como antes, so com os trilhos (D-090): nenhum no `Laterais` em
## TerrenoDinamico, nenhuma instancia de modelo da natureza (Ultimate Nature, D-084) em nenhum
## lugar do modo, nenhum prop de decoracao da biblioteca (deco_*/luz_*) no TerrenoDinamico (a
## estrada; o cenario de arena que ja existia antes da D-101 fica como esta), e sem os dados
## mortos da faixa lateral. Contrato: tests/CONTRATO_cenario_detalhes.md.

const Deco = preload("res://tests/_support/decoracao.gd")

const SIDES_NODE: String = "Laterais"
const DATA_SIDES: String = "res://data/terreno/decoracao/reflexo_laterais.json"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const NATURE_DIR: String = "res://assets/natureza/"
const ELOS: PackedStringArray = ["bronze", "desafiante"]
const FIXED_ROAD: float = 3.0
const FRAMES: int = 30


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


## Geometria sob `root` que vem da decoracao de cenario: modelo da natureza (pelo id no
## nome/meta ou pela malha importada de res://assets/natureza/) ou, com `with_props`, prop de
## decoracao da biblioteca.
func _decoration_in(m: Node, root: Node, with_props: bool) -> PackedStringArray:
	var nm: Dictionary = Deco.nature_models()
	var props: Dictionary = _prop_ids()
	var out: PackedStringArray = []
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var mid: String = Deco.model_of(n)
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
		var from_nature: bool = mesh != null and mesh.resource_path.begins_with(NATURE_DIR)
		if nm.has(mid) or from_nature or (with_props and props.has(mid)):
			out.append("%s (%s)" % [m.get_path_to(n), mid])
	return out


func test_estrada_sem_laterais_de_decoracao() -> void:
	for elo: String in ELOS:
		var m: Node = await mode({"elo": elo, "road_speed": FIXED_ROAD}, false)
		if m == null:
			return
		await wait_physics_frames(FRAMES)
		var t: Node = m.get_node_or_null(NODE_NAME)
		assert_not_null(t, "o Reflexo com estrada continua com %s" % NODE_NAME)
		if t != null:
			assert_null(t.get_node_or_null(SIDES_NODE),
				"D-103 (%s): %s/%s saiu do Reflexo; a estrada fica so com os trilhos" % [elo, NODE_NAME, SIDES_NODE])
			assert_not_null(t.get_node_or_null(ROAD_NODE), "a estrada (%s) continua" % ROAD_NODE)
		var nat: PackedStringArray = _decoration_in(m, m, false)
		assert_eq(nat.size(), 0, "D-103 (%s): natureza no Reflexo:\n%s" % [elo, "\n".join(nat.slice(0, 8))])
		if t != null:
			var deco: PackedStringArray = _decoration_in(m, t, true)
			assert_eq(deco.size(), 0, "D-103 (%s): decoracao de cenario na estrada (%s):\n%s" % [elo, NODE_NAME, "\n".join(deco.slice(0, 8))])
		drop(m)


func test_sem_dados_da_faixa_lateral() -> void:
	assert_false(FileAccess.file_exists(DATA_SIDES),
		"D-103: %s (faixa lateral da D-101) nao e mais usado; remova os dados mortos" % DATA_SIDES)
