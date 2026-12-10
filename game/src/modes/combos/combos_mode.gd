extends Node3D
## Combos mode (D-049): each exercise asks for one combo executed within a time
## window that opens at the first combo step. A session is attempts_per_session
## attempts or 5 minutes (D-008); the rating comes from hit rate and execution time.
##   e_flash     Flash and E: the E has to throw the target into a wall, Flash used first.
##   q_w         Q, then 3 basic attacks landing on the target (the 3rd procs W).
##   r_q_ataque  R, then Q (stealth), then a basic attack landing while stealthed.
## A combo step out of order fails at once (wrong_order); other actions do not count.
## scenario_setup keys: elo, exercise, player_pos, target_pos, walls ([] = none), attempts.
## Contract: tests/CONTRATO_modo_combos.md.

## D-047 navigation (tests/CONTRATO_menu_resultado.md).
signal scene_requested(next: Node)

const DEFAULT_ELO: String = "bronze"
const EX_E_FLASH: String = "e_flash"
const EX_Q_W: String = "q_w"
const EX_R_Q_ATTACK: String = "r_q_ataque"
const STATE_WAITING: String = "waiting"
const STATE_RUNNING: String = "running"
const STATE_PAUSE: String = "pause"
const STATE_ENDED: String = "ended"
const FAIL_TIMEOUT: String = "timeout"
const FAIL_WRONG_ORDER: String = "wrong_order"
const FAIL_NO_STUN: String = "no_stun"
const FAIL_NO_STEALTH: String = "no_stealth"
const FAIL_TEXT: Dictionary = {
	"timeout": "a janela acabou",
	"wrong_order": "ordem errada",
	"no_stun": "o alvo não bateu na parede",
	"no_stealth": "o ataque não saiu invisível",
}
const SLOT_Q: String = "q"
const SLOT_E: String = "e"
const SLOT_R: String = "r"
const SLOT_FLASH: String = "d"
const WALL_LAYER: int = 2
const ARENA_SIZE: Vector2 = Vector2(24.0, 24.0)
const CAMERA_ORTHO_SIZE: float = 16.0
const ACTION_MENU_BACK: StringName = &"menu_back"
## The HUD countdown refreshes in steps of 1 / COUNTDOWN_STEPS s.
const COUNTDOWN_STEPS: float = 10.0

var auto_navigate: bool = true

var _result: Dictionary = {}
var _result_screen: Node
var _elo: String = DEFAULT_ELO
var _exercise_id: String = ""
var _cfg: Dictionary = {}
var _table: ComboTable
var _exercise: ComboExercise
var _params: EloParams
var _clock: MatchClock = MatchClock.new()
var _player_start: Vector3 = Vector3.ZERO
var _target_start: Vector3 = Vector3.ZERO
var _max_attempts: int = 1
var _target: ComboTarget
## Shared with Player.targets.
var _targets: Array[Unit] = []
var _walls: Array = []

var _state: String = STATE_WAITING
var _attempts: int = 0
var _successes: int = 0
var _success_seconds_total: float = 0.0
var _attempt_seconds: float = 0.0
var _pause_left: float = 0.0
# --- current attempt ---
var _flash_used: bool = false
var _r_done: bool = false
var _q_done: bool = false
var _hits: int = 0
var _awaiting_stun: bool = false
var _last_text: String = ""
var _shown_steps: int = -1

var _hud: Label
var _ability_hud: AbilityHud

@onready var _player: Player = $Player


func scenario_setup(cfg: Dictionary) -> void:
	_cfg = cfg
	_elo = str(cfg.get("elo", DEFAULT_ELO))
	_table = ComboTable.load_table()
	_exercise = _table.find(str(cfg.get("exercise", "")))
	_exercise_id = _exercise.id


func _ensure_config() -> void:
	if _table == null:
		scenario_setup({})


