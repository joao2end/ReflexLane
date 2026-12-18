extends "res://tests/_support/metricas_d150.gd"
## D-150 no jogo: o autoload Metricas grava contexto, eventos e contadores do Kiting real; toggle
## nas Opcoes; desligar a opcao fecha a sessao; harness passa --metricas=off; commit no export.
## Contrato: tests/CONTRATO_metricas_d150.md. Headless: a sessao do autoload e aberta pelo teste
## numa pasta temporaria e fechada no after_each.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const OPTIONS_SCENE: String = "res://src/ui/opcoes.tscn"
const MAP_SEED: int = 7
const FRAMES_RUNNING: int = 90
const FRAMES_PAUSED: int = 20
const CTX_TYPES: Dictionary = {
	"cena": TYPE_STRING, "submodo": TYPE_STRING, "nivel": TYPE_STRING, "fase": TYPE_INT, "estado": TYPE_STRING,
	"pausado": TYPE_BOOL, "tempo_partida_s": TYPE_FLOAT, "inimigos": TYPE_INT, "chefe": TYPE_BOOL,
	"formacao": TYPE_STRING, "projeteis": TYPE_INT, "particulas": TYPE_INT, "luzes_dinamicas": TYPE_INT,
	"chunks_ativos": TYPE_INT, "hora_do_dia": TYPE_FLOAT, "periodo": TYPE_STRING, "heroi": TYPE_ARRAY,
}
const HARNESS_SCRIPTS: Array[String] = ["scripts/perf.ps1", "scripts/shot.ps1", "scripts/scenario.ps1"]

var _autoload_session: bool = false


func after_each() -> void:
	var m: Node = _metricas()
	if m != null and _autoload_session:
		if m.has_method(&"close_session"):
			m.call(&"close_session", "teste")
		if m.has_method(&"set_context_source"):
			m.call(&"set_context_source", null)
	_autoload_session = false
	super.after_each()


func _metricas() -> Node:
	return get_tree().root.get_node_or_null(^"Metricas")


func _repo_file(rel: String) -> String:
	var root: String = ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var path: String = root.path_join(rel)
	if not FileAccess.file_exists(path):
		fail_test("falta %s" % rel)
		return ""
	return FileAccess.get_file_as_string(path)


## Abre a sessao do autoload numa pasta temporaria (intervalo curto).
func _start_autoload(over: Dictionary = {}) -> Node:
	var m: Node = _metricas()
	if m == null:
		fail_test("contrato: autoload Metricas nao registrado")
		return null
	if not need_method(m, "start_session"):
		return null
	var p: Resource = params(over)
	if p == null:
		return null
	if m.call(&"start_session", p, tmp_dir()) != true:
		fail_test("Metricas.start_session falhou")
		return null
	_autoload_session = true
	return m


func test_autoload_registrado() -> void:
	assert_eq(str(ProjectSettings.get_setting("autoload/Metricas", "")), "*" + REC_PATH, "autoload Metricas no project.godot")
	assert_ne(str(ProjectSettings.get_setting("application/config/version", "")), "", "versao do jogo definida")


func test_contexto_do_kiting_bate_com_o_modo() -> void:
	var mode: Node = spawn_mode(SCENE, {"map_seed": MAP_SEED, "enemies_passive": true, "level": "medio"})
	if mode == null:
		return
	await wait_physics_frames(30)
	if not need_method(mode, "get_metrics_context"):
		return
	var ctx: Dictionary = mode.call(&"get_metrics_context")
	for k: String in CTX_TYPES:
		assert_true(ctx.has(k), "ctx tem %s" % k)
		if ctx.has(k):
			assert_eq(typeof(ctx[k]), CTX_TYPES[k], "tipo de ctx.%s (%s)" % [k, str(ctx[k])])
	assert_eq(ctx.get("cena"), "kiting")
	assert_eq(ctx.get("submodo"), mode.call(&"get_submode"))
	assert_eq(ctx.get("nivel"), mode.call(&"get_level"))
	var run: Object = mode.call(&"get_run")
	assert_eq(ctx.get("fase"), int(run.get("phase")))
	assert_eq(ctx.get("estado"), str(run.get("state")))
	assert_eq(ctx.get("pausado"), mode.call(&"is_paused"))
	var alive: int = 0
	for e: Variant in mode.call(&"get_enemies"):
		if is_instance_valid(e) and not (e as Object).call(&"is_dead"):
			alive += 1
	assert_eq(ctx.get("inimigos"), alive, "inimigos vivos")
	assert_gt(alive, 0, "fase 1 tem inimigo")
	assert_eq(ctx.get("chunks_ativos"), (mode.call(&"get_active_chunks") as Array).size())
	var dn: Object = mode.call(&"get_day_night")
	assert_almost_eq(float(ctx.get("hora_do_dia", -1.0)), float(dn.call(&"get_time_of_day")), 0.01)
	assert_eq(ctx.get("periodo"), String(dn.call(&"get_phase")))
	assert_gte(int(ctx.get("projeteis", -1)), 0)
	assert_gte(int(ctx.get("particulas", -1)), 0)
	assert_gte(int(ctx.get("luzes_dinamicas", -1)), 0)
	assert_gte(float(ctx.get("tempo_partida_s", -1.0)), 0.0)
	var hero: Vector3 = (mode.call(&"get_player") as Node3D).global_position
	var hp: Array = ctx.get("heroi", [])
	assert_eq(hp.size(), 2)
	if hp.size() == 2:
		assert_almost_eq(float(hp[0]), hero.x, 0.01)
		assert_almost_eq(float(hp[1]), hero.z, 0.01)


