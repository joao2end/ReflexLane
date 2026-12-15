extends "res://tests/_support/arma_d126.gd"
## D-126: cada arma tem o seu evento de som `hero_shot_<arma>`, montado sobre a chama da
## heroina (hero_flame, D-118) mais uma camada propria, abaixo dos tiros inimigos, afinado na
## trilha (D-080), tocando na hora do comando. Contrato: tests/CONTRATO_projetil_arma_d126.md,
## secao 3. Disco, Orbe e Lanca so podem ser equipados depois da D-116 (comportamento
## vermelho ate la; dados e arquivos valem ja).

const WAV = preload("res://tests/_support/audio_wav.gd")
const CREDITOS: String = "res://assets/sons/CREDITOS.md"
const MUSICA_DATA: String = "res://data/musica.tres"
const GENERATOR: String = "art/sons/gerar_efeitos.py"
const VENDOR_DIR: String = "art/vendor"
const LEGIT_MARK: String = "LEGIT Audio — Fire Staff Sound Effects (OpenGameArt)"
const BASE_EVENT: String = "hero_shot"
const ENEMY_FIRE: PackedStringArray = ["enemy_shot", "goo_throw", "stun_shot"]
const ALL_IDS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const BELOW_ENEMY_DB: float = 3.0
const MIN_FIRE_S: float = 0.12
const EPS_S: float = 1e-4
## Pico minimo do evento no barramento SFX (o teste de audibilidade existente usa -25 dBFS com -1,5 dB de variacao).
const MIN_BUS_PEAK_DB: float = -25.0
const VOLUME_JITTER_DB: float = 1.5


