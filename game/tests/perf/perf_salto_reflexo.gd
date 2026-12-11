extends Node
## Cenario de perf da D-091 (salto da rampa sem travada). NAO e teste GUT (nao comeca com
## test_): renderiza de verdade numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name salto_reflexo -Scene res://tests/perf/perf_salto_reflexo.tscn -Seconds 15
## Reflexo com a estrada "manual" a velocidade fixa: a cada ciclo nasce uma rampa adiante da
## heroina e ela sobe a rampa andando contra a estrada, salta, pousa e volta. O primeiro salto
## e o que importa (primeira vez que algo do salto e desenhado). Imprime PERF_SALTO com o
## maior quadro desenhado nos quadros logo depois de cada decolagem e a mediana geral.
## Precisa continuar PERF OK (frame_ms_max <= 33 ms) e o pico do salto perto da mediana.
## Contrato: tests/CONTRATO_terreno_reflexo.md, secao D-091.

const SETTINGS: String = "res://src/core/graphics_settings.gd"
const GFX_FILE: String = "user://perf_graficos.cfg"
const PROGRESS_FILE: String = "user://preview_progresso.json"
const ELO: String = "ouro"
const ROAD_SPEED: float = 3.0
const CYCLE_SECONDS: float = 7.0
## s (ao longo da estrada) de onde ela parte, do centro da rampa nova e do alvo da subida.
const START_S: float = 8.0
const RAMP_S: float = -2.0
const TARGET_S: float = -14.0
const WATCH_FRAMES: int = 10

var _mode: Node
var _player: Node3D
var _left: float = 0.5
var _up: bool = false
var _was_air: bool = false
var _last_us: int = 0
var _frames: PackedFloat32Array = []
var _watch: int = 0
var _jump_max: float = 0.0
var _jumps: int = 0


func _ready() -> void:
	if FileAccess.file_exists(GFX_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GFX_FILE))
	if ResourceLoader.exists(SETTINGS):
		(load(SETTINGS) as GDScript).call(&"set_default_path", GFX_FILE)
	ProgressStore.set_default_path(PROGRESS_FILE)  # nunca o save real
	_mode = Flow.build_mode("reflexo", ELO, {
		"terrain": "manual", "road_speed": ROAD_SPEED, "spawn": "manual", "augments": "off",
		"max_hits": 100000, "player_pos": [0, 0, START_S],
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D


func _at(s: float) -> Vector3:
	var d: Vector3 = _mode.call(&"get_road_direction") as Vector3
	return d * s


func _physics_process(delta: float) -> void:
	if _mode == null or _player == null:
		return
	_left -= delta
	if _left > 0.0:
		return
	_left = CYCLE_SECONDS * 0.5
	_up = not _up
	if _up:
		_mode.call(&"add_terrain", "rampa", _at(RAMP_S))
		_player.call(&"command_move", _at(TARGET_S))
	else:
		_player.call(&"command_move", _at(START_S))


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _last_us > 0:
		var ms: float = float(now - _last_us) / 1000.0
		_frames.append(ms)
		if _watch > 0:
			_jump_max = maxf(_jump_max, ms)
			_watch -= 1
			if _watch == 0:
				_jumps += 1
				print("PERF_SALTO jump=%d max_ms=%.2f median_ms=%.2f" % [_jumps, _jump_max, _median()])
	_last_us = now
	if _player == null:
		return
	var air: bool = bool(_player.call(&"is_airborne"))
	if air and not _was_air:
		_watch = WATCH_FRAMES
		_jump_max = 0.0
	_was_air = air


func _median() -> float:
	if _frames.is_empty():
		return 0.0
	var a: PackedFloat32Array = _frames.duplicate()
	a.sort()
	return a[a.size() / 2]
