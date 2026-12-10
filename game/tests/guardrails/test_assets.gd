extends GutTest
## Guardrail: every exported model matches its manifest (written by the Blender
## build) and the rules in docs/arte.md. Runs on every .glb in res://assets/models.

const MODELS_DIR: String = "res://assets/models"
const MIN_ANIMS: Dictionary = {
	"personagem": ["idle", "walk", "attack", "hit", "death"],
	"inimigo": ["idle", "walk", "attack", "hit", "death"],
	"minion": ["idle", "walk", "attack", "hit", "death"],
	"calibracao": ["idle", "attack"],
	"efeito": [],
	"cenario": [],
}
## D-061/D-062: teto de um cenario/modulo de terreno estatico (sem animacoes).
const CENARIO_MAX_TRIS: int = 20000
const CENARIO_MAX_MATERIALS: int = 6


func _manifests() -> Array[String]:
	var out: Array[String] = []
	var dir: DirAccess = DirAccess.open(MODELS_DIR)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".manifest.json"):
			out.append(MODELS_DIR.path_join(f))
	return out


func test_ha_pelo_menos_um_asset() -> void:
	assert_gt(_manifests().size(), 0, "nenhum asset exportado; rode scripts/assets.ps1")


func test_assets_carregam_e_tem_animacoes_obrigatorias() -> void:
	for mpath: String in _manifests():
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(mpath))
		var glb: String = MODELS_DIR.path_join(str(m["file"]))
		var scene: PackedScene = load(glb) as PackedScene
		assert_not_null(scene, "nao carregou %s" % glb)
		if scene == null:
			continue
		var inst: Node = scene.instantiate()
		var anims: PackedStringArray = PackedStringArray()
		for ap: Node in inst.find_children("*", "AnimationPlayer", true, false):
			anims.append_array((ap as AnimationPlayer).get_animation_list())
		var kind: String = str(m["kind"])
		assert_true(MIN_ANIMS.has(kind), "tipo desconhecido %s em %s" % [kind, mpath])
		for a: String in MIN_ANIMS.get(kind, []):
			assert_has(anims, a, "%s sem animacao %s" % [glb, a])
		inst.free()


func test_assets_dentro_do_orcamento() -> void:
	for mpath: String in _manifests():
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(mpath))
		assert_true(int(m["tris"]) <= int(m["budget"]["tris"]), "%s: tris acima do orcamento" % mpath)
		assert_true(bool(m["palette_ok"]), "%s: cor fora da paleta" % mpath)
		assert_true(bool(m["scale_ok"]), "%s: escala fora do padrao" % mpath)
		if str(m["kind"]) == "cenario":
			assert_lte(int(m["tris"]), CENARIO_MAX_TRIS, "%s: cenario acima de %d tris" % [mpath, CENARIO_MAX_TRIS])
			assert_lte((m["materials"] as Array).size(), CENARIO_MAX_MATERIALS,
				"%s: cenario com mais de %d materiais" % [mpath, CENARIO_MAX_MATERIALS])
