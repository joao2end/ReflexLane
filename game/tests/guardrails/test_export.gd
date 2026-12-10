extends GutTest
## Guardrail do export para Windows (D-052; backlog M6 "Export Windows (scripts/export.ps1)").
## Confere a configuracao (game/export_presets.cfg e scripts/export.ps1), nao gera o .exe:
## a verificacao do .exe de verdade e um passo de script (ver tests/CONTRATO_controles_remap.md).

const PRESETS: String = "res://export_presets.cfg"
const PRESET_NAME: String = "Windows Desktop"
const PRODUCT: String = "Reflex Lane"
const EXE_NAME: String = "ReflexLane.exe"


func _repo_root() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


func _read_repo_file(rel: String) -> String:
	var p: String = _repo_root().path_join(rel)
	if not FileAccess.file_exists(p):
		return ""
	return FileAccess.get_file_as_string(p)


## Devolve a secao "preset.N" do preset Windows Desktop; "" se nao houver.
func _windows_section(cf: ConfigFile) -> String:
	for s: String in cf.get_sections():
		if s.begins_with("preset.") and not s.ends_with(".options"):
			if str(cf.get_value(s, "name", "")) == PRESET_NAME:
				return s
	return ""


func _load_presets() -> ConfigFile:
	var cf: ConfigFile = ConfigFile.new()
	var abs_path: String = ProjectSettings.globalize_path(PRESETS)
	if not FileAccess.file_exists(abs_path):
		fail_test("contrato: falta game/export_presets.cfg (D-052)")
		return null
	var err: Error = cf.load(abs_path)
	if err != OK:
		fail_test("export_presets.cfg nao carregou como ConfigFile (erro %d)" % err)
		return null
	return cf


func _section() -> Array:
	var cf: ConfigFile = _load_presets()
	if cf == null:
		return []
	var s: String = _windows_section(cf)
	if s == "":
		fail_test("contrato: falta o preset \"%s\" em export_presets.cfg" % PRESET_NAME)
		return []
	return [cf, s]


func test_preset_windows_desktop_existe() -> void:
	var r: Array = _section()
	if r.is_empty():
		return
	var cf: ConfigFile = r[0]
	var s: String = r[1]
	assert_eq(str(cf.get_value(s, "platform", "")), "Windows Desktop", "plataforma Windows")
	assert_true(cf.has_section(s + ".options"), "o preset tem a secao de opcoes")


func test_arquitetura_x86_64() -> void:
	var r: Array = _section()
	if r.is_empty():
		return
	var cf: ConfigFile = r[0]
	var s: String = r[1]
	assert_eq(str(cf.get_value(s + ".options", "binary_format/architecture", "")), "x86_64")


func test_exporta_para_out_export() -> void:
	var r: Array = _section()
	if r.is_empty():
		return
	var cf: ConfigFile = r[0]
	var s: String = r[1]
	var path: String = str(cf.get_value(s, "export_path", ""))
	assert_ne(path, "", "export_path definido")
	if path == "":
		return
	var abs_path: String = path
	if not path.is_absolute_path():
		abs_path = ProjectSettings.globalize_path("res://").path_join(path)
	abs_path = abs_path.simplify_path().replace("\\", "/")
	var want_dir: String = _repo_root().path_join("out/export").replace("\\", "/")
	assert_eq(abs_path.get_base_dir().to_lower(), want_dir.to_lower(),
		"o .exe sai em out/export/ (ignorado pelo git), nao dentro de game/")
	assert_eq(abs_path.get_file(), EXE_NAME)
	assert_false(path.is_absolute_path(), "caminho relativo ao projeto (funciona em qualquer worktree)")


func test_out_e_ignorado_pelo_git() -> void:
	var gi: String = _read_repo_file(".gitignore")
	assert_ne(gi, "", "falta o .gitignore")
	var lines: PackedStringArray = gi.replace("\r", "").split("\n")
	assert_true(lines.has("out/") or lines.has("/out/") or lines.has("out"), ".gitignore ignora out/")
	assert_false(lines.has("export_presets.cfg") or lines.has("game/export_presets.cfg"),
		"export_presets.cfg e versionado (so o .local e ignorado)")


func test_nao_embute_testes_nem_gut() -> void:
	var r: Array = _section()
	if r.is_empty():
		return
	var cf: ConfigFile = r[0]
	var s: String = r[1]
	var ex: String = str(cf.get_value(s, "exclude_filter", ""))
	var parts: Array[String] = []
	for p: String in ex.split(",", false):
		parts.append(p.strip_edges().trim_prefix("res://"))
	assert_has(parts, "tests/*", "exclude_filter tira tests/* do pacote")
	assert_has(parts, "addons/gut/*", "exclude_filter tira addons/gut/* do pacote")
	var inc: String = str(cf.get_value(s, "include_filter", ""))
	assert_false(inc.contains("tests"), "include_filter nao traz os testes de volta")
	var flt: String = str(cf.get_value(s, "export_filter", ""))
	assert_true(flt in ["all_resources", "scenes", "resources", "exclude"],
		"export_filter valido (%s)" % flt)


func test_nome_e_versao_reflex_lane() -> void:
	assert_eq(str(ProjectSettings.get_setting("application/config/name", "")), PRODUCT)
	var r: Array = _section()
	if r.is_empty():
		return
	var cf: ConfigFile = r[0]
	var o: String = r[1] + ".options"
	assert_eq(str(cf.get_value(o, "application/product_name", "")), PRODUCT, "nome do produto no .exe")
	var pv: String = str(cf.get_value(o, "application/product_version", ""))
	var fv: String = str(cf.get_value(o, "application/file_version", ""))
	var re: RegEx = RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+(\\.\\d+)?$")
	assert_not_null(re.search(pv), "product_version no formato 1.0.0 (veio \"%s\")" % pv)
	assert_not_null(re.search(fv), "file_version no formato 1.0.0 (veio \"%s\")" % fv)


func test_sem_segredos_no_preset() -> void:
	var r: Array = _section()
	if r.is_empty():
		return
	var cf: ConfigFile = r[0]
	var o: String = r[1] + ".options"
	for k: String in ["codesign/password", "codesign/identity"]:
		assert_eq(str(cf.get_value(o, k, "")), "", "%s vazio (arquivo versionado)" % k)
	assert_eq(str(cf.get_value(r[1], "script_encryption_key", "")), "", "sem chave de criptografia versionada")


func test_script_de_export() -> void:
	var ps: String = _read_repo_file("scripts/export.ps1")
	assert_ne(ps, "", "contrato: falta scripts/export.ps1")
	if ps == "":
		return
	var ascii: bool = true
	for i: int in ps.length():
		if ps.unicode_at(i) > 127:
			ascii = false
			break
	assert_true(ascii, "scripts .ps1 so com ASCII (PowerShell 5.1)")
	assert_string_contains(ps, "--headless", false)
	assert_string_contains(ps, "--export-release", false)
	assert_string_contains(ps, PRESET_NAME, false)
	assert_string_contains(ps, "_env.ps1", false)
	assert_string_contains(ps, EXE_NAME, false)
