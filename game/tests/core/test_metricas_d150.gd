extends "res://tests/_support/metricas_d150.gd"
## D-150: coletor de metricas de desempenho (autoload Metricas, classe MetricsRecorder).
## Dados, opcao, regras de inicio, nome/rotacao, cabecalho, agregacao com tempos injetados,
## engasgos, contadores/eventos, escrita em lote, limites, fechamento, opcao desligada, custo.
## Contrato: tests/CONTRATO_metricas_d150.md. Headless; os quadros vem de push_frame (nada de hardware).

const HEADER_MACHINE_KEYS: Dictionary = {
	"cpu": TYPE_STRING, "nucleos": TYPE_FLOAT, "memoria_mb": TYPE_FLOAT, "gpu": TYPE_STRING,
	"gpu_fabricante": TYPE_STRING, "gpu_tipo": TYPE_STRING, "gpu_driver": TYPE_STRING,
	"api_video": TYPE_STRING, "renderizador": TYPE_STRING,
}
const HEADER_SCREEN_KEYS: Dictionary = {
	"resolucao_tela": TYPE_ARRAY, "janela": TYPE_ARRAY, "modo_janela": TYPE_STRING,
	"hz": TYPE_FLOAT, "escala": TYPE_FLOAT,
}
const WINDOW_MODES: Array[String] = ["janela", "minimizada", "maximizada", "tela_cheia", "tela_cheia_exclusiva"]
const VSYNC_NAMES: Array[String] = ["desligado", "ligado", "adaptativo", "mailbox"]
const INTERVAL_KEYS: Array[String] = [
	"t_s", "dur_s", "quadros", "fps", "ft_media_ms", "ft_p50_ms", "ft_p95_ms", "ft_p99_ms", "ft_max_ms",
	"acima_33", "acima_50", "engasgos", "process_media_ms", "process_max_ms", "fisica_media_ms",
	"fisica_max_ms", "render_cpu_media_ms", "render_cpu_max_ms", "gpu_media_ms", "gpu_max_ms",
	"draw_calls_media", "draw_calls_max", "primitivas_media", "primitivas_max", "pipelines",
	"contadores", "contadores_max", "objetos", "nos", "nos_orfaos", "mem_estatica_mb", "mem_video_mb",
	"eventos", "eventos_descartados", "ctx",
]
const HITCH_KEYS: Array[String] = [
	"t_s", "quadro", "ft_ms", "limiar_ms", "mediana_ms", "process_ms", "fisica_ms", "render_cpu_ms",
	"gpu_ms", "draw_calls", "primitivas", "pipelines", "contadores", "eventos", "ultimo_evento", "ctx",
]
const COUNTERS: Array[String] = ["chunks_ativados", "chunks_montados", "inimigos_surgidos", "projeteis_disparados", "efeitos_iniciados"]

## Orcamentos de custo (headless, build de debug do editor).
const MAX_PUSH_US: float = 25.0
const MAX_SAMPLE_US: float = 60.0
const MAX_CLOSE_INTERVAL_MS: float = 3.0
const MAX_STATIC_GROWTH_BYTES: int = 4096


class CtxSource extends Node:
	func get_metrics_context() -> Dictionary:
		return {"cena": "fonte_teste", "fase": 4}


# === dados ========================================================================================

func test_dados_metricas_tres_nas_faixas() -> void:
	need_script(PARAMS_PATH)
	var p: Resource = params()
	if p == null:
		return
	assert_true(p.get_script() != null and (p.get_script() as Script).resource_path == PARAMS_PATH,
		"metricas.tres usa o script MetricsParams")
	var interval: float = num(p, "interval_s")
	assert_between(interval, 0.5, 5.0, "interval_s")
	assert_between(num(p, "flush_interval_s"), interval, 10.0, "flush_interval_s >= interval_s e <= 10")
	assert_between(num(p, "hitch_min_ms"), 30.0, 50.0, "hitch_min_ms")
	assert_between(num(p, "hitch_median_factor"), 2.0, 4.0, "hitch_median_factor")
	assert_gt(num(p, "severe_frame_ms"), num(p, "slow_frame_ms"), "severe > slow")
	assert_between(num(p, "slow_frame_ms"), 30.0, 40.0, "slow_frame_ms ~33 ms")
	assert_gte(num(p, "frame_capacity"), 2048.0, "frame_capacity")
	assert_between(num(p, "max_hitch_lines_per_interval"), 1.0, 100.0, "max_hitch_lines_per_interval")
	assert_between(num(p, "max_events_per_interval"), 8.0, 256.0, "max_events_per_interval")
	assert_between(num(p, "max_files"), 5.0, 100.0, "max_files")
	assert_between(num(p, "max_file_bytes"), 1000000.0, 50000000.0, "max_file_bytes")
	assert_gte(num(p, "max_total_bytes"), num(p, "max_file_bytes"), "max_total_bytes >= max_file_bytes")
	if need_prop(p, "dir"):
		assert_true(str(p.get("dir")).begins_with("user://logs/metricas"), "dir em user://logs/metricas")


