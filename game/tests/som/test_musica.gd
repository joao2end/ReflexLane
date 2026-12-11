extends "res://tests/_support/musica.gd"
## D-080: trilha eletronica gerada em tempo real (sintetizador proprio, AudioStreamGenerator),
## BPM/tonalidade/escala/camadas em dados, camadas por intensidade, voz de percussao do disparo
## inimigo, barramentos Music/SFX. D-002: o caminho que enche o buffer nao aloca.
## No headless o driver e dummy: as amostras sao conferidas chamando render_block direto.
## Contrato: tests/CONTRATO_musica.md (secoes 1, 3 e 4).

const MIN_BPM: float = 90.0
const MAX_BPM: float = 180.0
const SUBDIVISIONS: Array[int] = [1, 2, 4]
const MIN_RATE: int = 22050
const MAX_RATE: int = 48000
const MIN_RMS: float = 0.005
const MAX_RENDER_MS: float = 120.0
const MAX_STATIC_GROWTH: int = 64 * 1024
const ALLOC_BLOCKS: int = 300
const FORBIDDEN_IN_RENDER: PackedStringArray = [".new(", "PackedVector2Array(", "PackedFloat32Array(",
	".duplicate(", ".resize(", ".append("]


func after_each() -> void:
	super.after_each()
	var d: Node = get_tree().root.get_node_or_null(^"MusicDirector")
	if d != null and d.has_method(&"reset"):
		d.call(&"reset")
		d.call(&"set_intensity", 0.0)


# --- dados ------------------------------------------------------------------

func test_dados_da_trilha() -> void:
	var p: Resource = music_params()
	if p == null:
		return
	for f: String in ["bpm", "key_root", "scale", "layers", "layer_thresholds", "attack_subdivision",
			"enemy_voices", "mix_rate", "volume_db"]:
		if not need_prop(p, f):
			return
	var bpm: float = float(p.get("bpm"))
	assert_between(bpm, MIN_BPM, MAX_BPM, "bpm eletronico entre 90 e 180")
	assert_between(int(p.get("key_root")), 0, 11, "key_root e um semitom 0..11")
	var scale: PackedInt32Array = p.get("scale") as PackedInt32Array
	assert_gte(scale.size(), 5, "escala com pelo menos 5 notas")
	if scale.size() > 0:
		assert_eq(scale[0], 0, "a escala comeca na tonica (0)")
	for i: int in range(1, scale.size()):
		assert_gt(scale[i], scale[i - 1], "escala estritamente crescente")
	for v: int in scale:
		assert_between(v, 0, 11, "notas da escala dentro de uma oitava")
	assert_has(SUBDIVISIONS, int(p.get("attack_subdivision")), "attack_subdivision e 1, 2 ou 4")
	assert_between(int(p.get("mix_rate")), MIN_RATE, MAX_RATE)
	assert_between(float(p.get("volume_db")), -30.0, 0.0)
	var voices: PackedStringArray = p.get("enemy_voices") as PackedStringArray
	assert_gt(voices.size(), 0, "pelo menos uma voz de percussao para o disparo inimigo")
	var grid: float = grid_from_data()
	assert_gte(grid, 2.0 * frame_s(), "grade de ataques com pelo menos 2 frames de fisica")


func test_camadas_e_limiares() -> void:
	var p: Resource = music_params()
	if p == null or not need_prop(p, "layers") or not need_prop(p, "layer_thresholds"):
		return
	var layers: PackedStringArray = p.get("layers") as PackedStringArray
	var th: PackedFloat32Array = p.get("layer_thresholds") as PackedFloat32Array
	for l: String in REQUIRED_LAYERS:
		assert_has(layers, l, "camada obrigatoria '%s'" % l)
	assert_eq(th.size(), layers.size(), "um limiar por camada")
	var has_zero: bool = false
	var has_up: bool = false
	for v: float in th:
		assert_between(v, 0.0, 1.0, "limiar em [0, 1]")
		has_zero = has_zero or v <= 0.0
		has_up = has_up or v > 0.0
	assert_true(has_zero, "alguma camada toca sempre (limiar 0)")
	assert_true(has_up, "alguma camada so entra com intensidade (limiar > 0)")


