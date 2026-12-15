extends "res://tests/_support/playlist.gd"
## D-124: no Kiting a playlist toca e a grade de ataques dos inimigos segue a batida da faixa
## tocando (bpm + deslocamento da 1a batida), lida do relogio de audio (aqui injetado como
## "tempo da partida + SHIFT" para provar que a grade nao depende do tempo da partida), e
## troca de grade no crossfade sem perder o ataque. Contrato: tests/CONTRATO_playlist_d124.md (secao 4).

const ELO: String = "ouro"
const SHIFT: float = 0.37
const MELEE_SECONDS: float = 4.0
const SWITCH_SECONDS: float = 9.0
const TRIGGER_AT: float = 1.0
const GUARD_S: float = 0.12


func _kiting(enemies: Array) -> Node:
	Log.clear_buffer()
	var m: Node = spawn_music_mode(KITING, {"elo": ELO, "player_pos": [0, 0, 0], "enemies": enemies})
	if m == null:
		return null
	for meth: String in ["get_enemies", "get_run"]:
		if not need_method(m, meth):
			return null
	return m


func _elapsed(m: Node) -> float:
	return float(((m.call(&"get_run") as Object).get("clock") as Object).get("elapsed"))


## Tempos da partida em que algum inimigo comecou um windup, com o tempo de fisica de cada um.
func _watch(m: Node, seconds: float, out: Array[float]) -> void:
	var winding: Dictionary = {}
	var pr: FrameProbe = probe(func() -> void:
		if not is_instance_valid(m) or not m.is_inside_tree():
			return
		var t: float = _elapsed(m)
		for e: Variant in m.call(&"get_enemies") as Array:
			var n: Node = e as Node
			if n == null or not n.has_method(&"is_winding_up"):
				continue
			var w: bool = bool(n.call(&"is_winding_up"))
			if w and not bool(winding.get(n.get_instance_id(), false)):
				out.append(t)
			winding[n.get_instance_id()] = w
	)
	await run_frames(pr, int(seconds / frame_s()))
	pr.on_frame = Callable()


func _dist(track_t: float, bc: Object) -> float:
	var g: float = float(bc.call(&"grid_seconds"))
	return grid_distance(track_t - float(bc.get("offset")), g)


func test_kiting_toca_a_playlist_e_usa_o_relogio_do_diretor() -> void:
	var d: Node = dj()
	if d == null:
		return
	var m: Node = _kiting([[-8, 0, -8]])
	if m == null:
		return
	await wait_physics_frames(3)
	assert_true(bool(d.call(&"is_playlist_active")), "a partida do Kiting toca a playlist")
	assert_ne(str(d.call(&"get_current_track_id")), "")
	assert_same(m.call(&"get_beat_clock"), d.call(&"get_beat_clock"), "o relogio do modo e o do diretor (troca de faixa chega aos inimigos sem copiar)")
	d.call(&"play_track", TRACK_B)
	assert_almost_eq(float((m.call(&"get_beat_clock") as Object).get("bpm")), float(track_of(TRACK_B).get("bpm")), 1e-9, "o modo acompanha a troca de faixa")
	mode_grid(m)


func test_ataques_na_grade_da_faixa_nao_na_do_tempo_da_partida() -> void:
	var d: Node = dj()
	if d == null:
		return
	var m: Node = _kiting([[1.2, 0, 0]])
	if m == null:
		return
	d.call(&"play_track", TRACK_A)
	d.call(&"set_track_time_provider", func() -> float: return _elapsed(m) + SHIFT)
	var bc: Object = d.call(&"get_beat_clock") as Object
	var starts: Array[float] = []
	await _watch(m, MELEE_SECONDS, starts)
	assert_gte(starts.size(), 2, "pre-condicao: o corpo a corpo colado ataca mais de uma vez")
	var tol: float = frame_s() + 1e-4
	var off_match_grid: int = 0
	for t: float in starts:
		assert_lte(_dist(t + SHIFT, bc), tol, "ataque em t=%.4f fora da grade da faixa (tempo da faixa = partida + %.2f)" % [t, SHIFT])
		if grid_distance(t, float(bc.call(&"grid_seconds"))) > tol:
			off_match_grid += 1
	assert_gt(off_match_grid, 0, "a grade e a da faixa, nao a do tempo da partida (SHIFT prova a diferenca)")
	if starts.size() > 0:
		assert_lte(starts[0], float(bc.call(&"grid_seconds")) + 2.0 * frame_s() + 1e-4, "sem atraso grande no primeiro ataque")


func test_atacantes_trocam_de_grade_no_crossfade_sem_perder_ataque() -> void:
	var d: Node = dj()
	if d == null:
		return
	var m: Node = _kiting([[1.2, 0, 0]])
	if m == null:
		return
	d.call(&"set_shuffle_seed", 5)
	d.call(&"play_track", TRACK_A)
	var ta: Object = track_of(TRACK_A)
	var cf: float = float((d.call(&"get_playlist") as Resource).get("crossfade_seconds"))
	var length: float = float(d.call(&"get_track_length"))
	var ka: float = length - cf - TRIGGER_AT
	var bc: Object = d.call(&"get_beat_clock") as Object
	var state: Dictionary = {"flip": -1.0, "fade": -1.0, "id": TRACK_A}
	d.call(&"set_track_time_provider", func() -> float:
		var el: float = _elapsed(m)
		var id: String = str(d.call(&"get_current_track_id"))
		if id != str(state["id"]):
			state["id"] = id
			state["flip"] = el
		if bool(d.call(&"is_crossfading")) and float(state["fade"]) < 0.0:
			state["fade"] = el
		if id == TRACK_A:
			return el + ka
		return el - float(state["fade"]) if float(state["fade"]) >= 0.0 else 0.0)
	var starts: Array[float] = []
	await _watch(m, SWITCH_SECONDS, starts)
	assert_gt(float(state["flip"]), 0.0, "pre-condicao: a grade trocou durante a partida")
	var flip: float = float(state["flip"])
	var tb: Object = track_of(str(state["id"]))
	var before: int = 0
	var after: int = 0
	var tol: float = frame_s() + 1e-4
	var g: float = float(bc.call(&"grid_seconds"))
	for t: float in starts:
		if t < flip - GUARD_S:
			before += 1
			var ta_t: float = t + ka - float(ta.get("first_beat_offset"))
			assert_lte(grid_distance(ta_t, 60.0 / float(ta.get("bpm")) / float(music_params().get("attack_subdivision"))), tol,
				"antes da troca: ataque em t=%.3f na grade da faixa antiga" % t)
		elif t > flip + GUARD_S:
			after += 1
			var tb_t: float = t - float(state["fade"]) - float(tb.get("first_beat_offset"))
			assert_lte(grid_distance(tb_t, g), tol, "depois da troca: ataque em t=%.3f na grade da faixa nova" % t)
	assert_gte(before, 1, "houve ataque antes da troca")
	assert_gte(after, 2, "os ataques continuam depois da troca (nenhuma janela perdida)")
