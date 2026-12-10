extends Node3D
## Farm mode (D-007, D-008): waves of minions walk down the lane and take
## progressive damage from allied units; only the player's last hit is CS.
## scenario_setup keys: elo, first_wave_delay (s), wave_damage_enabled (bool).

## D-047 navigation (tests/CONTRATO_menu_resultado.md).
signal scene_requested(next: Node)

const DEFAULT_ELO: String = "bronze"
const DEFAULT_FIRST_WAVE_DELAY: float = 2.0
const WAVE_INTERVAL: float = 30.0
const WAVE_SIZE: int = 6
const MINION_SPEED: float = 3.0
## Lane runs along x; minions spawn at SPAWN_X and queue up from FRONT_X.
const SPAWN_X: float = 14.0
const FRONT_X: float = 2.0
const SLOT_SPACING: float = 1.1
const LANE_Z_SPREAD: float = 0.5
## Allied units that wear the wave down (the "other enemies" of D-007).
const ALLY_COUNT: int = 3
const ALLY_X: float = 0.0
const ALLY_Z_SPACING: float = 1.2
const ALLY_REACH_X: float = 4.5
## Minion hp and ally damage/interval come from EloParams.farm_* (D-055).
const ALLY_RADIUS: float = 0.35
const ALLY_HEIGHT: float = 0.9
const PLAYER_START: Vector3 = Vector3(-4.0, 0.0, 0.0)
const LANE_CENTER: Vector3 = Vector3(4.0, 0.0, 0.0)
const GROUND_SIZE: Vector2 = Vector2(40.0, 24.0)
const CAMERA_ORTHO_SIZE: float = 22.0
const ACTION_MENU_BACK: StringName = &"menu_back"

var auto_navigate: bool = true
var _result: Dictionary = {}
var _result_screen: Node

var _elo: String = DEFAULT_ELO
var _first_wave_delay: float = DEFAULT_FIRST_WAVE_DELAY
var _wave_damage: bool = true
var _params: EloParams
var _clock: MatchClock = MatchClock.new()
var _cs: CsCounter = CsCounter.new()
var _minions: Array[Unit] = []
var _wave_timer: float = 0.0
var _waves: int = 0
var _ally_cd: PackedFloat32Array = PackedFloat32Array()
var _over: bool = false
var _hud: Label
## D-044: ability bar + controls hint.
var _ability_hud: AbilityHud
var _hud_second: int = -1
## Dead minions playing their death animation (out of Minions and of the target list).
var _dying_root: Node3D

@onready var _player: Player = $Player
@onready var _minions_root: Node3D = $Minions


func scenario_setup(cfg: Dictionary) -> void:
	_elo = str(cfg.get("elo", DEFAULT_ELO))
	_first_wave_delay = float(cfg.get("first_wave_delay", DEFAULT_FIRST_WAVE_DELAY))
	_wave_damage = bool(cfg.get("wave_damage_enabled", true))


func _ready() -> void:
	_params = Difficulty.params(_elo)
	if _params == null:
		push_warning("farm: unknown elo '%s', using %s" % [_elo, DEFAULT_ELO])
		_elo = DEFAULT_ELO
		_params = Difficulty.params(_elo)
	var cam: Camera3D = Arena.build(self, LANE_CENTER, GROUND_SIZE, CAMERA_ORTHO_SIZE)
	CameraCenter.attach(self, cam, _player, LANE_CENTER)
	_hud = Arena.build_hud(self)
	_ability_hud = AbilityHud.build(self, _player)
	_dying_root = Node3D.new()
	_dying_root.name = "Dying"
	add_child(_dying_root)
	_player.position = PLAYER_START
	_player.configure(_params)
	_build_prewarm(_player.position)
	_player.targets = _minions
	_player.attach_fx(self)
	# D-059: minions do not stack, and the player bumps into them.
	UnitSeparation.attach(self, _player, [_minions])
	_clock.finished.connect(_on_match_finished)
	_build_allies()
	_wave_timer = _first_wave_delay
	Log.event("farm", "started", {"elo": _elo, "wave_damage": _wave_damage})
	_update_hud()


func get_player() -> Player:
	return _player


## Prewarm (tests/CONTRATO_preaquecimento.md): PackedScenes and shared Materials shown
## later in the match, held for the whole match; built in _ready.
var _prewarm_list: Array = []


func get_prewarm_list() -> Array:
	return _prewarm_list


func _build_prewarm(at: Vector3) -> void:
	var list: Array = Prewarm.base_list()
	Prewarm.add_unit(list, Minion.MODEL, Palette.TIME_INIMIGO, Minion.BODY_RADIUS, Palette.TIME_INIMIGO)
	_prewarm_list = list
	Prewarm.attach(self, list, at)


func get_hud() -> AbilityHud:
	return _ability_hud


func get_minions() -> Array[Unit]:
	return _minions


func get_minion_count() -> int:
	return _minions.size()


func get_cs() -> int:
	return _cs.cs


func get_clock() -> MatchClock:
	return _clock


