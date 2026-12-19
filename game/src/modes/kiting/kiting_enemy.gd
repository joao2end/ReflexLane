class_name KitingEnemy
extends Unit
## Kiting chaser (enemy_type "melee"). Walks to the player and, in melee range, winds
## up an attack; the hit lands only if the player is still close at the end of
## the windup (so good kiting dodges it). Stats from EloParams.
## Base of the shooter too (KitingShooter, enemy_type "ranged", D-030).

const BODY_RADIUS: float = 0.45
## Height of the Imp model (imp.manifest.json), used to place the health bar.
const BODY_HEIGHT: float = 1.7
const ATTACK_RANGE: float = 1.6
const ATTACK_WINDUP: float = 0.25
## The windup still lands if the player is within ATTACK_RANGE * this.
const WINDUP_LEASH: float = 1.25
## Float tolerance when deciding "in range" after walking up to ATTACK_RANGE.
const RANGE_EPSILON: float = 0.01
## Where the "hit" event sits in the attack clip (art/blender/assets/imp.py): the
## clip is sped up so the swing lands when the windup ends.
const ATTACK_HIT_FRACTION: float = 0.45
const MODEL: PackedScene = preload("res://assets/models/imp.glb")
## D-074 navigation: seconds between path checks toward the player (each enemy staggers
## its first check), and how close (m) a waypoint counts as reached.
const REPATH_SECONDS: float = 0.35
const WAYPOINT_EPSILON: float = 0.15
## D-134: the boss carries meta "chefe" = true, a mark of its own (child BOSS_MARK_NODE: a golden
## crown over the head and a red ring on the ground) and a bigger model (size_mult).
const BOSS_META: StringName = &"chefe"
const BOSS_MARK_NODE: String = "ChefeMarca"
const BOSS_CROWN_LIFT: float = 1.0
const BOSS_CROWN_RADII: Vector2 = Vector2(0.22, 0.34)
const BOSS_CROWN_ENERGY: float = 2.4
const BOSS_AURA_RADII: Vector2 = Vector2(0.62, 0.74)
const BOSS_AURA_LIFT: float = 0.04
const BOSS_AURA_ENERGY: float = 1.6
## D-158 phase 3: the elite mark (a bronze ring on the ground and a small band over the head;
## matte amber, no neon) and its node name.
const ELITE_MARK_NODE: String = "EliteMark"
const ELITE_RING_RADII: Vector2 = Vector2(0.5, 0.6)
const ELITE_RING_LIFT: float = 0.05
const ELITE_BAND_RADII: Vector2 = Vector2(0.12, 0.17)
const ELITE_BAND_LIFT: float = 0.45
const ELITE_ENERGY: float = 0.35

## D-138: formation states (tests/CONTRATO_formacoes_d138.md). "" = not in a formation.
const FS_HOLD: String = "hold"
const FS_ENGAGE: String = "engage"
const FS_CHARGE: String = "charge"
const FS_DASH: String = "dash"
const FS_RECOVER: String = "recover"
const FS_CHANNEL: String = "channel"
const FS_REPOSITION: String = "reposition"
## Closer than this (m) to its slot, a holding enemy stands.
const SLOT_EPSILON: float = 0.08
## Poses (purely visual): guard up of the barrier (deg back), crouch of a charging tip
## (weight at start / full), lean into the dash (deg), the channel stance.
const GUARD_LEAN_DEG: float = 8.0
const GUARD_CROUCH: float = 0.25
const CHARGE_CROUCH_START: float = 0.45
const DASH_LEAN_DEG: float = 22.0
const CHANNEL_LEAN_DEG: float = 6.0
## Walk clip speed bounds while holding a formation pace.
const PACE_ANIM_MIN: float = 0.45
const PACE_ANIM_MAX: float = 1.6
## A dash that moved less than this fraction of its step hit something: it ends.
const DASH_BLOCKED: float = 0.5

