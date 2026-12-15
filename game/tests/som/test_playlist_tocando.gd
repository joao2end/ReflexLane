extends "res://tests/_support/playlist.gd"
## D-124: reproducao da playlist no MusicDirector: faixa por streaming, ordem embaralhada,
## crossfade de ~2 s, volume das Opcoes, abaixar na pausa, faixa do menu e sintetizador de
## reserva. No headless o driver e dummy: o relogio da faixa e injetado (set_track_time_provider)
## e o crossfade avanca por advance(delta). Contrato: tests/CONTRATO_playlist_d124.md (secao 3).

const SEED: int = 24
const TRANSITIONS: int = 20
const NO_ALLOC_STEPS: int = 300
const FORBIDDEN_PER_FRAME: PackedStringArray = [".new(", ".duplicate(", "PackedFloat32Array(", "PackedVector2Array(",
	".append(", ".resize(", "load("]

var _iso_audio: String = "user://test_audio_pl_%d.cfg" % OS.get_process_id()


func before_each() -> void:
	super.before_each()
	if ResourceLoader.exists(AUDIO_SETTINGS):
		(load(AUDIO_SETTINGS) as GDScript).call(&"set_default_path", _iso_audio)


func after_each() -> void:
	super.after_each()
	if FileAccess.file_exists(_iso_audio):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_iso_audio))
	for bus: String in [BUS_MASTER, BUS_MUSIC, BUS_SFX]:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx >= 0:
			AudioServer.set_bus_mute(idx, false)
			AudioServer.set_bus_volume_db(idx, 0.0)


func _base_db(d: Node) -> float:
	var p: Resource = d.call(&"get_playlist") as Resource
	var t: Object = d.call(&"get_current_track") as Object
	return float(p.get("volume_db")) + float(t.get("gain_db"))


## Roda ate o fim de uma troca de faixa (crossfade) e devolve o id da nova faixa atual.
## Posiciona o relogio perto do fim da faixa atual (fade comeca em length - crossfade).
func _next_track(d: Node) -> String:
	var cf: float = float((d.call(&"get_playlist") as Resource).get("crossfade_seconds"))
	use_value_clock(d)
	t_value = float(d.call(&"get_track_length")) - cf + 0.05
	d.call(&"advance", 0.0)
	var guard: int = 0
	while bool(d.call(&"is_crossfading")) and guard < int((cf + 2.0) / FRAME):
		t_value += FRAME
		d.call(&"advance", FRAME)
		guard += 1
	return str(d.call(&"get_current_track_id"))


func test_api_do_diretor_e_dados_do_diretor() -> void:
	var d: Node = dj()
	if d == null:
		return
	assert_eq((d.call(&"get_playlist") as Resource), playlist(), "get_playlist() e o playlist.tres")
	var pl: Array = d.call(&"get_playlist_players") as Array
	assert_eq(pl.size(), 2, "dois players de faixa (atual e entrante do crossfade)")
	for p: Variant in pl:
		var ap: AudioStreamPlayer = p as AudioStreamPlayer
		assert_not_null(ap)
		if ap != null:
			assert_true(d.is_ancestor_of(ap), "player filho do MusicDirector")
			assert_eq(str(ap.bus), BUS_MUSIC, "faixas tocam no barramento Music (volume das Opcoes)")


func test_play_playlist_toca_uma_faixa_por_streaming() -> void:
	var d: Node = dj()
	if d == null:
		return
	d.call(&"set_shuffle_seed", SEED)
	d.call(&"play_playlist")
	assert_true(bool(d.call(&"is_playlist_active")))
	var id: String = str(d.call(&"get_current_track_id"))
	assert_has(EXPECTED_IDS, id, "toca uma faixa da lista")
	var t: Object = d.call(&"get_current_track") as Object
	assert_eq(str(t.get("id")), id)
	var cur: AudioStreamPlayer = d.call(&"get_current_player") as AudioStreamPlayer
	assert_not_null(cur)
	if cur == null:
		return
	assert_true(cur.playing, "o player da faixa atual esta tocando")
	var s: AudioStreamOggVorbis = cur.stream as AudioStreamOggVorbis
	assert_not_null(s, "stream OGG (streaming)")
	if s != null:
		assert_eq(s.resource_path, str(t.get("file")), "o stream e o arquivo da faixa")
		assert_false(s.loop)
	assert_almost_eq(cur.volume_db, _base_db(d), 0.01, "volume = playlist.volume_db + gain_db da faixa")
	assert_gt(float(d.call(&"get_track_length")), 60.0, "get_track_length() = duracao da faixa")
	assert_false(bool(d.call(&"is_synth_audible")), "a playlist substitui o sintetizador como musica principal")
	assert_false(bool(d.call(&"is_crossfading")))
	d.call(&"stop_playlist")
	assert_false(bool(d.call(&"is_playlist_active")), "stop_playlist para")


