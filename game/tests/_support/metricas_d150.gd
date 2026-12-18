extends "res://tests/_support/contract_test.gd"
## Apoio dos testes da D-150 (metricas de desempenho). Contrato: tests/CONTRATO_metricas_d150.md.
## Tudo em pastas user://test_metricas_d150_<pid>_<usec>_<rand>/ apagadas no after_each; o
## user://logs/metricas real nunca e tocado. A opcao (MetricsSettings) aponta para arquivo temporario.

const REC_PATH: String = "res://src/core/metrics_recorder.gd"
const PARAMS_PATH: String = "res://src/core/metrics_params.gd"
const SETTINGS_PATH: String = "res://src/core/metrics_settings.gd"
const DATA_PATH: String = "res://data/metricas.tres"
const FILE_RE: String = "^\\d{4}-\\d{2}-\\d{2}_\\d{2}-\\d{2}-\\d{2}(_\\d+)?\\.jsonl$"

var _dirs: Array[String] = []
var _files: Array[String] = []
var _recs: Array[Node] = []


func before_each() -> void:
	super.before_each()
	var s: GDScript = _settings_script()
	if s != null:
		var p: String = unique_user_path("test_metricas_d150_opcao", "cfg")
		_files.append(p)
		s.call(&"set_default_path", p)


func after_each() -> void:
	for r: Node in _recs:
		if is_instance_valid(r) and r.has_method(&"close_session"):
			r.call(&"close_session", "teste")
	_recs.clear()
	var s: GDScript = load(SETTINGS_PATH) as GDScript if ResourceLoader.exists(SETTINGS_PATH) else null
	if s != null:
		s.call(&"set_default_path", "")
	for d: String in _dirs:
		_remove_dir(d)
	_dirs.clear()
	for f: String in _files:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	_files.clear()
	super.after_each()


# === helpers ======================================================================================

func _settings_script() -> GDScript:
	if not ResourceLoader.exists(SETTINGS_PATH):
		return null
	return load(SETTINGS_PATH) as GDScript


func tmp_dir() -> String:
	var d: String = "user://test_metricas_d150_%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	_dirs.append(d)
	return d


func _remove_dir(d: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(d)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	for f: String in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	DirAccess.remove_absolute(abs_dir)


func rec_const(cname: String) -> Variant:
	var s: GDScript = need_script(REC_PATH)
	if s == null:
		return null
	var m: Dictionary = s.get_script_constant_map()
	if not m.has(cname):
		fail_test("contrato: MetricsRecorder nao tem a constante %s" % cname)
		return null
	return m[cname]


## Parametros = metricas.tres duplicado com sobrescritas.
func params(over: Dictionary = {}) -> Resource:
	if not ResourceLoader.exists(DATA_PATH):
		fail_test("contrato: falta %s" % DATA_PATH)
		return null
	var base: Resource = load(DATA_PATH)
	if base == null:
		fail_test("contrato: %s nao carregou" % DATA_PATH)
		return null
	var p: Resource = base.duplicate()
	for k: String in over:
		if not (k in p):
			fail_test("contrato: MetricsParams nao tem %s" % k)
			return null
		p.set(k, over[k])
	return p


## Coletor novo FORA da arvore (sem _process): os quadros vem so de push_frame.
func new_rec() -> Node:
	var s: GDScript = need_script(REC_PATH)
	if s == null:
		return null
	var r: Node = s.new() as Node
	if r == null:
		fail_test("contrato: MetricsRecorder.new() nao e um Node")
		return null
	autofree(r)
	_recs.append(r)
	return r


## Coletor com sessao aberta numa pasta temporaria. Devolve null se falhar.
func started(over: Dictionary = {}, dir: String = "") -> Node:
	var r: Node = new_rec()
	var p: Resource = params(over)
	if r == null or p == null:
		return null
	if not need_method(r, "start_session"):
		return null
	var d: String = dir if dir != "" else tmp_dir()
	var ok: Variant = r.call(&"start_session", p, d)
	if ok != true:
		fail_test("start_session(params, %s) devolveu %s" % [d, ok])
		return null
	return r


## push_frame com divisao padrao (process 2, fisica 1, render cpu 3, gpu 5, 100 draw calls, 1000 primitivas, 0 pipelines).
func push(r: Node, ms: float, n: int = 1) -> void:
	for i: int in n:
		r.call(&"push_frame", ms, 2.0, 1.0, 3.0, 5.0, 100, 1000, 0)


func read_lines(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		fail_test("arquivo de metricas nao existe: %s" % path)
		return out
	var text: String = FileAccess.get_file_as_string(path)
	for line: String in text.split("\n", false):
		var t: String = line.strip_edges()
		if t == "":
			continue
		var v: Variant = JSON.parse_string(t)
		if not (v is Dictionary):
			fail_test("linha nao e um objeto JSON: %s" % t.left(120))
			continue
		out.append(v as Dictionary)
	return out


func of_type(lines: Array[Dictionary], tipo: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in lines:
		if str(l.get("tipo", "")) == tipo:
			out.append(l)
	return out


func metric_files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var abs_dir: String = ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return out
	var re: RegEx = RegEx.create_from_string(FILE_RE)
	for f: String in DirAccess.get_files_at(abs_dir):
		if re.search(f) != null:
			out.append(f)
	out.sort()
	return out


## Fecha a sessao e devolve as linhas do arquivo.
func close_and_read(r: Node) -> Array[Dictionary]:
	var path: String = str(r.call(&"get_session_path"))
	r.call(&"close_session", "saida")
	return read_lines(path)


func near(a: Variant, b: float, eps: float = 0.001) -> bool:
	return a != null and absf(float(a) - b) <= eps