## D-138: an escort blast exploded at `at` (the mode draws the flash).
signal formation_blast(at: Vector3, radius: float)

static var _boss_crown_mesh: TorusMesh
static var _boss_aura_mesh: TorusMesh
static var _boss_crown_mat: StandardMaterial3D
static var _boss_aura_mat: StandardMaterial3D

## KitingRun.ENEMY_MELEE or KitingRun.ENEMY_RANGED.
var enemy_type: String = KitingRun.ENEMY_MELEE
var move_speed: float = 0.0
var attack_damage: float = 0.0
var attack_cooldown: float = 1.0
## Seconds between starting a swing and landing it (EloParams.enemy_attack_windup; the
## Kiting numbers keep ATTACK_WINDUP, the D-096 Melee submode tunes it).
var attack_windup: float = ATTACK_WINDUP
var active: bool = true
## Test/drill setup (kiting key enemies_passive): never moves nor attacks.
var passive: bool = false
## D-074: walkable map of the mode (null = open flat ground: straight chase).
var terrain: TerrainMap = null
## D-080/D-124: attacks start on the beat grid of the track playing, in the track time
## (MusicDirector.get_grid_time) while the match clock runs (both null = start at once).
var beat: BeatClock = null
var match_clock: MatchClock = null
## D-134: name of the boss on screen ("" for a regular) and how many times bigger it is drawn.
var boss_name: String = ""
var size_mult: float = 1.0
## D-138: the formation of its wave (EnemyFormations ids, "" = none), its role there
## (EnemyFormations.roles), its state (FS_*) and, in the pincer, its group (0 = pinca_a).
var formation_id: String = ""
var formation_role: String = ""
var formation_state: String = ""
var formation_group: int = 0
## D-138: a pooled unit (the boss escort): leaves the tree after its death, the mode reuses it.
var pooled: bool = false

var _formation: KitingFormation
var _slot: Vector3 = Vector3.ZERO
var _hold_speed: float = 0.0
## Charge / dash / recover / channel timers (s) and the action numbers.
var _form_left: float = 0.0
var _form_total: float = 0.0
var _dash_dir: Vector3 = Vector3.ZERO
var _dash_done: float = 0.0
var _dash_hit: bool = false
var _blast_at: Vector3 = Vector3.ZERO
var _telegraph_progress: float = 0.0
## The visual warning of its role (FormationTelegraph), built when it takes the role.
var _glow: Node3D
var _circle: Node3D

var _player: Player
var _cooldown_left: float = 0.0
var _windup_left: float = -1.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _repath_left: float = 0.0
## D-158 pressure: hp and damage of this enemy before the pressure factor of the match.
var _base_max_hp: float = 0.0
var _base_damage: float = 0.0
## D-158 phase 3: an elite of the items (more hp, bigger, marked).
var _elite: bool = false

static var _elite_ring_mesh: TorusMesh
static var _elite_band_mesh: TorusMesh
static var _elite_mat: StandardMaterial3D


func configure(p: EloParams, player: Player) -> void:
	max_hp = p.enemy_max_hp
	move_speed = p.enemy_move_speed
	attack_damage = p.enemy_attack_damage
	attack_cooldown = p.enemy_attack_cooldown
	attack_windup = p.enemy_attack_windup
	_player = player
	_base_max_hp = max_hp
	_base_damage = attack_damage


func body_radius() -> float:
	return BODY_RADIUS


## D-134: turns this (not yet in the tree) enemy into the boss of its type: meta "chefe", name,
## bigger model and the boss numbers of `p` (hp x boss_hp_mult, walk x boss_speed_mult, windup
## x boss_windup_mult; damage and range stay the type's).
func make_boss(p: EloParams, display_name: String, scale: float) -> void:
	set_meta(BOSS_META, true)
	boss_name = display_name
	size_mult = scale
	max_hp = p.enemy_max_hp * p.boss_hp_mult
	_base_max_hp = max_hp
	move_speed = p.enemy_move_speed * p.boss_speed_mult
	_scale_windup(p.boss_windup_mult)


