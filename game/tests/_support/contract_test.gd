extends GutTest
## Base for feature tests written BEFORE the code exists (test-first, see
## tests/CONTRATO_kiting_farm.md). Game scripts and scenes are loaded by path,
## so a missing file fails the test with a clear "contrato:" message instead of
## a parse error that would hide the other tests.


func need_script(path: String) -> GDScript:
	if not ResourceLoader.exists(path):
		fail_test("contrato: falta o script %s" % path)
		return null
	var s: GDScript = load(path) as GDScript
	if s == null:
		fail_test("contrato: %s nao carregou como GDScript" % path)
	return s


func need_scene(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		fail_test("contrato: falta a cena %s" % path)
		return null
	var p: PackedScene = load(path) as PackedScene
	if p == null:
		fail_test("contrato: %s nao carregou como PackedScene" % path)
	return p


func need_method(obj: Object, method: String) -> bool:
	if obj == null:
		fail_test("contrato: objeto nulo (esperava o metodo %s)" % method)
		return false
	if not obj.has_method(method):
		fail_test("contrato: %s nao tem o metodo %s()" % [obj, method])
		return false
	return true


func need_prop(obj: Object, prop: String) -> bool:
	if obj == null:
		fail_test("contrato: objeto nulo (esperava a propriedade %s)" % prop)
		return false
	if not (prop in obj):
		fail_test("contrato: %s nao tem a propriedade %s" % [obj, prop])
		return false
	return true


## Reads a numeric property, failing the test if it is missing.
func num(obj: Object, prop: String) -> float:
	if not need_prop(obj, prop):
		return NAN
	return float(obj.get(prop))


## Instantiates a mode scene, calls scenario_setup(cfg) BEFORE adding it to the
## tree (same order as harness/scenario/scenario_runner.gd) and adds it with autofree.
func spawn_mode(path: String, cfg: Dictionary) -> Node:
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_method(root, "scenario_setup"):
		root.free()
		return null
	root.call(&"scenario_setup", cfg)
	add_child_autofree(root)
	return root
