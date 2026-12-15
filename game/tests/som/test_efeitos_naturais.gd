extends "res://tests/_support/contract_test.gd"
## D-087: efeitos sonoros menos artificiais. Cada efeito mapeado nasce de gravacoes Kenney CC0
## tratadas com o FFmpeg por um script versionado (art/sons/gerar_efeitos.py), com nivel
## consistente, envelope natural (ataque rapido, decaimento suave, cauda curta de ambiencia),
## sem DC nem clipping, sem soar como tom puro, com variacao pequena de tom e volume a cada
## disparo e com mixagem leve nos barramentos (compressao, reverb e saturacao na Music; reverb
## curto no SFX). Os sons da heroina continuam bateria eletronica suave afinada (D-080/D-081).
## As medidas leem o .wav-fonte do disco (nada toca no alto-falante).
## Contrato: tests/CONTRATO_som.md, secao D-087.

const WAV = preload("res://tests/_support/audio_wav.gd")

const SONS_DATA: String = "res://data/sons.tres"
const CREDITOS: String = "res://assets/sons/CREDITOS.md"
const LAYOUT: String = "res://default_bus_layout.tres"
## Caminhos relativos a raiz do repositorio.
const GENERATOR: String = "art/sons/gerar_efeitos.py"
const OLD_SYNTH: String = "bateria_heroina.py"
const KENNEY_DIR: String = "art/vendor/kenney"
## D-118: origem dos sons de fogo (pacote CC0 da LEGIT Audio, fora da regra Kenney).
const LEGIT_DIR: String = "art/vendor/legit_audio_fire_staff"
const LEGIT_MARK: String = "LEGIT Audio — Fire Staff Sound Effects (OpenGameArt)"

## Categorias de nivel (a heroina = Sfx.tuned_events(); o resto e "jogo").
const UI_EVENTS: PackedStringArray = ["ui_click", "phase_start", "phase_cleared", "match_end"]
## Sons que crescem (vassourinha do avanco do Q, shaker do W, prato invertido do R): o pico
## pode vir depois do ataque, mas sobra cauda.
const SWELL_EVENTS: PackedStringArray = ["q_dash", "ability_w", "ability_r"]
## Disparo inimigo: elemento ritmico da trilha (D-080), fica no tom original.
const RHYTHM_EVENT: String = "enemy_shot"

const PEAK_MIN_DB: float = -6.0
const PEAK_MAX_DB: float = -1.0
const LEVEL_SPREAD_DB: float = 4.0
const MAX_LEAD_S: float = 0.010
const MAX_ATTACK_S: float = 0.100
const SWELL_PEAK_FRAC: float = 0.75
const TAIL_FRAC: float = 0.20
const TAIL_MIN_DB: float = -50.0
const TAIL_MAX_DB: float = -12.0
const END_MS: float = 5.0
const END_MAX_DB: float = -40.0
const MAX_DROP_DB: float = 24.0
const MAX_DC: float = 0.003
const MIN_RESIDUAL_DB: float = -35.0
const HERO_MAX_LEN_S: float = 1.0

## Variacao por disparo.
const PITCH_JITTER: float = 0.03
const TUNED_PITCH_JITTER: float = 0.006
const VOLUME_JITTER_DB: float = 1.5
const PLAYS: int = 60
const EPS: float = 1e-4

const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"


# --- apoio ------------------------------------------------------------------

func _sfx() -> Node:
	var n: Node = get_tree().root.get_node_or_null(^"Sfx")
	if n == null:
		fail_test("contrato: autoload Sfx nao esta em /root/Sfx")
		return null
	for meth: String in ["play", "events", "stream_path", "tuned_events"]:
		if not need_method(n, meth):
			return null
	return n


## evento -> caminho res:// do arquivo.
func _mapped() -> Dictionary:
	var s: Node = _sfx()
	if s == null:
		return {}
	var out: Dictionary = {}
	for ev: String in s.call(&"events") as PackedStringArray:
		out[ev] = str(s.call(&"stream_path", ev))
	return out