## D-158 pressure: hp and damage = the base x the factors (call before it enters the field; the
## hp is reset to the new max by reset_state / _ready).
func apply_pressure(hp_mult: float, damage_mult: float) -> void:
	max_hp = _base_max_hp * hp_mult
	attack_damage = _base_damage * damage_mult


func is_boss() -> bool:
	return has_meta(BOSS_META) and bool(get_meta(BOSS_META))


## D-158 phase 3: turns this regular (call before the pressure and before it enters the field)
## into an elite: hp x hp_mult, scale x scale_mult and the "EliteMark".
func make_elite(hp_mult: float, scale_mult: float) -> void:
	if _elite or is_boss():
		return
	_elite = true
	_base_max_hp *= hp_mult
	max_hp = _base_max_hp
	scale = Vector3.ONE * scale_mult
	if is_node_ready():
		_add_elite_mark()


func is_elite() -> bool:
	return _elite


func _add_elite_mark() -> void:
	if get_node_or_null(ELITE_MARK_NODE) != null:
		return
	elite_materials()
	var mark: Node3D = Node3D.new()
	mark.name = ELITE_MARK_NODE
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "Anel"
	ring.mesh = _elite_ring_mesh
	ring.material_override = _elite_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0.0, ELITE_RING_LIFT, 0.0)
	mark.add_child(ring)
	var band: MeshInstance3D = MeshInstance3D.new()
	band.name = "Faixa"
	band.mesh = _elite_band_mesh
	band.material_override = _elite_mat
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	band.position = Vector3(0.0, _body_height() + ELITE_BAND_LIFT, 0.0)
	mark.add_child(band)
	add_child(mark)


## D-158 phase 3: the shared material of the elite mark (the mode prewarm lists it).
static func elite_materials() -> Array[Material]:
	if _elite_mat == null:
		_elite_ring_mesh = TorusMesh.new()
		_elite_ring_mesh.inner_radius = ELITE_RING_RADII.x
		_elite_ring_mesh.outer_radius = ELITE_RING_RADII.y
		_elite_band_mesh = TorusMesh.new()
		_elite_band_mesh.inner_radius = ELITE_BAND_RADII.x
		_elite_band_mesh.outer_radius = ELITE_BAND_RADII.y
		var c: Color = LootParams.get_default().elite_color
		_elite_mat = Arena.material(c, true)
		_elite_mat.emission_enabled = true
		_elite_mat.emission = c
		_elite_mat.emission_energy_multiplier = ELITE_ENERGY
	return [_elite_mat]


## Windup of this type times `mult` (the melee swing).
func _scale_windup(mult: float) -> void:
	attack_windup *= mult


func _body_height() -> float:
	return BODY_HEIGHT * size_mult


func _build_visuals() -> void:
	_attach_model(MODEL, Palette.TIME_INIMIGO)
	if size_mult != 1.0:
		_model.model.scale *= size_mult
		var ring: Node3D = get_node_or_null(NodePath(UnitModel.RING_NODE)) as Node3D
		if ring != null:
			ring.scale = Vector3.ONE * size_mult
	if is_boss():
		_add_boss_mark()
	elif _elite:
		_add_elite_mark()


## D-134: crown over the head and ring on the ground (shared meshes and materials).
func _add_boss_mark() -> void:
	boss_materials()
	var mark: Node3D = Node3D.new()
	mark.name = BOSS_MARK_NODE
	var crown: MeshInstance3D = MeshInstance3D.new()
	crown.name = "Coroa"
	crown.mesh = _boss_crown_mesh
	crown.material_override = _boss_crown_mat
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.position = Vector3(0.0, _body_height() + BOSS_CROWN_LIFT, 0.0)
	mark.add_child(crown)
	var aura: MeshInstance3D = MeshInstance3D.new()
	aura.name = "Aura"
	aura.mesh = _boss_aura_mesh
	aura.material_override = _boss_aura_mat
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.position = Vector3(0.0, BOSS_AURA_LIFT, 0.0)
	aura.scale = Vector3.ONE * size_mult
	mark.add_child(aura)
	add_child(mark)


