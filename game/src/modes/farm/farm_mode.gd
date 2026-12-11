extends Node3D
## Farm mode as a real lane (D-065, refines D-007/D-027; D-008 5 min): an allied
## and an enemy tower, waves of both teams that fight each other (every 3rd wave
## brings a siege minion, the cannon), an enemy laner (FarmOpponent) that farms
## our minions and pokes the player, and 4 objectives on screen (FarmObjectives).
## Only the player's last hit on an enemy minion is CS. Reuses the Wave Control
## lane pieces: WaveTower, WaveMinion, WaveProjectile (TowerShots).
## Contract: tests/CONTRATO_farm_lane.md.
## scenario_setup keys: elo, first_wave_delay, wave_damage_enabled, waves_enabled,
## wave_interval, minions_ai, towers_active, opponent_ai, tower_last_hits_target.

## D-047 navigation (tests/CONTRATO_menu_resultado.md).
signal scene_requested(next: Node)

const PARAMS_PATH: String = "res://data/farm_mode.tres"
const DEFAULT_ELO: String = "bronze"
const TEAM_ALLY: String = WaveMinion.TEAM_ALLY
const TEAM_ENEMY: String = WaveMinion.TEAM_ENEMY
## Lane along x: allied tower on the left (enemy minions come from +x, as before).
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
## Player starts in front of the allied tower, the opponent in front of the enemy one.
const PLAYER_START_AHEAD: float = 2.5
const OPPONENT_START_AHEAD: float = 7.0
## The opponent comes back here (behind the enemy tower range edge, m from the tower).
const OPPONENT_RESPAWN_AHEAD: float = 1.5
const ACTION_MENU_BACK: StringName = &"menu_back"
## Objectives panel (top left, under the CS/timer line).
const PANEL_POS: Vector2 = Vector2(16.0, 56.0)
const PANEL_WIDTH: float = 420.0
const PANEL_PAD: float = 12.0
const PANEL_ALPHA: float = 0.78
const ROW_GAP: int = 6
const BAR_HEIGHT: float = 8.0
const NAME_FONT_SIZE: int = 18
const DETAIL_FONT_SIZE: int = 16

var auto_navigate: bool = true
var _result: Dictionary = {}
var _result_screen: Node

var _elo: String = DEFAULT_ELO
var _first_wave_delay: float = -1.0
var _wave_damage: bool = true
var _waves_enabled: bool = true
var _wave_interval: float = -1.0
var _minions_ai: bool = true
var _towers_active: bool = true
var _opponent_ai: bool = true
var _tower_target_knob: int = -1

var _params: FarmParams
var _elo_params: EloParams
var _clock: MatchClock = MatchClock.new()
var _cs: CsCounter = CsCounter.new()
var _objectives: FarmObjectives
var _allies: Array[Unit] = []
var _enemies: Array[Unit] = []
var _towers: Array[WaveTower] = []
## One element: the current opponent (also a separation group and a click target).
var _opponent_list: Array[Unit] = []
var _opponent: FarmOpponent
var _opponent_respawn_left: float = -1.0
var _separation: UnitSeparation
var _shots: TowerShots
var _dir: Vector3 = Vector3.RIGHT
var _side: Vector3 = Vector3.BACK
var _wave_timer: float = 0.0
var _waves: int = 0
var _spawned: int = 0
var _over: bool = false

var _hud: Label
var _hud_second: int = -1
var _hud_dirty: bool = true
var _ability_hud: AbilityHud
var _obj_names: Array[Label] = []
var _obj_details: Array[Label] = []
var _obj_bars: Array[ProgressBar] = []
var _fill_open: StyleBoxFlat
var _fill_done: StyleBoxFlat
var _fill_failed: StyleBoxFlat

@onready var _player: Player = $Player
@onready var _minions_root: Node3D = $Minions
@onready var _towers_root: Node3D = $Towers
@onready var _projectiles_root: Node3D = $Projectiles
@onready var _dying_root: Node3D = $Dying


