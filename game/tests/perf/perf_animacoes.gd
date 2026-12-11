extends Node
## Cenario de perf do D-072 (animacoes mais detalhadas: blend, preparacao/recuo, reacao ao
## dano, morte, variacao de parado, poeira nos passos e brilho das habilidades). NAO e teste
## GUT (nao comeca com test_): renderiza de verdade numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name animacoes -Scene res://tests/perf/perf_animacoes.tscn -Seconds 12
## Passa com "PERF OK" (scripts/perf-budget.json). Modo Kiting (ouro; D-077: so Kiting e
## Reflexo) com ENEMIES inimigos animados (Imp; 1 em cada SHOOTER_EVERY e atirador) num anel em
## volta da heroina: a cena de stress de 25 unidades do docs/performance.md. Eles perseguem,
## preparam e golpeiam (a heroina fica invulneravel, entao o acerto nao reinicia a fase), levam
## dano (reacao) e morrem (death). A heroina anda em zigue-zague (poeira), ataca o inimigo
## mais perto e lanca W e Curar em rodizio (brilho). Tudo dentro da janela medida (apos 2 s).
## A medicao de referencia antes do D-072 esta em tests/CONTRATO_animacoes.md.

const ENEMIES: int = 25
const SHOOTER_EVERY: int = 5
const RING_RADIUS: float = 11.0
const INVULNERABLE_SECONDS: float = 999.0
const MOVE_EVERY: float = 1.2
const ATTACK_EVERY: float = 3.0
const CAST_EVERY: float = 2.0
const ZIG: float = 3.0
const SPIKE_MS: float = 16.0

var _mode: Node
var _t: float = 0.0
var _next_move: float = 2.2
var _next_attack: float = 3.1
var _next_cast: float = 2.4
var _moves: int = 0
var _casts: int = 0


func _ready() -> void:
	ProgressStore.set_default_path("user://perf_animacoes.json")  # nunca o save real
	var list: Array = []
	for i: int in ENEMIES:
		var a: float = TAU * float(i) / float(ENEMIES)
		var pos: Array = [cos(a) * RING_RADIUS, 0.0, sin(a) * RING_RADIUS]
		list.append({"pos": pos, "type": "ranged" if i % SHOOTER_EVERY == 0 else "melee"})
	_mode = Flow.build_mode("kiting", "ouro", {"player_pos": [0, 0, 0], "enemies": list})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	print("PERF_MARK inimigos=%d" % (_mode.call(&"get_enemies") as Array).size())


func _process(delta: float) -> void:
	_t += delta
	var p: Node3D = _mode.call(&"get_player") as Node3D
	if p == null:
		return
	p.call(&"grant_invulnerability", INVULNERABLE_SECONDS)
	var ms: float = delta * 1000.0
	if ms > SPIKE_MS and _t > 2.0:
		print("PERF_SPIKE t=%.2f ms=%.1f inimigos=%d" % [_t, ms, (_mode.call(&"get_enemies") as Array).size()])
	if _t >= _next_move:
		_next_move += MOVE_EVERY
		var side: float = ZIG if _moves % 2 == 0 else -ZIG
		p.call(&"command_move", Vector3(side, 0.0, side * 0.5))
		_moves += 1
	if _t >= _next_attack:
		_next_attack += ATTACK_EVERY
		var best: Node3D = null
		for e: Variant in _mode.call(&"get_enemies") as Array:
			var n: Node3D = e as Node3D
			if best == null or n.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
				best = n
		if best != null:
			p.call(&"command_attack", best)
	if _t >= _next_cast:
		_next_cast += CAST_EVERY
		p.call(&"reset_kit")
		if _casts % 2 == 0:
			p.call(&"cast_w")
		else:
			p.call(&"cast_heal")
		_casts += 1