## D-134: the shared materials of the boss mark (the mode prewarm lists them).
static func boss_materials() -> Array[Material]:
	if _boss_crown_mat == null:
		_boss_crown_mesh = TorusMesh.new()
		_boss_crown_mesh.inner_radius = BOSS_CROWN_RADII.x
		_boss_crown_mesh.outer_radius = BOSS_CROWN_RADII.y
		_boss_aura_mesh = TorusMesh.new()
		_boss_aura_mesh.inner_radius = BOSS_AURA_RADII.x
		_boss_aura_mesh.outer_radius = BOSS_AURA_RADII.y
		_boss_crown_mat = Arena.material(Palette.CRISTAL_BASE, true)
		_boss_crown_mat.emission_enabled = true
		_boss_crown_mat.emission = Palette.CRISTAL_BASE
		_boss_crown_mat.emission_energy_multiplier = BOSS_CROWN_ENERGY
		_boss_aura_mat = Arena.material(Palette.DANO, true)
		_boss_aura_mat.emission_enabled = true
		_boss_aura_mat.emission = Palette.DANO
		_boss_aura_mat.emission_energy_multiplier = BOSS_AURA_ENERGY
	return [_boss_crown_mat, _boss_aura_mat]


## D-134: a pooled boss leaves the tree when its death animation ends (the mode reuses it).
func _death_finished() -> void:
	if not is_boss() and not pooled:
		super._death_finished()
		return
	_death_left = -1.0
	var parent: Node = get_parent()
	if parent != null:
		parent.remove_child(self)


## Winding up an attack (D-138: a formation charge or channel is a wind up too).
func is_winding_up() -> bool:
	return _windup_left >= 0.0 or formation_state == FS_CHARGE or formation_state == FS_CHANNEL


## Interrupts a windup when crowd controlled (stunned units do not attack).
func stun(seconds: float) -> void:
	super.stun(seconds)
	_cancel_windup()


func knock_back(dest: Vector3, seconds: float, stun_seconds: float) -> void:
	super.knock_back(dest, seconds, stun_seconds)
	_cancel_windup()


func _cancel_windup() -> void:
	_windup_left = -1.0


## Phase restart (D-037): back to full hp, no attack under way, active again.
func reset_state() -> void:
	super.reset_state()
	_cooldown_left = 0.0
	_cancel_windup()
	active = true
	_path.clear()
	_repath_left = 0.0
	_end_telegraph()


func _unit_physics(delta: float) -> void:
	if not active or passive or _dead or _player == null:
		return
	if in_formation_control():
		_cooldown_left = maxf(_cooldown_left - delta, 0.0)
		_formation_physics(delta)
		return
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	var to: Vector3 = _player.global_position - global_position
	to.y = 0.0
	var dist: float = to.length()
	if _windup_left >= 0.0:
		_windup_left -= delta
		if _windup_left <= 0.0:
			_windup_left = -1.0
			_cooldown_left = attack_cooldown
			if dist <= ATTACK_RANGE * WINDUP_LEASH:
				_player.take_hit(attack_damage, str(name))
		return
	if dist > ATTACK_RANGE + RANGE_EPSILON:
		_chase(minf(move_speed * delta, dist - ATTACK_RANGE), delta)
	else:
		_model.face(to)
		if _cooldown_left <= 0.0 and not _player.is_stealthed() and _on_beat(delta):
			_windup_left = attack_windup
			_model.play_attack(attack_windup / ATTACK_HIT_FRACTION)
			_log_attack_start()


## D-080: this physics step is the one nearest a point of the attack grid (or there is no grid).
func _on_beat(delta: float) -> bool:
	return beat == null or match_clock == null or beat.crossed_grid(MusicDirector.get_grid_time() + delta * 0.5, delta)