func test_sessao_no_jogo_real_grava_contexto_eventos_e_contadores() -> void:
	var m: Node = _start_autoload({"interval_s": 0.25, "flush_interval_s": 1.0})
	if m == null:
		return
	var path: String = str(m.call(&"get_session_path"))
	var mode: Node = spawn_mode(SCENE, {"map_seed": MAP_SEED, "enemies_passive": true})
	if mode == null:
		return
	m.call(&"set_context_source", mode)
	await wait_physics_frames(FRAMES_RUNNING)
	if need_method(mode, "pause"):
		mode.call(&"pause")
	await wait_physics_frames(FRAMES_PAUSED)
	assert_gt(int(m.call(&"get_frame_count")), FRAMES_RUNNING, "o autoload amostra quadros reais (_process)")
	m.call(&"close_session", "teste")
	_autoload_session = false
	if mode.has_method(&"resume"):
		mode.call(&"resume")
	var lines: Array[Dictionary] = read_lines(path)
	var ivs: Array[Dictionary] = of_type(lines, "intervalo")
	assert_gte(ivs.size(), 4, "intervalos de 0,25 s gravados")
	if ivs.is_empty():
		return
	var last_ctx: Dictionary = ivs[-1].get("ctx", {})
	assert_eq(last_ctx.get("cena"), "kiting", "ctx do modo real no arquivo")
	for k: String in CTX_TYPES:
		assert_true(last_ctx.has(k), "ctx no arquivo tem %s" % k)
	assert_eq(last_ctx.get("pausado"), true, "ultimo intervalo com o jogo pausado")
	var kinds: Dictionary = {}
	var chunks: int = 0
	var spawned: int = 0
	for iv: Dictionary in ivs:
		for ev: Variant in iv.get("eventos", []):
			kinds["%s:%s" % [str((ev as Dictionary).get("tipo")), str((ev as Dictionary).get("detalhe"))]] = true
		chunks += int((iv.get("contadores", {}) as Dictionary).get("chunks_ativados", 0))
		spawned += int((iv.get("contadores", {}) as Dictionary).get("inimigos_surgidos", 0))
	assert_true(kinds.has("fase_inicio:1"), "evento fase_inicio da fase 1 (%s)" % str(kinds.keys()))
	assert_true(kinds.has("pausa:on"), "evento de pausa (%s)" % str(kinds.keys()))
	assert_gt(chunks, 0, "WorldChunks conta blocos ativados")
	assert_gt(spawned, 0, "inimigos surgidos contados")


func test_opcoes_tem_toggle_de_metricas() -> void:
	var s: GDScript = need_script(SETTINGS_PATH)
	var packed: PackedScene = need_scene(OPTIONS_SCENE)
	if s == null or packed == null:
		return
	var screen: Node = packed.instantiate()
	screen.set(&"auto_navigate", false)
	add_child_autofree(screen)
	await wait_process_frames(2)
	if not need_method(screen, "get_metrics_toggle"):
		return
	var t: CheckButton = screen.call(&"get_metrics_toggle") as CheckButton
	assert_not_null(t, "CheckButton das metricas")
	if t == null:
		return
	var consts: Dictionary = (screen.get_script() as GDScript).get_script_constant_map()
	assert_eq(str(consts.get("METRICS_NAME", "")), "Registrar métricas de desempenho")
	var hint: String = str(consts.get("METRICS_HINT", ""))
	assert_between(hint.length(), 1, 80, "dica curta")
	assert_eq(t.text, "Registrar métricas de desempenho")
	assert_true(t.is_visible_in_tree() and not t.disabled)
	var shared: Object = s.call(&"shared")
	assert_eq(t.button_pressed, shared.call(&"is_enabled"), "estado inicial = opcao salva")
	t.button_pressed = false
	assert_false(shared.call(&"is_enabled"), "desligou na hora")
	var reread: Object = s.new(str(shared.call(&"get_path")))
	assert_false(reread.call(&"is_enabled"), "salvou no arquivo")


func test_desligar_a_opcao_fecha_a_sessao_do_autoload() -> void:
	var s: GDScript = need_script(SETTINGS_PATH)
	if s == null:
		return
	var m: Node = _start_autoload({"interval_s": 0.25})
	if m == null:
		return
	var path: String = str(m.call(&"get_session_path"))
	await wait_process_frames(5)
	var shared: Object = s.call(&"shared")
	shared.call(&"set_enabled", false)
	assert_false(m.call(&"is_recording"), "opcao desligada fecha a sessao")
	_autoload_session = false
	var lines: Array[Dictionary] = read_lines(path)
	if not lines.is_empty():
		assert_eq(str(lines[-1].get("tipo")), "fim")
		assert_eq(str(lines[-1].get("motivo")), "desligado")
	shared.call(&"set_enabled", true)
	assert_false(m.call(&"is_recording"), "no headless, religar nao abre sessao sozinho")


func test_harness_passa_metricas_off() -> void:
	for rel: String in HARNESS_SCRIPTS:
		var text: String = _repo_file(rel)
		assert_string_contains(text, "--metricas=off", "%s desliga as metricas" % rel)


func test_export_grava_o_commit_no_build() -> void:
	assert_string_contains(_repo_file("scripts/export.ps1"), "build_commit.txt", "export.ps1 grava o commit")
	assert_string_contains(_repo_file(".gitignore"), "build_commit.txt", "build_commit.txt fora do git")