func test_valores_padrao_do_tres() -> void:
	var p: Resource = params()
	if p == null:
		return
	assert_almost_eq(num(p, "interval_s"), 1.0, 0.001)
	assert_almost_eq(num(p, "flush_interval_s"), 5.0, 0.001)
	assert_almost_eq(num(p, "hitch_min_ms"), 33.3, 0.05)
	assert_almost_eq(num(p, "hitch_median_factor"), 2.5, 0.001)
	assert_almost_eq(num(p, "severe_frame_ms"), 50.0, 0.001)
	assert_eq(int(num(p, "max_files")), 30)
	assert_eq(int(num(p, "max_file_bytes")), 8000000)
	assert_eq(int(num(p, "max_total_bytes")), 100000000)


# === opcao ========================================================================================

func test_opcao_ligada_por_padrao_e_salva() -> void:
	var s: GDScript = need_script(SETTINGS_PATH)
	if s == null:
		return
	var path: String = unique_user_path("test_metricas_d150_cfg", "cfg")
	_files.append(path)
	var a: Object = s.new(path)
	assert_true(a.call(&"is_enabled"), "sem arquivo: ligado")
	var got: Array = []
	a.connect(&"changed", func(on: bool) -> void: got.append(on))
	a.call(&"set_enabled", true)
	assert_eq(got.size(), 0, "sem mudanca, sem sinal")
	a.call(&"set_enabled", false)
	assert_eq(got, [false], "changed(false) ao desligar")
	assert_true(a.call(&"save"), "save() -> true")
	var b: Object = s.new(path)
	assert_false(b.call(&"is_enabled"), "relido desligado")
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[metricas]\nenabled=\"talvez\"\n")
	f.close()
	b.call(&"reload")
	assert_true(b.call(&"is_enabled"), "valor nao booleano: ligado")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("isto nao e um cfg [[[")
	f.close()
	b.call(&"reload")
	assert_true(b.call(&"is_enabled"), "arquivo corrompido: ligado")
	assert_eq(str(s.get_script_constant_map().get("DEFAULT_PATH", "")), "user://metricas.cfg")


func test_should_autostart_regras() -> void:
	var s: GDScript = need_script(REC_PATH)
	if s == null:
		return
	var off: String = str(rec_const("ARG_OFF"))
	var on: String = str(rec_const("ARG_ON"))
	assert_eq(off, "--metricas=off")
	assert_eq(on, "--metricas=on")
	var cases: Array = [
		[PackedStringArray(), "Windows", true, true],
		[PackedStringArray(), "Windows", false, false],
		[PackedStringArray(), "headless", true, false],
		[PackedStringArray([off]), "Windows", true, false],
		[PackedStringArray([on]), "headless", false, true],
		[PackedStringArray([on, off]), "Windows", true, false],
		[PackedStringArray(["--perf-out=x.json"]), "Windows", true, true],
	]
	for c: Array in cases:
		assert_eq(s.call(&"should_autostart", c[0], c[1], c[2]), c[3], "should_autostart%s" % str(c))


func test_autoload_nao_grava_no_headless() -> void:
	var m: Node = get_tree().root.get_node_or_null(^"Metricas")
	assert_not_null(m, "autoload Metricas registrado")
	if m == null:
		return
	assert_eq(str((m.get_script() as Script).resource_path), REC_PATH)
	assert_false(m.call(&"is_recording"), "testes headless nao gravam metricas")


# === arquivo e cabecalho ==========================================================================

func test_nome_do_arquivo_da_sessao() -> void:
	var s: GDScript = need_script(REC_PATH)
	if s == null:
		return
	var dt: Dictionary = {"year": 2026, "month": 12, "day": 8, "hour": 7, "minute": 4, "second": 9}
	assert_eq(s.call(&"session_file_name", dt), "2026-12-08_07-04-09.jsonl")


