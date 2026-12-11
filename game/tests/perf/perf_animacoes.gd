extends Node
## Cenario de perf do D-072 (animacoes mais detalhadas: blend, preparacao/recuo, reacao ao
## dano, morte, variacao de parado, poeira nos passos e brilho das habilidades). NAO e teste
## GUT (nao comeca com test_): renderiza de verdade numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name animacoes -Scene res://tests/perf/perf_animacoes.tscn -Seconds 12
## Passa com "PERF OK" (scripts/perf-budget.json). Partida de Controle de Wave (ouro) com as
## waves normais e, em SWARM_AT, mais minions dos dois times no meio da lane ate pelo menos
## MIN_UNITS unidades animadas vivas (a cena de stress de 25 unidades do docs/performance.md):
## andam, atacam, levam dano (reacao) e morrem (death). A heroina anda em zigue-zague o tempo
## todo (poeira) e lanca W e Curar em rodizio (brilho). Tudo dentro da janela medida (apos 2 s).
## A medicao de referencia antes do D-072 esta em tests/CONTRATO_animacoes.md.

const FIRST_WAVE_DELAY: float = 2.5
const SWARM_AT: float = 3.0
const MIN_UNITS: int = 25
const SWARM_SPACING: float = 0.9
const MOVE_EVERY: float = 1.2
const CAST_EVERY: float = 2.0
const ZIG: float = 3.0
const SPIKE_MS: float = 16.0

var _mode: Node
var _t: float = 0.0
var _swarmed: bool = false
var _next_move: float = 2.2
var _next_cast: float = 2.4
var _moves: int = 0
var _casts: int = 0
var _home: Vector3 = Vector3.ZERO


func _ready() -> void:
	ProgressStore.set_default_path("user://perf_animacoes.json")  # nunca o save real
	_mode = Flow.build_mode("wave", "ouro", {"first_wave_delay": FIRST_WAVE_DELAY, "hold_seconds": 999.0})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)


func _units() -> int:
	return (_mode.call(&"get_minions", "ally") as Array).size() + (_mode.call(&"get_minions", "enemy") as Array).size()


func _process(delta: float) -> void:
	_t += delta
	var ms: float = delta * 1000.0
	if ms > SPIKE_MS and _t > 2.0:
		print("PERF_SPIKE t=%.2f ms=%.1f unidades=%d" % [_t, ms, _units()])
	var p: Node3D = _mode.call(&"get_player") as Node3D
	if p == null:
		return
	if not _swarmed and _t >= SWARM_AT:
		_swarmed = true
		_swarm()
	if _t >= _next_move:
		_next_move += MOVE_EVERY
		if _moves == 0:
			_home = p.global_position
		var side: float = ZIG if _moves % 2 == 0 else -ZIG
		p.call(&"command_move", _home + Vector3(side, 0.0, side * 0.5))
		_moves += 1
	if _t >= _next_cast:
		_next_cast += CAST_EVERY
		p.call(&"reset_kit")
		if _casts % 2 == 0:
			p.call(&"cast_w")
		else:
			p.call(&"cast_heal")
		_casts += 1


func _swarm() -> void:
	var towers: Array = _mode.call(&"get_towers") as Array
	var a: Vector3 = (towers[0] as Node3D).global_position
	var b: Vector3 = (towers[1] as Node3D).global_position
	var mid: Vector3 = (a + b) * 0.5
	var dir: Vector3 = (b - a).normalized()
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
	var i: int = 0
	while _units() < MIN_UNITS and i < MIN_UNITS * 2:
		var row: float = float(i / 4) * SWARM_SPACING
		var col: float = (float(i % 4) - 1.5) * SWARM_SPACING
		_mode.call(&"spawn_minion", "ally", mid - dir * (2.0 + row) + side * col)
		_mode.call(&"spawn_minion", "enemy", mid + dir * (2.0 + row) + side * col)
		i += 1
	print("PERF_MARK t=%.2f enxame unidades=%d" % [_t, _units()])
