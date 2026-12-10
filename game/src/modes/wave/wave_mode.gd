extends Node3D
## Wave Control mode (D-012, D-048, D-050): one lane with an allied and an enemy
## tower, waves of both teams (D-027) and one objective per match, met by holding
## its condition without interruption for a while. Ends when met or at 5 min (D-008).
## Contract: tests/CONTRATO_modo_wave.md.
## scenario_setup keys: elo, objective, first_wave_delay, waves_enabled,
## minions_ai, towers_active, hold_seconds (test knob).

## D-047 navigation (tests/CONTRATO_menu_resultado.md).
signal scene_requested(next: Node)

const PARAMS_PATH: String = "res://data/wave_mode.tres"
const DEFAULT_ELO: String = "bronze"
const TEAM_ALLY: String = WaveMinion.TEAM_ALLY
const TEAM_ENEMY: String = WaveMinion.TEAM_ENEMY
## Lane along x: allied tower on the left (x < 0), enemy tower on the right.
const ALLY_TOWER_POS: Vector3 = Vector3(-14.0, 0.0, 0.0)
const ENEMY_TOWER_POS: Vector3 = Vector3(14.0, 0.0, 0.0)
const LANE_CENTER: Vector3 = Vector3(0.0, 0.0, 0.0)
const GROUND_SIZE: Vector2 = Vector2(90.0, 90.0)
const LANE_SIZE: Vector2 = Vector2(80.0, 5.0)
const LANE_HEIGHT: float = 0.01
const CAMERA_ORTHO_SIZE: float = 25.0
## Waves come out from behind their tower, in two columns.
const SPAWN_BEHIND: float = 1.5
const SPAWN_ROW_SPACING: float = 1.1
const SPAWN_SIDE_OFFSET: float = 0.5
const SPAWN_COLUMNS: int = 2
## Player starts in front of the allied tower.
const PLAYER_START_AHEAD: float = 2.5
## Laner (deny) starts this far in front of the enemy tower.
const LANER_START_AHEAD: float = 7.0
const ACTION_MENU_BACK: StringName = &"menu_back"
## Objective HUD.
const OBJ_PANEL_TOP: float = 16.0
const OBJ_PANEL_WIDTH: float = 720.0
const OBJ_BAR_HEIGHT: float = 22.0
const OBJ_GAP: int = 6

var auto_navigate: bool = true
var _result: Dictionary = {}
var _result_screen: Node

var _elo: String = DEFAULT_ELO
var _objective: String = WaveObjectives.DEFAULT_OBJECTIVE
var _first_wave_delay: float = -1.0
var _waves_enabled: bool = true
var _minions_ai: bool = true
var _towers_active: bool = true
var _hold_knob: float = -1.0

var _params: WaveParams
var _elo_params: EloParams
var _clock: MatchClock = MatchClock.new()
var _cs: CsCounter = CsCounter.new()
var _tracker: ObjectiveTracker
var _allies: Array[Unit] = []
var _enemies: Array[Unit] = []
var _towers: Array[WaveTower] = []
var _laner: WaveLaner
## D-059 separation step (UnitSeparation), after every unit moved.
var _separation: UnitSeparation
var _projectiles: Array[WaveProjectile] = []
var _projectile_pool: Array[WaveProjectile] = []
var _dir: Vector3 = Vector3.RIGHT
var _side: Vector3 = Vector3.BACK
var _wave_timer: float = 0.0
var _waves: int = 0
var _spawned: int = 0
var _over: bool = false
## Reused every frame (no per-frame allocation): snapshot dictionary and its arrays.
var _snap: Dictionary = {}
var _snap_allied: Array = []
var _snap_enemy: Array = []

var _hud: Label
var _hud_second: int = -1
var _ability_hud: AbilityHud
var _obj_bar: ProgressBar
var _obj_title: Label

