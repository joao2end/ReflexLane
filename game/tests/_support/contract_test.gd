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
## O user:// e o mesmo para todo processo do projeto (worktrees e execucoes em paralelo usam
## %APPDATA%/Godot/app_userdata/Reflex Lane): por isso os arquivos isolados levam o PID no nome.
## Com um nome fixo, o after_each de outra execucao apagava o save que este teste acabou de gravar.
const _ISO_PROGRESS: String = "res://src/core/progress_store.gd"
const _ISO_KEYS: String = "res://src/core/key_bindings.gd"
const _ISO_GRAPHICS: String = "res://src/core/graphics_settings.gd"
var _iso_progress_file: String = "user://test_progresso_iso_%d.json" % OS.get_process_id()
var _iso_keys_file: String = "user://test_controles_iso_%d.cfg" % OS.get_process_id()
var _iso_graphics_file: String = "user://test_graficos_iso_%d.cfg" % OS.get_process_id()


## Caminho user:// unico entre processos e testes: <prefixo>_<pid>_<usec>_<aleatorio>.<ext>.
func unique_user_path(prefix: String, ext: String) -> String:
	return "user://%s_%d_%d_%d.%s" % [prefix, OS.get_process_id(), Time.get_ticks_usec(), randi(), ext]


func before_each() -> void:
	_iso_set(_ISO_PROGRESS, _iso_progress_file)
	_iso_set(_ISO_KEYS, _iso_keys_file)
	_iso_set(_ISO_GRAPHICS, _iso_graphics_file)


## O caminho isolado continua valendo depois do teste: um modo pode terminar a partida num
## frame depois do teste (antes do autofree) e nao pode gravar no save real.
func after_each() -> void:
	for f: String in [_iso_progress_file, _iso_keys_file, _iso_graphics_file]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _iso_set(script_path: String, file: String) -> void:
	if not ResourceLoader.exists(script_path):
		return
	var s: GDScript = load(script_path) as GDScript
	if s != null:
		s.call(&"set_default_path", file)
