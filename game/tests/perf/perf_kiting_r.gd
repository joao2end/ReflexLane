extends Node
## Cenario de perf do bug 2 (R trava o jogo). NAO e teste GUT (nao comeca com test_):
## roda renderizando de verdade, numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name kiting_r -Scene res://tests/perf/perf_kiting_r.tscn -Seconds 8
## O PerfProbe mede todos os frames depois do aquecimento (2 s) e o perf.ps1 compara
## frame_ms_max com scripts/perf-budget.json (33 ms, docs/performance.md).
## Linha do tempo (segundos desde o inicio): 3.0 aperta R; 4.0 aperta Q (invisivel, pois
## o R esta ativo); 6.0 aperta D (Flash); 7.0 aperta F (Curar). Os primeiros usos de cada
## efeito acontecem dentro da janela medida: um engasgo de compilacao de shader/pipeline
## no primeiro uso estoura o frame_ms_max.

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {
	"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true,
}
## [segundo, tecla]
const TIMELINE: Array = [[3.0, KEY_R], [4.0, KEY_Q], [6.0, KEY_D], [7.0, KEY_F]]

var _t: float = 0.0
var _next: int = 0
var _release: Array[Key] = []


func _ready() -> void:
	var packed: PackedScene = load(MODE) as PackedScene
	var mode: Node = packed.instantiate()
	mode.call(&"scenario_setup", SETUP)
	add_child(mode)


func _process(delta: float) -> void:
	for k: Key in _release:
		_send(k, false)
	_release.clear()
	_t += delta
	while _next < TIMELINE.size() and _t >= float(TIMELINE[_next][0]):
		var key: Key = TIMELINE[_next][1]
		var t0: int = Time.get_ticks_usec()
		_send(key, true)
		Log.event("perf", "key", {"key": OS.get_keycode_string(key), "t": _t, "input_ms": float(Time.get_ticks_usec() - t0) / 1000.0})
		_release.append(key)
		_next += 1


func _send(key: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)