func is_match_over() -> bool:
	return _clock.is_over()


func _physics_process(delta: float) -> void:
	if _over:
		return
	_clock.tick(delta)
	if _over:
		return
	_wave_timer -= delta
	if _wave_timer <= 0.0:
		_wave_timer += WAVE_INTERVAL
		_spawn_wave()
	if _wave_damage:
		_tick_allies(delta)
	var sec: int = int(ceil(_clock.remaining()))
	if sec != _hud_second:
		_update_hud()


func _build_allies() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Allies"
	add_child(root)
	var mesh: CapsuleMesh = Arena.capsule(ALLY_RADIUS, ALLY_HEIGHT)
	var mat: StandardMaterial3D = Arena.material(Palette.TIME_ALIADO)
	_ally_cd.resize(ALLY_COUNT)
	for i: int in ALLY_COUNT:
		var a: MeshInstance3D = MeshInstance3D.new()
		a.mesh = mesh
		a.material_override = mat
		a.position = Vector3(ALLY_X, ALLY_HEIGHT * 0.5, (float(i) - float(ALLY_COUNT - 1) * 0.5) * ALLY_Z_SPACING)
		root.add_child(a)
		# Staggered so the wave takes hits one by one (progressive damage).
		_ally_cd[i] = _params.farm_ally_attack_interval * float(i) / float(ALLY_COUNT)


func _front_target() -> Unit:
	if _minions.is_empty():
		return null
	var m: Unit = _minions[0]
	return m if m.position.x <= ALLY_REACH_X else null


func _tick_allies(delta: float) -> void:
	var target: Unit = _front_target()
	if target == null:
		return
	for i: int in ALLY_COUNT:
		_ally_cd[i] = maxf(_ally_cd[i] - delta, 0.0)
		if _ally_cd[i] > 0.0:
			continue
		_ally_cd[i] = _params.farm_ally_attack_interval
		target.take_damage(_params.farm_ally_damage, false)
		if target.is_dead():
			target = _front_target()
			if target == null:
				return


func _spawn_wave() -> void:
	_waves += 1
	for i: int in WAVE_SIZE:
		var m: Minion = Minion.new()
		m.name = "Minion_w%d_%d" % [_waves, i]
		m.max_hp = _params.farm_minion_max_hp
		m.move_speed = MINION_SPEED
		var z: float = LANE_Z_SPREAD if i % 2 == 0 else -LANE_Z_SPREAD
		m.position = Vector3(SPAWN_X + float(i) * SLOT_SPACING, 0.0, z)
		m.damaged.connect(_on_minion_damaged.bind(m))
		m.died.connect(_on_minion_died.bind(m))
		_minions_root.add_child(m)
		_minions.append(m)
	_assign_slots()
	Log.event("farm", "wave_spawned", {"wave": _waves, "size": WAVE_SIZE})


func _assign_slots() -> void:
	for i: int in _minions.size():
		var m: Minion = _minions[i] as Minion
		m.stop_x = FRONT_X + float(i) * SLOT_SPACING
		m.marching = not _over


func _on_minion_damaged(amount: float, by_player: bool, m: Unit) -> void:
	Log.event("farm", "minion_damaged", {"minion": str(m.name), "dmg": amount, "hp": m.hp, "by_player": by_player})


func _on_minion_died(by_player: bool, m: Unit) -> void:
	_minions.erase(m)
	_cs.register_kill(by_player)
	if by_player:
		Log.event("farm", "last_hit", {"minion": str(m.name), "cs": _cs.cs})
		Sfx.play("last_hit", m.global_position)
	else:
		Log.event("farm", "minion_lost", {"minion": str(m.name)})
	# The body stays until its death animation ends (Unit frees itself).
	m.reparent(_dying_root)
	_assign_slots()
	_update_hud()


func _on_match_finished() -> void:
	_over = true
	_player.set_active(false)
	for m: Unit in _minions:
		(m as Minion).marching = false
	var elapsed: float = _clock.elapsed
	var cpm: float = _cs.cs_per_min(elapsed)
	var hp_ratio: float = _player.hp / _player.max_hp
	Sfx.play("match_end")
	Log.event("match", "ended", {
		"mode": "farm", "elo_played": _elo, "cs": _cs.cs, "cs_per_min": cpm,
		"hp_ratio": hp_ratio, "seconds": elapsed, "rating": EloScore.rate(cpm, hp_ratio, elapsed),
	})
	_update_hud()
	_show_result(MatchResult.farm(_elo, _cs.cs, elapsed, hp_ratio))


func _update_hud() -> void:
	if _hud == null:
		return
	_hud_second = int(ceil(_clock.remaining()))
	var status: String = "  -  FIM" if _over else ""
	_hud.text = "Farm  %s  |  CS %d  |  %d:%02d%s" % [
		_elo, _cs.cs, _hud_second / 60, _hud_second % 60, status]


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
	ProgressStore.record_match(result)
	_result_screen = Flow.show_result(self, result, auto_navigate)
