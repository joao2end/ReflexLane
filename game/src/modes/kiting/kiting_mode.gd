extends Node3D
## Kiting mode (D-006, D-024): survive enemies that chase you, phase n has n enemies.
## D-023/D-037: a hit restarts the current phase: enemies (position, hp) and the
## player (position, hp, target, pending commands) go back to the phase start
## state (plus a short grace period); the run only ends on win or time up.
## scenario_setup keys: elo, phase, player_pos [x,y,z], enemies [[x,y,z], ...]
## (the starting phase spawns exactly these, whatever the phase count), and
## enemies_passive (bool: enemies neither move nor attack, for ability drills).

## D-047 navigation (tests/CONTRATO_menu_resultado.md).
signal scene_requested(next: Node)

const DEFAULT_ELO: String = "bronze"
const ENEMY_SPAWN_RADIUS: float = 8.0
## Pause between clearing a phase and spawning the next one.
const PHASE_BREAK_SECONDS: float = 1.0
## Grace after a phase restart so the player is not hit again instantly.
const RESTART_GRACE_SECONDS: float = 1.0
const ARENA_SIZE: Vector2 = Vector2(30.0, 30.0)
const CAMERA_ORTHO_SIZE: float = 24.0
const ACTION_MENU_BACK: StringName = &"menu_back"

var auto_navigate: bool = true
var _result: Dictionary = {}
var _result_screen: Node

var _elo: String = DEFAULT_ELO
var _start_phase: int = 1
var _player_start: Vector3 = Vector3.ZERO
var _custom_enemy_positions: Array[Vector3] = []
var _enemies_passive: bool = false
## Where the current phase's enemies started (reused by a restart, D-023).
var _phase_enemy_positions: Array[Vector3] = []
## Where the player stood when the current phase began (restored by a restart, D-037).
var _phase_player_position: Vector3 = Vector3.ZERO
var _params: EloParams
var _run: KitingRun
## Shared with Player.targets: mutate in place, never reassign.
var _enemies: Array[Unit] = []
var _break_left: float = -1.0
var _hud: Label
## Dead enemies playing their death animation (out of Enemies and of the target list).
var _dying_root: Node3D

@onready var _player: Player = $Player
@onready var _enemies_root: Node3D = $Enemies


func scenario_setup(cfg: Dictionary) -> void:
	_elo = str(cfg.get("elo", DEFAULT_ELO))
	_start_phase = int(cfg.get("phase", 1))
	_player_start = Arena.to_vec3(cfg.get("player_pos", null), Vector3.ZERO)
	_enemies_passive = bool(cfg.get("enemies_passive", false))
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
	var cam: Camera3D = Arena.build(self, Vector3.ZERO, ARENA_SIZE, CAMERA_ORTHO_SIZE)
	CameraCenter.attach(self, cam, _player, Vector3.ZERO)
	_hud = Arena.build_hud(self)
	_dying_root = Node3D.new()
	_dying_root.name = "Dying"
	add_child(_dying_root)
	_run = KitingRun.new(_elo, _start_phase)
	_run.ended.connect(_on_run_ended)
	_run.phase_restarted.connect(_on_phase_restarted)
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


## Starts a new phase: records where the enemies start so a restart can reuse it.
func _spawn_phase() -> void:
	var n: int = _run.enemy_count()
	if not _custom_enemy_positions.is_empty():
		n = _custom_enemy_positions.size()
	_phase_enemy_positions.clear()
	for i: int in n:
		if i < _custom_enemy_positions.size():
			_phase_enemy_positions.append(_custom_enemy_positions[i])
		else:
			var a: float = TAU * float(i) / float(n)
			_phase_enemy_positions.append(Vector3(cos(a), 0.0, sin(a)) * ENEMY_SPAWN_RADIUS)
	_custom_enemy_positions.clear()
	_phase_player_position = _player.position
	_place_enemies()
	Log.event("kiting", "phase_started", {"phase": _run.phase, "enemies": n})
	Sfx.play("phase_start")
	_update_hud()


func _place_enemies() -> void:
	for i: int in _phase_enemy_positions.size():
		var e: KitingEnemy = KitingEnemy.new()
		e.name = "Enemy%d" % i
		e.configure(_params, _player)
		e.passive = _enemies_passive
		e.position = _phase_enemy_positions[i]
		e.died.connect(_on_enemy_died.bind(e))
		_enemies_root.add_child(e)
		_enemies.append(e)


func _clear_enemies() -> void:
	for e: Unit in _enemies:
		(e as KitingEnemy).active = false
		_enemies_root.remove_child(e)
		e.queue_free()
	_enemies.clear()


func _on_enemy_died(by_player: bool, e: Unit) -> void:
	_enemies.erase(e)
	# The body stays until its death animation ends (Unit frees itself), but it leaves
	# the Enemies container now so counts only see living enemies.
	e.reparent(_dying_root)
	Log.event("kiting", "enemy_killed", {"by_player": by_player, "left": _enemies.size()})
	if _enemies.is_empty() and _run.is_running():
		_run.on_phase_cleared()
		if _run.is_running():
			_break_left = PHASE_BREAK_SECONDS
			Sfx.play("phase_cleared")
	_update_hud()


## Any enemy damage (auto, projectile, ability) counts as a hit (D-025).
func _on_player_hit(_amount: float, kind: String) -> void:
	_run.on_player_hit(kind)
	_update_hud()


## D-023/D-037: same phase again, everything back to where the phase began.
func _on_phase_restarted(phase: int) -> void:
	_clear_enemies()
	_break_left = -1.0
	_player.reset_to(_phase_player_position)
	_player.grant_invulnerability(RESTART_GRACE_SECONDS)
	_place_enemies()
	Log.event("kiting", "phase_restarted", {
		"phase": phase, "enemies": _enemies.size(), "restarts": _run.phase_restarts,
	})


func _on_run_ended(state: String) -> void:
	Sfx.play("match_end")
	Log.event("kiting", "ended", {
		"state": state, "phase": _run.phase, "hits_taken": _run.hits_taken,
		"restarts": _run.phase_restarts, "seconds": _run.clock.elapsed, "elo": _elo,
	})
	_player.set_active(false)
	for e: Unit in _enemies:
		(e as KitingEnemy).active = false
	_update_hud()
	var cleared: int = KitingRun.LAST_PHASE if state == KitingRun.STATE_WON else _run.phase - 1
	_show_result(MatchResult.kiting(_elo, state, cleared, _run.phase_restarts, _run.clock.elapsed))


func _update_hud() -> void:
	if _hud == null or _run == null:
		return
	var status: String = ""
	match _run.state:
		KitingRun.STATE_WON:
			status = "  -  VENCEU"
		KitingRun.STATE_TIME_UP:
			status = "  -  TEMPO ESGOTADO"
	_hud.text = "Kiting  %s  |  Fase %d/%d  |  Acertos %d  |  Reinicios %d%s" % [
		_elo, _run.phase, KitingRun.LAST_PHASE, _run.hits_taken, _run.phase_restarts, status]


## --- D-047: menu / result navigation -----------------------------------------

func get_elo() -> String:
	return _elo


func get_result() -> Dictionary:
	return _result


func get_result_screen() -> Node:
	return _result_screen


func back_to_menu() -> void:
	var next: Node = Flow.build_menu()
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_MENU_BACK):
		get_viewport().set_input_as_handled()
		back_to_menu()


func _show_result(result: Dictionary) -> void:
	_result = result
	_result_screen = Flow.show_result(self, result, auto_navigate)
