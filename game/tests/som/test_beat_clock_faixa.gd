extends "res://tests/_support/playlist.gd"
## D-124: o relogio de batidas segue a faixa tocando (bpm, deslocamento da 1a batida, compasso),
## vem da posicao de reproducao do player (nao de delta acumulado) e troca limpo no crossfade.
## Contrato: tests/CONTRATO_playlist_d124.md (secoes 4 e 7).

const FORBIDDEN: PackedStringArray = ["Time.", "OS.get_ticks", "get_ticks_", "AudioServer", "randf", "randi"]
const SIM_SECONDS: float = 12.0


func _bc(bpm: float, sub: int, off: float, bars: int) -> Object:
	var s: GDScript = need_script(BEAT_CLOCK)
	if s == null:
		return null
	var bc: Object = s.new(bpm, sub)
	if not need_method(bc, "configure"):
		return null
	bc.call(&"configure", bpm, sub, off, bars)
	for meth: String in ["configure", "bar_at", "beat_in_bar_at", "beat_at", "grid_index_at", "next_grid_time",
			"time_to_next_beat", "is_on_grid", "crossed_grid", "seconds_per_beat", "grid_seconds"]:
		if not need_method(bc, meth):
			return null
	return bc


# --- BeatClock com deslocamento e compasso (puro) ----------------------------------------

func test_deslocamento_da_primeira_batida() -> void:
	var bc: Object = _bc(120.0, 2, 0.3, 3)
	if bc == null:
		return
	assert_almost_eq(float(bc.get("offset")), 0.3, 1e-9)
	assert_eq(int(bc.get("beats_per_bar")), 3)
	assert_eq(int(bc.call(&"beat_at", 0.29)), -1, "antes da 1a batida: -1")
	assert_eq(int(bc.call(&"beat_at", 0.3)), 0)
	assert_eq(int(bc.call(&"beat_at", 0.79)), 0)
	assert_eq(int(bc.call(&"beat_at", 0.8)), 1)
	assert_eq(int(bc.call(&"grid_index_at", 0.54)), 0)
	assert_eq(int(bc.call(&"grid_index_at", 0.55)), 1)
	assert_almost_eq(float(bc.call(&"next_grid_time", 0.0)), 0.05, 1e-9, "pontos da grade: offset + k * grade (k pode ser negativo)")
	assert_almost_eq(float(bc.call(&"next_grid_time", 0.31)), 0.55, 1e-9)
	assert_almost_eq(float(bc.call(&"next_grid_time", 0.55 - 1e-7)), 0.55, 1e-9, "tolerancia de 1e-6")
	assert_almost_eq(float(bc.call(&"time_to_next_beat", 0.3)), 0.0, 1e-9)
	assert_almost_eq(float(bc.call(&"time_to_next_beat", 0.4)), 0.4, 1e-9)
	assert_true(bool(bc.call(&"is_on_grid", 0.55, 1e-6)))
	assert_false(bool(bc.call(&"is_on_grid", 0.5, 1e-3)), "0,5 fica a 0,05 s da grade que comeca em 0,3")
	assert_true(bool(bc.call(&"crossed_grid", 0.55, 1.0 / 60.0)))
	assert_false(bool(bc.call(&"crossed_grid", 0.60, 1.0 / 60.0)))


func test_compasso_de_tres_tempos() -> void:
	var bc: Object = _bc(120.0, 1, 0.3, 3)
	if bc == null:
		return
	assert_eq(int(bc.call(&"bar_at", 0.3)), 0)
	assert_eq(int(bc.call(&"beat_in_bar_at", 0.3)), 0)
	assert_eq(int(bc.call(&"beat_in_bar_at", 1.3)), 2, "terceiro tempo do compasso")
	assert_eq(int(bc.call(&"bar_at", 1.79)), 0)
	assert_eq(int(bc.call(&"bar_at", 1.8)), 1, "3 batidas de 0,5 s = compasso novo em 1,8 s")
	assert_eq(int(bc.call(&"beat_in_bar_at", 1.8)), 0)


func test_configure_muda_no_lugar_e_from_track_usa_os_dados() -> void:
	var bc: Object = _bc(120.0, 1, 0.0, 4)
	if bc == null:
		return
	bc.call(&"configure", 90.0, 4, 0.25, 3)
	assert_almost_eq(float(bc.get("bpm")), 90.0, 1e-9)
	assert_eq(int(bc.get("subdivision")), 4)
	assert_almost_eq(float(bc.get("offset")), 0.25, 1e-9)
	assert_eq(int(bc.get("beats_per_bar")), 3)
	assert_almost_eq(float(bc.call(&"grid_seconds")), 60.0 / 90.0 / 4.0, 1e-9)
	var s: GDScript = need_script(BEAT_CLOCK)
	var t: Object = track_of(MOONLIGHT)
	if s == null or t == null or not need_method(s, "from_track"):
		return
	var m: Object = s.call(&"from_track", t, 4) as Object
	assert_almost_eq(float(m.get("bpm")), float(t.get("bpm")), 1e-9)
	assert_almost_eq(float(m.get("offset")), float(t.get("first_beat_offset")), 1e-9)
	assert_eq(int(m.get("beats_per_bar")), 3, "Moonlight Sonata em 3/4")
	assert_eq(int(m.get("subdivision")), 4)


func test_beat_clock_continua_puro() -> void:
	var src: String = FileAccess.get_file_as_string(BEAT_CLOCK)
	for w: String in FORBIDDEN:
		assert_false(src.contains(w), "beat_clock.gd nao pode usar '%s' (puro; o diretor le o audio)" % w)


# --- de onde vem o tempo -----------------------------------------------------------------

