extends "res://tests/_support/metricas_d150.gd"
## D-150: scripts/metricas.ps1 resume uma sessao de metricas. O teste escreve um arquivo de exemplo
## (independente do coletor), roda `powershell -File scripts/metricas.ps1 -Path <arquivo> -Json`
## (sem janela) e confere os totais, os engasgos por minuto e os piores momentos com o que mais pesou.
## Contrato: tests/CONTRATO_metricas_d150.md ("scripts/metricas.ps1").

const SCRIPT_REL: String = "scripts/metricas.ps1"
const SESSION_S: int = 60


func _repo_root() -> String:
	return ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()


func _interval(t: int, extra: Dictionary = {}) -> Dictionary:
	var iv: Dictionary = {
		"tipo": "intervalo", "t_s": float(t), "dur_s": 1.0, "quadros": 60, "fps": 60.0,
		"ft_media_ms": 16.6, "ft_p50_ms": 16.5, "ft_p95_ms": 17.0, "ft_p99_ms": 17.0, "ft_max_ms": 17.5,
		"acima_33": 0, "acima_50": 0, "engasgos": 0,
		"process_media_ms": 4.0, "process_max_ms": 5.0, "fisica_media_ms": 2.0, "fisica_max_ms": 3.0,
		"render_cpu_media_ms": 3.0, "render_cpu_max_ms": 4.0, "gpu_media_ms": 6.0, "gpu_max_ms": 7.0,
		"draw_calls_media": 200.0, "draw_calls_max": 220, "primitivas_media": 90000.0, "primitivas_max": 95000,
		"pipelines": 0, "contadores": {"chunks_ativados": 0, "chunks_montados": 0, "inimigos_surgidos": 0,
			"projeteis_disparados": 0, "efeitos_iniciados": 0},
		"contadores_max": {}, "objetos": 9000, "nos": 3000, "nos_orfaos": 0, "mem_estatica_mb": 300.0,
		"mem_video_mb": 900.0, "eventos": [], "eventos_descartados": 0,
		"ctx": {"cena": "kiting", "submodo": "misto", "fase": 1 + int(t / 20.0), "inimigos": 3, "hora_do_dia": 9.0},
	}
	iv.merge(extra, true)
	return iv


