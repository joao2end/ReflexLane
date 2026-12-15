extends "res://tests/_support/contract_test.gd"
## Apoio dos testes da D-080 (trilha gerada, inimigos no tempo). Contrato: tests/CONTRATO_musica.md.
## Tudo carregado por caminho/no: a falta de um arquivo vira "contrato: ..." e nao erro de parse.

const MUSIC_DATA: String = "res://data/musica.tres"
const MUSIC_PARAMS: String = "res://src/core/music_params.gd"
const BEAT_CLOCK: String = "res://src/core/beat_clock.gd"
const DIRECTOR_SCRIPT: String = "res://src/core/music_director.gd"
const AUDIO_SETTINGS: String = "res://src/core/audio_settings.gd"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const BUS_MUSIC: String = "Music"
const BUS_SFX: String = "SFX"
const BUS_MASTER: String = "Master"
const REQUIRED_LAYERS: PackedStringArray = ["kick", "hat", "bass", "pad"]


## Roda `on_frame` uma vez por passo de fisica, DEPOIS de todos os nos do jogo (prioridade alta):
## amostra exata por frame, sem depender da granularidade de wait_physics_frames.
class FrameProbe extends Node:
	var on_frame: Callable
	var frames: int = 0

	func _physics_process(_delta: float) -> void:
		frames += 1
		if on_frame.is_valid():
			on_frame.call()


const PROBE_PRIORITY: int = 100000


func probe(cb: Callable) -> FrameProbe:
	var p: FrameProbe = FrameProbe.new()
	p.process_physics_priority = PROBE_PRIORITY
	p.on_frame = cb
	add_child_autofree(p)
	return p


## Espera `n` passos de fisica contados pela sonda.
func run_frames(p: FrameProbe, n: int) -> void:
	var target: int = p.frames + n
	await wait_until(func() -> bool: return p.frames >= target, float(n) / _tps() * 4.0 + 2.0)


func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func frame_s() -> float:
	return 1.0 / _tps()


## Os dados da trilha (MusicParams), ou null com falha de contrato.
func music_params() -> Resource:
	if need_script(MUSIC_PARAMS) == null:
		return null
	if not ResourceLoader.exists(MUSIC_DATA):
		fail_test("contrato: falta %s (MusicParams)" % MUSIC_DATA)
		return null
	var r: Resource = load(MUSIC_DATA) as Resource
	if r == null or r.get_script() == null or (r.get_script() as Script).resource_path != MUSIC_PARAMS:
		fail_test("contrato: %s precisa ser um recurso do script %s" % [MUSIC_DATA, MUSIC_PARAMS])
		return null
	return r


## Segundos de um passo da grade de ataques, lidos dos dados (60 / bpm / attack_subdivision).
func grid_from_data() -> float:
	var p: Resource = music_params()
	if p == null or not need_prop(p, "bpm") or not need_prop(p, "attack_subdivision"):
		return NAN
	var sub: int = int(p.get("attack_subdivision"))
	if sub <= 0:
		fail_test("attack_subdivision precisa ser positivo")
		return NAN
	return 60.0 / float(p.get("bpm")) / float(sub)


## Distancia (s) de t ate o ponto k*grid mais proximo.
static func grid_distance(t: float, grid: float) -> float:
	var k: float = roundf(t / grid)
	return absf(t - k * grid)


## O autoload MusicDirector (no /root/MusicDirector) com a API minima.
func director() -> Node:
	var setting: String = str(ProjectSettings.get_setting("autoload/MusicDirector", ""))
	if setting.trim_prefix("*") != DIRECTOR_SCRIPT:
		fail_test("contrato: falta o autoload MusicDirector = *%s em project.godot (achei '%s')" % [DIRECTOR_SCRIPT, setting])
		return null
	var n: Node = get_tree().root.get_node_or_null(^"MusicDirector")
	if n == null:
		fail_test("contrato: autoload MusicDirector nao esta em /root/MusicDirector")
		return null
	for meth: String in ["get_params", "get_player", "render_block", "reset", "get_song_time",
			"set_intensity", "get_intensity", "get_active_layers", "enemy_hit", "get_enemy_hit_count",
			"follow_match_time", "get_match_time"]:
		if not need_method(n, meth):
			return null
	return n