func _category(s: Node, ev: String) -> String:
	if (s.call(&"tuned_events") as PackedStringArray).has(ev):
		return "heroina"
	if UI_EVENTS.has(ev):
		return "interface"
	return "jogo"


func _repo(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").path_join(rel).simplify_path()


func _wav(path: String) -> Dictionary:
	var w: Dictionary = WAV.load_wav(path)
	if not bool(w["ok"]):
		fail_test("D-087: %s" % str(w["error"]))
	return w


## arquivo res:// -> {eventos, dados do wav}; so arquivos unicos.
func _files() -> Dictionary:
	var map: Dictionary = _mapped()
	var out: Dictionary = {}
	for ev: String in map:
		var path: String = str(map[ev])
		if not out.has(path):
			out[path] = {"events": [], "wav": {}}
		(out[path]["events"] as Array).append(ev)
	for path: String in out:
		out[path]["wav"] = WAV.load_wav(path)
	return out


func _credit_line(file: String) -> String:
	if not FileAccess.file_exists(CREDITOS):
		return ""
	for l: String in FileAccess.get_file_as_string(CREDITOS).split("\n"):
		if l.contains(file):
			return l
	return ""


## nome.ogg -> caminho em art/vendor/kenney/<pacote>/Audio/ ("" se nao existe).
func _kenney_file(name: String) -> String:
	var root: String = _repo(KENNEY_DIR)
	for pack: String in DirAccess.get_directories_at(root):
		var p: String = root.path_join(pack).path_join("Audio").path_join(name)
		if FileAccess.file_exists(p):
			return p
	return ""


func _ogg_names(line: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var re: RegEx = RegEx.create_from_string("([A-Za-z0-9_\\-]+\\.ogg)")
	for m: RegExMatch in re.search_all(line):
		out.append(m.get_string(1))
	return out


# --- 1. origem: script versionado + FFmpeg + gravacoes Kenney CC0 ------------

func test_script_gerador_versionado_usa_ffmpeg_e_tratamento() -> void:
	var path: String = _repo(GENERATOR)
	if not FileAccess.file_exists(path):
		fail_test("D-087: falta o script versionado %s que monta os efeitos com o FFmpeg" % GENERATOR)
		return
	var src: String = FileAccess.get_file_as_string(path)
	assert_true(src.to_lower().contains("ffmpeg"), "D-087: %s usa o FFmpeg" % GENERATOR)
	assert_true(src.contains("acompressor"), "D-087: compressao leve (filtro acompressor do FFmpeg)")
	assert_true(src.contains("loudnorm") or src.contains("volumedetect") or src.contains("ebur128"),
		"D-087: normalizacao de loudness (loudnorm/ebur128/volumedetect do FFmpeg)")
	assert_true(src.contains("aecho") or src.contains("afir"),
		"D-087: cauda curta de ambiencia/reverb (aecho ou afir do FFmpeg)")
	var eq: bool = false
	for f: String in ["equalizer", "highpass", "lowpass", "highshelf", "lowshelf", "treble", "bass"]:
		eq = eq or src.contains(f)
	assert_true(eq, "D-087: EQ suave (equalizer/highpass/lowpass/shelf do FFmpeg)")
	for ev: String in _mapped():
		var file: String = str(_mapped()[ev]).get_file()
		assert_true(src.contains(file), "D-087: %s nao gera %s (evento '%s')" % [GENERATOR, file, ev])


func test_creditos_citam_gerador_e_gravacoes_kenney_de_cada_arquivo() -> void:
	var map: Dictionary = _mapped()
	if map.is_empty():
		return
	var gen_src: String = ""
	if FileAccess.file_exists(_repo(GENERATOR)):
		gen_src = FileAccess.get_file_as_string(_repo(GENERATOR))
	for ev: String in map:
		var file: String = str(map[ev]).get_file()
		var line: String = _credit_line(file)
		if line == "":
			fail_test("CREDITOS.md nao cita %s (evento '%s')" % [file, ev])
			continue
		assert_true(line.contains(GENERATOR), "D-087: a linha de %s cita o gerador %s: %s" % [file, GENERATOR, line])
		assert_false(line.contains(OLD_SYNTH), "D-087: %s nao vem mais do sintetizador %s: %s" % [file, OLD_SYNTH, line])
		if line.contains(LEGIT_MARK):
			# D-118: som de fogo do pacote CC0 da LEGIT Audio (art/vendor/legit_audio_fire_staff/);
			# as origens citadas existem la (a regra Kenney acima vale para os outros arquivos).
			_check_legit_sources(line, file, gen_src)
			continue
		var srcs: PackedStringArray = _ogg_names(line.replace("`%s`" % file, "").replace(file, ""))
		assert_gt(srcs.size(), 0, "D-087: a linha de %s cita a(s) gravacao(oes) Kenney de origem (.ogg): %s" % [file, line])
		for o: String in srcs:
			assert_ne(_kenney_file(o), "", "D-087: %s (origem de %s) existe em %s/<pacote>/Audio/" % [o, file, KENNEY_DIR])
			if gen_src != "":
				assert_true(gen_src.contains(o), "D-087: %s usa %s (origem citada de %s)" % [GENERATOR, o, file])


## D-118: as gravacoes de origem de um som de fogo (.wav/.ogg/.flac/.mp3) existem na pasta do
## pacote e aparecem no script gerador.
func _check_legit_sources(line: String, file: String, gen_src: String) -> void:
	var names: Array[String] = []
	var re: RegEx = RegEx.create_from_string("([A-Za-z0-9_\\-\\. ]+\\.(?:wav|ogg|flac|mp3))")
	for m: RegExMatch in re.search_all(line.replace(file, "")):
		names.append(m.get_string(1).strip_edges().get_file())
	assert_gt(names.size(), 0, "D-118: a linha de %s cita a gravacao de origem da LEGIT Audio: %s" % [file, line])
	var found: Dictionary = {}
	var stack: Array[String] = []
	if DirAccess.dir_exists_absolute(_repo(LEGIT_DIR)):
		stack.append(_repo(LEGIT_DIR))
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub: String in DirAccess.get_directories_at(d):
			stack.append(d.path_join(sub))
		for f: String in DirAccess.get_files_at(d):
			found[f] = true
	var has_legit: bool = false
	for n: String in names:
		has_legit = has_legit or found.has(n)
		# D-126: o som de cada arma soma uma camada propria (gravacao Kenney) a chama da LEGIT.
		assert_true(found.has(n) or _kenney_file(n) != "", "D-118/D-126: %s (origem de %s) existe em %s ou no Kenney" % [n, file, LEGIT_DIR])
		if gen_src != "":
			assert_true(gen_src.contains(n), "D-118: %s usa %s (origem citada de %s)" % [GENERATOR, n, file])
	assert_true(has_legit, "D-118: a linha de %s cita pelo menos uma gravacao da LEGIT Audio" % file)


func test_todo_arquivo_mapeado_e_wav_pcm_16() -> void:
	var files: Dictionary = _files()
	for path: String in files:
		var w: Dictionary = files[path]["wav"] as Dictionary
		assert_true(path.ends_with(".wav"), "D-087: %s sai do gerador como .wav (PCM 16 bits)" % path)
		if not bool(w["ok"]):
			fail_test("D-087: %s" % str(w["error"]))
			continue
		assert_has([44100, 48000], int(w["rate"]), "%s: taxa 44,1 ou 48 kHz" % path)
		assert_between(int(w["channels"]), 1, 2, "%s: mono ou estereo" % path)


# --- 2. nivel consistente ---------------------------------------------------

func test_pico_entre_menos_6_e_menos_1_dbfs_sem_clipping() -> void:
	var files: Dictionary = _files()
	for path: String in files:
		var w: Dictionary = files[path]["wav"] as Dictionary
		if not bool(w["ok"]):
			fail_test("D-087: %s" % str(w["error"]))
			continue
		var pk: float = WAV.db(float(w["peak_any"]))
		assert_between(pk, PEAK_MIN_DB, PEAK_MAX_DB,
			"D-087: pico de %s = %.1f dBFS (esperado %.0f..%.0f, sem clipping)" % [path.get_file(), pk, PEAK_MIN_DB, PEAK_MAX_DB])


func test_nivel_ativo_perto_da_mediana_da_categoria() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	var files: Dictionary = _files()
	var by_cat: Dictionary = {}
	for path: String in files:
		var w: Dictionary = files[path]["wav"] as Dictionary
		if not bool(w["ok"]):
			fail_test("D-087: %s" % str(w["error"]))
			continue
		var cat: String = _category(s, str((files[path]["events"] as Array)[0]))
		if not by_cat.has(cat):
			by_cat[cat] = {}
		by_cat[cat][path] = WAV.active_level_db(w["samples"] as PackedFloat64Array, int(w["rate"]))
	for cat: String in by_cat:
		var lv: Array = (by_cat[cat] as Dictionary).values()
		lv.sort()
		var med: float = float(lv[lv.size() / 2]) if lv.size() % 2 == 1 else 0.5 * (float(lv[lv.size() / 2 - 1]) + float(lv[lv.size() / 2]))
		for path: String in by_cat[cat]:
			var v: float = float(by_cat[cat][path])
			assert_almost_eq(v, med, LEVEL_SPREAD_DB,
				"D-087: nivel ativo de %s = %.1f dB; mediana da categoria '%s' = %.1f dB (tolerancia %.0f dB)" %
				[path.get_file(), v, cat, med, LEVEL_SPREAD_DB])


# --- 3. envelope natural, sem DC --------------------------------------------

func test_envelope_ataque_rapido_e_cauda_curta_sem_corte() -> void:
	var files: Dictionary = _files()
	for path: String in files:
		var w: Dictionary = files[path]["wav"] as Dictionary
		if not bool(w["ok"]):
			fail_test("D-087: %s" % str(w["error"]))
			continue
		var x: PackedFloat64Array = w["samples"] as PackedFloat64Array
		var rate: int = int(w["rate"])
		var f: String = path.get_file()
		var dur: float = float(x.size()) / float(rate)
		var swell: bool = false
		for ev: String in files[path]["events"] as Array:
			swell = swell or SWELL_EVENTS.has(ev)
		var lead: float = WAV.leading_silence(x, rate)
		assert_lte(lead, MAX_LEAD_S, "D-087: %s comeca em %.0f ms (o som sai na hora do comando: <= %.0f ms acima de -50 dBFS)" % [f, lead * 1000.0, MAX_LEAD_S * 1000.0])
		var tp: float = WAV.loudest_block_time(x, rate)
		if swell:
			assert_lte(tp, dur * SWELL_PEAK_FRAC, "D-087: %s (cresce) chega ao pico em %.2f s de %.2f s; tem de sobrar cauda (<= %.0f%%)" % [f, tp, dur, SWELL_PEAK_FRAC * 100.0])
		else:
			assert_lte(tp, MAX_ATTACK_S, "D-087: %s chega ao pico em %.0f ms (ataque rapido: <= %.0f ms)" % [f, tp * 1000.0, MAX_ATTACK_S * 1000.0])
		var act: float = WAV.active_level_db(x, rate)
		var tail: float = WAV.db(WAV.rms(x, int(x.size() * (1.0 - TAIL_FRAC)), x.size())) - act
		assert_between(tail, TAIL_MIN_DB, TAIL_MAX_DB,
			"D-087: %s: ultimos 20%% a %.1f dB do nivel ativo (cauda curta de ambiencia: %.0f..%.0f dB)" % [f, tail, TAIL_MIN_DB, TAIL_MAX_DB])
		var end_db: float = WAV.db(WAV.peak(x, x.size() - int(rate * END_MS / 1000.0)))
		assert_lte(end_db, END_MAX_DB, "D-087: %s termina sem corte seco: ultimos 5 ms a %.1f dBFS (<= %.0f)" % [f, end_db, END_MAX_DB])
		var drop: float = WAV.max_block_drop(x, rate)
		gut.p("D-087 medida %s: %.2f s, pico %.1f dBFS, nivel ativo %.1f dB, inicio %.0f ms, pico do envelope %.2f s, cauda %.1f dB, fim %.1f dBFS, queda %.1f dB, DC %.4f" %
			[f, dur, WAV.db(float(w["peak_any"])), act, lead * 1000.0, tp, tail, end_db, drop, WAV.mean(x)])
		assert_lte(drop, MAX_DROP_DB, "D-087: %s decai suave: maior queda entre blocos de 10 ms = %.1f dB (<= %.0f)" % [f, drop, MAX_DROP_DB])


func test_sem_dc_offset() -> void:
	var files: Dictionary = _files()
	for path: String in files:
		var w: Dictionary = files[path]["wav"] as Dictionary
		if not bool(w["ok"]):
			fail_test("D-087: %s" % str(w["error"]))
			continue
		var dc: float = WAV.mean(w["samples"] as PackedFloat64Array)
		assert_lte(absf(dc), MAX_DC, "D-087: %s com DC offset %.4f (<= %.3f)" % [path.get_file(), dc, MAX_DC])


# --- 4. nao soa como tom puro -----------------------------------------------

## A medida separa tom sintetico de som com corpo real (autoverificacao da metrica).
func test_medida_de_tom_puro_reprova_seno_e_aprova_ruido() -> void:
	var rate: int = 44100
	var n: int = int(0.3 * rate)
	var sine: PackedFloat64Array = PackedFloat64Array()
	var chord: PackedFloat64Array = PackedFloat64Array()
	var noise: PackedFloat64Array = PackedFloat64Array()
	sine.resize(n)
	chord.resize(n)
	noise.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in n:
		var t: float = float(i) / float(rate)
		var e: float = exp(-t / 0.1)
		sine[i] = 0.7 * e * sin(TAU * 523.25 * t)
		chord[i] = 0.4 * e * (sin(TAU * 261.63 * t) + 0.5 * sin(TAU * 523.25 * t) + 0.3 * sin(TAU * 784.0 * t))
		noise[i] = 0.5 * e * rng.randf_range(-1.0, 1.0)
	var r_sine: float = WAV.spectral_residual_db(sine, rate)
	var r_chord: float = WAV.spectral_residual_db(chord, rate)
	var r_noise: float = WAV.spectral_residual_db(noise, rate)
	assert_lt(r_sine, MIN_RESIDUAL_DB, "seno puro reprova (residuo %.1f dB)" % r_sine)
	assert_lt(r_chord, MIN_RESIDUAL_DB, "soma de 3 senos reprova (residuo %.1f dB)" % r_chord)
	assert_gt(r_noise, MIN_RESIDUAL_DB, "ruido aprova (residuo %.1f dB)" % r_noise)
	var dc: PackedFloat64Array = sine.duplicate()
	for i: int in n:
		dc[i] += 0.01
	assert_gt(absf(WAV.mean(dc)), MAX_DC, "a medida de DC pega um deslocamento de 0,01")


func test_sons_da_heroina_nao_sao_tom_puro() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	var map: Dictionary = _mapped()
	var seen: Dictionary = {}
	for ev: String in s.call(&"tuned_events") as PackedStringArray:
		var path: String = str(map.get(ev, ""))
		if path == "" or seen.has(path):
			continue
		seen[path] = true
		var w: Dictionary = _wav(path)
		if not bool(w["ok"]):
			continue
		var r: float = WAV.spectral_residual_db(w["samples"] as PackedFloat64Array, int(w["rate"]))
		gut.p("D-087 medida %s: residuo espectral %.1f dB" % [path.get_file(), r])
		assert_gte(r, MIN_RESIDUAL_DB,
			"D-087: %s (%s) soa como tom sintetico: residuo espectral %.1f dB (minimo %.0f; seno puro ~ -60)" %
			[path.get_file(), ev, r, MIN_RESIDUAL_DB])


# --- 5. variacao por disparo -------------------------------------------------

## Dispara `ev` e devolve o log sfx/<ev> (dados) ou {}.
func _play(s: Node, ev: String, pos: Vector3 = Vector3.INF) -> Dictionary:
	Log.clear_buffer()
	s.call(&"play", ev, pos)
	var logs: Array[Dictionary] = Log.find("sfx", ev)
	if logs.size() != 1:
		fail_test("sfx/%s logado %d vezes (esperado 1)" % [ev, logs.size()])
		return {}
	return logs[0]["data"] as Dictionary


func _need_jitter_log(ev: String, d: Dictionary) -> bool:
	for k: String in ["pitch_scale", "pitch_jitter", "volume_db", "volume_jitter_db"]:
		if not d.has(k):
			fail_test("contrato D-087: o log sfx/%s precisa de '%s' (tem %s)" % [ev, k, str(d.keys())])
			return false
	return true


func _voice_matches(s: Node, path: String, pitch: float, vol: float) -> bool:
	for c: Node in s.get_children():
		if not (c is AudioStreamPlayer or c is AudioStreamPlayer3D):
			continue
		var st: AudioStream = c.get(&"stream") as AudioStream
		if st != null and st.resource_path == path and absf(float(c.get(&"pitch_scale")) - pitch) < 1e-3 \
				and absf(float(c.get(&"volume_db")) - vol) < 1e-3:
			return true
	return false


func test_variacao_de_tom_e_volume_a_cada_disparo() -> void:
	var s: Node = _sfx()
	if s == null or not need_method(s, "seed_variation"):
		return
	var tuned: PackedStringArray = s.call(&"tuned_events") as PackedStringArray
	s.call(&"seed_variation", 1234)
	for ev: String in ["ui_click", "player_hit", "phase_start", RHYTHM_EVENT, "player_attack", "ability_q", "heal"]:
		var pj: PackedFloat64Array = PackedFloat64Array()
		var vj: PackedFloat64Array = PackedFloat64Array()
		var base_vol: float = NAN
		for i: int in PLAYS:
			var d: Dictionary = _play(s, ev, Vector3(1, 0, 1) if i % 2 == 0 else Vector3.INF)
			if d.is_empty() or not _need_jitter_log(ev, d):
				return
			var p: float = float(d["pitch_scale"])
			var j: float = float(d["pitch_jitter"])
			var v: float = float(d["volume_db"])
			var vjit: float = float(d["volume_jitter_db"])
			pj.append(j)
			vj.append(vjit)
			assert_lte(absf(vjit), VOLUME_JITTER_DB + EPS, "%s: variacao de volume %.2f dB (<= %.1f)" % [ev, vjit, VOLUME_JITTER_DB])
			if is_nan(base_vol):
				base_vol = v - vjit
			assert_almost_eq(v - vjit, base_vol, 1e-3, "%s: volume = nivel do banco + variacao" % ev)
			var base_p: float = 1.0
			if tuned.has(ev):
				if not d.has("semitones"):
					fail_test("contrato D-080: sfx/%s precisa de semitones" % ev)
					return
				base_p = pow(2.0, float(d["semitones"]) / 12.0)
				assert_lte(absf(j), TUNED_PITCH_JITTER + EPS, "%s (afinado): variacao de tom %.4f (<= %.3f, ~10 cents)" % [ev, j, TUNED_PITCH_JITTER])
				assert_eq(int(round(12.0 * log(p) / log(2.0))), int(d["semitones"]),
					"%s: o tom continua na nota do acorde (semitons %d)" % [ev, int(d["semitones"])])
			elif ev == RHYTHM_EVENT:
				assert_eq(j, 0.0, "%s (elemento ritmico da trilha) fica no tom original" % ev)
			else:
				assert_lte(absf(j), PITCH_JITTER + EPS, "%s: variacao de tom %.4f (<= %.2f)" % [ev, j, PITCH_JITTER])
			assert_almost_eq(p, base_p * (1.0 + j), 1e-4, "%s: pitch_scale = tom base x (1 + variacao)" % ev)
			assert_true(_voice_matches(s, str(s.call(&"stream_path", ev)), p, v),
				"%s: a voz que tocou usa o pitch_scale (%.4f) e o volume_db (%.2f) do log" % [ev, p, v])
		var vmin: float = vj[0]
		var vmax: float = vj[0]
		var pmin: float = pj[0]
		var pmax: float = pj[0]
		for k: int in vj.size():
			vmin = minf(vmin, vj[k])
			vmax = maxf(vmax, vj[k])
			pmin = minf(pmin, pj[k])
			pmax = maxf(pmax, pj[k])
		assert_gte(vmax - vmin, VOLUME_JITTER_DB, "%s: o volume varia entre disparos (faixa %.2f dB em %d)" % [ev, vmax - vmin, PLAYS])
		if tuned.has(ev):
			assert_gte(pmax - pmin, TUNED_PITCH_JITTER * 0.66, "%s: o tom varia um pouco (faixa %.4f)" % [ev, pmax - pmin])
		elif ev != RHYTHM_EVENT:
			assert_gte(pmax - pmin, PITCH_JITTER * 0.66, "%s: o tom varia (faixa %.4f)" % [ev, pmax - pmin])


func test_variacao_deterministica_com_semente() -> void:
	var s: Node = _sfx()
	if s == null or not need_method(s, "seed_variation"):
		return
	var seq: PackedStringArray = ["ui_click", "player_attack", "player_hit", "ability_q", "enemy_shot", "heal"]
	var runs: Array = []
	for r: int in 3:
		s.call(&"seed_variation", 42 if r < 2 else 43)
		seed(1000 + r)  # o RNG global nao pode mudar o resultado
		var vals: PackedFloat64Array = PackedFloat64Array()
		for i: int in 20:
			var ev: String = seq[i % seq.size()]
			var d: Dictionary = _play(s, ev)
			if d.is_empty() or not _need_jitter_log(ev, d):
				return
			vals.append(float(d["pitch_jitter"]))
			vals.append(float(d["volume_jitter_db"]))
		runs.append(vals)
	assert_eq(runs[0], runs[1], "mesma semente (seed_variation), mesma sequencia de variacoes")
	assert_ne(runs[0], runs[2], "outra semente, outra sequencia")


# --- 6. mixagem nos barramentos (default_bus_layout.tres) -------------------

## Efeitos do barramento `bus` no arquivo do layout: [{class, effect, enabled}].
func _layout_effects(bus: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var layout: AudioBusLayout = load(LAYOUT) as AudioBusLayout
	if layout == null:
		fail_test("contrato: %s nao carregou como AudioBusLayout" % LAYOUT)
		return out
	for b: int in range(0, 8):
		if StringName(str(layout.get("bus/%d/name" % b))) != bus:
			continue
		for e: int in range(0, 16):
			var fx: Object = layout.get("bus/%d/effect/%d/effect" % [b, e]) as Object
			if fx == null:
				break
			out.append({"class": fx.get_class(), "effect": fx, "enabled": bool(layout.get("bus/%d/effect/%d/enabled" % [b, e]))})
	return out


func _find(fx: Array[Dictionary], cls: String) -> Object:
	for d: Dictionary in fx:
		if str(d["class"]) == cls and bool(d["enabled"]):
			return d["effect"] as Object
	return null


func _runtime_has(bus: StringName, cls: String) -> bool:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0:
		return false
	for i: int in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i).get_class() == cls and AudioServer.is_bus_effect_enabled(idx, i):
			return true
	return false


func test_barramento_music_tem_compressao_reverb_e_saturacao_leves() -> void:
	var fx: Array[Dictionary] = _layout_effects(BUS_MUSIC)
	var comp: AudioEffectCompressor = _find(fx, "AudioEffectCompressor") as AudioEffectCompressor
	var rev: AudioEffectReverb = _find(fx, "AudioEffectReverb") as AudioEffectReverb
	var sat: AudioEffectDistortion = _find(fx, "AudioEffectDistortion") as AudioEffectDistortion
	assert_not_null(comp, "D-087: Music tem um AudioEffectCompressor (ligado) no %s" % LAYOUT)
	assert_not_null(rev, "D-087: Music tem um AudioEffectReverb (ligado) no %s" % LAYOUT)
	assert_not_null(sat, "D-087: Music tem saturacao leve (AudioEffectDistortion ligado) no %s" % LAYOUT)
	if comp != null:
		assert_between(comp.ratio, 1.5, 4.0, "compressao leve: ratio 1,5..4 (%.1f)" % comp.ratio)
		assert_between(comp.threshold, -30.0, -6.0, "compressao leve: threshold -30..-6 dB (%.1f)" % comp.threshold)
		assert_between(comp.gain, -6.0, 6.0, "compressor sem ganho exagerado (%.1f dB)" % comp.gain)
		assert_true(_runtime_has(BUS_MUSIC, "AudioEffectCompressor"), "o compressor da Music esta ativo no AudioServer")
	if rev != null:
		assert_between(rev.wet, 0.03, 0.3, "reverb leve na Music: wet 0,03..0,3 (%.2f)" % rev.wet)
		assert_gte(rev.dry, 0.7, "reverb leve na Music: dry >= 0,7 (%.2f)" % rev.dry)
		assert_lte(rev.room_size, 0.7, "reverb da Music com sala media/pequena (%.2f)" % rev.room_size)
		assert_true(_runtime_has(BUS_MUSIC, "AudioEffectReverb"), "o reverb da Music esta ativo no AudioServer")
	if sat != null:
		assert_between(sat.drive, 0.01, 0.3, "saturacao leve: drive 0,01..0,3 (%.2f)" % sat.drive)
		assert_lte(sat.post_gain, 0.0, "saturacao sem subir o volume (post_gain <= 0)")


func test_barramento_sfx_tem_reverb_curto_de_ambiencia() -> void:
	var fx: Array[Dictionary] = _layout_effects(BUS_SFX)
	var rev: AudioEffectReverb = _find(fx, "AudioEffectReverb") as AudioEffectReverb
	assert_not_null(rev, "D-087: SFX tem um AudioEffectReverb curto (ligado) no %s" % LAYOUT)
	if rev == null:
		return
	assert_lte(rev.room_size, 0.4, "ambiencia curta no SFX: room_size <= 0,4 (%.2f)" % rev.room_size)
	assert_between(rev.wet, 0.02, 0.25, "ambiencia discreta no SFX: wet 0,02..0,25 (%.2f)" % rev.wet)
	assert_gte(rev.dry, 0.8, "o som seco continua na frente: dry >= 0,8 (%.2f)" % rev.dry)
	assert_lte(rev.predelay_msec, 50.0, "pre-delay curto (%.0f ms)" % rev.predelay_msec)
	assert_true(_runtime_has(BUS_SFX, "AudioEffectReverb"), "o reverb do SFX esta ativo no AudioServer")


# --- 7. heroina continua bateria eletronica suave ---------------------------

func test_heroina_continua_bateria_curta_um_som_por_acao() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	var map: Dictionary = _mapped()
	var tuned: PackedStringArray = s.call(&"tuned_events") as PackedStringArray
	var used: Dictionary = {}
	for ev: String in map:
		if not tuned.has(ev):
			used[str(map[ev])] = ev
	for ev: String in tuned:
		var path: String = str(map.get(ev, ""))
		if path == "":
			fail_test("evento da heroina %s sem som" % ev)
			continue
		assert_false(used.has(path), "D-081: %s tem som proprio (nao reaproveita o de '%s')" % [ev, str(used.get(path, ""))])
		var st: AudioStream = load(path) as AudioStream
		if st != null:
			assert_between(st.get_length(), 0.05, HERO_MAX_LEN_S,
				"D-081: %s e uma batida curta (%.2f s, ate %.1f s)" % [ev, st.get_length(), HERO_MAX_LEN_S])
