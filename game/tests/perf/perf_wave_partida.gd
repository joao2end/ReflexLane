extends Node
## Cenario de perf de uma partida curta de Controle de Wave, do primeiro spawn ao fim
## (tests/CONTRATO_preaquecimento.md). NAO e teste GUT (nao comeca com test_): roda
## renderizando de verdade, numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name wave_partida -Scene res://tests/perf/perf_wave_partida.tscn -Seconds 10
## O PerfProbe mede todos os frames depois do aquecimento (2 s) e o perf.ps1 compara
## frame_ms_max com scripts/perf-budget.json (33 ms, docs/performance.md).
## Linha do tempo (segundos desde o inicio), toda dentro da janela medida (2 s a 12 s):
##   3.0   primeira wave dos dois times (primeira instancia de Puglin, aneis de time,
##         barras de vida);
##   5.0   oito aliados aparecem dentro do alcance da torre inimiga: primeiro tiro de torre
##         (primeiro projetil, ~5,0 s), primeira morte (animacao de morte, ~7,0 s) e o
##         objetivo "recall" cumprido 3 s depois, que FECHA A PARTIDA e abre a tela de
##         resultado (~8,0 s).
## Medido em 2026-12-10 (RTX 3060): spawn, tiro e morte ficam em ~2 ms; o unico frame
## acima do orcamento e o seguinte ao fim da partida (41-64 ms), por causa do
## load("res://src/ui/resultado.tscn") no meio do jogo (~34 ms so no load).
## Todo frame acima de SPIKE_MS vira uma linha "PERF_SPIKE" (t, frame, ms e o que mudou
## desde o frame anterior); a primeira vez de cada evento vira "PERF_MARK". Assim o log
## mostra QUANDO o engasgo acontece.

const FIRST_WAVE_DELAY: float = 3.0
const PUSH_AT: float = 5.0
const PUSH_ALLIES: int = 8
const PUSH_BEHIND_TOWER: float = 5.0
const PUSH_ROW_SPACING: float = 0.8
const PUSH_SIDE_OFFSET: float = 0.6
const SPIKE_MS: float = 16.0

var _mode: Node
var _t: float = 0.0
var _frame: int = 0
var _pushed: bool = false
var _last: Dictionary = {}
var _marked: Dictionary = {}


func _ready() -> void:
	ProgressStore.set_default_path("user://perf_wave_partida.json")  # nunca o save real
	_mode = Flow.build_mode("wave", "ouro", {"objective": "recall", "first_wave_delay": FIRST_WAVE_DELAY})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	_last = _state()


func _process(delta: float) -> void:
	_t += delta
	_frame += 1
	var now: Dictionary = _state()
	var what: PackedStringArray = PackedStringArray()
	for k: String in now:
		if now[k] != _last[k]:
			what.append("%s %s->%s" % [k, _last[k], now[k]])
			if not _marked.has(k):
				_marked[k] = true
				print("PERF_MARK t=%.3f frame=%d first %s %s->%s" % [_t, _frame, k, _last[k], now[k]])
	var ms: float = delta * 1000.0
	if ms > SPIKE_MS:
		print("PERF_SPIKE t=%.3f frame=%d ms=%.2f changed=[%s]" % [_t, _frame, ms, ", ".join(what)])
		Log.event("perf", "spike", {"t": _t, "frame": _frame, "ms": ms, "changed": what})
	_last = now
	if not _pushed and _t >= PUSH_AT:
		_pushed = true
		_push_allies()


func _push_allies() -> void:
	var towers: Array = _mode.call(&"get_towers") as Array
	var enemy_tower: Vector3 = (towers[1] as Node3D).global_position
	for i: int in PUSH_ALLIES:
		var side: float = PUSH_SIDE_OFFSET if i % 2 == 0 else -PUSH_SIDE_OFFSET
		var offset: Vector3 = Vector3(-PUSH_BEHIND_TOWER - PUSH_ROW_SPACING * float(i / 2), 0.0, side)
		_mode.call(&"spawn_minion", "ally", enemy_tower + offset)
	print("PERF_MARK t=%.3f frame=%d push_allies" % [_t, _frame])


func _state() -> Dictionary:
	var allies: Array = _mode.call(&"get_minions", "ally") as Array
	var enemies: Array = _mode.call(&"get_minions", "enemy") as Array
	var shots: Array = _mode.call(&"get_projectiles") as Array
	var dying: Node = _mode.get_node_or_null(^"Dying")
	return {
		"allies": allies.size(), "enemies": enemies.size(), "shots": shots.size(),
		"dying": dying.get_child_count() if dying != null else 0,
		"over": bool(_mode.call(&"is_match_over")),
	}