@onready var _player: Player = $Player
@onready var _minions_root: Node3D = $Minions
@onready var _towers_root: Node3D = $Towers
@onready var _projectiles_root: Node3D = $Projectiles
@onready var _dying_root: Node3D = $Dying


func scenario_setup(cfg: Dictionary) -> void:
	_elo = str(cfg.get("elo", DEFAULT_ELO))
	var obj: String = str(cfg.get("objective", WaveObjectives.DEFAULT_OBJECTIVE))
	_objective = obj if WaveObjectives.is_objective(obj) else WaveObjectives.DEFAULT_OBJECTIVE
	_first_wave_delay = float(cfg.get("first_wave_delay", -1.0))
	_waves_enabled = bool(cfg.get("waves_enabled", true))
	_minions_ai = bool(cfg.get("minions_ai", true))
	_towers_active = bool(cfg.get("towers_active", true))
	_hold_knob = float(cfg.get("hold_seconds", -1.0))


func _ready() -> void:
	_params = load(PARAMS_PATH) as WaveParams
	_elo_params = Difficulty.params(_elo)
	if _elo_params == null:
		push_warning("wave: unknown elo '%s', using %s" % [_elo, DEFAULT_ELO])
		_elo = DEFAULT_ELO
		_elo_params = Difficulty.params(_elo)
	_dir = (ENEMY_TOWER_POS - ALLY_TOWER_POS).normalized()
	_side = Vector3(-_dir.z, 0.0, _dir.x)
	var cam: Camera3D = Arena.build(self, LANE_CENTER, GROUND_SIZE, CAMERA_ORTHO_SIZE)
	CameraCenter.attach(self, cam, _player, LANE_CENTER)
	_build_lane()
	_hud = Arena.build_hud(self)
	_ability_hud = AbilityHud.build(self, _player)
	_player.position = ALLY_TOWER_POS + _dir * PLAYER_START_AHEAD
	_player.configure(_elo_params)
	_build_prewarm(_player.position)
	_player.targets = _enemies
	_player.attach_fx(self)
	_build_towers()
	if _objective == "deny":
		_build_laner()
	# D-059: nobody stands on top of anybody (minions of both teams, laner, player).
	# Runs only with the minion AI on, like the old push-apart (drills place minions by hand).
	_separation = UnitSeparation.attach(self, _player, [_allies, _enemies])
	_separation.enabled = _minions_ai
	if _laner != null:
		_separation.add_extra(_laner, WaveLaner.BODY_RADIUS)
	_tracker = ObjectiveTracker.new(objective_hold_seconds())
	_tracker.met.connect(_on_objective_met)
	_clock.finished.connect(_on_match_finished)
	_wave_timer = _first_wave_delay if _first_wave_delay >= 0.0 else _params.first_wave_delay
	_snap_allied.resize(0)
	_snap_enemy.resize(0)
	_build_objective_hud()
	Log.event("wave", "started", {"elo": _elo, "objective": _objective})
	_update_hud()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Pooled projectiles are out of the tree: free them with the mode.
		for pr: WaveProjectile in _projectile_pool:
			pr.free()
		_projectile_pool.clear()


# --- contract -----------------------------------------------------------------

func get_elo() -> String:
	return _elo


func get_player() -> Player:
	return _player


## Prewarm (tests/CONTRATO_preaquecimento.md): PackedScenes and shared Materials shown
## later in the match, held for the whole match; built in _ready.
var _prewarm_list: Array = []


func get_prewarm_list() -> Array:
	return _prewarm_list


func _build_prewarm(at: Vector3) -> void:
	var list: Array = Prewarm.base_list()
	Prewarm.add_unit(list, WaveMinion.MODEL, Palette.TIME_ALIADO, WaveMinion.BODY_RADIUS, Palette.TIME_ALIADO)
	Prewarm.add_unit(list, WaveMinion.MODEL, Palette.TIME_INIMIGO, WaveMinion.BODY_RADIUS, Palette.TIME_INIMIGO)
	Prewarm.add_all(list, [WaveLaner.MODEL, UnitModel.ring_material(Palette.TIME_INIMIGO, WaveLaner.BODY_RADIUS),
		WaveProjectile.material_for(Palette.TIME_ALIADO), WaveProjectile.material_for(Palette.TIME_INIMIGO)])
	_prewarm_list = list
	Prewarm.attach(self, list, at)