func test_sessao_cria_arquivo_com_cabecalho() -> void:
	var dir: String = tmp_dir()
	var r: Node = started({}, dir)
	if r == null:
		return
	assert_true(r.call(&"is_recording"))
	var path: String = str(r.call(&"get_session_path"))
	assert_eq(path.get_base_dir().trim_suffix("/"), dir.trim_suffix("/"), "arquivo dentro da pasta pedida")
	assert_not_null(RegEx.create_from_string(FILE_RE).search(path.get_file()), "nome AAAA-MM-DD_HH-MM-SS.jsonl: %s" % path.get_file())
	assert_eq(int(r.call(&"get_flush_count")), 1, "cabecalho ja descarregado (1o flush)")
	assert_eq(int(r.call(&"get_pending_line_count")), 0)
	var lines: Array[Dictionary] = close_and_read(r)
	if lines.is_empty():
		return
	var h: Dictionary = lines[0]
	assert_eq(str(h.get("tipo")), "sessao", "primeira linha = sessao")
	assert_eq(int(h.get("formato", 0)), 1)
	assert_eq(str(h.get("versao", "")), str(ProjectSettings.get_setting("application/config/version", "")))
	assert_ne(str(h.get("versao", "")), "", "application/config/version definida no project.godot")
	assert_true(h.get("commit") is String and str(h.get("commit")) != "", "commit (hash ou dev)")
	if not FileAccess.file_exists("res://build_commit.txt"):
		assert_eq(str(h.get("commit")), "dev", "sem build_commit.txt: dev")
	assert_true(str(h.get("godot", "")).begins_with("4.7"), "versao do Godot")
	assert_true(h.get("inicio") is String and str(h.get("inicio")).length() >= 19, "inicio ISO")
	assert_true(h.get("so") is String)
	var m: Variant = h.get("maquina")
	assert_true(m is Dictionary, "maquina")
	if m is Dictionary:
		for k: String in HEADER_MACHINE_KEYS:
			assert_true((m as Dictionary).has(k) and typeof((m as Dictionary)[k]) == HEADER_MACHINE_KEYS[k],
				"maquina.%s com tipo certo (%s)" % [k, str((m as Dictionary).get(k))])
		assert_eq(str((m as Dictionary).get("cpu")), OS.get_processor_name())
		assert_eq(int((m as Dictionary).get("nucleos", 0)), OS.get_processor_count())
		assert_gt(float((m as Dictionary).get("memoria_mb", 0)), 0.0)
	var t: Variant = h.get("tela")
	assert_true(t is Dictionary, "tela")
	if t is Dictionary:
		for k: String in HEADER_SCREEN_KEYS:
			assert_true((t as Dictionary).has(k) and typeof((t as Dictionary)[k]) == HEADER_SCREEN_KEYS[k],
				"tela.%s com tipo certo (%s)" % [k, str((t as Dictionary).get(k))])
		assert_eq(((t as Dictionary).get("janela", []) as Array).size(), 2)
		assert_has(WINDOW_MODES, str((t as Dictionary).get("modo_janela")))
	assert_has(VSYNC_NAMES, str(h.get("vsync")), "vsync com nome")
	assert_eq(int(h.get("max_fps", -1)), Engine.max_fps, "max_fps = Engine.max_fps")
	assert_true(h.get("graficos") is Dictionary and (h.get("graficos") as Dictionary).has("vsync"), "opcoes graficas")
	var pr: Variant = h.get("parametros")
	assert_true(pr is Dictionary and near((pr as Dictionary).get("interval_s"), 1.0) \
		and near((pr as Dictionary).get("hitch_median_factor"), 2.5), "parametros: %s" % str(pr))
	assert_true(h.get("args") is Array, "args")
	assert_eq(str(lines[-1].get("tipo")), "fim", "ultima linha = fim")


func test_nome_repetido_nao_sobrescreve() -> void:
	var s: GDScript = need_script(REC_PATH)
	if s == null:
		return
	var dir: String = tmp_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var now: int = int(Time.get_unix_time_from_system())
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var taken: Array[String] = []
	for k: int in 3:
		var dt: Dictionary = Time.get_datetime_dict_from_unix_time(now + bias + k)
		var fname: String = str(s.call(&"session_file_name", dt))
		var f: FileAccess = FileAccess.open(dir.path_join(fname), FileAccess.WRITE)
		f.store_string("x")
		f.close()
		taken.append(fname)
	var r: Node = started({}, dir)
	if r == null:
		return
	var path: String = str(r.call(&"get_session_path"))
	assert_does_not_have(taken, path.get_file(), "sessao nova nao reusa nome existente")
	for fname: String in taken:
		assert_eq(FileAccess.get_file_as_string(dir.path_join(fname)), "x", "%s intacto" % fname)
	assert_not_null(RegEx.create_from_string(FILE_RE).search(path.get_file()), path.get_file())


# === rotacao =====================================================================================