func test_tempo_da_faixa_vem_da_posicao_de_reproducao() -> void:
	var d: Node = dj()
	if d == null:
		return
	var body: String = func_body(FileAccess.get_file_as_string(DIRECTOR_SCRIPT), "get_track_time")
	assert_ne(body, "", "contrato: func get_track_time")
	for w: String in ["get_playback_position", "get_time_since_last_mix", "get_output_latency"]:
		assert_true(body.contains(w), "get_track_time usa %s (posicao do player + latencia de mixagem)" % w)
	for w: String in ["delta", "+=", "Time.", "get_ticks"]:
		assert_false(body.contains(w), "get_track_time nao acumula delta nem le relogio de parede ('%s')" % w)
	d.call(&"play_track", TRACK_A)
	var t: float = float(d.call(&"get_track_time"))
	assert_true(is_finite(t) and t >= 0.0 and t < 5.0, "logo apos tocar, o tempo da faixa e finito e pequeno (%.3f)" % t)


func test_relogio_injetado_vale_e_some_ao_limpar() -> void:
	var d: Node = dj()
	if d == null:
		return
	d.call(&"play_track", TRACK_A)
	use_value_clock(d)
	t_value = 42.5
	assert_almost_eq(float(d.call(&"get_track_time")), 42.5, 1e-9, "get_track_time() usa o relogio injetado")
	d.call(&"set_track_time_provider", Callable())
	assert_lt(float(d.call(&"get_track_time")), 5.0, "sem relogio injetado volta a posicao do player")


func test_relogio_segue_a_faixa_tocando() -> void:
	var d: Node = dj()
	var p: Resource = music_params()
	if d == null or p == null:
		return
	var bc0: Object = d.call(&"get_beat_clock") as Object
	for id: String in [TRACK_A, TRACK_B, MOONLIGHT]:
		d.call(&"play_track", id)
		var t: Object = track_of(id)
		var bc: Object = d.call(&"get_beat_clock") as Object
		assert_same(bc, bc0, "o diretor mantem a mesma instancia de BeatClock (sem alocar; os modos guardam a referencia)")
		assert_almost_eq(float(bc.get("bpm")), float(t.get("bpm")), 1e-9, "%s: bpm" % id)
		assert_almost_eq(float(bc.get("offset")), float(t.get("first_beat_offset")), 1e-9, "%s: offset" % id)
		assert_eq(int(bc.get("beats_per_bar")), int(t.get("beats_per_bar")), "%s: compasso" % id)
		assert_eq(int(bc.get("subdivision")), int(p.get("attack_subdivision")), "%s: subdivisao de musica.tres" % id)


# --- troca no crossfade ----------------------------------------------------------------

func test_troca_de_grade_no_crossfade_sem_disparo_duplo_nem_buraco() -> void:
	var d: Node = dj()
	if d == null:
		return
	d.call(&"set_shuffle_seed", SEED_FOR_SWITCH)
	d.call(&"play_track", TRACK_A)
	var ta: Object = track_of(TRACK_A)
	var cf: float = float((d.call(&"get_playlist") as Resource).get("crossfade_seconds"))
	var length: float = float(d.call(&"get_track_length"))
	use_ab_clock(d, TRACK_A)
	t_a = length - cf - 3.0
	t_b = 0.0
	var bc: Object = d.call(&"get_beat_clock") as Object
	var fires: Array[Dictionary] = []
	var started: bool = false
	var flip_step: int = -1
	var steps: int = int(SIM_SECONDS / FRAME)
	var last_id: String = TRACK_A
	var out_id: String = ""
	for k: int in steps:
		t_a += FRAME
		if started:
			t_b += FRAME
		d.call(&"advance", FRAME)
		if bool(d.call(&"is_crossfading")) and not started:
			started = true
			t_b = 0.0
		var id: String = str(d.call(&"get_current_track_id"))
		if id != last_id and flip_step < 0:
			flip_step = k
			out_id = id
		last_id = id
		var t: float = float(d.call(&"get_track_time"))
		if bool(bc.call(&"crossed_grid", t, FRAME)):
			fires.append({"id": id, "idx": int(bc.call(&"grid_index_at", t)), "k": k})
	assert_gt(flip_step, 0, "a grade trocou para a da faixa entrante durante o crossfade")
	assert_ne(out_id, TRACK_A)
	var seen: Dictionary = {}
	for f: Dictionary in fires:
		var key: String = "%s:%d" % [f["id"], f["idx"]]
		assert_false(seen.has(key), "disparo duplo: a grade %s disparou duas vezes" % key)
		seen[key] = true
	var tb: Object = track_of(out_id)
	var max_beat: float = maxf(60.0 / float(ta.get("bpm")), 60.0 / float(tb.get("bpm")))
	var longest: float = 0.0
	for i: int in range(1, fires.size()):
		longest = maxf(longest, float(int(fires[i]["k"]) - int(fires[i - 1]["k"])) * FRAME)
	assert_gt(fires.size(), 20, "a grade disparou ao longo de toda a simulacao")
	assert_lte(longest, max_beat + FRAME + 1e-6, "nenhuma janela sem disparo maior que uma batida (%.3f s)" % longest)
	assert_almost_eq(float(bc.get("bpm")), float(tb.get("bpm")), 1e-9, "depois da troca o relogio e o da faixa entrante")
	assert_same(d.call(&"get_beat_clock"), bc, "mesma instancia depois da troca")
	assert_gt(float(fires[0]["k"]), -1.0)
	var on_new: int = 0
	for f: Dictionary in fires:
		if str(f["id"]) == out_id:
			on_new += 1
	assert_gt(on_new, 10, "a grade nova assume e dispara")


const SEED_FOR_SWITCH: int = 5