func get_hud() -> AbilityHud:
	return _ability_hud


func get_objective() -> String:
	return _objective


func get_params() -> WaveParams:
	return _params


func objective_hold_seconds() -> float:
	if _hold_knob > 0.0:
		return _hold_knob
	return _params.hold_seconds_for(_objective)


func objective_progress() -> float:
	return _tracker.progress()


func is_objective_met() -> bool:
	return _tracker.is_met()


func objective_condition() -> bool:
	return WaveObjectives.condition(_objective, _fill_snapshot(), _params)


## Copy of the lane state the objective conditions read (format in the contract).
func snapshot() -> Dictionary:
	return _fill_snapshot().duplicate(true)


func get_towers() -> Array[WaveTower]:
	return _towers


## Living minions of `team` ("ally" / "enemy").
func get_minions(team: String) -> Array[Unit]:
	return _allies if team == TEAM_ALLY else _enemies


func get_enemy_laner() -> Node3D:
	return _laner


func get_cs() -> int:
	return _cs.cs


func get_clock() -> MatchClock:
	return _clock


func is_match_over() -> bool:
	return _over


func get_projectiles() -> Array[WaveProjectile]:
	return _projectiles


## Puts a minion of `team` at `pos` (also used by the waves).
func spawn_minion(team: String, pos: Vector3) -> Node3D:
	if team != TEAM_ALLY and team != TEAM_ENEMY:
		return null
	var ally: bool = team == TEAM_ALLY
	var m: WaveMinion = WaveMinion.new()
	_spawned += 1
	m.name = "Minion_%s_%d" % [team, _spawned]
	var goal: Vector3 = ENEMY_TOWER_POS if ally else ALLY_TOWER_POS
	m.configure(_params, team, _dir if ally else -_dir, goal, _enemies if ally else _allies)
	m.ai = _minions_ai
	m.position = Vector3(pos.x, 0.0, pos.z)
	m.died.connect(_on_minion_died.bind(m))
	_minions_root.add_child(m)
	if ally:
		_allies.append(m)
	else:
		_enemies.append(m)
	return m


# --- loop ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _over:
		return
	_clock.tick(delta)
	if _over:
		return
	if _waves_enabled:
		_wave_timer -= delta
		if _wave_timer <= 0.0:
			_wave_timer += _params.wave_interval
			_spawn_wave()
	for t: WaveTower in _towers:
		var target: Node3D = t.pick_shot(delta)
		if target != null:
			_fire(t, target)
	_tick_projectiles(delta)
	if _player.hp <= 0.0:
		_player.reset_to(ALLY_TOWER_POS + _dir * PLAYER_START_AHEAD)
		Log.event("wave", "player_down", {})
	_tracker.tick(delta, objective_condition())
	if _over:
		return
	_obj_bar.value = _tracker.progress()
	var sec: int = int(ceil(_clock.remaining()))
	if sec != _hud_second:
		_update_hud()


func _fill_snapshot() -> Dictionary:
	_snap_allied.resize(_allies.size())
	for i: int in _allies.size():
		_snap_allied[i] = _allies[i].global_position
	_snap_enemy.resize(_enemies.size())
	for i: int in _enemies.size():
		_snap_enemy[i] = _enemies[i].global_position
	_snap["allied_tower"] = ALLY_TOWER_POS
	_snap["enemy_tower"] = ENEMY_TOWER_POS
	_snap["allied_tower_range"] = _params.tower_range
	_snap["enemy_tower_range"] = _params.tower_range
	_snap["player"] = _player.global_position
	_snap["allied"] = _snap_allied
	_snap["enemy"] = _snap_enemy
	_snap["laner"] = _laner.global_position if _laner != null else null
	return _snap