func _fake_files(dir: String, n: int, size: int) -> PackedStringArray:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var names: PackedStringArray = PackedStringArray()
	var body: String = "x".repeat(size)
	for i: int in n:
		var fname: String = "2020-01-01_00-%02d-%02d.jsonl" % [i / 60, i % 60]
		var f: FileAccess = FileAccess.open(dir.path_join(fname), FileAccess.WRITE)
		f.store_string(body)
		f.close()
		names.append(fname)
	return names


func test_rotacao_por_quantidade_mantem_outros_arquivos() -> void:
	var dir: String = tmp_dir()
	var olds: PackedStringArray = _fake_files(dir, 25, 10)
	for extra: String in ["outro.txt", "notas.jsonl"]:
		var f: FileAccess = FileAccess.open(dir.path_join(extra), FileAccess.WRITE)
		f.store_string("manter")
		f.close()
	var r: Node = started({"max_files": 20}, dir)
	if r == null:
		return
	var left: PackedStringArray = metric_files(dir)
	assert_eq(left.size(), 20, "19 antigos + o novo")
	for i: int in 6:
		assert_false(left.has(olds[i]), "o mais antigo %s foi apagado" % olds[i])
	for i: int in range(6, 25):
		assert_true(left.has(olds[i]), "%s mantido" % olds[i])
	assert_true(left.has(str(r.call(&"get_session_path")).get_file()), "o novo existe")
	assert_true(FileAccess.file_exists(dir.path_join("outro.txt")), "outros arquivos nao sao tocados")
	assert_true(FileAccess.file_exists(dir.path_join("notas.jsonl")), "jsonl fora do padrao nao e tocado")


func test_rotacao_por_tamanho_total() -> void:
	var s: GDScript = need_script(REC_PATH)
	if s == null:
		return
	var dir: String = tmp_dir()
	var olds: PackedStringArray = _fake_files(dir, 10, 1000)
	var removed: Variant = s.call(&"rotate", dir, 100, 5500)
	assert_eq(int(removed), 5, "apaga os 5 mais antigos (5 x 1000 <= 5500)")
	var left: PackedStringArray = metric_files(dir)
	assert_eq(left, olds.slice(5), "ficam os 5 mais novos")


# === agregacao ===================================================================================

## Intervalo de 1 s exato com 97 quadros: 85 x 8 ms, 10 x 20 ms, 1 x 40 ms (indice 50), 1 x 80 ms (indice 90).
func _frames_97() -> Array:
	var out: Array = []
	for i: int in 97:
		out.append(8.0)
	for i: int in range(60, 70):
		out[i] = 20.0
	out[50] = 40.0
	out[90] = 80.0
	return out