func scenario_setup(cfg: Dictionary) -> void:
	_elo = str(cfg.get("elo", DEFAULT_ELO))
	_first_wave_delay = float(cfg.get("first_wave_delay", -1.0))
	_wave_damage = bool(cfg.get("wave_damage_enabled", true))
	_waves_enabled = bool(cfg.get("waves_enabled", true))
	_wave_interval = float(cfg.get("wave_interval", -1.0))
	_minions_ai = bool(cfg.get("minions_ai", true))
	_towers_active = bool(cfg.get("towers_active", true))
	_opponent_ai = bool(cfg.get("opponent_ai", true))
	_tower_target_knob = int(cfg.get("tower_last_hits_target", -1))


func _ready() -> void:
	_params = load(PARAMS_PATH) as FarmParams
	_elo_params = Difficulty.params(_elo)
	if _elo_params == null:
		push_warning("farm: unknown elo '%s', using %s" % [_elo, DEFAULT_ELO])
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
	_player.click_targets = _opponent_list
	_player.attach_fx(self)
	_shots = TowerShots.new(_projectiles_root, _player)
	_build_towers()
	_opponent_list.resize(1)
	_spawn_opponent(ENEMY_TOWER_POS - _dir * OPPONENT_START_AHEAD)
	# D-059: nobody stands on top of anybody (minions of both teams, opponent, player).
	# Runs with the minion AI on (drills place minions by hand), as in Wave Control.
	_separation = UnitSeparation.attach(self, _player, [_allies, _enemies, _opponent_list])
	_separation.enabled = _minions_ai
	var target: int = _tower_target_knob if _tower_target_knob > 0 else _params.tower_last_hits_target
	_objectives = FarmObjectives.new(_elo, target)
	_clock.finished.connect(_on_match_finished)
	_wave_timer = _first_wave_delay if _first_wave_delay >= 0.0 else _params.first_wave_delay
	_build_objective_hud()
	Log.event("farm", "started", {"elo": _elo, "wave_damage": _wave_damage})
	_update_hud()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _shots != null:
		# Pooled projectiles are out of the tree: free them with the mode.
		_shots.free_pool()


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
	var siege_radius: float = WaveMinion.BODY_RADIUS * WaveMinion.SIEGE_SCALE
	for team: Color in [Palette.TIME_ALIADO, Palette.TIME_INIMIGO]:
		Prewarm.add_unit(list, WaveMinion.MODEL, team, WaveMinion.BODY_RADIUS, team)
		Prewarm.add_unit(list, WaveMinion.MODEL, team, siege_radius, team)
	Prewarm.add_unit(list, FarmOpponent.MODEL, FarmOpponent.COLOR, FarmOpponent.BODY_RADIUS, FarmOpponent.COLOR)
	Prewarm.add_all(list, [WaveProjectile.material_for(Palette.TIME_ALIADO),
		WaveProjectile.material_for(Palette.TIME_INIMIGO), WaveProjectile.material_for(FarmOpponent.COLOR)])
	ProjectileVfx.add_prewarm(list, TowerShots.VFX_STYLES)
	_prewarm_list = list
	var warm: Prewarm = Prewarm.attach(self, list, at)
	ProjectileVfx.add_prewarm_copies(warm, TowerShots.VFX_STYLES)


func get_hud() -> AbilityHud:
	return _ability_hud


func get_params() -> FarmParams:
	return _params


## Living minions of `team`; no argument = the enemy minions (the ones that give CS).
func get_minions(team: String = TEAM_ENEMY) -> Array[Unit]:
	return _allies if team == TEAM_ALLY else _enemies


## Living enemy minions.
func get_minion_count() -> int:
	return _enemies.size()


func get_cs() -> int:
	return _cs.cs


func get_clock() -> MatchClock:
	return _clock


func is_match_over() -> bool:
	return _clock.is_over()