func max_block(d: Node) -> int:
	var cm: Dictionary = (d.get_script() as GDScript).get_script_constant_map()
	if not cm.has("MAX_BLOCK_FRAMES"):
		fail_test("contrato: MusicDirector precisa de const MAX_BLOCK_FRAMES")
		return 0
	return int(cm["MAX_BLOCK_FRAMES"])


## Gera `seconds` de musica (copia das amostras) em blocos de MAX_BLOCK_FRAMES.
func render_seconds(d: Node, seconds: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var p: Resource = d.call(&"get_params") as Resource
	var block: int = max_block(d)
	if p == null or block <= 0:
		fail_test("contrato: get_params()/MAX_BLOCK_FRAMES invalidos")
		return out
	var total: int = int(float(p.get("mix_rate")) * seconds)
	while out.size() < total:
		var n: int = mini(block, total - out.size())
		var buf: PackedVector2Array = d.call(&"render_block", n) as PackedVector2Array
		if buf.size() < n:
			fail_test("render_block(%d) devolveu so %d quadros" % [n, buf.size()])
			return out
		for i: int in n:
			out.append(buf[i])
	return out


static func rms(s: PackedVector2Array) -> float:
	if s.is_empty():
		return 0.0
	var acc: float = 0.0
	for v: Vector2 in s:
		acc += v.x * v.x + v.y * v.y
	return sqrt(acc / float(s.size() * 2))


## Instancia um modo (scenario_setup antes de entrar na arvore) com get_beat_clock/get_music_time.
func spawn_music_mode(path: String, cfg: Dictionary) -> Node:
	var m: Node = spawn_mode(path, cfg)
	if m == null:
		return null
	if not need_method(m, "get_beat_clock") or not need_method(m, "get_music_time"):
		return null
	return m


## Le o tempo do grid do relogio do modo e confere com os dados.
## D-124: com a playlist tocando, o relogio do modo e o da faixa atual (bpm da faixa,
## subdivisao de musica.tres); sem playlist (sintetizador de reserva), o de musica.tres.
func mode_grid(m: Node) -> float:
	var bc: Object = m.call(&"get_beat_clock") as Object
	if bc == null or not need_method(bc, "grid_seconds"):
		fail_test("contrato: get_beat_clock() precisa devolver um BeatClock")
		return NAN
	var g: float = float(bc.call(&"grid_seconds"))
	var expect: float = grid_from_data()
	var d: Node = director()
	if d != null and d.has_method(&"is_playlist_active") and bool(d.call(&"is_playlist_active")):
		var cur: Object = d.call(&"get_current_track") as Object
		var p: Resource = music_params()
		if cur != null and p != null:
			expect = 60.0 / float(cur.get("bpm")) / float(p.get("attack_subdivision"))
	assert_almost_eq(g, expect, 1e-6, "o BeatClock do modo usa o bpm da faixa tocando (ou o de musica.tres sem playlist) e a attack_subdivision de musica.tres")
	return g


## D-124: devolve o MusicDirector global ao estado neutro (sem relogio injetado, sem playlist
## tocando, sem abaixar). Chamado pelos after_each dos testes que mexem na musica.
func reset_music_state() -> void:
	var d: Node = get_tree().root.get_node_or_null(^"MusicDirector")
	if d == null:
		return
	if d.has_method(&"set_track_time_provider"):
		d.call(&"set_track_time_provider", Callable())
	if d.has_method(&"stop_playlist"):
		d.call(&"stop_playlist")
	if d.has_method(&"set_duck_db"):
		d.call(&"set_duck_db", 0.0)