func _log_attack_start() -> void:
	var t: float = match_clock.elapsed if match_clock != null else 0.0
	Log.event("combat", "enemy_attack_start", {"by": str(name), "type": enemy_type, "t": t})


## Walks `step` meters toward the player: straight when nothing is in the way, else
## along a TerrainMap path (rechecked every REPATH_SECONDS); walls and cliffs stop it.
func _chase(step: float, delta: float) -> void:
	_walk_to(_player.global_position, step, delta)


## Walks `step` meters toward `target` (D-138: a formation slot; else the player).
func _walk_to(target: Vector3, step: float, delta: float) -> void:
	step *= get_slow_factor()  # D-116: Lanca de Geada / Vento trail
	var before: Vector3 = global_position
	var goal: Vector3 = target
	if terrain != null:
		_repath_left -= delta
		if _repath_left <= 0.0:
			_repath_left = REPATH_SECONDS
			_path_i = 0
			_path.clear()
			if not terrain.is_clear(before, goal):
				terrain.find_path(before, goal, _path)
		while _path_i < _path.size() and Vector2(_path[_path_i].x - before.x, _path[_path_i].z - before.z).length() <= WAYPOINT_EPSILON:
			_path_i += 1
		if _path_i < _path.size():
			goal = _path[_path_i]
	var to: Vector3 = goal - before
	to.y = 0.0
	var d: float = to.length()
	if d > RANGE_EPSILON:
		global_position += to * (minf(step, d) / d)
	if terrain != null:
		global_position = terrain.settle(before, global_position)


## Keeps the body on the ground while pushed (E) or stunned.
func _tick_crowd_control(delta: float) -> bool:
	var held: bool = super(delta)
	if held and terrain != null:
		var p: Vector3 = global_position
		global_position = Vector3(p.x, terrain.get_ground_height(p.x, p.z), p.z)
	return held


# --- D-138 formations -----------------------------------------------------------

## Takes role `role` in `group` (pincer group `group_index`): holds its slot from now on. The
## visual warning of the role is built here, once (FormationTelegraph, hidden until used).
func join_formation(group: KitingFormation, role: String, group_index: int) -> void:
	_formation = group
	formation_id = group.id
	formation_role = role
	formation_group = group_index
	formation_state = FS_HOLD
	_end_telegraph()
	_path.clear()
	_repath_left = 0.0
	if role == EnemyFormations.ROLE_TIP and _glow == null:
		_glow = FormationTelegraph.build_glow(_body_height())
		add_child(_glow)
	if role == EnemyFormations.ROLE_ESCORT and enemy_type != KitingRun.ENEMY_MELEE and _circle == null:
		_circle = FormationTelegraph.build_circle()
		# The circle is around her, not the guard: it stays drawn even when the fog hides the
		# guard (a child of the mode, next to the units' container, not of this unit).
		var holder: Node = get_parent().get_parent() if get_parent() != null else null
		if holder != null:
			holder.add_child(_circle)
		else:
			add_child(_circle)


## Out of any formation (plain chase / shoot).
func leave_formation() -> void:
	_end_telegraph()
	_formation = null
	formation_id = ""
	formation_role = ""
	formation_state = ""
	formation_group = 0


## The slot it walks to while holding (world).
func get_formation_slot() -> Vector3:
	return _slot


## The visual warning of its role (charge glow of the tip, channel circle of an escort), or null.
func get_formation_telegraph() -> Node3D:
	if formation_role == EnemyFormations.ROLE_TIP:
		return _glow
	if formation_role == EnemyFormations.ROLE_ESCORT:
		return _circle
	return null


## 0..1 growing while it charges / channels; 0 otherwise.
func get_telegraph_progress() -> float:
	return _telegraph_progress if formation_state == FS_CHARGE or formation_state == FS_CHANNEL else 0.0