func _ready() -> void:
	_ensure_config()
	_params = Difficulty.params(_elo)
	if _params == null:
		push_warning("combos: unknown elo '%s', using %s" % [_elo, DEFAULT_ELO])
		_elo = DEFAULT_ELO
		_params = Difficulty.params(_elo)
	_player_start = Arena.to_vec3(_cfg.get("player_pos", null), _exercise.player_pos)
	_target_start = Arena.to_vec3(_cfg.get("target_pos", null), _exercise.target_pos)
	_max_attempts = maxi(int(_cfg.get("attempts", _table.attempts_per_session)), 1)
	var center: Vector3 = (_player_start + _target_start) * 0.5
	var cam: Camera3D = Arena.build(self, center, ARENA_SIZE, CAMERA_ORTHO_SIZE)
	CameraCenter.attach(self, cam, _player, center)
	if not _cfg.has("walls"):
		for pos: Vector3 in _exercise.wall_positions:
			_walls.append(_build_wall(pos, _exercise.wall_size))
	_target = ComboTarget.new()
	_target.name = "Target"
	_target.max_hp = _table.target_max_hp
	_target.position = _target_start
	add_child(_target)
	_targets.append(_target)
	_player.configure(_params)
	_build_prewarm(_player_start)
	_player.targets = _targets
	_player.ability_cast.connect(_on_ability_cast)
	_player.attack_landed.connect(_on_attack_landed)
	_player.knockback_applied.connect(_on_knockback_applied)
	_clock.finished.connect(_on_clock_finished)
	_hud = Arena.build_hud(self)
	_ability_hud = AbilityHud.build(self, _player)
	Log.event("combo", "started", {"elo": _elo, "exercise": _exercise_id, "attempts": _max_attempts})
	_start_attempt()


func _build_wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	wall.name = "Wall%d" % _walls.size()
	wall.collision_layer = WALL_LAYER
	wall.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = Arena.material(Palette.ARENA_LINHA)
	wall.add_child(mesh)
	wall.position = pos
	add_child(wall)
	return wall


# --- queries ---------------------------------------------------------------------

func get_player() -> Player:
	return _player


## Prewarm (tests/CONTRATO_preaquecimento.md): PackedScenes and shared Materials shown
## later in the match, held for the whole match; built in _ready.
var _prewarm_list: Array = []


func get_prewarm_list() -> Array:
	return _prewarm_list


func _build_prewarm(at: Vector3) -> void:
	var list: Array = Prewarm.base_list()
	Prewarm.add_unit(list, ComboTarget.MODEL, Palette.TIME_INIMIGO, ComboTarget.BODY_RADIUS, Palette.TIME_INIMIGO)
	_prewarm_list = list
	Prewarm.attach(self, list, at)


func get_target() -> Node3D:
	return _target


func get_walls() -> Array:
	return _walls


func get_hud() -> AbilityHud:
	return _ability_hud


func get_elo() -> String:
	return _elo


func get_exercise() -> String:
	_ensure_config()
	return _exercise_id


## The combo window in seconds. The contract calls it get_window(), but that name is
## Node.get_window() -> Window and GDScript cannot return a float from it.
func get_window_seconds() -> float:
	_ensure_config()
	return _exercise.window_seconds


func get_attempts() -> int:
	return _attempts


func get_successes() -> int:
	return _successes


func get_avg_seconds() -> float:
	return _success_seconds_total / float(_successes) if _successes > 0 else 0.0


func get_attempt_state() -> String:
	return _state


func get_clock() -> MatchClock:
	return _clock


func get_result() -> Dictionary:
	return _result


func get_result_screen() -> Node:
	return _result_screen


# --- loop ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _state == STATE_ENDED:
		return
	_clock.tick(delta)
	if _state == STATE_RUNNING:
		_attempt_seconds += delta
		if _awaiting_stun and _target.is_stunned():
			if _flash_used:
				_finish(true, "")
			else:
				_finish(false, FAIL_WRONG_ORDER)
		elif _attempt_seconds >= _exercise.window_seconds:
			_finish(false, FAIL_TIMEOUT)
		else:
			_update_countdown()
	elif _state == STATE_PAUSE:
		_pause_left -= delta
		if _pause_left <= 0.0:
			_start_attempt()


## Player and target back to the start (D-037), window closed.
func _start_attempt() -> void:
	_player.reset_to(_player_start)
	_player.set_active(true)
	_target.reset_to(_target_start)
	_flash_used = false
	_r_done = false
	_q_done = false
	_hits = 0
	_awaiting_stun = false
	_attempt_seconds = 0.0
	_state = STATE_WAITING
	_update_hud()


func _open_window() -> void:
	if _state != STATE_WAITING:
		return
	_state = STATE_RUNNING
	_attempt_seconds = 0.0
	Log.event("combo", "attempt_started", {"exercise": _exercise_id})
	_update_hud()


func _accepting() -> bool:
	return _state == STATE_WAITING or _state == STATE_RUNNING


func _on_ability_cast(slot: String) -> void:
	if not _accepting():
		return
	match _exercise_id:
		EX_E_FLASH:
			if slot == SLOT_FLASH:
				_flash_used = true
				_open_window()
			elif slot == SLOT_E:
				_open_window()
		EX_Q_W:
			if slot == SLOT_Q:
				_q_done = true
				_open_window()
		EX_R_Q_ATTACK:
			if slot == SLOT_R:
				_r_done = true
				_open_window()
			elif slot == SLOT_Q:
				if not _r_done:
					_finish(false, FAIL_WRONG_ORDER)
				else:
					_q_done = true


