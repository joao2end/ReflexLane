extends Node
## Cenario de perf do mapa do Kiting (D-070/D-074, D-002). NAO e teste GUT: roda
## renderizando de verdade, numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15
## Fase 5 (5 inimigos perseguindo), heroina invulneravel atravessando o mapa de canto a
## canto (a camera segue), para medir o terreno inteiro passando pela tela. Os limites
## sao os de scripts/perf-budget.json. Contrato: tests/CONTRATO_mapa_kiting.md.

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"elo": "bronze", "phase": 5, "player_pos": [0, 0, 0]}
## D-115 (mundo aberto ~250 m, blocos ativos): pernas de ~37 m (cruzam blocos) e 12 s cada.
const ROUTE_FRACTION: float = 0.3
const LEG_SECONDS: float = 12.0
const SEARCH_STEP: float = 1.0
const SEARCH_RADIUS: int = 8

var _mode: Node
var _route: Array[Vector3] = []
var _t: float = 0.0
var _leg: int = -1


func _ready() -> void:
	var packed: PackedScene = load(MODE) as PackedScene
	_mode = packed.instantiate()
	_mode.call(&"scenario_setup", SETUP)
	if "auto_navigate" in _mode:
		_mode.set("auto_navigate", false)
	add_child(_mode)
	var player: Node = _mode.call(&"get_player")
	player.call(&"grant_invulnerability", 3600.0)
	if not _mode.has_method("get_map_bounds"):
		return
	var b: Rect2 = _mode.call(&"get_map_bounds")
	var c: Vector2 = b.get_center()
	var h: Vector2 = b.size * 0.5 * ROUTE_FRACTION
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0)]:
		var p: Variant = _walkable_near(Vector3(c.x + s.x * h.x, 0.0, c.y + s.y * h.y))
		if p != null:
			_route.append(p)


func _walkable_near(q: Vector3) -> Variant:
	for r: int in SEARCH_RADIUS:
		for i: int in range(-r, r + 1):
			for j: int in range(-r, r + 1):
				var x: float = q.x + float(i) * SEARCH_STEP
				var z: float = q.z + float(j) * SEARCH_STEP
				if bool(_mode.call(&"is_walkable", x, z)):
					return Vector3(x, 0.0, z)
	return null


func _process(delta: float) -> void:
	if _route.is_empty():
		return
	_t += delta
	var leg: int = int(_t / LEG_SECONDS) % _route.size()
	if leg != _leg:
		_leg = leg
		(_mode.call(&"get_player") as Node).call(&"command_move", _route[leg])