func _hitch(t: float, ft: float, comp: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var h: Dictionary = {
		"tipo": "engasgo", "t_s": t, "quadro": int(t * 60.0), "ft_ms": ft, "limiar_ms": 41.0, "mediana_ms": 16.5,
		"process_ms": 4.0, "fisica_ms": 2.0, "render_cpu_ms": 3.0, "gpu_ms": 6.0, "draw_calls": 200,
		"primitivas": 90000, "pipelines": 0,
		"contadores": {"chunks_ativados": 0, "chunks_montados": 0, "inimigos_surgidos": 0,
			"projeteis_disparados": 0, "efeitos_iniciados": 0},
		"eventos": [], "ultimo_evento": null,
		"ctx": {"cena": "kiting", "submodo": "misto", "fase": 2, "inimigos": 4, "hora_do_dia": 12.0},
	}
	h.merge(comp, true)
	h.merge(extra, true)
	return h


## Sessao de 60 s a 60 FPS: engasgos em 29,5 s (90 ms, process 70, blocos + inicio de fase),
## 29,8 s (40 ms, gpu 30, 5 pipelines) e 44,2 s (60 ms, fisica 45, draw calls 900).
func _write_fixture(dir: String, fname: String, with_end: bool) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path: String = dir.path_join(fname)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	var header: Dictionary = {"tipo": "sessao", "formato": 1, "versao": "0.9.0", "commit": "abc1234",
		"godot": "4.7.2", "inicio": "2026-12-18T21:04:09", "so": "Windows",
		"maquina": {"cpu": "CPU Teste 8-Core", "nucleos": 16, "memoria_mb": 32000, "gpu": "GPU Teste 9000",
			"gpu_fabricante": "X", "gpu_tipo": "discreta", "gpu_driver": "1.2.3", "api_video": "1.3", "renderizador": "forward_plus"},
		"tela": {"resolucao_tela": [1920, 1080], "janela": [1920, 1080], "modo_janela": "tela_cheia", "hz": 60.0, "escala": 1.0},
		"vsync": "mailbox", "max_fps": 120, "graficos": {}, "parametros": {}, "args": []}
	f.store_line(JSON.stringify(header))
	for t: int in range(1, SESSION_S + 1):
		if t == 30:
			f.store_line(JSON.stringify(_hitch(29.5, 90.0, {"process_ms": 70.0},
				{"contadores": {"chunks_ativados": 3, "chunks_montados": 0, "inimigos_surgidos": 0,
					"projeteis_disparados": 0, "efeitos_iniciados": 0},
				"eventos": [{"t_s": 29.5, "tipo": "fase_inicio", "detalhe": "2"}]})))
			f.store_line(JSON.stringify(_hitch(29.8, 40.0, {"gpu_ms": 30.0}, {"pipelines": 5})))
			f.store_line(JSON.stringify(_interval(t, {"ft_p99_ms": 80.0, "ft_max_ms": 90.0, "acima_33": 2,
				"acima_50": 1, "engasgos": 2})))
		elif t == 45:
			f.store_line(JSON.stringify(_hitch(44.2, 60.0, {"fisica_ms": 45.0}, {"draw_calls": 900})))
			f.store_line(JSON.stringify(_interval(t, {"ft_p99_ms": 60.0, "ft_max_ms": 60.0, "acima_33": 1,
				"engasgos": 1})))
		else:
			f.store_line(JSON.stringify(_interval(t)))
	if with_end:
		f.store_line(JSON.stringify({"tipo": "fim", "t_s": 60.0, "quadros": 3600, "intervalos": 60,
			"engasgos": 3, "motivo": "saida", "fim": "2026-12-18T21:05:09"}))
	else:
		f.store_string("{\"tipo\":\"intervalo\",\"t_s\":61.0,\"dur_")  # linha truncada por queda
	f.close()
	return path


func _run(args: Array[String]) -> Variant:
	var script: String = _repo_root().path_join(SCRIPT_REL)
	if not FileAccess.file_exists(script):
		fail_test("contrato: falta %s" % SCRIPT_REL)
		return null
	var full: PackedStringArray = PackedStringArray(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
		"-File", script])
	full.append_array(PackedStringArray(args))
	var out: Array = []
	var code: int = OS.execute("powershell.exe", full, out, true)
	var text: String = "".join(PackedStringArray(out))
	assert_eq(code, 0, "metricas.ps1 saiu com %d: %s" % [code, text.left(400)])
	var start: int = text.find("{")
	if start < 0:
		fail_test("metricas.ps1 -Json nao imprimiu JSON: %s" % text.left(400))
		return null
	var v: Variant = JSON.parse_string(text.substr(start))
	if not (v is Dictionary):
		fail_test("saida -Json nao e um objeto: %s" % text.left(400))
		return null
	return v


func test_script_e_ascii() -> void:
	var path: String = _repo_root().path_join(SCRIPT_REL)
	if not FileAccess.file_exists(path):
		fail_test("contrato: falta %s" % SCRIPT_REL)
		return
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var bad: int = 0
	for b: int in bytes:
		if b > 127:
			bad += 1
	assert_eq(bad, 0, "metricas.ps1 so com ASCII (PowerShell 5.1)")


