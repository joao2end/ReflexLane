extends Node
## Cenario de perf da D-085 (estrada do Reflexo; antes D-079). NAO e teste GUT (nao comeca com
## test_): renderiza de verdade numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name terreno_reflexo -Scene res://tests/perf/perf_terreno_reflexo.tscn -Seconds 15
## Reflexo em desafiante (estrada mais rapida, mais elementos), terreno "auto" com turnos
## curtos (agenda acelerando), perigos automaticos e a heroina andando pela arena (pisos,
## barreiras empurrando, saltos nas rampas). Efeitos graficos todos ligados (arquivo proprio, como perf_efeitos.gd).
## Contrato: tests/CONTRATO_terreno_reflexo.md.

const SETTINGS: String = "res://src/core/graphics_settings.gd"
const GFX_FILE: String = "user://perf_graficos.cfg"
const PROGRESS_FILE: String = "user://preview_progresso.json"
const ELO: String = "desafiante"
const ROUND_SECONDS: float = 4.0
const SEED: int = 5
const MAX_HITS: int = 100000
const STEP_SECONDS: float = 2.5
const ROUTE: Array[Vector3] = [
	Vector3(-12, 0, -12), Vector3(12, 0, -12), Vector3(12, 0, 12), Vector3(-12, 0, 12), Vector3(0, 0, 0),
]

var _mode: Node
var _left: float = 0.0
var _i: int = 0


func _ready() -> void:
	if FileAccess.file_exists(GFX_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GFX_FILE))
	if ResourceLoader.exists(SETTINGS):
		(load(SETTINGS) as GDScript).call(&"set_default_path", GFX_FILE)
	ProgressStore.set_default_path(PROGRESS_FILE)  # nunca o save real
	_mode = Flow.build_mode("reflexo", ELO, {
		"terrain": "auto", "round_seconds": ROUND_SECONDS, "augments": "off", "max_hits": MAX_HITS, "seed": SEED,
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	var setting: String = str(_mode.call(&"get_terrain_setting")) if _mode.has_method(&"get_terrain_setting") else "?"
	print("PERF_TERRENO terrain=", setting)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0 or _mode == null:
		return
	_left = STEP_SECONDS
	var p: Node = _mode.call(&"get_player") as Node
	if p != null:
		p.call(&"command_move", ROUTE[_i % ROUTE.size()])
	_i += 1
