extends Node3D
## Kiting mode (D-006): survive enemies that chase you, phase n has n enemies.
## scenario_setup keys: elo, phase, player_pos [x,y,z], enemies [[x,y,z], ...].

const DEFAULT_ELO: String = "bronze"
const ENEMY_SPAWN_RADIUS: float = 8.0
## Pause between clearing a phase and spawning the next one.
const PHASE_BREAK_SECONDS: float = 1.0
const ARENA_SIZE: Vector2 = Vector2(30.0, 30.0)
const CAMERA_ORTHO_SIZE: float = 24.0

var _elo: String = DEFAULT_ELO
var _start_phase: int = 1
var _player_start: Vector3 = Vector3.ZERO
var _custom_enemy_positions: Array[Vector3] = []
var _params: EloParams
var _run: KitingRun
var _enemies: Array[Unit] = []
var _break_left: float = -1.0
var _hud: Label

@onready var _player: Player = $Player
@onready var _enemies_root: Node3D = $Enemies


func scenario_setup(cfg: Dictionary) -> void:
	_elo = str(cfg.get("elo", DEFAULT_ELO))
	_start_phase = int(cfg.get("phase", 1))
	_player_start = Arena.to_vec3(cfg.get("player_pos", null), Vector3.ZERO)
	var list: Variant = cfg.get("enemies", [])
	if list is Array:
		for v: Variant in list:
			_custom_enemy_positions.append(Arena.to_vec3(v))


func _ready() -> void:
	_params = Difficulty.params(_elo)
	if _params == null:
		push_warning("kiting: unknown elo '%s', using %s" % [_elo, DEFAULT_ELO])
		_elo = DEFAULT_ELO
		_params = Difficulty.params(_elo)
	Arena.build(self, Vector3.ZERO, ARENA_SIZE, CAMERA_ORTHO_SIZE)
	_hud = Arena.build_hud(self)
	_run = KitingRun.new(_elo, _start_phase)
	_run.ended.connect(_on_run_ended)
	_player.position = _player_start
	_player.configure(_params)
	_player.targets = _enemies
	_player.hit_taken.connect(_on_player_hit)
	Log.event("kiting", "started", {"elo": _elo, "phase": _run.phase})
	_spawn_phase()


func get_player() -> Player:
	return _player


func get_enemies() -> Array[Unit]:
	return _enemies


func get_run() -> KitingRun:
	return _run


func _physics_process(delta: float) -> void:
	if not _run.is_running():
		return
	_run.tick(delta)
	if _break_left > 0.0 and _run.is_running():
		_break_left -= delta
		if _break_left <= 0.0:
			_break_left = -1.0
			_spawn_phase()


func _spawn_phase() -> void:
	var n: int = _run.enemy_count()
	for i: int in n:
		var pos: Vector3
		if i < _custom_enemy_positions.size():
			pos = _custom_enemy_positions[i]
		else:
			var a: float = TAU * float(i) / float(n)
			pos = Vector3(cos(a), 0.0, sin(a)) * ENEMY_SPAWN_RADIUS
		var e: KitingEnemy = KitingEnemy.new()
		e.name = "Enemy%d" % i
		e.configure(_params, _player)
		e.position = pos
		e.died.connect(_on_enemy_died.bind(e))
		_enemies_root.add_child(e)
		_enemies.append(e)
	_custom_enemy_positions.clear()
	Log.event("kiting", "phase_started", {"phase": _run.phase, "enemies": n})
	_update_hud()


func _on_enemy_died(by_player: bool, e: Unit) -> void:
	_enemies.erase(e)
	e.queue_free()
	Log.event("kiting", "enemy_killed", {"by_player": by_player, "left": _enemies.size()})
	if _enemies.is_empty() and _run.is_running():
		_run.on_phase_cleared()
		if _run.is_running():
			_break_left = PHASE_BREAK_SECONDS
	_update_hud()


func _on_player_hit(_amount: float) -> void:
	_run.on_player_hit()
	_update_hud()


func _on_run_ended(state: String) -> void:
	Log.event("kiting", "ended", {
		"state": state, "phase": _run.phase, "hits_taken": _run.hits_taken,
		"seconds": _run.clock.elapsed, "elo": _elo,
	})
	_player.set_active(false)
	for e: Unit in _enemies:
		(e as KitingEnemy).active = false
	_update_hud()


func _update_hud() -> void:
	if _hud == null or _run == null:
		return
	var status: String = ""
	match _run.state:
		KitingRun.STATE_FAILED:
			status = "  -  FALHOU (tomou acerto)"
		KitingRun.STATE_WON:
			status = "  -  VENCEU"
		KitingRun.STATE_TIME_UP:
			status = "  -  TEMPO ESGOTADO"
	_hud.text = "Kiting  %s  |  Fase %d/%d  |  Acertos %d%s" % [
		_elo, _run.phase, KitingRun.LAST_PHASE, _run.hits_taken, status]
