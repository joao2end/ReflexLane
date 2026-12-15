extends "res://tests/_support/musica.gd"
## Apoio dos testes da D-124 (playlist). Contrato: tests/CONTRATO_playlist_d124.md.
## Tudo carregado por caminho/no, por chamada dinamica: a falta de um arquivo vira
## "contrato: ..." e nao erro de parse.

const PLAYLIST_DATA: String = "res://data/playlist.tres"
const PLAYLIST_SCRIPT: String = "res://src/core/playlist.gd"
const TRACK_SCRIPT: String = "res://src/core/playlist_track.gd"
const ORDER_SCRIPT: String = "res://src/core/playlist_order.gd"
const CREDITS_MD: String = "res://assets/musica/CREDITOS.md"
const MUSIC_DIR: String = "res://assets/musica/playlist/"
const OPCOES: String = "res://src/ui/opcoes.tscn"
const README: String = "res://../README.md"
const FRAME: float = 1.0 / 60.0
## Faixas usadas quando o teste precisa de bpm/offset conhecidos.
const TRACK_A: String = "subspace"
const TRACK_B: String = "inevitable"
const MOONLIGHT: String = "cyberpunk-moonlight-sonata"
const EXPECTED_IDS: PackedStringArray = ["cyberpunk-moonlight-sonata", "subspace", "inevitable",
	"the-final-frontier", "cruise", "epic-journey", "classic-modern", "menu-theme-2"]
const DIRECTOR_API: PackedStringArray = ["get_playlist", "set_playlist", "set_shuffle_seed",
	"play_playlist", "play_menu_track", "play_track", "stop_playlist", "is_playlist_active",
	"is_synth_audible", "get_current_track_id", "get_current_track", "get_incoming_track_id",
	"get_current_player", "get_playlist_players", "get_track_length", "advance", "get_track_time",
	"set_track_time_provider", "get_beat_clock", "is_crossfading", "get_crossfade_progress",
	"set_duck_db", "get_duck_db", "get_music_db"]

## Relogio injetado nos testes: tempo "dentro do arquivo" de cada faixa (ver contrato, secao 4).
var t_a: float = 0.0
var t_b: float = 0.0
var t_value: float = 0.0


func after_each() -> void:
	super.after_each()
	reset_music_state()
	var d: Node = get_tree().root.get_node_or_null(^"MusicDirector")
	if d != null and d.has_method(&"set_playlist") and ResourceLoader.exists(PLAYLIST_DATA):
		d.call(&"set_playlist", load(PLAYLIST_DATA))


func playlist() -> Resource:
	if need_script(PLAYLIST_SCRIPT) == null or need_script(TRACK_SCRIPT) == null:
		return null
	if not ResourceLoader.exists(PLAYLIST_DATA):
		fail_test("contrato: falta %s (Playlist)" % PLAYLIST_DATA)
		return null
	var r: Resource = load(PLAYLIST_DATA) as Resource
	if r == null or r.get_script() == null or (r.get_script() as Script).resource_path != PLAYLIST_SCRIPT:
		fail_test("contrato: %s precisa ser um recurso do script %s" % [PLAYLIST_DATA, PLAYLIST_SCRIPT])
		return null
	for f: String in ["tracks", "crossfade_seconds", "volume_db", "menu_track_id"]:
		if not need_prop(r, f):
			return null
	return r


func track_of(id: String) -> Object:
	var p: Resource = playlist()
	if p == null:
		return null
	for t: Variant in p.get("tracks") as Array:
		if t != null and str((t as Object).get("id")) == id:
			return t as Object
	fail_test("contrato: playlist.tres sem a faixa '%s'" % id)
	return null


## O MusicDirector com a API da D-124.
func dj() -> Node:
	var d: Node = director()
	if d == null:
		return null
	for meth: String in DIRECTOR_API:
		if not need_method(d, meth):
			return null
	return d


## Liga o relogio injetado: o diretor le o tempo da faixa de t_value.
func use_value_clock(d: Node) -> void:
	d.call(&"set_track_time_provider", func() -> float: return t_value)


## Liga o relogio de dois arquivos: devolve o tempo da faixa que e a atual no diretor.
func use_ab_clock(d: Node, id_a: String) -> void:
	d.call(&"set_track_time_provider", func() -> float:
		return t_a if str(d.call(&"get_current_track_id")) == id_a else t_b)


## Linhas da tabela do CREDITOS.md: nome do arquivo sem extensao -> celulas (sem espacos nas pontas).
func credits_rows() -> Dictionary:
	var out: Dictionary = {}
	if not FileAccess.file_exists(CREDITS_MD):
		fail_test("contrato: falta %s" % CREDITS_MD)
		return out
	for line: String in FileAccess.get_file_as_string(CREDITS_MD).split("\n"):
		if not line.begins_with("| playlist/"):
			continue
		var cells: PackedStringArray = line.split("|")
		var cl: Array[String] = []
		for i: int in range(1, cells.size() - 1):
			cl.append(cells[i].strip_edges())
		var base: String = cl[0].get_file().get_basename()
		out[base] = cl
	return out


## Corpo de `func name(` ate a proxima func de nivel zero.
static func func_body(src: String, name: String) -> String:
	var start: int = src.find("func %s(" % name)
	if start < 0:
		return ""
	var next: int = src.find("\nfunc ", start + 1)
	var next_static: int = src.find("\nstatic func ", start + 1)
	if next < 0 or (next_static >= 0 and next_static < next):
		next = next_static
	return src.substr(start, (next - start) if next >= 0 else -1)