func test_play_track_escolhe_a_faixa() -> void:
	var d: Node = dj()
	if d == null:
		return
	for id: String in EXPECTED_IDS:
		d.call(&"play_track", id)
		assert_eq(str(d.call(&"get_current_track_id")), id)
	d.call(&"play_track", "nao-existe")
	assert_eq(str(d.call(&"get_current_track_id")), EXPECTED_IDS[EXPECTED_IDS.size() - 1], "id desconhecido nao muda a faixa")


func test_volume_das_opcoes_e_mudo_valem_para_as_faixas() -> void:
	var d: Node = dj()
	if d == null or need_script(AUDIO_SETTINGS) == null:
		return
	d.call(&"play_track", TRACK_A)
	var a: Object = (load(AUDIO_SETTINGS) as GDScript).call(&"shared") as Object
	a.call(&"set_volume", "music", 0.4)
	a.call(&"apply")
	var idx: int = AudioServer.get_bus_index(BUS_MUSIC)
	assert_almost_eq(AudioServer.get_bus_volume_db(idx), linear_to_db(0.4), 0.01, "o volume de musica das Opcoes vai no barramento das faixas")
	a.call(&"set_muted", true)
	a.call(&"apply")
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(BUS_MASTER)), "mudo vale para a playlist")
	a.call(&"set_muted", false)
	a.call(&"set_volume", "music", 1.0)
	a.call(&"apply")


func test_abaixar_na_pausa_vale_para_as_faixas_e_o_crossfade() -> void:
	var d: Node = dj()
	if d == null:
		return
	d.call(&"play_track", TRACK_A)
	var base: float = float(d.call(&"get_music_db"))
	assert_almost_eq(base, _base_db(d), 0.01, "get_music_db() = nivel da faixa audivel")
	d.call(&"set_duck_db", 12.0)
	assert_almost_eq(float(d.call(&"get_duck_db")), 12.0, 1e-6)
	assert_almost_eq(float(d.call(&"get_music_db")), base - 12.0, 0.01, "abaixar 12 dB (D-102: musica baixa na pausa)")
	assert_almost_eq((d.call(&"get_current_player") as AudioStreamPlayer).volume_db, base - 12.0, 0.01, "o player da faixa leva o abaixamento")
	d.call(&"set_duck_db", 0.0)
	assert_almost_eq(float(d.call(&"get_music_db")), base, 0.01, "volta ao nivel")


func test_menu_toca_a_faixa_do_menu_e_a_partida_troca_para_outra() -> void:
	var d: Node = dj()
	if d == null:
		return
	var menu_id: String = str((d.call(&"get_playlist") as Resource).get("menu_track_id"))
	d.call(&"set_shuffle_seed", SEED)
	d.call(&"play_menu_track")
	assert_eq(str(d.call(&"get_current_track_id")), menu_id, "o menu toca a faixa menu_track_id (Menu Theme 2)")
	assert_true(bool(d.call(&"is_playlist_active")))
	d.call(&"play_playlist")
	assert_true(bool(d.call(&"is_crossfading")), "da faixa do menu para a partida: crossfade")
	var inc: String = str(d.call(&"get_incoming_track_id"))
	assert_ne(inc, "", "ha faixa entrando")
	assert_ne(inc, menu_id, "a primeira faixa da partida nao repete a do menu")
	assert_has(EXPECTED_IDS, inc)