func _repo(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").path_join(rel).simplify_path()


static func ev_of(id: String) -> String:
	return "hero_shot_%s" % id


func _bank() -> Resource:
	if not ResourceLoader.exists(SONS_DATA):
		fail_test("falta %s" % SONS_DATA)
		return null
	return load(SONS_DATA) as Resource


func _path(bank: Resource, ev: String) -> String:
	return str((bank.get("sounds") as Dictionary).get(ev, ""))


func _bank_db(bank: Resource, ev: String) -> float:
	return float(bank.get("volume_db")) + float((bank.get("volumes") as Dictionary).get(ev, 0.0))


func _level(bank: Resource, ev: String) -> float:
	var w: Dictionary = WAV.load_wav(_path(bank, ev))
	if not bool(w["ok"]):
		fail_test("D-126: %s" % str(w["error"]))
		return NAN
	return WAV.active_level_db(w["samples"] as PackedFloat64Array, int(w["rate"])) + _bank_db(bank, ev)


func _credit_line(file: String) -> String:
	if not FileAccess.file_exists(CREDITOS):
		return ""
	for l: String in FileAccess.get_file_as_string(CREDITOS).split("\n"):
		if l.contains(file):
			return l
	return ""


## Nomes de gravacoes (.ogg/.wav/...) citados numa linha de credito (sem o proprio arquivo).
func _recordings(line: String, own: String) -> Array[String]:
	var out: Array[String] = []
	var re: RegEx = RegEx.create_from_string("([A-Za-z0-9_\\-\\.]+\\.(?:wav|ogg|flac|mp3))")
	for m: RegExMatch in re.search_all(line.replace(own, "")):
		var n: String = m.get_string(1)
		if not out.has(n):
			out.append(n)
	return out


func _vendor_has(name: String) -> bool:
	var stack: Array[String] = [_repo(VENDOR_DIR)]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub: String in DirAccess.get_directories_at(d):
			stack.append(d.path_join(sub))
		if FileAccess.file_exists(d.path_join(name)):
			return true
	return false


# === dados: eventos, arquivos, creditos ===================================================================

func test_sete_eventos_mapeados_com_arquivos_distintos() -> void:
	var bank: Resource = _bank()
	if bank == null:
		return
	var seen: Dictionary = {}
	seen[FileAccess.get_md5(_path(bank, BASE_EVENT))] = BASE_EVENT
	for ev: String in ENEMY_FIRE:
		seen[FileAccess.get_md5(_path(bank, ev))] = ev
	for id: String in ALL_IDS:
		var ev: String = ev_of(id)
		var path: String = _path(bank, ev)
		if path == "":
			fail_test("D-126: sons.tres nao mapeia o evento '%s'" % ev)
			continue
		if not FileAccess.file_exists(path):
			fail_test("D-126: '%s' aponta para arquivo inexistente: %s" % [ev, path])
			continue
		assert_true(path.begins_with("res://assets/sons/"), "%s: arquivo em assets/sons" % ev)
		var md5: String = FileAccess.get_md5(path)
		assert_false(seen.has(md5), "D-126: '%s' repete o som de '%s'" % [ev, str(seen.get(md5, ""))])
		seen[md5] = ev
	assert_has((bank.get("sounds") as Dictionary).keys(), BASE_EVENT, "hero_shot continua mapeado (a chama base, D-118)")


func test_creditos_chama_base_mais_camada_propria() -> void:
	var bank: Resource = _bank()
	if bank == null:
		return
	var base_line: String = _credit_line(_path(bank, BASE_EVENT).get_file())
	var base: Array[String] = _recordings(base_line, _path(bank, BASE_EVENT).get_file())
	assert_gt(base.size(), 0, "pre-condicao: a linha de hero_flame cita as gravacoes-base")
	var gen_src: String = ""
	if FileAccess.file_exists(_repo(GENERATOR)):
		gen_src = FileAccess.get_file_as_string(_repo(GENERATOR))
	var layers: Dictionary = {}
	for id: String in ALL_IDS:
		var file: String = _path(bank, ev_of(id)).get_file()
		if file == "":
			fail_test("D-126: sem arquivo para %s" % ev_of(id))
			continue
		var line: String = _credit_line(file)
		if line == "":
			fail_test("D-126: CREDITOS.md nao cita %s (evento %s)" % [file, ev_of(id)])
			continue
		assert_true(line.contains(GENERATOR), "%s: cita o gerador" % file)
		assert_true(line.contains("CC0"), "%s: diz CC0" % file)
		assert_true(line.contains(LEGIT_MARK), "%s: cita a chama base (%s)" % [file, LEGIT_MARK])
		var rec: Array[String] = _recordings(line, file)
		for b: String in base:
			assert_has(rec, b, "%s: construido sobre a gravacao-base %s da chama" % [file, b])
		var extra: Array[String] = []
		for r: String in rec:
			if not base.has(r):
				extra.append(r)
			assert_true(_vendor_has(r), "%s: gravacao %s existe em art/vendor/" % [file, r])
			if gen_src != "":
				assert_true(gen_src.contains(r), "%s: %s usa %s" % [file, GENERATOR, r])
		assert_gt(extra.size(), 0, "%s: tem camada propria alem da chama base" % file)
		extra.sort()
		var key: String = ",".join(extra)
		assert_false(layers.has(key), "%s: camada propria igual a de %s (cada arma tem a sua)" % [file, str(layers.get(key, ""))])
		layers[key] = file
		if gen_src != "":
			assert_true(gen_src.contains(file), "%s: o gerador monta %s" % [GENERATOR, file])


# === mixagem e duracao ==================================================================================

func test_cada_som_cabe_na_batida_e_nos_dados() -> void:
	var bank: Resource = _bank()
	if bank == null or not need_prop(bank, "max_seconds"):
		return
	var limits: Dictionary = bank.get("max_seconds") as Dictionary
	var beat: float = 60.0 / float((load(MUSICA_DATA) as Resource).get("bpm"))
	for id: String in ALL_IDS:
		var ev: String = ev_of(id)
		if not limits.has(ev):
			fail_test("D-126: SfxBank.max_seconds define a duracao maxima de '%s'" % ev)
			continue
		var cap: float = float(limits[ev])
		assert_between(cap, MIN_FIRE_S, beat, "%s: max_seconds %.2f entre %.2f s e uma batida (%.2f s)" % [ev, cap, MIN_FIRE_S, beat])
		var st: AudioStream = load(_path(bank, ev)) as AudioStream
		if st == null:
			fail_test("%s nao carrega" % ev)
			continue
		assert_between(st.get_length(), 0.05, cap + EPS_S, "%s: dura %.3f s (maximo %.2f s)" % [ev, st.get_length(), cap])


func test_cada_som_fica_3_db_abaixo_dos_tiros_inimigos() -> void:
	var bank: Resource = _bank()
	if bank == null:
		return
	for id: String in ALL_IDS:
		var ev: String = ev_of(id)
		if _path(bank, ev) == "":
			fail_test("D-126: sem '%s' no banco" % ev)
			continue
		var db: float = _bank_db(bank, ev)
		var lv: float = _level(bank, ev)
		var wh: Dictionary = WAV.load_wav(_path(bank, ev))
		for en: String in ENEMY_FIRE:
			assert_lte(db, _bank_db(bank, en) - BELOW_ENEMY_DB, "%s: volume do banco (%.1f dB) >= %.0f dB abaixo de %s (%.1f)" % [ev, db, BELOW_ENEMY_DB, en, _bank_db(bank, en)])
			var le: float = _level(bank, en)
			if not is_nan(lv) and not is_nan(le):
				assert_lte(lv, le - BELOW_ENEMY_DB, "%s: nivel ativo (%.1f dB) >= %.0f dB abaixo de %s (%.1f dB)" % [ev, lv, BELOW_ENEMY_DB, en, le])
			var we: Dictionary = WAV.load_wav(_path(bank, en))
			if bool(wh["ok"]) and bool(we["ok"]):
				var ph: float = WAV.db(WAV.peak(wh["samples"] as PackedFloat64Array)) + db
				var pe: float = WAV.db(WAV.peak(we["samples"] as PackedFloat64Array)) + _bank_db(bank, en)
				assert_lt(ph, pe, "%s: pico (%.1f) abaixo do pico de %s (%.1f)" % [ev, ph, en, pe])
		if bool(wh["ok"]):
			var pk: float = WAV.db(WAV.peak(wh["samples"] as PackedFloat64Array))
			assert_between(pk, -6.0, -1.0, "%s: pico do arquivo %.1f dBFS entre -6 e -1" % [ev, pk])
			assert_gte(pk + db - VOLUME_JITTER_DB, MIN_BUS_PEAK_DB, "%s: continua audivel (pico no barramento %.1f dBFS >= %.0f)" % [ev, pk + db - VOLUME_JITTER_DB, MIN_BUS_PEAK_DB])
		assert_between(db, -20.0, 0.0, "%s: volume efetivo entre -20 e 0 dB (D-058)" % ev)


func test_eventos_afinados_na_trilha() -> void:
	var s: Node = get_tree().root.get_node_or_null(^"Sfx")
	if s == null or not need_method(s, "tuned_events"):
		return
	var tuned: PackedStringArray = s.call(&"tuned_events") as PackedStringArray
	for id: String in ALL_IDS:
		assert_has(tuned, ev_of(id), "%s afinado na trilha (D-080)" % ev_of(id))
	for en: String in ENEMY_FIRE:
		assert_does_not_have(tuned, en, "%s nao e som da heroina" % en)


# === o som que toca e o da arma equipada ===============================================================

func _play_check(id: String) -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	if not equip(p, id):
		return
	await step(2)
	Log.clear_buffer()
	var f_cmd: int = Engine.get_physics_frames()
	var shot: Dictionary = await first_shot(p, e)
	if shot.is_empty():
		return
	p.call(&"stop")
	var all_events: Array[Dictionary] = Log.find("sfx")
	var mine: Array[Dictionary] = []
	var other: PackedStringArray = PackedStringArray()
	for r: Dictionary in all_events:
		var name: String = str(r.get("ev", ""))
		if name == ev_of(id):
			mine.append(r)
		elif name == BASE_EVENT or name.begins_with("hero_shot_"):
			other.append(name)
	assert_eq(mine.size(), 1, "%s: um %s por projetil lancado" % [id, ev_of(id)])
	assert_eq(other.size(), 0, "%s: nenhum outro evento de disparo da heroina (veio %s)" % [id, str(other)])
	if mine.is_empty():
		return
	var d: Dictionary = mine[0].get("data", {}) as Dictionary
	# na hora do comando: no quadro do lancamento (nada de esperar a batida, D-080)
	assert_lte(int(mine[0].get("frame", 0)) - f_cmd, 3, "%s: o som toca no quadro do disparo, sem esperar a batida" % id)
	assert_true(d.has("semitones"), "%s: afinado (nota do acorde da trilha)" % id)
	if d.has("semitones"):
		var want: float = pow(2.0, float(int(d["semitones"])) / 12.0)
		assert_almost_eq(float(d.get("pitch_scale", 0.0)), want, want * 0.01, "%s: pitch = 2^(s/12) +-0,6%%" % id)


func test_toca_hero_shot_jato_agua() -> void:
	await _play_check("jato_agua")


func test_toca_hero_shot_arco_longo() -> void:
	await _play_check("arco_longo")


func test_toca_hero_shot_besta_rapida() -> void:
	await _play_check("besta_rapida")


func test_toca_hero_shot_canhao_mare() -> void:
	await _play_check("canhao_mare")


func test_toca_hero_shot_disco_bumerangue() -> void:
	await _play_check("disco_bumerangue")


func test_toca_hero_shot_orbe_ricochete() -> void:
	await _play_check("orbe_ricochete")


func test_toca_hero_shot_lanca_geada() -> void:
	await _play_check("lanca_geada")


func test_trocar_de_arma_troca_o_som_no_ataque_seguinte() -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	for id: String in NOW_IDS:
		if not equip(p, id):
			return
		await step(2)
		Log.clear_buffer()
		var shot: Dictionary = await first_shot(p, e)
		p.call(&"stop")
		if shot.is_empty():
			return
		assert_eq(Log.find("sfx", ev_of(id)).size(), 1, "%s: o som acompanha a arma que esta na mao" % id)
		await step(90)