func get_towers() -> Array[WaveTower]:
	return _towers


## The enemy laner (never null; while dead, the body waiting for its respawn).
func get_opponent() -> Node:
	return _opponent


## The 4 objectives (FarmObjectives.IDS order): id, name, progress, done, failed.
func get_objectives() -> Array[Dictionary]:
	return _objectives.list()


## Enemy waves spawned so far.
func get_wave_count() -> int:
	return _waves


func get_projectiles() -> Array[WaveProjectile]:
	return _shots.projectiles


## Puts a minion of `team` at `pos` (also used by the waves). kind "cerco" = cannon.
func spawn_minion(team: String, pos: Vector3, kind: String = WaveMinion.KIND_NORMAL) -> Node3D:
	if team != TEAM_ALLY and team != TEAM_ENEMY:
		return null
	var ally: bool = team == TEAM_ALLY
	var m: WaveMinion = WaveMinion.new()
	_spawned += 1
	m.name = "Minion_%s_%d" % [team, _spawned]
	var goal: Vector3 = ENEMY_TOWER_POS if ally else ALLY_TOWER_POS
	m.configure(_params, team, _dir if ally else -_dir, goal, _enemies if ally else _allies)
	if kind == WaveMinion.KIND_SIEGE:
		m.make_siege(_params.siege_max_hp, _params.siege_damage, _params.siege_attack_range,
			_params.siege_attack_interval)
	if not _wave_damage:
		m.damage = 0.0
	m.ai = _minions_ai
	m.position = Vector3(pos.x, 0.0, pos.z)
	m.died.connect(_on_minion_died.bind(m))
	_minions_root.add_child(m)
	if ally:
		_allies.append(m)
	else:
		_enemies.append(m)
		# Contract (CONTRATO_kiting_farm): farm/minion_damaged per hit on a CS-able minion.
		m.damaged.connect(_on_enemy_minion_damaged.bind(m))
		if m.is_siege():
			_objectives.on_siege_spawned()
			_hud_dirty = true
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
			_wave_timer += _wave_interval if _wave_interval > 0.0 else _params.wave_interval
			_spawn_wave()
	for t: WaveTower in _towers:
		var target: Node3D = t.pick_shot(delta)
		if target != null:
			_fire(t, target)
	_shots.tick(delta)
	_tick_opponent_respawn(delta)
	_objectives.tick(_cs.cs, _clock.elapsed, _player.hp / _player.max_hp)
	if _player.hp <= 0.0:
		_player.reset_to(ALLY_TOWER_POS + _dir * PLAYER_START_AHEAD)
		Log.event("farm", "player_down", {})
		_hud_dirty = true
	var sec: int = int(ceil(_clock.remaining()))
	if sec != _hud_second or _hud_dirty:
		_update_hud()


func _spawn_wave() -> void:
	_waves += 1
	var siege: bool = _params.siege_every > 0 and _waves % _params.siege_every == 0
	for team: String in [TEAM_ALLY, TEAM_ENEMY]:
		var ally: bool = team == TEAM_ALLY
		var base: Vector3 = ALLY_TOWER_POS if ally else ENEMY_TOWER_POS
		var back: Vector3 = -_dir if ally else _dir
		var count: int = _params.wave_size + (1 if siege else 0)
		for i: int in count:
			var row: int = i / SPAWN_COLUMNS
			var col: float = SPAWN_SIDE_OFFSET if i % SPAWN_COLUMNS == 0 else -SPAWN_SIDE_OFFSET
			var kind: String = WaveMinion.KIND_NORMAL
			if siege and i == count - 1:
				# The cannon walks behind the wave, in the middle of the lane.
				kind = WaveMinion.KIND_SIEGE
				col = 0.0
			spawn_minion(team, base + back * (SPAWN_BEHIND + float(row) * SPAWN_ROW_SPACING) + _side * col, kind)
		Log.event("farm", "wave_spawned", {"team": team, "wave": _waves, "size": count, "siege": siege})


