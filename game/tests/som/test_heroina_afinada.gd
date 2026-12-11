extends "res://tests/_support/musica.gd"
## D-080: os sons das habilidades e ataques da heroina ficam suaves (abaixo da musica e do
## disparo inimigo), afinados na tonalidade/escala da trilha (pitch_scale = 2^(s/12), s numa nota
## da escala) e tocam na hora do comando (sem esperar a batida).
## Contrato: tests/CONTRATO_musica.md (secao 6). Os testes de tests/som/test_sfx*.gd continuam.

const SONS_DATA: String = "res://data/sons.tres"
const HERO_EVENTS: PackedStringArray = ["hero_shot", "player_attack", "ability_q", "q_dash", "ability_w",
	"ability_e", "ability_r", "flash", "heal"]
const ENEMY_EVENT: String = "enemy_shot"
## Quanto (dB) a heroina fica abaixo da musica e do disparo inimigo.
const BELOW_MUSIC_DB: float = 6.0
const BELOW_ENEMY_DB: float = 3.0
const MIN_PITCH: float = 0.5
const MAX_PITCH: float = 2.0
const SEMITONES_PER_OCTAVE: int = 12
## D-087: variacao de tom por disparo dos sons afinados (relativa).
const TUNED_JITTER: float = 0.006


func _sfx() -> Node:
	var n: Node = get_tree().root.get_node_or_null(^"Sfx")
	if n == null:
		fail_test("contrato: autoload Sfx nao esta em /root/Sfx")
		return null
	for meth: String in ["play", "events", "stream_path", "tuned_events"]:
		if not need_method(n, meth):
			return null
	return n


func _bank() -> Resource:
	return load(SONS_DATA) as Resource


func _effective_db(bank: Resource, ev: String) -> float:
	var vols: Dictionary = bank.get("volumes") as Dictionary
	return float(bank.get("volume_db")) + float(vols.get(ev, 0.0))


func test_eventos_da_heroina_sao_afinados() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	var tuned: PackedStringArray = s.call(&"tuned_events") as PackedStringArray
	for ev: String in HERO_EVENTS:
		assert_has(tuned, ev, "Sfx.tuned_events() inclui %s" % ev)
	assert_false(tuned.has(ENEMY_EVENT), "o disparo inimigo nao e um som da heroina")


func test_pitch_cai_numa_nota_da_escala_da_trilha() -> void:
	var s: Node = _sfx()
	var p: Resource = music_params()
	if s == null or p == null:
		return
	var root: int = int(p.get("key_root"))
	var scale: PackedInt32Array = p.get("scale") as PackedInt32Array
	var mapped: PackedStringArray = s.call(&"events") as PackedStringArray
	for ev: String in HERO_EVENTS:
		if not mapped.has(ev):
			fail_test("evento %s nao esta mapeado" % ev)
			continue
		for rep: int in 3:
			Log.clear_buffer()
			s.call(&"play", ev, Vector3(1, 0, 1) if rep % 2 == 0 else Vector3.INF)
			var logs: Array[Dictionary] = Log.find("sfx", ev)
			assert_eq(logs.size(), 1, "%s loga na propria chamada (sem esperar a batida)" % ev)
			if logs.size() != 1:
				continue
			var data: Dictionary = logs[0]["data"] as Dictionary
			if not data.has("semitones") or not data.has("pitch_scale"):
				fail_test("contrato: sfx/%s precisa de semitones e pitch_scale no log" % ev)
				break
			var semi: int = int(data["semitones"])
			var pitch: float = float(data["pitch_scale"])
			# D-087: variacao pequena por disparo (+-0,6%, ~10 cents) em volta da nota do acorde.
			var note: float = pow(2.0, float(semi) / float(SEMITONES_PER_OCTAVE))
			assert_almost_eq(pitch, note, note * TUNED_JITTER + 1e-3,
				"%s: pitch_scale = 2^(semitons/12) x (1 +- %.3f)" % [ev, TUNED_JITTER])
			assert_between(pitch, MIN_PITCH, MAX_PITCH, "%s: pitch dentro de uma oitava" % ev)
			assert_has(scale, posmod(semi - root, SEMITONES_PER_OCTAVE),
				"%s: %d semitons nao e nota da escala (tonica %d)" % [ev, semi, root])
			assert_true(_voice_with_pitch(s, str(s.call(&"stream_path", ev)), pitch),
				"%s: a voz que tocou tem esse pitch_scale" % ev)


func test_eventos_nao_afinados_ficam_no_pitch_original() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	Log.clear_buffer()
	s.call(&"play", ENEMY_EVENT, Vector3(2, 0, 2))
	var path: String = str(s.call(&"stream_path", ENEMY_EVENT))
	assert_true(_voice_with_pitch(s, path, 1.0), "enemy_shot toca com pitch_scale 1")


func test_heroina_mais_suave_que_a_musica_e_o_disparo_inimigo() -> void:
	var bank: Resource = _bank()
	var p: Resource = music_params()
	if bank == null or p == null:
		return
	var music_db: float = float(p.get("volume_db"))
	var enemy_db: float = _effective_db(bank, ENEMY_EVENT)
	for ev: String in HERO_EVENTS:
		var db: float = _effective_db(bank, ev)
		assert_lte(db, music_db - BELOW_MUSIC_DB,
			"%s (%.1f dB) fica pelo menos %.0f dB abaixo da musica (%.1f dB)" % [ev, db, BELOW_MUSIC_DB, music_db])
		assert_lte(db, enemy_db - BELOW_ENEMY_DB,
			"%s (%.1f dB) fica pelo menos %.0f dB abaixo do disparo inimigo (%.1f dB)" % [ev, db, BELOW_ENEMY_DB, enemy_db])
		assert_gte(db, -20.0, "%s continua audivel (>= -20 dB, D-058)" % ev)


func test_som_do_q_toca_no_frame_do_comando() -> void:
	Log.clear_buffer()
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-8, 0, -8]],
		"enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(3)
	var p: Node3D = m.call(&"get_player") as Node3D
	if p == null or not need_method(p, "cast_q"):
		return
	var frame: int = Engine.get_physics_frames()
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 4))
	var logs: Array[Dictionary] = Log.find("sfx", "ability_q")
	assert_eq(logs.size(), 1, "o som do Q sai na hora do comando (sem esperar a batida)")
	if logs.size() == 1:
		assert_eq(int(logs[0]["frame"]), frame, "no mesmo frame de fisica do comando")


func _voice_with_pitch(s: Node, path: String, pitch: float) -> bool:
	for c: Node in s.get_children():
		var stream: AudioStream = null
		var ps: float = -1.0
		if c is AudioStreamPlayer:
			stream = (c as AudioStreamPlayer).stream
			ps = (c as AudioStreamPlayer).pitch_scale
		elif c is AudioStreamPlayer3D:
			stream = (c as AudioStreamPlayer3D).stream
			ps = (c as AudioStreamPlayer3D).pitch_scale
		if stream != null and stream.resource_path == path and absf(ps - pitch) < 1e-3:
			return true
	return false