## Evaluated when the hit lands, before the damage (stealth is still on).
func _on_attack_landed(target: Unit) -> void:
	if not _accepting() or target != _target:
		return
	match _exercise_id:
		EX_Q_W:
			if not _q_done:
				_finish(false, FAIL_WRONG_ORDER)
				return
			_hits += 1
			if _hits >= _player.kit.w_hits_to_proc:
				_finish(true, "")
		EX_R_Q_ATTACK:
			if not _r_done or not _q_done:
				_finish(false, FAIL_WRONG_ORDER)
			elif _player.is_stealthed():
				_finish(true, "")
			else:
				_finish(false, FAIL_NO_STEALTH)


func _on_knockback_applied(target: Unit, wall: bool) -> void:
	if _exercise_id != EX_E_FLASH or _state != STATE_RUNNING or target != _target:
		return
	if wall:
		_awaiting_stun = true
	else:
		_finish(false, FAIL_NO_STUN)


## Counts the attempt (success or one failure reason) without changing state.
func _record(success: bool, reason: String) -> void:
	_attempts += 1
	if success:
		_successes += 1
		_success_seconds_total += _attempt_seconds
		Log.event("combo", "success", {"exercise": _exercise_id, "seconds": _attempt_seconds})
		Sfx.play("phase_cleared")
		_last_text = "Acertou! %s s" % _decimal(_attempt_seconds)
	else:
		Log.event("combo", "fail", {"exercise": _exercise_id, "reason": reason})
		Sfx.play("player_hit")
		_last_text = "Falhou: %s" % str(FAIL_TEXT.get(reason, reason))


func _finish(success: bool, reason: String) -> void:
	_record(success, reason)
	_player.set_active(false)
	if _attempts >= _max_attempts:
		_end_session()
		return
	_state = STATE_PAUSE
	_pause_left = _table.pause_seconds
	_update_hud()


## D-008: time is up. An open window fails (timeout); a waiting attempt does not count.
func _on_clock_finished() -> void:
	if _state == STATE_ENDED:
		return
	if _state == STATE_RUNNING:
		_record(false, FAIL_TIMEOUT)
	_end_session()


func _end_session() -> void:
	_state = STATE_ENDED
	_player.set_active(false)
	Sfx.play("match_end")
	Log.event("match", "ended", {
		"mode": MatchResult.MODE_COMBOS, "exercise": _exercise_id, "attempts": _attempts,
		"successes": _successes, "seconds": _clock.elapsed, "elo": _elo,
	})
	_update_hud()
	_show_result(MatchResult.combos(_elo, _exercise_id, _attempts, _successes, get_avg_seconds(), _clock.elapsed))


func _show_result(result: Dictionary) -> void:
	_result = result
	ProgressStore.record_match(result)
	_result_screen = Flow.show_result(self, result, auto_navigate)


# --- HUD -----------------------------------------------------------------------

func _update_countdown() -> void:
	var steps: int = ceili(maxf(_exercise.window_seconds - _attempt_seconds, 0.0) * COUNTDOWN_STEPS)
	if steps != _shown_steps:
		_update_hud()


func _update_hud() -> void:
	if _hud == null:
		return
	var left: float = _exercise.window_seconds
	var status: String = "Pronto: a janela abre no primeiro passo"
	match _state:
		STATE_RUNNING:
			left = maxf(_exercise.window_seconds - _attempt_seconds, 0.0)
			status = "Valendo!"
		STATE_PAUSE:
			status = "Próxima tentativa..."
		STATE_ENDED:
			status = "Fim da sessão"
	_shown_steps = ceili(left * COUNTDOWN_STEPS)
	var shown: float = float(_shown_steps) / COUNTDOWN_STEPS
	_hud.text = "Combos: %s  |  Elo %s\n%s\nTentativas %d/%d  |  Acertos %d  |  Janela %s s\n%s%s" % [
		_exercise.display_name, Flow.elo_name(_elo), _exercise.hint,
		_attempts, _max_attempts, _successes, _decimal(shown), status,
		("  |  " + _last_text) if _last_text != "" else ""]


static func _decimal(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


# --- D-047: menu / result navigation ------------------------------------------------

func back_to_menu() -> void:
	var next: Node = Flow.build_menu()
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_MENU_BACK):
		get_viewport().set_input_as_handled()
		back_to_menu()