func _on_enemy_minion_damaged(amount: float, by_player: bool, m: WaveMinion) -> void:
	Log.event("farm", "minion_damaged", {"minion": m.name, "dmg": amount, "hp": m.hp, "by_player": by_player})


func _on_minion_died(by_player: bool, m: WaveMinion) -> void:
	if m.team == TEAM_ALLY:
		_allies.erase(m)
	else:
		_enemies.erase(m)
		_cs.register_kill(by_player)
		var under: bool = WaveObjectives.flat_distance(m.global_position, ALLY_TOWER_POS) <= _params.tower_range
		_objectives.on_enemy_died(by_player, m.is_siege(), under)
		if by_player:
			Log.event("farm", "last_hit", {"minion": str(m.name), "cs": _cs.cs, "under_tower": under})
			Sfx.play("last_hit", m.global_position)
		else:
			Log.event("farm", "minion_lost", {"minion": str(m.name), "siege": m.is_siege()})
	# The body stays until its death animation ends (Unit frees itself).
	m.reparent(_dying_root)
	_hud_dirty = true


func _fire(t: WaveTower, target: Node3D) -> void:
	var dmg: float = _params.tower_damage_player
	if target != _player:
		dmg = _params.tower_damage_minion if _wave_damage else 0.0
	_shots.fire_tower(t, target, dmg, _params.tower_projectile_speed)


# --- opponent -------------------------------------------------------------------

func _spawn_opponent(pos: Vector3) -> void:
	var o: FarmOpponent = FarmOpponent.new()
	o.name = "Opponent"
	o.configure(_params, _elo_params)
	o.ai = _opponent_ai
	o.farms = _wave_damage
	o.prey = _allies
	o.friends = _enemies
	o.player = _player
	o.shots = _shots
	o.allied_tower = ALLY_TOWER_POS
	o.allied_tower_range = _params.tower_range
	o.home_tower = ENEMY_TOWER_POS
	o.home_tower_range = _params.tower_range
	o.position = Vector3(pos.x, 0.0, pos.z)
	o.died.connect(_on_opponent_died)
	var old: FarmOpponent = _opponent
	_opponent = o
	_opponent_list[0] = o
	add_child(o)
	if old != null and is_instance_valid(old):
		old.queue_free()


func _on_opponent_died(by_player: bool) -> void:
	_opponent_respawn_left = _params.opponent_respawn_seconds
	Log.event("farm", "opponent_down", {"by_player": by_player})


func _tick_opponent_respawn(delta: float) -> void:
	if _opponent_respawn_left < 0.0:
		return
	_opponent_respawn_left -= delta
	if _opponent_respawn_left <= 0.0:
		_opponent_respawn_left = -1.0
		_spawn_opponent(ENEMY_TOWER_POS - _dir * OPPONENT_RESPAWN_AHEAD)
		Log.event("farm", "opponent_back", {})


# --- end of match ---------------------------------------------------------------

func _on_match_finished() -> void:
	if _over:
		return
	_over = true
	_player.set_active(false)
	for u: Unit in _allies:
		(u as WaveMinion).ai = false
	for u: Unit in _enemies:
		(u as WaveMinion).ai = false
	_opponent.ai = false
	_shots.clear()
	var elapsed: float = _clock.elapsed
	var hp_ratio: float = _player.hp / _player.max_hp
	_objectives.finish(_cs.cs, elapsed, hp_ratio)
	var result: Dictionary = MatchResult.farm(_elo, _cs.cs, elapsed, hp_ratio, _objectives.snapshot())
	Sfx.play("match_end")
	Log.event("match", "ended", {
		"mode": "farm", "elo_played": _elo, "cs": _cs.cs, "cs_per_min": result.get("cs_per_min"),
		"hp_ratio": hp_ratio, "seconds": elapsed, "rating": result.get("rating"),
	})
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