## Holding, charging, dashing, recovering or channeling: the formation drives it.
func in_formation_control() -> bool:
	return formation_state == FS_HOLD or formation_state == FS_CHARGE or formation_state == FS_DASH \
			or formation_state == FS_RECOVER or formation_state == FS_CHANNEL


## The group sets its slot each frame and the speed (m/s) it may walk to keep up with it.
func set_formation_slot(slot: Vector3, speed: float) -> void:
	_slot = slot
	_hold_speed = minf(move_speed, speed)


## Leaves the formation to fight (plain chase / shoot).
func formation_engage() -> void:
	formation_state = FS_ENGAGE
	_end_telegraph()
	_path.clear()
	_repath_left = 0.0
	_on_leave_formation()


## Hook: it just left its formation to fight on its own (a shooter may fan out first).
func _on_leave_formation() -> void:
	pass


## Back to holding its slot (an escort she left behind).
func formation_hold() -> void:
	formation_state = FS_HOLD
	_end_telegraph()
	_path.clear()
	_repath_left = 0.0


## The line it held is gone (barrier): it fights on its own, keeping its range.
func formation_reposition() -> void:
	formation_state = FS_REPOSITION
	_end_telegraph()
	_path.clear()
	_repath_left = 0.0
	_on_leave_formation()


## Wedge tip: crouches and charges `seconds` (growing glow), then dashes along `dir`.
func start_charge(dir: Vector3, seconds: float) -> void:
	var d: Vector3 = Vector3(dir.x, 0.0, dir.z)
	_dash_dir = d.normalized() if d.length_squared() > 0.000001 else Vector3(0.0, 0.0, 1.0)
	formation_state = FS_CHARGE
	_form_total = maxf(seconds, 0.001)
	_form_left = _form_total
	_telegraph_progress = 0.0
	_cancel_windup()
	if _model != null:
		_model.face(_dash_dir)
	if _glow != null:
		FormationTelegraph.show_glow(_glow, 0.0)
	var p: Vector3 = global_position
	Log.event("formation", "telegraph", {"id": formation_id, "action": "dash", "x": p.x, "z": p.z, "seconds": seconds})


## Escort: channels `seconds` a blast centered on `at` (the circle grows there), then explodes.
func start_channel(at: Vector3, seconds: float) -> void:
	formation_state = FS_CHANNEL
	_form_total = maxf(seconds, 0.001)
	_form_left = _form_total
	_telegraph_progress = 0.0
	_blast_at = at
	_cancel_windup()
	_update_channel_visual()
	Log.event("formation", "telegraph", {"id": formation_id, "action": "aoe", "x": at.x, "z": at.z, "seconds": seconds})


func _end_telegraph() -> void:
	_telegraph_progress = 0.0
	if _glow != null:
		_glow.visible = false
	if _circle != null:
		_circle.visible = false
	if _model != null:
		_model.pose_crouch = 0.0
		_model.pose_lean = 0.0
		_model.locomotion_speed = 1.0


## One step of the formation-driven states (hold, charge, dash, recover, channel).
func _formation_physics(delta: float) -> void:
	match formation_state:
		FS_HOLD:
			_hold_slot(delta)
		FS_CHARGE:
			_form_left -= delta
			_telegraph_progress = clampf(1.0 - _form_left / _form_total, 0.0, 1.0)
			_model.face(_dash_dir)
			_model.pose_crouch = lerpf(CHARGE_CROUCH_START, 1.0, _telegraph_progress)
			if _glow != null:
				FormationTelegraph.show_glow(_glow, _telegraph_progress)
			if _form_left <= 0.0:
				_begin_dash()
		FS_DASH:
			_dash_step(delta)
		FS_RECOVER:
			_form_left -= delta
			if _form_left <= 0.0:
				formation_engage()
		FS_CHANNEL:
			_form_left -= delta
			_telegraph_progress = clampf(1.0 - _form_left / _form_total, 0.0, 1.0)
			_update_channel_visual()
			if _form_left <= 0.0:
				_blast()