# --- autoload e player ----------------------------------------------------------

func test_autoload_com_player_de_musica_gerada() -> void:
	var d: Node = director()
	var p: Resource = music_params()
	if d == null or p == null:
		return
	assert_eq(d.call(&"get_params"), p, "get_params() e o musica.tres")
	var pl: AudioStreamPlayer = d.call(&"get_player") as AudioStreamPlayer
	assert_not_null(pl, "get_player() devolve um AudioStreamPlayer")
	if pl == null:
		return
	assert_true(pl.is_inside_tree() and d.is_ancestor_of(pl), "o player e filho do MusicDirector")
	assert_eq(str(pl.bus), BUS_MUSIC, "a musica toca no barramento Music")
	var gen: AudioStreamGenerator = pl.stream as AudioStreamGenerator
	assert_not_null(gen, "o stream e um AudioStreamGenerator (sintetizador proprio, nada de arquivo)")
	if gen != null:
		assert_almost_eq(gen.mix_rate, float(p.get("mix_rate")), 0.5, "mix_rate do gerador = dos dados")
	assert_almost_eq(pl.volume_db, float(p.get("volume_db")), 0.01, "volume da trilha = musica.tres")
	assert_gte(max_block(d), 512, "MAX_BLOCK_FRAMES >= 512")


# --- sintetizador -------------------------------------------------------------

func test_amostras_validas_e_audiveis() -> void:
	var d: Node = director()
	if d == null:
		return
	for intensity: float in [0.0, 1.0]:
		d.call(&"reset")
		d.call(&"set_intensity", intensity)
		var s: PackedVector2Array = render_seconds(d, 2.0)
		var bad: int = 0
		var out_of_range: int = 0
		for v: Vector2 in s:
			if is_nan(v.x) or is_nan(v.y) or is_inf(v.x) or is_inf(v.y):
				bad += 1
			elif absf(v.x) > 1.0 or absf(v.y) > 1.0:
				out_of_range += 1
		assert_eq(bad, 0, "sem NaN/inf (intensidade %.1f)" % intensity)
		assert_eq(out_of_range, 0, "amostras em [-1, 1] (intensidade %.1f)" % intensity)
		assert_gt(rms(s), MIN_RMS, "a trilha nao e silencio (intensidade %.1f)" % intensity)


func test_tempo_da_musica_avanca_com_os_quadros() -> void:
	var d: Node = director()
	var p: Resource = music_params()
	if d == null or p == null:
		return
	d.call(&"reset")
	assert_almost_eq(float(d.call(&"get_song_time")), 0.0, 1e-9, "reset volta ao tempo 0")
	d.call(&"render_block", 500)
	d.call(&"render_block", 500)
	assert_almost_eq(float(d.call(&"get_song_time")), 1000.0 / float(p.get("mix_rate")), 1e-6,
		"song_time = quadros gerados / mix_rate")


func test_mais_intensidade_soa_mais_cheio() -> void:
	var d: Node = director()
	if d == null:
		return
	d.call(&"reset")
	d.call(&"set_intensity", 0.0)
	var low: float = rms(render_seconds(d, 2.0))
	d.call(&"reset")
	d.call(&"set_intensity", 1.0)
	var high: float = rms(render_seconds(d, 2.0))
	assert_gt(high, low, "com todas as camadas o RMS e maior que so com a base")


