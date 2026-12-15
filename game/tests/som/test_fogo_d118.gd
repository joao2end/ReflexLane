extends "res://tests/_support/contract_test.gd"
## D-118: o projetil da heroina soa como uma chama lancada (suave, afinada) e os projeteis dos
## inimigos (atirador, gosma, atordoador) tambem soam como fogo, mais asperos e distintos do dela.
## O fogo vem do pacote CC0 "Fire Staff Sound Effects" (LEGIT Audio, OpenGameArt), cujos
## originais ficam em art/vendor/legit_audio_fire_staff/ (com nota de licenca) e cuja origem e
## licenca constam em CREDITOS.md. As medidas leem o .wav-fonte do disco (nada toca no alto-falante).
## Contrato: tests/CONTRATO_som.md, secao D-118.

const WAV = preload("res://tests/_support/audio_wav.gd")

const SONS_DATA: String = "res://data/sons.tres"
const MUSICA_DATA: String = "res://data/musica.tres"
const CREDITOS: String = "res://assets/sons/CREDITOS.md"
const GENERATOR: String = "art/sons/gerar_efeitos.py"
const VENDOR_DIR: String = "art/vendor/legit_audio_fire_staff"
const CREDIT_MARK: String = "LEGIT Audio — Fire Staff Sound Effects (OpenGameArt)"
const AUDIO_EXT: PackedStringArray = ["wav", "ogg", "flac", "mp3"]

const HERO_FIRE: String = "hero_shot"
const ENEMY_FIRE: PackedStringArray = ["enemy_shot", "goo_throw", "stun_shot"]
## A heroina fica pelo menos tanto (dB, nivel ativo do arquivo + volume do banco) abaixo de
## cada projetil inimigo; e a D-080 (<= enemy_shot - 3 no banco) continua valendo.
const HERO_BELOW_ENEMY_DB: float = 3.0
const MIN_FIRE_S: float = 0.12
const EPS: float = 1e-4