func test_agregacao_do_intervalo_com_tempos_injetados() -> void:
	var r: Node = started({"interval_s": 1.0, "hitch_min_ms": 33.3, "hitch_median_factor": 2.5,
		"slow_frame_ms": 33.3, "severe_frame_ms": 50.0})
	if r == null:
		return
	var fr: Array = _frames_97()
	for i: int in fr.size():
		var proc: float = 60.0 if i == 90 else 2.0
		var gpu: float = 7.0 if i == 50 else 5.0
		var dc: int = 250 if i == 10 else 100
		var pipes: int = 3 if i == 20 else 0
		r.call(&"push_frame", float(fr[i]), proc, 1.0, 3.0, gpu, dc, 1000, pipes)
	assert_eq(int(r.call(&"get_interval_count")), 1, "fechou exatamente 1 intervalo em 1000 ms")
	assert_eq(int(r.call(&"get_frame_count")), 97)
	var iv: Dictionary = r.call(&"get_last_interval")
	for k: String in INTERVAL_KEYS:
		assert_true(iv.has(k), "intervalo tem %s" % k)
	assert_eq(int(iv.get("quadros", 0)), 97)
	assert_true(near(iv.get("dur_s"), 1.0), "dur_s")
	assert_true(near(iv.get("t_s"), 1.0), "t_s")
	assert_true(near(iv.get("fps"), 97.0, 0.01), "fps = 97")
	assert_true(near(iv.get("ft_media_ms"), 1000.0 / 97.0, 0.01), "media")
	assert_true(near(iv.get("ft_p50_ms"), 8.0), "p50 (indice 48)")
	assert_true(near(iv.get("ft_p95_ms"), 20.0), "p95 (indice 92)")
	assert_true(near(iv.get("ft_p99_ms"), 80.0), "p99 (indice 96)")
	assert_true(near(iv.get("ft_max_ms"), 80.0), "max")
	assert_eq(int(iv.get("acima_33", -1)), 2, "acima de 33 ms")
	assert_eq(int(iv.get("acima_50", -1)), 1, "acima de 50 ms")
	assert_eq(int(iv.get("engasgos", -1)), 2, "40 e 80 ms sao engasgos (antes do 1o intervalo so vale hitch_min)")
	assert_true(near(iv.get("process_media_ms"), (96.0 * 2.0 + 60.0) / 97.0, 0.01), "process medio")
	assert_true(near(iv.get("process_max_ms"), 60.0), "process max")
	assert_true(near(iv.get("fisica_media_ms"), 1.0), "fisica media")
	assert_true(near(iv.get("render_cpu_media_ms"), 3.0), "render cpu")
	assert_true(near(iv.get("gpu_media_ms"), (96.0 * 5.0 + 7.0) / 97.0, 0.01), "gpu media")
	assert_true(near(iv.get("gpu_max_ms"), 7.0), "gpu max")
	assert_true(near(iv.get("draw_calls_media"), (96.0 * 100.0 + 250.0) / 97.0, 0.01), "draw calls media")
	assert_eq(int(iv.get("draw_calls_max", 0)), 250)
	assert_true(near(iv.get("primitivas_media"), 1000.0), "primitivas")
	assert_eq(int(iv.get("pipelines", -1)), 3, "pipelines somadas")
	for k: String in ["objetos", "nos", "nos_orfaos", "mem_estatica_mb", "mem_video_mb"]:
		assert_gte(float(iv.get(k, -1.0)), 0.0, "%s >= 0" % k)
	assert_gt(float(iv.get("objetos", 0)), 0.0, "objetos lidos do Performance")
	assert_true(iv.get("contadores") is Dictionary and (iv.get("contadores") as Dictionary).size() == COUNTERS.size(),
		"todos os contadores, mesmo zerados")
	var lines: Array[Dictionary] = close_and_read(r)
	var hitches: Array[Dictionary] = of_type(lines, "engasgo")
	assert_eq(hitches.size(), 2, "2 linhas de engasgo")
	if hitches.size() == 2:
		assert_true(near(hitches[0].get("ft_ms"), 40.0) and int(hitches[0].get("quadro", 0)) == 51, "1o engasgo: quadro 51, 40 ms")
		assert_true(near(hitches[0].get("t_s"), (50.0 * 8.0 + 40.0) / 1000.0), "t_s do 1o engasgo inclui o quadro")
		assert_true(near(hitches[0].get("gpu_ms"), 7.0), "divisao do quadro do engasgo (gpu)")
		assert_true(near(hitches[1].get("ft_ms"), 80.0) and near(hitches[1].get("process_ms"), 60.0), "2o engasgo com process 60")
		assert_true(near(hitches[1].get("limiar_ms"), 33.3, 0.05), "limiar = hitch_min antes do 1o intervalo")
		for k: String in HITCH_KEYS:
			assert_true(hitches[1].has(k), "engasgo tem %s" % k)
	var ivs: Array[Dictionary] = of_type(lines, "intervalo")
	assert_eq(ivs.size(), 1, "sem quadros depois, nao ha intervalo parcial")
	var idx_last_hitch: int = lines.find(hitches[-1]) if not hitches.is_empty() else -1
	var idx_iv: int = lines.find(ivs[0]) if not ivs.is_empty() else -1
	assert_lt(idx_last_hitch, idx_iv, "ordem do tempo: engasgos antes do intervalo que os contem")


func test_engasgo_usa_mediana_do_intervalo_anterior() -> void:
	var r: Node = started({"interval_s": 1.0, "hitch_min_ms": 33.3, "hitch_median_factor": 2.5,
		"max_hitch_lines_per_interval": 20})
	if r == null:
		return
	push(r, 45.0)
	assert_eq(int(r.call(&"get_hitch_count")), 1, "antes do 1o intervalo, 45 ms > 33,3 e engasgo")
	push(r, 19.0, 50)
	push(r, 20.0, 3)  # fecha o 1o intervalo (45 + 950 + 60 = 1055 ms) com mediana 19
	assert_eq(int(r.call(&"get_interval_count")), 1)
	var p50: float = float((r.call(&"get_last_interval") as Dictionary).get("ft_p50_ms", 0.0))
	assert_almost_eq(p50, 19.0, 0.001)
	push(r, 45.0)
	assert_eq(int(r.call(&"get_hitch_count")), 1, "45 ms < 2,5 x 19 = 47,5: nao e engasgo")
	push(r, 48.0)
	assert_eq(int(r.call(&"get_hitch_count")), 2, "48 ms > 47,5: engasgo")
	var lines: Array[Dictionary] = close_and_read(r)
	var hitches: Array[Dictionary] = of_type(lines, "engasgo")
	if hitches.size() == 2:
		assert_true(near(hitches[1].get("limiar_ms"), 47.5), "limiar = 2,5 x mediana")
		assert_true(near(hitches[1].get("mediana_ms"), 19.0), "mediana do intervalo anterior")


