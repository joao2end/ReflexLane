extends "res://tests/_support/musica.gd"
## D-080: relogio de batidas puro e deterministico (tempo de partida, nao relogio de parede).
## Contrato: tests/CONTRATO_musica.md (secao 2).

const FORBIDDEN: PackedStringArray = ["Time.", "OS.get_ticks", "get_ticks_", "AudioServer", "randf", "randi"]


func _clock(bpm: float, sub: int) -> Object:
	var s: GDScript = need_script(BEAT_CLOCK)
	if s == null:
		return null
	var bc: Object = s.new(bpm, sub)
	for meth: String in ["seconds_per_beat", "grid_seconds", "beat_at", "grid_index_at",
			"next_grid_time", "time_to_next_beat", "is_on_grid"]:
		if not need_method(bc, meth):
			return null
	return bc


func test_tempos_basicos() -> void:
	var bc: Object = _clock(120.0, 2)
	if bc == null:
		return
	assert_almost_eq(float(bc.call(&"seconds_per_beat")), 0.5, 1e-9, "120 bpm = 0,5 s por batida")
	assert_almost_eq(float(bc.call(&"grid_seconds")), 0.25, 1e-9, "subdivisao 2 = grade de 0,25 s")
	assert_eq(int(bc.get("subdivision")), 2)
	assert_almost_eq(float(bc.get("bpm")), 120.0, 1e-9)


func test_batida_e_indice_da_grade() -> void:
	var bc: Object = _clock(120.0, 2)
	if bc == null:
		return
	assert_eq(int(bc.call(&"beat_at", 0.0)), 0)
	assert_eq(int(bc.call(&"beat_at", 0.49)), 0)
	assert_eq(int(bc.call(&"beat_at", 0.5)), 1)
	assert_eq(int(bc.call(&"beat_at", 1.2)), 2)
	assert_eq(int(bc.call(&"grid_index_at", 0.74)), 2)
	assert_eq(int(bc.call(&"grid_index_at", 0.75)), 3)


func test_proximo_ponto_da_grade() -> void:
	var bc: Object = _clock(120.0, 2)
	if bc == null:
		return
	assert_almost_eq(float(bc.call(&"next_grid_time", 0.0)), 0.0, 1e-9, "em cima da grade = o proprio ponto")
	assert_almost_eq(float(bc.call(&"next_grid_time", 0.25)), 0.25, 1e-9)
	assert_almost_eq(float(bc.call(&"next_grid_time", 0.26)), 0.5, 1e-9)
	assert_almost_eq(float(bc.call(&"next_grid_time", 0.25 - 1e-7)), 0.25, 1e-9, "erro de ponto flutuante tolerado")
	assert_almost_eq(float(bc.call(&"time_to_next_beat", 0.3)), 0.2, 1e-9)
	assert_almost_eq(float(bc.call(&"time_to_next_beat", 1.0)), 0.0, 1e-9, "em cima da batida = 0")


func test_soma_de_passos_de_fisica_cai_na_grade() -> void:
	var bc: Object = _clock(120.0, 4)
	if bc == null:
		return
	# 15 frames a 60 Hz = 0,25 s somados um a um (como o MatchClock faz).
	var t: float = 0.0
	for i: int in 15:
		t += 1.0 / 60.0
	assert_almost_eq(float(bc.call(&"next_grid_time", t)), 0.25, 1e-9, "soma de deltas tolera o erro de arredondamento")
	assert_true(bool(bc.call(&"is_on_grid", t, 1.0 / 60.0)))
	assert_true(bool(bc.call(&"is_on_grid", 0.75, 1.0 / 60.0)))
	assert_false(bool(bc.call(&"is_on_grid", 0.6, 1.0 / 60.0)), "0,6 s esta a 0,025 s da grade de 0,125")


func test_from_params_usa_os_dados() -> void:
	var s: GDScript = need_script(BEAT_CLOCK)
	var p: Resource = music_params()
	if s == null or p == null:
		return
	var bc: Object = s.call(&"from_params", p) as Object
	assert_not_null(bc, "BeatClock.from_params(musica.tres)")
	if bc == null:
		return
	assert_almost_eq(float(bc.get("bpm")), float(p.get("bpm")), 1e-9)
	assert_eq(int(bc.get("subdivision")), int(p.get("attack_subdivision")))


func test_deterministico_e_sem_relogio_de_parede() -> void:
	var a: Object = _clock(128.0, 2)
	var b: Object = _clock(128.0, 2)
	if a == null or b == null:
		return
	for i: int in 200:
		var t: float = float(i) * 0.037
		assert_eq(float(a.call(&"next_grid_time", t)), float(b.call(&"next_grid_time", t)))
		assert_eq(int(a.call(&"beat_at", t)), int(b.call(&"beat_at", t)))
	var src: String = FileAccess.get_file_as_string(BEAT_CLOCK)
	for word: String in FORBIDDEN:
		assert_false(src.contains(word), "beat_clock.gd nao pode usar '%s' (so o tempo da partida)" % word)