func test_resumo_json_da_sessao() -> void:
	var dir: String = tmp_dir()
	var path: String = _write_fixture(dir, "2026-12-18_21-04-09.jsonl", true)
	var v: Variant = _run(["-Path", ProjectSettings.globalize_path(path), "-Json"])
	if v == null:
		return
	var r: Dictionary = v
	assert_eq(str((r.get("maquina", {}) as Dictionary).get("cpu", "")), "CPU Teste 8-Core")
	assert_eq(str((r.get("maquina", {}) as Dictionary).get("gpu", "")), "GPU Teste 9000")
	assert_eq(str(r.get("vsync", "")), "mailbox")
	assert_true(near(r.get("duracao_s"), 60.0), "duracao_s")
	assert_eq(int(r.get("quadros", 0)), 3600)
	assert_true(near(r.get("fps_media"), 60.0), "fps_media")
	assert_true(near(r.get("ft_p99_pior_ms"), 80.0), "pior p99")
	assert_true(near(r.get("ft_p99_mediana_ms"), 17.0), "p99 mediano")
	assert_eq(int(r.get("engasgos", 0)), 3)
	assert_eq(int(r.get("acima_33", 0)), 3)
	assert_eq(int(r.get("acima_50", 0)), 1)
	assert_true(near(r.get("engasgos_por_min"), 3.0), "engasgos por minuto")
	assert_eq(r.get("encerrada"), true)
	var worst: Array = r.get("piores", [])
	assert_eq(worst.size(), 3, "3 engasgos listados")
	if worst.size() == 3:
		var a: Dictionary = worst[0]
		var b: Dictionary = worst[1]
		var c: Dictionary = worst[2]
		assert_true(near(a.get("ft_ms"), 90.0) and near(b.get("ft_ms"), 60.0) and near(c.get("ft_ms"), 40.0),
			"ordem por ft_ms decrescente")
		assert_eq(str(a.get("maior_componente")), "process")
		assert_eq(str(b.get("maior_componente")), "fisica")
		assert_eq(str(c.get("maior_componente")), "gpu")
		assert_has(a.get("pistas", []), "chunks")
		assert_has(a.get("pistas", []), "evento:fase_inicio")
		assert_does_not_have(a.get("pistas", []), "compilacao_pipeline")
		assert_has(b.get("pistas", []), "draw_calls")
		assert_has(c.get("pistas", []), "compilacao_pipeline")
		assert_true(near(a.get("t_s"), 29.5), "t_s do pior")
		assert_eq(int((a.get("ctx", {}) as Dictionary).get("fase", 0)), 2, "contexto do pior momento")
	var wi: Array = r.get("piores_intervalos", [])
	assert_eq(wi.size(), 5)
	if wi.size() >= 2:
		assert_true(near((wi[0] as Dictionary).get("t_s"), 30.0) and near((wi[1] as Dictionary).get("t_s"), 45.0),
			"piores intervalos: 30 s e 45 s")


func test_pasta_usa_o_arquivo_mais_novo_e_ignora_linha_truncada() -> void:
	var dir: String = tmp_dir()
	_write_fixture(dir, "2026-12-17_10-00-00.jsonl", true)
	_write_fixture(dir, "2026-12-18_21-04-09.jsonl", false)
	var f: FileAccess = FileAccess.open(dir.path_join("zz_outro.jsonl"), FileAccess.WRITE)
	f.store_line("{\"tipo\":\"sessao\"}")
	f.close()
	var v: Variant = _run(["-Path", ProjectSettings.globalize_path(dir), "-Json", "-Top", "2"])
	if v == null:
		return
	var r: Dictionary = v
	assert_string_contains(str(r.get("arquivo", "")), "2026-12-18_21-04-09.jsonl", "o mais novo pelo nome")
	assert_eq(r.get("encerrada"), false, "sem linha fim")
	assert_true(near(r.get("duracao_s"), 60.0), "linha truncada ignorada")
	assert_eq((r.get("piores", []) as Array).size(), 2, "-Top 2")


func test_resumo_em_texto() -> void:
	var dir: String = tmp_dir()
	var path: String = _write_fixture(dir, "2026-12-18_21-04-09.jsonl", true)
	var script: String = _repo_root().path_join(SCRIPT_REL)
	if not FileAccess.file_exists(script):
		fail_test("contrato: falta %s" % SCRIPT_REL)
		return
	var out: Array = []
	var code: int = OS.execute("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive",
		"-ExecutionPolicy", "Bypass", "-File", script, "-Path", ProjectSettings.globalize_path(path)]), out, true)
	var text: String = "".join(PackedStringArray(out))
	assert_eq(code, 0, text.left(300))
	assert_string_contains(text, "GPU Teste 9000")
	assert_string_contains(text, "process")
	assert_string_contains(text, "90")