func test_contadores_e_eventos_vao_para_o_engasgo_e_o_intervalo() -> void:
	var r: Node = started({"interval_s": 1.0})
	if r == null:
		return
	var c_chunks: int = int(rec_const("C_CHUNKS_ACTIVATED"))
	var c_enemies: int = int(rec_const("C_ENEMIES_SPAWNED"))
	var ev_phase: StringName = rec_const("EV_PHASE_START")
	assert_eq(ev_phase, &"fase_inicio")
	assert_eq(rec_const("COUNTER_NAMES"), PackedStringArray(COUNTERS))
	push(r, 10.0, 5)
	r.call(&"add_count", c_chunks, 2)
	push(r, 10.0)
	r.call(&"add_count", c_chunks, 1)
	r.call(&"add_count", c_enemies)
	r.call(&"add_count", 999, 5)  # fora de faixa: ignorado
	r.call(&"note_event", ev_phase, "3")
	push(r, 90.0)
	push(r, 10.0, 90)  # fecha o intervalo
	var lines: Array[Dictionary] = close_and_read(r)
	var hitches: Array[Dictionary] = of_type(lines, "engasgo")
	assert_eq(hitches.size(), 1)
	if hitches.size() == 1:
		var h: Dictionary = hitches[0]
		var cont: Dictionary = h.get("contadores", {})
		assert_eq(int(cont.get("chunks_ativados", -1)), 3, "contadores do quadro do engasgo + anterior")
		assert_eq(int(cont.get("inimigos_surgidos", -1)), 1)
		var evs: Array = h.get("eventos", [])
		assert_eq(evs.size(), 1, "evento do quadro do engasgo")
		if evs.size() == 1:
			assert_eq(str((evs[0] as Dictionary).get("tipo")), "fase_inicio")
			assert_eq(str((evs[0] as Dictionary).get("detalhe")), "3")
		var last: Variant = h.get("ultimo_evento")
		assert_true(last is Dictionary and str((last as Dictionary).get("tipo")) == "fase_inicio" \
			and float((last as Dictionary).get("ha_ms", -1.0)) >= 0.0 and float((last as Dictionary).get("ha_ms", 999.0)) <= 90.001,
			"ultimo_evento: %s" % str(last))
	var ivs: Array[Dictionary] = of_type(lines, "intervalo")
	assert_gte(ivs.size(), 1)
	if not ivs.is_empty():
		var iv: Dictionary = ivs[0]
		assert_eq(int((iv.get("contadores", {}) as Dictionary).get("chunks_ativados", -1)), 3, "soma no intervalo")
		assert_eq(int((iv.get("contadores_max", {}) as Dictionary).get("chunks_ativados", -1)), 2, "maior num quadro")
		var evs: Array = iv.get("eventos", [])
		assert_eq(evs.size(), 1, "evento listado no intervalo")
		if evs.size() == 1:
			assert_true(near((evs[0] as Dictionary).get("t_s"), 0.15), "t_s do evento = fim do quadro dele")


func test_limite_de_linhas_de_engasgo_e_de_eventos() -> void:
	var r: Node = started({"interval_s": 1.0, "max_hitch_lines_per_interval": 3, "max_events_per_interval": 8})
	if r == null:
		return
	for i: int in 12:
		r.call(&"note_event", &"habilidade", "Q")
	push(r, 100.0, 10)
	var lines: Array[Dictionary] = close_and_read(r)
	assert_eq(of_type(lines, "engasgo").size(), 3, "so 3 linhas de engasgo no intervalo")
	var ivs: Array[Dictionary] = of_type(lines, "intervalo")
	assert_eq(ivs.size(), 1)
	if ivs.size() == 1:
		assert_eq(int(ivs[0].get("engasgos", 0)), 10, "todos contam no intervalo")
		assert_eq((ivs[0].get("eventos", []) as Array).size(), 8, "eventos ate o limite")
		assert_eq(int(ivs[0].get("eventos_descartados", 0)), 4)


