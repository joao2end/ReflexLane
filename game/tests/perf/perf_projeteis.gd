extends Node
## Cenario de perf do D-073 (projeteis com nucleo emissivo, rastro e impacto). NAO e teste
## GUT (nao comeca com test_): renderiza de verdade numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name projeteis -Scene res://tests/perf/perf_projeteis.tscn -Seconds 12
## Passa com "PERF OK" (scripts/perf-budget.json: FPS medio, p99, frame maximo <= 33 ms,
## draw calls). Modo Reflexo (ouro, disparo manual): a cada FIRE_EVERY s um projetil de um
## tipo (skillshot, leque, orbe, bolha, em rodizio) sai de um ponto da borda e passa pela
## heroina; varios voam ao mesmo tempo e os acertos mostram impactos (max_hits alto, sem
## cartas). O primeiro disparo sai dentro da janela medida (depois de 2 s de aquecimento),
## entao um shader compilado no primeiro uso aparece como PERF_SPIKE.
## Conferencias junto: perf_wave_partida.tscn (tiros das torres) e perf_efeitos_kiting.tscn.

const FIRST_AT: float = 2.5
const FIRE_EVERY: float = 0.3
const RADIUS: float = 9.0
const OVERSHOOT: float = 4.0
const TYPES: PackedStringArray = ["skillshot", "leque", "orbe", "bolha"]
const ANGLES: int = 7
const SPIKE_MS: float = 16.0

var _mode: Node
var _t: float = 0.0
var _next: float = FIRST_AT
var _i: int = 0
var _first: bool = true


func _ready() -> void:
	ProgressStore.set_default_path("user://perf_projeteis.json")  # nunca o save real
	_mode = Flow.build_mode("reflexo", "ouro", {
		"spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 100000, "augments": "off",
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)


func _process(delta: float) -> void:
	_t += delta
	var ms: float = delta * 1000.0
	if ms > SPIKE_MS and _t > FIRST_AT:
		print("PERF_SPIKE t=%.2f ms=%.1f disparos=%d" % [_t, ms, _i])
	if _t < _next:
		return
	_next += FIRE_EVERY
	var p: Node3D = _mode.call(&"get_player") as Node3D
	var at: Vector3 = p.global_position
	var a: float = TAU * float(_i % ANGLES) / float(ANGLES)
	var from: Vector3 = at + Vector3(cos(a), 0.0, sin(a)) * RADIUS
	var to: Vector3 = at + (at - from).normalized() * OVERSHOOT
	var type: String = TYPES[_i % TYPES.size()]
	_mode.call(&"fire_skill", type, from, to)
	if _first:
		print("PERF_MARK t=%.2f primeiro disparo" % _t)
		_first = false
	_i += 1