func _repo(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").path_join(rel).simplify_path()


func _bank() -> Resource:
	if not ResourceLoader.exists(SONS_DATA):
		fail_test("contrato: falta %s" % SONS_DATA)
		return null
	return load(SONS_DATA) as Resource


func _path_of(bank: Resource, ev: String) -> String:
	return str((bank.get("sounds") as Dictionary).get(ev, ""))


func _bank_db(bank: Resource, ev: String) -> float:
	return float(bank.get("volume_db")) + float((bank.get("volumes") as Dictionary).get(ev, 0.0))


func _credit_line(file: String) -> String:
	if not FileAccess.file_exists(CREDITOS):
		return ""
	for l: String in FileAccess.get_file_as_string(CREDITOS).split("\n"):
		if l.contains(file):
			return l
	return ""


## Arquivos de audio (nome -> caminho) da pasta do pacote, recursivo.
func _vendor_audio() -> Dictionary:
	var out: Dictionary = {}
	if not DirAccess.dir_exists_absolute(_repo(VENDOR_DIR)):
		return out
	var stack: Array[String] = [_repo(VENDOR_DIR)]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub: String in DirAccess.get_directories_at(d):
			stack.append(d.path_join(sub))
		for f: String in DirAccess.get_files_at(d):
			if AUDIO_EXT.has(f.get_extension().to_lower()):
				out[f] = d.path_join(f)
	return out


func _fire_events() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray([HERO_FIRE])
	out.append_array(ENEMY_FIRE)
	return out


## Nivel (dB) do arquivo do evento no banco: nivel ativo do .wav + volume do banco.
func _level_db(bank: Resource, ev: String) -> float:
	var w: Dictionary = WAV.load_wav(_path_of(bank, ev))
	if not bool(w["ok"]):
		fail_test("D-118: %s" % str(w["error"]))
		return NAN
	return WAV.active_level_db(w["samples"] as PackedFloat64Array, int(w["rate"])) + _bank_db(bank, ev)


# --- 1. origem: pacote CC0 no repositorio, nota de licenca, creditos ----------------

func test_pasta_do_pacote_tem_audios_e_nota_de_licenca_cc0() -> void:
	var dir: String = _repo(VENDOR_DIR)
	if not DirAccess.dir_exists_absolute(dir):
		fail_test("D-118: falta a pasta %s com os originais do pacote Fire Staff Sound Effects" % VENDOR_DIR)
		return
	assert_gt(_vendor_audio().size(), 0, "D-118: %s tem arquivos de audio (.wav/.ogg/.flac/.mp3)" % VENDOR_DIR)
	var note: String = ""
	for f: String in DirAccess.get_files_at(dir):
		var low: String = f.to_lower()
		if low.begins_with("license") or low.begins_with("licence") or low.begins_with("readme"):
			note += FileAccess.get_file_as_string(dir.path_join(f)) + "\n"
	assert_ne(note, "", "D-118: %s tem uma nota LICENSE*/README* (origem e licenca)" % VENDOR_DIR)
	assert_true(note.contains("CC0"), "D-118: a nota da pasta declara a licenca CC0")
	assert_true(note.to_lower().contains("legit"), "D-118: a nota da pasta cita o autor (LEGIT Audio)")
	assert_true(note.to_lower().contains("opengameart"), "D-118: a nota da pasta cita a origem (OpenGameArt)")


func test_creditos_citam_legit_audio_e_cc0_para_cada_som_de_fogo() -> void:
	var bank: Resource = _bank()
	if bank == null:
		return
	var vendor: Dictionary = _vendor_audio()
	var gen_src: String = ""
	if FileAccess.file_exists(_repo(GENERATOR)):
		gen_src = FileAccess.get_file_as_string(_repo(GENERATOR))
	for ev: String in _fire_events():
		var file: String = _path_of(bank, ev).get_file()
		var line: String = _credit_line(file)
		if line == "":
			fail_test("D-118: CREDITOS.md nao cita %s (evento '%s')" % [file, ev])
			continue
		assert_true(line.contains(CREDIT_MARK), "D-118: a linha de %s cita a origem \"%s\": %s" % [file, CREDIT_MARK, line])
		assert_true(line.contains("CC0"), "D-118: a linha de %s diz CC0: %s" % [file, line])
		assert_true(line.contains(GENERATOR), "D-118: a linha de %s cita o gerador %s: %s" % [file, GENERATOR, line])
		var re: RegEx = RegEx.create_from_string("([A-Za-z0-9_\\-\\. ]+\\.(?:wav|ogg|flac|mp3))")
		var cited: int = 0
		for m: RegExMatch in re.search_all(line.replace(file, "")):
			var name: String = m.get_string(1).strip_edges().get_file()
			cited += 1
			assert_true(vendor.has(name), "D-118: %s (origem de %s) existe em %s" % [name, file, VENDOR_DIR])
			if gen_src != "":
				assert_true(gen_src.contains(name), "D-118: %s usa %s (origem citada de %s)" % [GENERATOR, name, file])
		assert_gt(cited, 0, "D-118: a linha de %s cita a(s) gravacao(oes) de origem do pacote: %s" % [file, line])


# --- 2. os quatro sons de fogo existem, sao distintos e curtos -------------------------

func test_quatro_arquivos_de_fogo_distintos() -> void:
	var bank: Resource = _bank()
	if bank == null:
		return
	var seen: Dictionary = {}
	for ev: String in _fire_events():
		var path: String = _path_of(bank, ev)
		if not FileAccess.file_exists(path):
			fail_test("D-118: '%s' aponta para arquivo inexistente: %s" % [ev, path])
			continue
		var md5: String = FileAccess.get_md5(path)
		assert_false(seen.has(md5), "D-118: '%s' repete o som de '%s' (cada projetil tem arquivo proprio)" % [ev, str(seen.get(md5, ""))])
		seen[md5] = ev
		assert_false(path.get_file() in ["hero_hat.wav"], "D-118: '%s' deixou de ser o chimbal e virou fogo" % ev)
	# o som do ataque basico na chegada (player_attack) continua separado do lancamento
	assert_ne(_path_of(bank, "player_attack"), _path_of(bank, HERO_FIRE), "player_attack segue com som proprio")


func test_cada_som_de_fogo_e_curto_e_cabe_na_batida() -> void:
	var bank: Resource = _bank()
	if bank == null or not need_prop(bank, "max_seconds"):
		return
	var limits: Dictionary = bank.get("max_seconds") as Dictionary
	var beat: float = 60.0 / float((load(MUSICA_DATA) as Resource).get("bpm"))
	for ev: String in _fire_events():
		if not limits.has(ev):
			fail_test("D-118: SfxBank.max_seconds define a duracao maxima de '%s'" % ev)
			continue
		var cap: float = float(limits[ev])
		assert_between(cap, MIN_FIRE_S, beat, "D-118: max_seconds de '%s' (%.2f s) entre %.2f s e uma batida (%.2f s, D-080)" % [ev, cap, MIN_FIRE_S, beat])
		var st: AudioStream = load(_path_of(bank, ev)) as AudioStream
		if st == null:
			fail_test("D-118: '%s' nao carrega como AudioStream" % ev)
			continue
		assert_between(st.get_length(), 0.05, cap + EPS, "D-118: '%s' dura %.3f s (maximo em dados %.2f s)" % [ev, st.get_length(), cap])


# --- 3. a heroina e mais suave que os inimigos -------------------------------------------

func test_projetil_da_heroina_e_mais_suave_que_os_dos_inimigos() -> void:
	var bank: Resource = _bank()
	if bank == null:
		return
	var hero_db: float = _bank_db(bank, HERO_FIRE)
	var hero_level: float = _level_db(bank, HERO_FIRE)
	for ev: String in ENEMY_FIRE:
		assert_lte(hero_db, _bank_db(bank, ev) - HERO_BELOW_ENEMY_DB, "D-118: volume do banco de %s (%.1f dB) fica %.0f dB abaixo de %s (%.1f dB)" % [HERO_FIRE, hero_db, HERO_BELOW_ENEMY_DB, ev, _bank_db(bank, ev)])
		var lv: float = _level_db(bank, ev)
		if is_nan(lv) or is_nan(hero_level):
			continue
		assert_lte(hero_level, lv - HERO_BELOW_ENEMY_DB, "D-118: nivel (RMS ativo do arquivo + banco) de %s (%.1f dB) fica %.0f dB abaixo de %s (%.1f dB)" % [HERO_FIRE, hero_level, HERO_BELOW_ENEMY_DB, ev, lv])
		var w_h: Dictionary = WAV.load_wav(_path_of(bank, HERO_FIRE))
		var w_e: Dictionary = WAV.load_wav(_path_of(bank, ev))
		if bool(w_h["ok"]) and bool(w_e["ok"]):
			# mais aspero = mais energia perto do pico, menos cauda: o pico do inimigo (banco incluso) nao fica abaixo do dela
			var ph: float = WAV.db(WAV.peak(w_h["samples"] as PackedFloat64Array)) + hero_db
			var pe: float = WAV.db(WAV.peak(w_e["samples"] as PackedFloat64Array)) + _bank_db(bank, ev)
			assert_lt(ph, pe, "D-118: pico de %s (%.1f dBFS) abaixo do pico de %s (%.1f dBFS)" % [HERO_FIRE, ph, ev, pe])


func test_heroina_continua_afinada_e_inimigos_de_fogo_nao() -> void:
	var s: Node = get_tree().root.get_node_or_null(^"Sfx")
	if s == null or not need_method(s, "tuned_events"):
		return
	var tuned: PackedStringArray = s.call(&"tuned_events") as PackedStringArray
	assert_has(tuned, HERO_FIRE, "D-118: o lancamento de fogo da heroina continua afinado na trilha (D-080)")
	for ev: String in ENEMY_FIRE:
		assert_does_not_have(tuned, ev, "D-118: '%s' nao e som da heroina" % ev)