func test_deterministico_depois_do_reset() -> void:
	var d: Node = director()
	if d == null:
		return
	d.call(&"reset")
	d.call(&"set_intensity", 1.0)
	var a: PackedVector2Array = render_seconds(d, 1.0)
	d.call(&"reset")
	d.call(&"set_intensity", 1.0)
	var b: PackedVector2Array = render_seconds(d, 1.0)
	assert_eq(a.size(), b.size())
	var diff: int = 0
	for i: int in mini(a.size(), b.size()):
		if a[i] != b[i]:
			diff += 1
	assert_eq(diff, 0, "reset + mesma intensidade = mesmas amostras (ruido com semente fixa)")


func test_render_nao_aloca() -> void:
	var d: Node = director()
	if d == null:
		return
	var block: int = max_block(d)
	if block <= 0:
		return
	d.call(&"reset")
	d.call(&"set_intensity", 1.0)
	d.call(&"enemy_hit", str((d.call(&"get_params") as Resource).get("enemy_voices")[0]), 0.0)
	for i: int in 20:
		d.call(&"render_block", block)
	var objs: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var mem: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	for i: int in ALLOC_BLOCKS:
		d.call(&"render_block", block)
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), objs, "render_block nao cria objetos")
	assert_lt(Performance.get_monitor(Performance.MEMORY_STATIC) - mem, float(MAX_STATIC_GROWTH),
		"render_block nao faz a memoria crescer (buffer criado uma vez)")
	var body: String = _func_body(FileAccess.get_file_as_string(DIRECTOR_SCRIPT), "render_block")
	assert_ne(body, "", "contrato: music_director.gd precisa de func render_block")
	for word: String in FORBIDDEN_IN_RENDER:
		assert_false(body.contains(word), "render_block nao pode usar '%s' (D-002: sem alocacao por bloco)" % word)


func test_custo_de_um_segundo_de_musica() -> void:
	var d: Node = director()
	var p: Resource = music_params()
	if d == null or p == null:
		return
	var block: int = max_block(d)
	if block <= 0:
		return
	var frames: int = int(p.get("mix_rate"))
	var best: float = INF
	for attempt: int in 3:
		d.call(&"reset")
		d.call(&"set_intensity", 1.0)
		var t0: int = Time.get_ticks_usec()
		var done: int = 0
		while done < frames:
			var n: int = mini(block, frames - done)
			d.call(&"render_block", n)
			done += n
		best = minf(best, float(Time.get_ticks_usec() - t0) / 1000.0)
	assert_lt(best, MAX_RENDER_MS, "1 s de musica com todas as camadas custa < %d ms (D-002)" % int(MAX_RENDER_MS))


# --- intensidade --------------------------------------------------------------

func test_camadas_ativas_seguem_a_intensidade() -> void:
	var d: Node = director()
	var p: Resource = music_params()
	if d == null or p == null:
		return
	var layers: PackedStringArray = p.get("layers") as PackedStringArray
	var th: PackedFloat32Array = p.get("layer_thresholds") as PackedFloat32Array
	d.call(&"set_intensity", 0.0)
	var zero: PackedStringArray = d.call(&"get_active_layers") as PackedStringArray
	assert_gt(zero.size(), 0, "com intensidade 0 a base toca")
	d.call(&"set_intensity", 1.0)
	var full: PackedStringArray = d.call(&"get_active_layers") as PackedStringArray
	for l: String in REQUIRED_LAYERS:
		assert_has(full, l, "intensidade 1 tem a camada %s" % l)
	assert_lt(zero.size(), full.size(), "a intensidade acrescenta camadas")
	var prev: PackedStringArray = PackedStringArray()
	for step: int in 11:
		var x: float = float(step) / 10.0
		d.call(&"set_intensity", x)
		var act: PackedStringArray = d.call(&"get_active_layers") as PackedStringArray
		var expect: PackedStringArray = PackedStringArray()
		for i: int in mini(layers.size(), th.size()):
			if th[i] <= x + 1e-6:
				expect.append(layers[i])
		assert_eq(act, expect, "camadas ativas = limiar <= intensidade, na ordem de layers (x=%.1f)" % x)
		for l: String in prev:
			assert_has(act, l, "subir a intensidade nunca tira camada")
		prev = act