func _spawn_wave() -> void:
	_waves += 1
	for team: String in [TEAM_ALLY, TEAM_ENEMY]:
		var ally: bool = team == TEAM_ALLY
		var base: Vector3 = ALLY_TOWER_POS if ally else ENEMY_TOWER_POS
		var back: Vector3 = -_dir if ally else _dir
		for i: int in _params.wave_size:
			var row: int = i / SPAWN_COLUMNS
			var col: float = SPAWN_SIDE_OFFSET if i % SPAWN_COLUMNS == 0 else -SPAWN_SIDE_OFFSET
			spawn_minion(team, base + back * (SPAWN_BEHIND + float(row) * SPAWN_ROW_SPACING) + _side * col)
		Log.event("wave", "spawned", {"team": team, "wave": _waves, "size": _params.wave_size})


func _on_minion_died(by_player: bool, m: WaveMinion) -> void:
	if m.team == TEAM_ALLY:
		_allies.erase(m)
	else:
		_enemies.erase(m)
		_cs.register_kill(by_player)
		if by_player:
			Log.event("wave", "last_hit", {"minion": str(m.name), "cs": _cs.cs})
			Sfx.play("last_hit", m.global_position)
	# The body stays until its death animation ends (Unit frees itself).
	m.reparent(_dying_root)
	_update_hud()


# --- towers and projectiles (pooled) --------------------------------------------

func _fire(t: WaveTower, target: Node3D) -> void:
	var hit_player: bool = target == _player
	var pr: WaveProjectile
	if _projectile_pool.is_empty():
		pr = WaveProjectile.new()
	else:
		pr = _projectile_pool.pop_back() as WaveProjectile
	var dmg: float = _params.tower_damage_player if hit_player else _params.tower_damage_minion
	pr.launch(t.muzzle(), target, hit_player, dmg, _params.tower_projectile_speed, t.team)
	_projectiles_root.add_child(pr)
	_projectiles.append(pr)
	Log.event("tower", "shot", {"team": t.team, "target": "player" if hit_player else "minion"})
	Sfx.play("tower_shot", t.muzzle())


func _tick_projectiles(delta: float) -> void:
	var i: int = _projectiles.size() - 1
	while i >= 0:
		var pr: WaveProjectile = _projectiles[i]
		if not is_instance_valid(pr.target) or (pr.target is Unit and (pr.target as Unit).is_dead()):
			_recycle_projectile(i)
		elif pr.advance(delta):
			var target: Node3D = pr.target
			var dmg: float = pr.damage
			var hit_player: bool = pr.to_player
			var side: String = pr.team
			_recycle_projectile(i)
			if hit_player:
				_player.take_hit(dmg, "tower_%s" % side)
			else:
				(target as Unit).take_damage(dmg, false)
		i = mini(i - 1, _projectiles.size() - 1)


func _recycle_projectile(index: int) -> void:
	var pr: WaveProjectile = _projectiles[index]
	_projectiles.remove_at(index)
	pr.target = null
	_projectiles_root.remove_child(pr)
	_projectile_pool.append(pr)


func _clear_projectiles() -> void:
	while not _projectiles.is_empty():
		_recycle_projectile(_projectiles.size() - 1)


# --- end of match ---------------------------------------------------------------

func _on_objective_met() -> void:
	Log.event("wave", "objective_met", {"objective": _objective, "seconds": _clock.elapsed})
	_end(true)


func _on_match_finished() -> void:
	_end(false)