## "Objetivos" panel, top left: per objective its name, a progress bar and a detail line.
func _build_objective_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ObjectivesHud"
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ObjectivesPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = PANEL_POS
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	var style: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(Palette.NEUTRO_ESCURO, PANEL_ALPHA), Palette.ARENA_LINHA)
	style.set_content_margin_all(PANEL_PAD)
	panel.add_theme_stylebox_override(&"panel", style)
	layer.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", ROW_GAP)
	panel.add_child(col)
	col.add_child(_hud_label("Objetivos", UiStyle.SIZE_SMALL, Palette.CRISTAL_BASE))
	_fill_open = UiStyle.box(Palette.AGUA_BASE, Palette.AGUA_BASE, 0)
	_fill_done = UiStyle.box(Palette.VIDA, Palette.VIDA, 0)
	_fill_failed = UiStyle.box(Palette.DANO, Palette.DANO, 0)
	var back: StyleBoxFlat = UiStyle.box(Palette.ARENA_CHAO, Palette.ARENA_LINHA, 0)
	for o: Dictionary in _objectives.list():
		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(row)
		var name_label: Label = _hud_label(str(o["name"]), NAME_FONT_SIZE, Palette.NEUTRO_CLARO)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		_obj_names.append(name_label)
		var detail: Label = _hud_label("", DETAIL_FONT_SIZE, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(detail)
		_obj_details.append(detail)
		var bar: ProgressBar = ProgressBar.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.step = 0.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(PANEL_WIDTH - PANEL_PAD * 2.0, BAR_HEIGHT)
		bar.add_theme_stylebox_override(&"background", back)
		bar.add_theme_stylebox_override(&"fill", _fill_open)
		col.add_child(bar)
		_obj_bars.append(bar)
	add_child(layer)


static func _hud_label(text: String, size: int, color: Color) -> Label:
	var l: Label = UiStyle.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _update_hud() -> void:
	_hud_dirty = false
	if _hud == null:
		return
	_hud_second = int(ceil(_clock.remaining()))
	var status: String = "  -  FIM" if _over else ""
	_hud.text = "Farm  %s  |  CS %d  |  %d:%02d%s" % [
		Flow.elo_name(_elo), _cs.cs, _hud_second / 60, _hud_second % 60, status]
	_update_objective_hud()


## Refreshed once a second and on events (kills, cannon, falls): no per-frame strings.
func _update_objective_hud() -> void:
	if _obj_bars.is_empty():
		return
	var list: Array[Dictionary] = _objectives.list()
	for i: int in list.size():
		var o: Dictionary = list[i]
		var done: bool = bool(o["done"])
		var failed: bool = bool(o["failed"])
		_obj_bars[i].value = float(o["progress"])
		_obj_bars[i].add_theme_stylebox_override(&"fill",
			_fill_done if done else (_fill_failed if failed else _fill_open))
		_obj_names[i].add_theme_color_override(&"font_color",
			Palette.VIDA if done else (Palette.DANO if failed else Palette.NEUTRO_CLARO))
		_obj_details[i].text = _detail(i, done, failed)


func _detail(i: int, done: bool, failed: bool) -> String:
	var state: String = ""
	if done:
		state = "  ok"
	elif failed:
		state = "  falhou"
	match i:
		FarmObjectives.I_CS:
			var cpm: float = FarmObjectives.cs_per_min(_cs.cs, _clock.elapsed)
			return "%s agora%s" % [("%.1f" % cpm).replace(".", ","), state]
		FarmObjectives.I_TOWER:
			return "%d/%d%s" % [_objectives.tower_count(), _objectives.tower_target(), state]
		FarmObjectives.I_SIEGE:
			return "%d/%d seus%s" % [
				_objectives.sieges_by_player(), _objectives.sieges_spawned(), state]
	return "%d%%%s" % [roundi(_player.hp / _player.max_hp * 100.0), state]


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