func test_crossfade_comeca_perto_do_fim_e_dura_cerca_de_2_s() -> void:
	var d: Node = dj()
	if d == null:
		return
	d.call(&"set_shuffle_seed", SEED)
	d.call(&"play_track", TRACK_A)
	var cf: float = float((d.call(&"get_playlist") as Resource).get("crossfade_seconds"))
	var length: float = float(d.call(&"get_track_length"))
	var base: float = _base_db(d)
	use_value_clock(d)
	t_value = length - cf - 5.0
	d.call(&"advance", FRAME)
	assert_false(bool(d.call(&"is_crossfading")), "longe do fim nao ha crossfade")
	t_value = length - cf + 0.05
	d.call(&"advance", 0.0)
	assert_true(bool(d.call(&"is_crossfading")), "a menos de crossfade_seconds do fim comeca o crossfade")
	var out_id: String = str(d.call(&"get_current_track_id"))
	var in_id: String = str(d.call(&"get_incoming_track_id"))
	assert_ne(in_id, out_id, "sem repeticao imediata")
	assert_has(EXPECTED_IDS, in_id)
	var players: Array = d.call(&"get_playlist_players") as Array
	assert_true((players[0] as AudioStreamPlayer).playing and (players[1] as AudioStreamPlayer).playing, "as duas faixas tocam durante o crossfade")
	var steps: int = 0
	var prev: float = float(d.call(&"get_crossfade_progress"))
	assert_lte(prev, 0.05, "progresso comeca em ~0")
	var worst: float = INF
	while bool(d.call(&"is_crossfading")) and steps < int((cf + 1.0) / FRAME):
		t_value += FRAME
		d.call(&"advance", FRAME)
		steps += 1
		var pr: float = float(d.call(&"get_crossfade_progress"))
		assert_gte(pr + 1e-6, prev, "progresso nunca volta")
		prev = pr
		worst = minf(worst, maxf((players[0] as AudioStreamPlayer).volume_db, (players[1] as AudioStreamPlayer).volume_db)
			if (players[0] as AudioStreamPlayer).playing and (players[1] as AudioStreamPlayer).playing else base)
	assert_between(float(steps) * FRAME, cf - 0.1, cf + 0.1, "o crossfade dura crossfade_seconds (%.2f s)" % cf)
	assert_gte(worst, base - 6.1, "sem buraco de volume: a mais alta das duas fica a menos de 6 dB do nivel")
	assert_false(bool(d.call(&"is_crossfading")))
	assert_eq(str(d.call(&"get_current_track_id")), in_id, "a faixa entrante virou a atual")
	assert_eq(str(d.call(&"get_incoming_track_id")), "", "ninguem entrando depois do fim")
	var cur: AudioStreamPlayer = d.call(&"get_current_player") as AudioStreamPlayer
	assert_true(cur.playing)
	assert_almost_eq(cur.volume_db, _base_db(d), 0.05, "a nova faixa chega ao nivel cheio")
	var other: AudioStreamPlayer = players[1] if cur == players[0] else players[0]
	assert_false(other.playing, "a faixa que saiu para")


func test_ordem_sem_repeticao_imediata_nas_transicoes() -> void:
	var d: Node = dj()
	if d == null:
		return
	d.call(&"set_shuffle_seed", SEED)
	d.call(&"play_playlist")
	var seq: Array[String] = [str(d.call(&"get_current_track_id"))]
	for i: int in TRANSITIONS:
		seq.append(_next_track(d))
	var seen: Dictionary = {}
	for i: int in seq.size():
		seen[seq[i]] = true
		if i > 0:
			assert_ne(seq[i], seq[i - 1], "transicao %d: nao repete a faixa anterior" % i)
	assert_eq(seen.size(), 8, "em %d faixas toca todas (embaralhada, nao sempre as mesmas)" % seq.size())


func test_sem_faixas_o_sintetizador_continua_como_reserva() -> void:
	var d: Node = dj()
	var p: Resource = music_params()
	if d == null or p == null or need_script(PLAYLIST_SCRIPT) == null:
		return
	var empty: Resource = (load(PLAYLIST_SCRIPT) as GDScript).new() as Resource
	d.call(&"set_playlist", empty)
	d.call(&"play_playlist")
	assert_false(bool(d.call(&"is_playlist_active")), "playlist vazia nao e playlist ativa")
	assert_true(bool(d.call(&"is_synth_audible")), "playlist vazia: o sintetizador (D-080) toca")
	assert_eq(str(d.call(&"get_current_track_id")), "")
	assert_null(d.call(&"get_current_track"))
	var bc: Object = d.call(&"get_beat_clock") as Object
	assert_almost_eq(float(bc.get("bpm")), float(p.get("bpm")), 1e-6, "relogio de reserva = bpm de musica.tres")
	assert_almost_eq(float(bc.get("offset")), 0.0, 1e-9, "reserva: sem deslocamento")
	assert_eq(int(bc.get("subdivision")), int(p.get("attack_subdivision")))
	d.call(&"follow_match_time", 5.0)
	assert_almost_eq(float(d.call(&"get_track_time")), 5.0, 1e-6, "no sintetizador o tempo da faixa e o da partida (como antes)")


func test_playlist_nao_aloca_por_quadro() -> void:
	var d: Node = dj()
	if d == null:
		return
	var src: String = FileAccess.get_file_as_string(DIRECTOR_SCRIPT)
	for fn: String in ["advance", "get_track_time", "get_beat_clock", "get_music_db"]:
		var body: String = func_body(src, fn)
		assert_ne(body, "", "contrato: music_director.gd precisa de func %s" % fn)
		for w: String in FORBIDDEN_PER_FRAME:
			assert_false(body.contains(w), "%s nao pode usar '%s' (D-002)" % [fn, w])
	d.call(&"play_track", TRACK_A)
	use_value_clock(d)
	t_value = 30.0
	for i: int in 30:
		d.call(&"advance", FRAME)
	var objs: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for i: int in NO_ALLOC_STEPS:
		t_value += FRAME
		d.call(&"advance", FRAME)
		d.call(&"get_track_time")
		d.call(&"get_beat_clock")
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), objs, "advance/get_track_time/get_beat_clock nao criam objetos")