func test_intensidade_limitada() -> void:
	var d: Node = director()
	if d == null:
		return
	d.call(&"set_intensity", 3.0)
	assert_almost_eq(float(d.call(&"get_intensity")), 1.0, 1e-9)
	d.call(&"set_intensity", -1.0)
	assert_almost_eq(float(d.call(&"get_intensity")), 0.0, 1e-9)


# --- voz do disparo inimigo ------------------------------------------------------

func test_disparo_inimigo_e_um_elemento_ritmico() -> void:
	var d: Node = director()
	var p: Resource = music_params()
	if d == null or p == null:
		return
	var voices: PackedStringArray = p.get("enemy_voices") as PackedStringArray
	if voices.is_empty():
		fail_test("sem enemy_voices")
		return
	d.call(&"reset")
	d.call(&"set_intensity", 0.0)
	var plain: PackedVector2Array = render_seconds(d, 0.5)
	d.call(&"reset")
	d.call(&"set_intensity", 0.0)
	var before: int = int(d.call(&"get_enemy_hit_count"))
	Log.clear_buffer()
	d.call(&"enemy_hit", voices[0], 0.0)
	assert_eq(int(d.call(&"get_enemy_hit_count")), before + 1, "enemy_hit conta um disparo")
	var logs: Array[Dictionary] = Log.find("music", "enemy_hit")
	assert_eq(logs.size(), 1, "enemy_hit loga music/enemy_hit")
	if logs.size() == 1:
		var data: Dictionary = logs[0]["data"] as Dictionary
		assert_eq(str(data.get("voice", "")), voices[0])
		assert_true(data.has("grid_t") and data.has("t"), "music/enemy_hit tem grid_t e t")
	var hit: PackedVector2Array = render_seconds(d, 0.5)
	var diff: float = 0.0
	for i: int in mini(plain.size(), hit.size()):
		diff += absf(plain[i].x - hit[i].x) + absf(plain[i].y - hit[i].y)
	assert_gt(diff, 0.1, "a voz de percussao do disparo e audivel nos primeiros 0,5 s")


# --- barramentos --------------------------------------------------------------

func test_barramentos_music_e_sfx() -> void:
	assert_true(ResourceLoader.exists("res://default_bus_layout.tres"), "contrato: falta res://default_bus_layout.tres")
	for bus: String in [BUS_MUSIC, BUS_SFX]:
		var idx: int = AudioServer.get_bus_index(bus)
		assert_gt(idx, 0, "barramento %s existe (alem do Master)" % bus)
		if idx > 0:
			assert_eq(str(AudioServer.get_bus_send(idx)), BUS_MASTER, "%s manda para o Master" % bus)


func test_vozes_do_sfx_no_barramento_sfx() -> void:
	var s: Node = get_tree().root.get_node_or_null(^"Sfx")
	if s == null:
		fail_test("contrato: autoload Sfx")
		return
	var n: int = 0
	for c: Node in s.get_children():
		if c is AudioStreamPlayer:
			assert_eq(str((c as AudioStreamPlayer).bus), BUS_SFX, "voz %s no barramento SFX" % c.name)
			n += 1
		elif c is AudioStreamPlayer3D:
			assert_eq(str((c as AudioStreamPlayer3D).bus), BUS_SFX, "voz %s no barramento SFX" % c.name)
			n += 1
	assert_gt(n, 0, "o Sfx tem vozes")


# --- apoio ------------------------------------------------------------------

## Corpo de `func name(` ate a proxima func de nivel zero.
static func _func_body(src: String, name: String) -> String:
	var start: int = src.find("func %s(" % name)
	if start < 0:
		return ""
	var next: int = src.find("\nfunc ", start + 1)
	var next_static: int = src.find("\nstatic func ", start + 1)
	if next < 0 or (next_static >= 0 and next_static < next):
		next = next_static
	return src.substr(start, (next - start) if next >= 0 else -1)