func test_contexto_da_fonte_e_padrao() -> void:
	var r: Node = started({"interval_s": 0.1})
	if r == null:
		return
	push(r, 10.0, 10)
	var iv: Dictionary = r.call(&"get_last_interval")
	assert_true(iv.get("ctx") is Dictionary and (iv.get("ctx") as Dictionary).has("cena"), "sem fonte: ctx com cena")
	var src: Node = CtxSource.new()
	autofree(src)
	r.call(&"set_context_source", src)
	push(r, 10.0, 10)
	iv = r.call(&"get_last_interval")
	assert_eq((iv.get("ctx", {}) as Dictionary).get("cena"), "fonte_teste", "ctx da fonte")
	assert_eq(int((iv.get("ctx", {}) as Dictionary).get("fase", 0)), 4)


func test_quadros_alem_da_capacidade_contam() -> void:
	var r: Node = started({"interval_s": 100.0, "frame_capacity": 2048})
	if r == null:
		return
	assert_eq(int(r.call(&"get_frame_capacity")), 2048)
	push(r, 0.1, 2999)
	push(r, 5.0)
	var lines: Array[Dictionary] = close_and_read(r)
	var ivs: Array[Dictionary] = of_type(lines, "intervalo")
	assert_eq(ivs.size(), 1, "intervalo parcial gravado no fechamento")
	if ivs.size() == 1:
		assert_eq(int(ivs[0].get("quadros", 0)), 3000)
		assert_true(near(ivs[0].get("ft_max_ms"), 5.0), "max inclui quadro alem da capacidade")
		assert_true(near(ivs[0].get("ft_media_ms"), (2999.0 * 0.1 + 5.0) / 3000.0, 0.0001), "media com todos")


# === escrita em lote, limite e fechamento ========================================================

func test_escrita_em_lote_sem_io_por_quadro() -> void:
	var r: Node = started({"interval_s": 1.0, "flush_interval_s": 5.0})
	if r == null:
		return
	assert_eq(int(r.call(&"get_flush_count")), 1)
	push(r, 10.0, 450)
	assert_eq(int(r.call(&"get_interval_count")), 4)
	assert_eq(int(r.call(&"get_flush_count")), 1, "4,5 s: nada escrito alem do cabecalho")
	assert_gte(int(r.call(&"get_pending_line_count")), 4, "linhas esperando o lote")
	push(r, 10.0, 50)
	assert_eq(int(r.call(&"get_flush_count")), 2, "5 s: um flush")
	assert_eq(int(r.call(&"get_pending_line_count")), 0)
	push(r, 10.0, 100)
	assert_eq(int(r.call(&"get_flush_count")), 2, "6 s: ainda o mesmo lote")


func test_limite_de_tamanho_do_arquivo() -> void:
	var r: Node = started({"interval_s": 0.01, "flush_interval_s": 0.05, "max_file_bytes": 6000})
	if r == null:
		return
	var path: String = str(r.call(&"get_session_path"))
	push(r, 10.0, 2000)
	r.call(&"close_session", "saida")
	var size: int = FileAccess.open(path, FileAccess.READ).get_length() if FileAccess.file_exists(path) else -1
	assert_between(size, 1, 6000 + 4096, "arquivo dentro do limite (%d bytes)" % size)
	var lines: Array[Dictionary] = read_lines(path)
	assert_eq(of_type(lines, "limite").size(), 1, "uma linha de limite")
	if not lines.is_empty():
		assert_eq(str(lines[-1].get("tipo")), "fim", "fim mesmo depois do limite")
		assert_eq(int(lines[-1].get("intervalos", 0)), 2000, "fim conta todos os intervalos")
		assert_eq(int(lines[-1].get("quadros", 0)), 2000)


func test_fechamento_ao_sair_da_arvore() -> void:
	var r: Node = new_rec()
	var p: Resource = params({"interval_s": 1.0, "flush_interval_s": 5.0})
	if r == null or p == null:
		return
	add_child(r)
	r.set_process(false)
	var dir: String = tmp_dir()
	if r.call(&"start_session", p, dir) != true:
		fail_test("start_session falhou")
		return
	var path: String = str(r.call(&"get_session_path"))
	push(r, 16.0, 150)
	remove_child(r)
	r.free()
	_recs.clear()
	var lines: Array[Dictionary] = read_lines(path)
	if lines.is_empty():
		return
	assert_eq(str(lines[0].get("tipo")), "sessao")
	var fim: Dictionary = lines[-1]
	assert_eq(str(fim.get("tipo")), "fim", "fim gravado ao sair da arvore")
	assert_eq(str(fim.get("motivo")), "saida")
	assert_eq(int(fim.get("quadros", 0)), 150)
	assert_eq(int(fim.get("intervalos", 0)), 3, "2 intervalos cheios + o parcial")
	assert_eq(of_type(lines, "intervalo").size(), 3, "linhas pendentes descarregadas")
	assert_true(near(fim.get("t_s"), 2.4), "t_s do fim")
	assert_true(fim.get("fim") is String, "hora do fim")


