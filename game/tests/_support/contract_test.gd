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

## Isolamento do save (D-054), dos controles (M6) e das opcoes graficas (D-063): nenhum teste que herda daqui grava os
## arquivos reais do jogador. Subclasses que definem before_each/after_each cuidam disso sozinhas.
const _ISO_PROGRESS: String = "res://src/core/progress_store.gd"
const _ISO_KEYS: String = "res://src/core/key_bindings.gd"
const _ISO_PROGRESS_FILE: String = "user://test_progresso_iso.json"
const _ISO_KEYS_FILE: String = "user://test_controles_iso.cfg"
const _ISO_GRAPHICS: String = "res://src/core/graphics_settings.gd"
const _ISO_GRAPHICS_FILE: String = "user://test_graficos_iso.cfg"


func before_each() -> void:
	_iso_set(_ISO_PROGRESS, _ISO_PROGRESS_FILE)
	_iso_set(_ISO_KEYS, _ISO_KEYS_FILE)
	_iso_set(_ISO_GRAPHICS, _ISO_GRAPHICS_FILE)


## O caminho isolado continua valendo depois do teste: um modo pode terminar a partida num
## frame depois do teste (antes do autofree) e nao pode gravar no save real.
func after_each() -> void:
	for f: String in [_ISO_PROGRESS_FILE, _ISO_KEYS_FILE, _ISO_GRAPHICS_FILE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _iso_set(script_path: String, file: String) -> void:
	if not ResourceLoader.exists(script_path):
		return
	var s: GDScript = load(script_path) as GDScript
	if s != null:
		s.call(&"set_default_path", file)