func _end(met: bool) -> void:
	if _over:
		return
	_over = true
	_player.set_active(false)
	for u: Unit in _allies:
		(u as WaveMinion).ai = false
	for u: Unit in _enemies:
		(u as WaveMinion).ai = false
	if _laner != null:
		_laner.ai = false
	_clear_projectiles()
	var elapsed: float = _clock.elapsed
	var result: Dictionary = MatchResult.wave(_elo, _objective, met, elapsed)
	Sfx.play("match_end")
	Log.event("match", "ended", {
		"mode": "wave", "elo_played": _elo, "objective": _objective, "met": met,
		"seconds": elapsed, "rating": result.get("rating"),
	})
	if _obj_bar != null:
		_obj_bar.value = _tracker.progress()
	_update_hud()
	_show_result(result)


# --- scene building -------------------------------------------------------------

func _build_lane() -> void:
	var lane: MeshInstance3D = MeshInstance3D.new()
	lane.name = "Lane"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = LANE_SIZE
	lane.mesh = plane
	lane.material_override = Arena.material(Palette.ARENA_LINHA)
	lane.position = Vector3(LANE_CENTER.x, LANE_HEIGHT, LANE_CENTER.z)
	add_child(lane)


func _build_towers() -> void:
	for team: String in [TEAM_ALLY, TEAM_ENEMY]:
		var ally: bool = team == TEAM_ALLY
		var t: WaveTower = WaveTower.new()
		t.name = "Tower_%s" % team
		t.configure(_params, team, _enemies if ally else _allies, _player)
		t.active = _towers_active
		t.position = ALLY_TOWER_POS if ally else ENEMY_TOWER_POS
		_towers_root.add_child(t)
		_towers.append(t)


func _build_laner() -> void:
	_laner = WaveLaner.new()
	_laner.name = "EnemyLaner"
	_laner.configure(_params, _allies, _enemies, ALLY_TOWER_POS, _params.tower_range)
	_laner.ai = _minions_ai
	_laner.position = ENEMY_TOWER_POS - _dir * LANER_START_AHEAD
	add_child(_laner)


## Objective name, hold-time progress bar and a one-line hint (top center).
func _build_objective_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ObjectiveHud"
	var root: Control = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	layer.add_child(root)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", OBJ_GAP)
	col.position = Vector2(-OBJ_PANEL_WIDTH * 0.5, OBJ_PANEL_TOP)
	col.custom_minimum_size = Vector2(OBJ_PANEL_WIDTH, 0.0)
	root.add_child(col)
	_obj_title = UiStyle.label("Objetivo: %s  (%s s)" % [
		WaveObjectives.display_name(_objective), _seconds_text(objective_hold_seconds())],
		UiStyle.SIZE_BODY, Palette.CRISTAL_BASE)
	_obj_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_obj_title)
	_obj_bar = ProgressBar.new()
	_obj_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_bar.min_value = 0.0
	_obj_bar.max_value = 1.0
	_obj_bar.step = 0.0
	_obj_bar.show_percentage = false
	_obj_bar.custom_minimum_size = Vector2(OBJ_PANEL_WIDTH, OBJ_BAR_HEIGHT)
	_obj_bar.add_theme_stylebox_override(&"background", UiStyle.box(Palette.NEUTRO_ESCURO, Palette.ARENA_LINHA))
	_obj_bar.add_theme_stylebox_override(&"fill", UiStyle.box(Palette.PLANTA_BASE, Palette.PLANTA_BASE))
	col.add_child(_obj_bar)
	var hint: Label = UiStyle.label(WaveObjectives.hint(_objective), UiStyle.SIZE_SMALL,
		UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(hint)
	add_child(layer)


static func _seconds_text(s: float) -> String:
	return ("%.1f" % s).replace(".", ",").trim_suffix(",0")


func _update_hud() -> void:
	if _hud == null:
		return
	_hud_second = int(ceil(_clock.remaining()))
	var status: String = "  -  FIM" if _over else ""
	_hud.text = "Controle de Wave  %s  |  CS %d  |  %d:%02d%s" % [
		Flow.elo_name(_elo), _cs.cs, _hud_second / 60, _hud_second % 60, status]


# --- D-047: menu / result navigation ---------------------------------------------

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