func test_close_request_fecha_e_close_e_idempotente() -> void:
	var r: Node = started({"interval_s": 1.0})
	if r == null:
		return
	var path: String = str(r.call(&"get_session_path"))
	push(r, 10.0, 20)
	r.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_false(r.call(&"is_recording"), "fechou no pedido de fechar a janela")
	r.call(&"close_session", "outra")
	push(r, 10.0, 20)
	var lines: Array[Dictionary] = read_lines(path)
	assert_eq(of_type(lines, "fim").size(), 1, "um so fim")
	if not lines.is_empty():
		assert_eq(str(lines[-1].get("motivo")), "saida")


func test_opcao_desligada_nao_grava_nada() -> void:
	var s: GDScript = need_script(SETTINGS_PATH)
	if s == null:
		return
	var shared: Object = s.call(&"shared")
	shared.call(&"set_enabled", false)
	var r: Node = new_rec()
	var p: Resource = params()
	if r == null or p == null:
		return
	var dir: String = tmp_dir()
	assert_false(r.call(&"start_if_enabled", p, dir), "opcao desligada: nao inicia")
	assert_false(r.call(&"is_recording"))
	push(r, 100.0, 30)
	r.call(&"add_count", 0, 3)
	r.call(&"note_event", &"fase_inicio", "1")
	assert_eq(int(r.call(&"get_frame_count")), 0, "sem sessao, push_frame nao conta")
	r.call(&"close_session", "saida")
	assert_false(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)) and metric_files(dir).size() > 0,
		"nenhum arquivo criado")
	shared.call(&"set_enabled", true)
	assert_true(r.call(&"start_if_enabled", p, dir), "opcao ligada: inicia")
	assert_eq(metric_files(dir).size(), 1)


# === custo (D-002) ===============================================================================

func test_sem_alocacao_por_quadro() -> void:
	var r: Node = started({"interval_s": 1000.0, "frame_capacity": 4096})
	if r == null:
		return
	var c: int = int(rec_const("C_PROJECTILES_FIRED"))
	push(r, 10.0, 200)  # aquecimento
	var pending: int = int(r.call(&"get_pending_line_count"))
	var objs: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var mem0: int = OS.get_static_memory_usage()
	for i: int in 3000:
		r.call(&"add_count", c, 1)
		r.call(&"push_frame", 10.0, 2.0, 1.0, 3.0, 5.0, 100, 1000, 0)
	var grew: int = OS.get_static_memory_usage() - mem0
	assert_lt(grew, MAX_STATIC_GROWTH_BYTES, "memoria estatica cresceu %d bytes em 3000 quadros" % grew)
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), objs, "nenhum objeto novo")
	assert_eq(int(r.call(&"get_pending_line_count")), pending, "nenhuma linha nova em quadro comum")


func test_orcamento_push_frame() -> void:
	var r: Node = started({"interval_s": 1000.0})
	if r == null:
		return
	push(r, 10.0, 200)
	var t0: int = Time.get_ticks_usec()
	for i: int in 5000:
		r.call(&"push_frame", 10.0, 2.0, 1.0, 3.0, 5.0, 100, 1000, 0)
	var avg: float = float(Time.get_ticks_usec() - t0) / 5000.0
	assert_lt(avg, MAX_PUSH_US, "push_frame medio %.2f us" % avg)


func test_orcamento_sample_frame() -> void:
	var r: Node = started({"interval_s": 1000.0})
	if r == null or not need_method(r, "sample_frame"):
		return
	r.call(&"sample_frame", 1.0 / 60.0)
	var t0: int = Time.get_ticks_usec()
	for i: int in 2000:
		r.call(&"sample_frame", 1.0 / 60.0)
	var avg: float = float(Time.get_ticks_usec() - t0) / 2000.0
	assert_lt(avg, MAX_SAMPLE_US, "sample_frame medio %.2f us" % avg)
	assert_eq(int(r.call(&"get_frame_count")), 2001, "sample_frame alimenta push_frame")


func test_orcamento_do_quadro_que_fecha_o_intervalo() -> void:
	var r: Node = started({"interval_s": 1.0})
	if r == null:
		return
	push(r, 0.5, 1999)
	var t0: int = Time.get_ticks_usec()
	push(r, 0.5)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	assert_eq(int(r.call(&"get_interval_count")), 1)
	assert_lt(ms, MAX_CLOSE_INTERVAL_MS, "fechar intervalo com 2000 quadros levou %.3f ms" % ms)