## Walks to its slot at the formation pace (slow and in step), or stands facing her there.
func _hold_slot(delta: float) -> void:
	var to: Vector3 = _slot - global_position
	to.y = 0.0
	var d: float = to.length()
	var guard: bool = formation_role == EnemyFormations.ROLE_GUARD and enemy_type == KitingRun.ENEMY_MELEE
	_model.pose_lean = -GUARD_LEAN_DEG if guard else 0.0
	_model.pose_crouch = GUARD_CROUCH if guard else 0.0
	_model.locomotion_speed = clampf(_hold_speed / maxf(move_speed, 0.001), PACE_ANIM_MIN, PACE_ANIM_MAX)
	if d > SLOT_EPSILON and not _holds_range():
		_walk_to(_slot, minf(_hold_speed * delta, d), delta)
	else:
		_model.face(_player.global_position - global_position)


## A shooter holding its slot never walks closer to her than its attack range (it shoots from
## there, like out of formation); the melee always may.
func _holds_range() -> bool:
	return false


func _begin_dash() -> void:
	formation_state = FS_DASH
	_dash_done = 0.0
	_dash_hit = false
	_telegraph_progress = 0.0
	if _glow != null:
		_glow.visible = false
	_model.pose_crouch = 0.0
	_model.pose_lean = DASH_LEAN_DEG
	var p: Vector3 = global_position
	Log.event("formation", "action", {"id": formation_id, "action": "dash", "x": p.x, "z": p.z})


## The dash: straight and very fast along the locked line, up to dash_distance; stops on a
## wall or when it reaches her. Touching her on the way is a melee hit (D-025).
func _dash_step(delta: float) -> void:
	var g: KitingFormation = _formation
	var speed: float = g.dash_speed if g != null else move_speed
	var total: float = g.dash_distance if g != null else 0.0
	var half: float = g.dash_half_width if g != null else BODY_RADIUS
	var step: float = minf(speed * delta, maxf(total - _dash_done, 0.0))
	var before: Vector3 = global_position
	var after: Vector3 = before + _dash_dir * step
	if terrain != null:
		after = terrain.settle(before, after)
	global_position = after
	var moved: float = Vector2(after.x - before.x, after.z - before.z).length()
	_dash_done += step
	var to: Vector3 = _player.global_position - after
	to.y = 0.0
	var reach: float = to.length()
	if not _dash_hit and reach <= half + Player.BODY_RADIUS:
		_dash_hit = true
		if not _player.is_invulnerable():
			_end_dash()
			_player.take_hit(attack_damage, str(name))
			return
	if _dash_done >= total - 0.0001 or moved < step * DASH_BLOCKED or reach <= BODY_RADIUS + Player.BODY_RADIUS:
		_end_dash()


func _end_dash() -> void:
	formation_state = FS_RECOVER
	_model.pose_lean = 0.0
	_form_left = _formation.recover_seconds if _formation != null else 0.0
	_cooldown_left = maxf(_cooldown_left, attack_cooldown)


func _update_channel_visual() -> void:
	var r: float = _formation.aoe_radius if _formation != null else 1.0
	if _model != null:
		_model.pose_lean = -CHANNEL_LEAN_DEG
		_model.face(_blast_at - global_position)
	if _circle != null and is_inside_tree():
		FormationTelegraph.show_circle(_circle, _blast_at, r, _telegraph_progress)


## The channel ends: the blast hits her if she is still inside the circle (D-025).
func _blast() -> void:
	var r: float = _formation.aoe_radius if _formation != null else 1.0
	var at: Vector3 = _blast_at
	formation_hold()
	Log.event("formation", "action", {"id": formation_id, "action": "aoe", "x": at.x, "z": at.z, "radius": r})
	formation_blast.emit(at, r)
	var her: Vector3 = _player.global_position
	if Vector2(her.x - at.x, her.z - at.z).length() <= r and not _player.is_invulnerable():
		_player.take_hit(attack_damage, str(name), KitingRun.HIT_ABILITY)
