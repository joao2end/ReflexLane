class_name Player
extends Node3D
## Player champion: the Quaternius heroine (D-041) with a blue team ring (D-042). Right click (action move_command, D-004) on
## the ground moves; on a target attacks it; S (action stop, D-033) stops.
## Stats come from EloParams; the ability kit (D-031, D-032) from KitParams
## (res://data/kit_jogavel.tres). Original names (D-013):
##   Q Slick Glide - short dash toward the cursor; next basic attack deals bonus damage.
##   W Current (D-069) - instant move speed boost (x (1 + w_speed_bonus)) for w_duration.
##   Undertow (innate passive, no key; was the old W) - every 3rd consecutive hit on the
##     same target adds true damage.
##   E Tide Shield (Kiting, D-105) - a water bubble for e_shield_seconds that blocks every
##     monster projectile that would reach her (the mode asks is_e_shield_up()); no target.
##     In the Reflexo the E is a dash instead (D-092/D-099, e_dash_enabled).
##   R Flood Hour - bonus attack damage for a while; Q also grants brief stealth.
##   D Flash - instant blink toward the cursor, capped at flash_distance.
##   F Heal - instant heal plus a short move speed bonus.

## `kind`: "auto" | "projectile" | "ability" (D-025, see KitingRun.HIT_*).
signal hit_taken(amount: float, kind: String)
signal attack_landed(target: Unit)
## A kit ability actually went off (not on cooldown / out of range): "q", "w", "e", "r", "d" or "f".
signal ability_cast(slot: String)
## D-105: she was stunned for `seconds` (Atordoador bolt): no moving, attacking or abilities.
signal stunned(seconds: float)
## A movement command was accepted: command_move, cast_flash or cast_q (D-051 reaction time).
signal command_issued
## D-060: a shield charge absorbed a hit (no hp lost, not counted as a hit).
signal hit_blocked(kind: String)

const BODY_RADIUS: float = 0.4
## Heroine model (D-041, art/blender/assets/heroina.py).
const MODEL: PackedScene = preload("res://assets/models/heroina.glb")
const ANIM_CAST_Q: StringName = &"cast_q"
## How close (m, on the ground) a right click must be to a unit to target it.
const PICK_RADIUS: float = 1.2
## Health bar height above the player's feet (m); the heroine is ~1.8 m tall.
const BAR_HEIGHT: float = 2.15
## D-039 indicator: ring at the attack range shown while A is armed (always, any elo:
## it is control feedback, not a range marker of D-026).
const ATTACK_MOVE_RING_WIDTH: float = 0.12
const ATTACK_MOVE_RING_HEIGHT: float = 0.03
const ATTACK_MOVE_INDICATOR: String = "AttackMoveIndicator"
const ARRIVE_EPSILON: float = 0.05
const MARKER_WIDTH: float = 0.08
const MARKER_HEIGHT: float = 0.02
const ACTION_MOVE: StringName = &"move_command"
const ACTION_STOP: StringName = &"stop"
const ACTION_ATTACK_MOVE: StringName = &"attack_move"
const ACTION_SELECT: StringName = &"select"
const HIT_KIND_AUTO: String = "auto"
const ACTION_Q: StringName = &"ability_q"
const ACTION_W: StringName = &"ability_w"
const ACTION_E: StringName = &"ability_e"
const ACTION_R: StringName = &"ability_r"
const ACTION_D: StringName = &"spell_d"
const ACTION_F: StringName = &"spell_f"
const KIT_PATH: String = "res://data/kit_jogavel.tres"
## Physics layer value of the map walls (layer 2, TerrainMap.build_collision).
const WALL_LAYER: int = 2
const DEFAULT_FACING: Vector3 = Vector3(0.0, 0.0, -1.0)
const STEALTH_ALPHA: float = 0.35
## Rendered frames the shader prewarm copies (stealth model, projectiles, effects) stay
## on screen at load, so their pipelines compile before play (bug 2).
const PREWARM_FRAMES: int = 3
const PREWARM_NODE: String = "Prewarm"
## Cooldown slots (cooldown_remaining accepts "q", "w", "e", "r", "d", "f").
const SLOT_Q: int = 0
const SLOT_E: int = 1
const SLOT_R: int = 2
const SLOT_D: int = 3
const SLOT_F: int = 4
const SLOT_W: int = 5
## D-106: Space jump of the Reflexo with the road (cooldown_remaining("jump")).
const SLOT_JUMP: int = 6
const SLOT_COUNT: int = 7
## D-106 (Reflexo with the road): the E dash always goes forward (road_forward); the cursor
## only tilts it sideways up to this many degrees. A cursor this close to straight behind (or
## on her) gives a straight dash.
const E_DASH_MAX_TILT_DEG: float = 45.0
const E_DASH_BEHIND_DEG: float = 1.0
## D-106 hook: hanging, her feet are this far under the ring center (hands on the ring); the
## line leaves her hands at this height over her feet.
const HOOK_HANG_DROP: float = 1.9
const HOOK_HAND_HEIGHT: float = 1.75
const HOOK_NONE: int = 0
const HOOK_PULL: int = 1
const HOOK_HANG: int = 2
## Slack on the hook timers (float sums of the fixed delta).
const HOOK_EPSILON: float = 0.0001
const ACTION_JUMP: StringName = &"center_camera"
## D-060 augment stats (tests/CONTRATO_aprimoramentos.md): value = (base + sum of
## adds) * product of muls. Index constants follow AUGMENT_STATS.
const AUGMENT_STATS: PackedStringArray = [
	"move_speed", "flash_cooldown", "flash_distance", "q_cooldown", "q_dash_distance",
	"heal_amount", "heal_cooldown", "heal_speed_bonus", "heal_speed_seconds",
	"body_radius", "shield_hits", "warn_bonus_seconds", "cooldown_mult", "max_hits_bonus",
]
const STAT_MOVE_SPEED: int = 0
const STAT_FLASH_COOLDOWN: int = 1
const STAT_FLASH_DISTANCE: int = 2
const STAT_Q_COOLDOWN: int = 3
const STAT_Q_DASH_DISTANCE: int = 4
const STAT_HEAL_AMOUNT: int = 5
const STAT_HEAL_COOLDOWN: int = 6
const STAT_HEAL_SPEED_BONUS: int = 7
const STAT_HEAL_SPEED_SECONDS: int = 8
const STAT_BODY_RADIUS: int = 9
const STAT_SHIELD_HITS: int = 10
const STAT_WARN_BONUS: int = 11
## D-067: multiplies the full cooldown of Q, W (D-069), E, R, D and F (base 1).
const STAT_COOLDOWN_MULT: int = 12
## D-067: extra hits of max life (only the Reflexo mode reads it; base 0).
const STAT_MAX_HITS_BONUS: int = 13

var max_hp: float = 1.0
var hp: float = 1.0:
	set = _set_hp
var move_speed: float = 0.0
## Attack damage without buffs; attack_damage() adds the active bonuses.
var base_attack_damage: float = 0.0
var attack_range: float = 0.0
var attack_cooldown: float = 1.0
## Units that can be targeted by a right click (shared array owned by the mode).
var targets: Array[Unit] = []
## Extra units a right click (and E) can pick, never auto-picked by attack-move
## (A + click keeps going for the regular targets).
var click_targets: Array[Unit] = []
@export var kit: KitParams

var _move_target: Vector3 = Vector3.ZERO
var _moving: bool = false
var _attack_target: Unit = null
## D-039: A pressed, waiting for the next click (setter shows/hides the indicator).
var _attack_move_armed: bool = false:
	set = _set_attack_move_armed
## D-039: walking to _move_target, attacking the first enemy that enters range.
var _attack_moving: bool = false
var _cooldown_left: float = 0.0
var _hits_taken: int = 0
var _pending_response: bool = false
var _active: bool = true
## Seconds left in which hits are ignored (grace after a phase restart).
var _invulnerable_left: float = 0.0

# --- kit state (all cleared by reset_kit, D-037) ---
var _cooldowns: PackedFloat32Array = PackedFloat32Array()
var _facing: Vector3 = DEFAULT_FACING
var _dash_dir: Vector3 = Vector3.ZERO
var _dash_left: float = 0.0
var _dash_speed: float = 0.0
## D-092: the Reflexo turns E into a dash (flag set by the mode); the mode may also set a
## resolver (from, to) -> Vector3 that clamps the destination (rails, arena) and moves it
## past a solid it would end inside.
var e_dash_enabled: bool = false
var e_dash_resolver: Callable = Callable()
## D-106: forward of the Reflexo road on the ground (toward the horizon); ZERO = no road (the
## E dash follows the cursor anywhere, D-092).
var road_forward: Vector3 = Vector3.ZERO
## D-106: R is the hook (Reflexo with the road) and Space jumps in place. The mode sets the
## rings source: hook_rings () -> Array of {id, position}, hook_ring_position (id) -> Vector3
## (INF when gone), and the fixed gravity / air control of the road jump (D-097).
var r_hook_enabled: bool = false
var space_jump_enabled: bool = false
var hook_rings: Callable = Callable()
var hook_ring_position: Callable = Callable()
var road_gravity: float = 9.8
var road_air_control: float = 1.0
var _hook_phase: int = HOOK_NONE
var _hook_ring: int = -1
var _hook_t: float = 0.0
## Her offset from the ring when the hook caught it (the pull eases it to the hang point).
var _hook_rel: Vector3 = Vector3.ZERO
var _e_dash_active: bool = false
var _e_dash_total: float = 0.0
var _e_dash_t: float = 0.0
var _empowered_left: float = 0.0
var _w_target: Unit = null
var _w_stacks: int = 0
var _r_left: float = 0.0
var _stealth_left: float = 0.0
var _haste_left: float = 0.0
## D-069: seconds left of the W (Current) speed boost.
var _w_left: float = 0.0
## D-105: seconds left of the E shield (Kiting) and of a stun; goo slow factor (1 = none).
var _e_shield_left: float = 0.0
var _stun_left: float = 0.0
var _goo_factor: float = 1.0
var _model: UnitModel
var _bar: HealthBar
var _attack_move_ring: MeshInstance3D
## Projectiles and ability effects (PlayerProjectiles/Effects under the mode).
var _fx: HeroFx
var _ghost_materials: Array[Material] = []
var _prewarm: Node3D
var _prewarm_frames: int = 0
## D-060: augment modifiers per AUGMENT_STATS index (never written into the shared kit).
var _stat_add: PackedFloat64Array = PackedFloat64Array()
var _stat_mul: PackedFloat64Array = PackedFloat64Array()
var _shield_charges: int = 0
## D-064: temporary slow (Reflexo bubble). Renews, never stacks: one factor, one timer.
var _slow_factor: float = 1.0
var _slow_left: float = 0.0
## D-064: short external push (Reflexo orb knockback): ground velocity and seconds left.
## Not a player command; the pending move resumes after it.
var _push_velocity: Vector3 = Vector3.ZERO
var _push_left: float = 0.0
## D-060: the mode paused the match (augment choice): no movement, cooldowns or input.
var _frozen: bool = false
## D-074: walkable map of the mode (null = open flat ground). Moves follow its paths
## around obstacles and over ramps, and the body stands on its ground height.
var terrain: TerrainMap = null
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
## D-083: the mode decides whether the heroine's range/aim indicators (RangeMarker,
## AttackMoveIndicator) may show. Reflexo sets false; applied live and kept across configure().
var show_range_indicators: bool = true:
	set = _set_show_range_indicators
## D-011/D-026: what the elo says about the RangeMarker (combined with show_range_indicators).
var _elo_range_marker: bool = true
## D-079: floor under the body, set every physics frame by the Reflexo dynamic terrain
## (ReflexoTerrain): speed multiplier (sticky floor) and the fraction of the speed difference
## kept after 1 s (wet floor; 0 = normal grip, the body goes at the commanded velocity).
var floor_speed_factor: float = 1.0
var floor_inertia: float = 0.0
## D-097: speed (m/s) of the Reflexo road running under her (0 = no road / stopped): on the
## ground she runs in place at that pace (purely visual, see UnitModel.set_road_speed).
var road_run_speed: float = 0.0
## Ground velocity of the last step (carried into wet floor).
var _ground_velocity: Vector3 = Vector3.ZERO
## D-079: below this speed (m/s) a body sliding with no command rests.
const SLIDE_REST_SPEED: float = 0.02
## D-085 / D-097: jump off a ramp of the Reflexo road. The body flies a ballistic arc from the
## takeoff height: y(t) = base + vy0 t - gravity t^2 / 2 (constant gravity, the takeoff speed is
## the climb speed of the ramp), until it reaches the ground; meanwhile it moves at
## current_move_speed() x _air_control toward the move command.
var _in_air: bool = false
var _air_t: float = 0.0
var _air_vy0: float = 0.0
var _air_g: float = 9.8
var _air_base: float = 0.0
var _air_control: float = 1.0
## Ground (m) under the arc: she lands when the arc gets down to it.
var _air_floor: float = 0.0
## D-091: physics frames walked since the takeoff (the ground speed eases to the air speed over
## AIR_EASE_FRAMES frames instead of halving at once).
var _air_frames: int = 0
const AIR_EPSILON: float = 0.000001
## D-097: touching down, the last step stays a step of the arc: she lands on the frame the
## arc is less than this fraction of its own step above the ground (instead of a tiny step).
const LAND_STEP_FRACTION: float = 0.5
## D-091: frames the ground speed takes to ease to the air speed after a takeoff (<= 2).
const AIR_EASE_FRAMES: int = 2
## D-093: weapon id when no collectible weapon is equipped.
const DEFAULT_WEAPON_ID: String = "padrao"
const PICKUP_LOG: String = "pickup"
## D-093 (Kiting collectibles): equipped weapon (null = default) and its multipliers.
var _weapon: PickupItem = null
var _weapon_range_mult: float = 1.0
var _weapon_speed_mult: float = 1.0
var _weapon_damage_mult: float = 1.0
var _weapon_projectile_mult: float = 1.0
var _weapon_aoe: float = 0.0
## D-093 active buffs, one entry per buff id ever started (seconds left 0 = off).
var _buffs: Array[PickupItem] = []
var _buff_left: PackedFloat32Array = PackedFloat32Array()
## Cached products of the active buffs (recomputed only when a buff starts or ends) and the
## number running, so the per-frame stat queries cost nothing extra without buffs.
var _buff_move_mult: float = 1.0
var _buff_cooldown_mult: float = 1.0
var _buff_attack_mult: float = 1.0
var _buffs_running: int = 0


func _init() -> void:
	_stat_add.resize(AUGMENT_STATS.size())
	_stat_add.fill(0.0)
	_stat_mul.resize(AUGMENT_STATS.size())
	_stat_mul.fill(1.0)

@onready var _marker: MeshInstance3D = $RangeMarker


func _ready() -> void:
	if kit == null:
		kit = load(KIT_PATH) as KitParams
	_cooldowns.resize(SLOT_COUNT)
	_cooldowns.fill(0.0)
	_model = UnitModel.attach(self, MODEL, Palette.TIME_ALIADO, BODY_RADIUS)
	UnitRim.apply(_model.model, Palette.TIME_ALIADO)  # D-104: team-colored rim overlay
	_model.face(_facing)
	_ghost_materials = _model.build_ghost_materials(STEALTH_ALPHA)
	_fx = HeroFx.new(self)
	_attach_fx_fallback.call_deferred()
	_build_prewarm()
	_marker.material_override = Arena.material(Palette.ALCANCE, true)
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.position = Vector3(0.0, MARKER_HEIGHT, 0.0)
	_elo_range_marker = _marker.visible
	_marker.visible = _elo_range_marker and show_range_indicators
	_bar = HealthBar.attach(self, BAR_HEIGHT, Palette.TIME_ALIADO)
	_attack_move_ring = MeshInstance3D.new()
	_attack_move_ring.name = ATTACK_MOVE_INDICATOR
	_attack_move_ring.material_override = Arena.material(Palette.DANO, true)
	_attack_move_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attack_move_ring.position = Vector3(0.0, ATTACK_MOVE_RING_HEIGHT, 0.0)
	_attack_move_ring.visible = false
	add_child(_attack_move_ring)
	_set_hp(hp)


## Puts PlayerProjectiles and Effects under `mode` (call from the mode's _ready;
## otherwise they go under the Player's parent at the end of the first frame).
func attach_fx(mode: Node) -> void:
	_fx.attach(mode)


## Stealth (Q during R) material variants, built in _ready before any cast (bug 2).
func get_prewarmed_materials() -> Array:
	return _ghost_materials


func get_fx() -> HeroFx:
	return _fx


## Animated model of the heroine (D-072).
func get_model() -> UnitModel:
	return _model


func configure(p: EloParams) -> void:
	max_hp = p.player_max_hp
	hp = max_hp
	move_speed = p.player_move_speed
	base_attack_damage = p.player_attack_damage
	attack_range = p.player_attack_range
	attack_cooldown = p.player_attack_cooldown
	var ring: TorusMesh = TorusMesh.new()
	_marker.mesh = ring
	_elo_range_marker = p.show_range_markers
	_marker.visible = _elo_range_marker and show_range_indicators
	_attack_move_ring.mesh = TorusMesh.new()
	_resize_range_rings()


func set_active(active: bool) -> void:
	_active = active
	if not active:
		_moving = false
		_attack_target = null
		_attack_move_armed = false
		_attack_moving = false


## Cancels movement and the attack target (action stop, D-033).
func stop() -> void:
	_moving = false
	_attack_target = null
	_attack_move_armed = false
	_attack_moving = false


## Back to the phase start state (D-037): position, full hp, no target or
## pending move, cooldowns and kit effects. Hit count and invulnerability are kept.
func reset_to(pos: Vector3) -> void:
	position = Vector3(pos.x, 0.0, pos.z)
	reset_physics_interpolation()
	hp = max_hp
	_moving = false
	_attack_target = null
	_attack_move_armed = false
	_attack_moving = false
	_cooldown_left = 0.0
	_pending_response = false
	reset_kit()


## D-037: cooldowns and every kit effect (R, stealth, Heal, W boost, empowered attack,
## passive hit count, dash, pending E) back to the start.
func reset_kit() -> void:
	_cooldowns.fill(0.0)
	_dash_left = 0.0
	_empowered_left = 0.0
	_w_target = null
	_w_stacks = 0
	_r_left = 0.0
	_haste_left = 0.0
	_w_left = 0.0
	_slow_left = 0.0
	_slow_factor = 1.0
	_push_left = 0.0
	_e_shield_left = 0.0
	_stun_left = 0.0
	_goo_factor = 1.0
	_hook_phase = HOOK_NONE
	_hook_ring = -1
	_carry_on = false
	_stagger_left = 0.0
	_falling = false
	_set_stealth(0.0)
	if _fx != null:
		_fx.clear()


# --- kit queries -----------------------------------------------------------

## Full cooldown (s) of `slot` ("q", "w", "e", "r", "d", "f"); 0 for anything else.
## D-067: the base cooldown of the slot times the cooldown_mult stat.
func cooldown_duration(slot: String) -> float:
	return _slot_cooldown(_slot_index(slot))


func _slot_cooldown(i: int) -> float:
	var base: float = 0.0
	match i:
		SLOT_Q:
			base = _stat(STAT_Q_COOLDOWN)
		SLOT_E:
			base = kit.e_dash_cooldown if e_dash_enabled else kit.e_shield_cooldown
		SLOT_R:
			base = kit.r_hook_cooldown if r_hook_enabled else kit.r_cooldown
		SLOT_D:
			base = _stat(STAT_FLASH_COOLDOWN)
		SLOT_F:
			base = _stat(STAT_HEAL_COOLDOWN)
		SLOT_W:
			base = kit.w_cooldown
		SLOT_JUMP:
			## D-106: the short jump cooldown is not cut by the Recarga card.
			return kit.space_jump_cooldown
	return base * _stat(STAT_COOLDOWN_MULT) * _buff_cooldown_mult


## Seconds until `slot` ("q", "w", "e", "r", "d", "f") can be used again; 0 = ready.
func cooldown_remaining(slot: String) -> float:
	var i: int = _slot_index(slot)
	if i < 0:
		return 0.0
	return _cooldowns[i]


## Seconds until the next basic attack can fire; 0 = ready.
## D-099: takes up to `seconds` off the remaining cooldown of `slot` (never below 0);
## returns what was actually taken off.
func refund_cooldown(slot: String, seconds: float) -> float:
	var i: int = _slot_index(slot)
	if i < 0 or seconds <= 0.0:
		return 0.0
	var taken: float = minf(_cooldowns[i], seconds)
	_cooldowns[i] -= taken
	return taken


func attack_cooldown_remaining() -> float:
	return _cooldown_left


## D-093: (base + R bonus) x weapon damage_mult (Q bonus and W true damage add outside).
func attack_damage() -> float:
	return (base_attack_damage + (kit.r_bonus_ad if _r_left > 0.0 else 0.0)) * _weapon_damage_mult


# --- D-093 collectible weapons and buffs ----------------------------------------

## D-093: attack_range x weapon range_mult.
func get_attack_range() -> float:
	return attack_range * _weapon_range_mult


## D-093: seconds between basic attacks: attack_cooldown / (weapon x "attack_speed" buff).
func get_attack_interval() -> float:
	return attack_cooldown / (_weapon_speed_mult * _buff_attack_mult)


func get_attack_projectile_speed() -> float:
	return kit.attack_projectile_speed * _weapon_projectile_mult


## D-093: area radius (m) of the weapon's hit; 0 = single target.
func get_attack_aoe_radius() -> float:
	return _weapon_aoe


func get_weapon() -> PickupItem:
	return _weapon


func get_weapon_id() -> String:
	return _weapon.id if _weapon != null else DEFAULT_WEAPON_ID


## D-093: equips `item` (null = default weapon), replacing the current one.
func equip_weapon(item: Resource) -> void:
	var w: PickupItem = item as PickupItem
	if w == _weapon or (w != null and _weapon != null and w.id == _weapon.id):
		_weapon = w
		return
	var from: String = get_weapon_id()
	_weapon = w
	_weapon_range_mult = w.range_mult if w != null else 1.0
	_weapon_speed_mult = maxf(w.attack_speed_mult, 0.01) if w != null else 1.0
	_weapon_damage_mult = w.damage_mult if w != null else 1.0
	_weapon_projectile_mult = w.projectile_speed_mult if w != null else 1.0
	_weapon_aoe = w.aoe_radius if w != null else 0.0
	_resize_range_rings()
	Log.event(PICKUP_LOG, "weapon_change", {"from": from, "to": get_weapon_id()})


## D-093: starts (or renews to `seconds`, never stacking) the buff `item`.
func start_buff(item: Resource, seconds: float) -> void:
	var b: PickupItem = item as PickupItem
	if b == null:
		return
	var i: int = _buff_index(b.id)
	if i < 0:
		_buffs.append(b)
		_buff_left.append(0.0)
		i = _buffs.size() - 1
	_buffs[i] = b
	_buff_left[i] = maxf(seconds, 0.0)
	_refresh_buff_mults()
	Log.event(PICKUP_LOG, "buff_start", {"id": b.id, "seconds": seconds})


## Seconds left of the buff `id` (0 = off).
func get_buff_time_left(id: String) -> float:
	var i: int = _buff_index(id)
	return _buff_left[i] if i >= 0 else 0.0


## D-093/D-037 phase restart: default weapon, no buffs.
func reset_pickups() -> void:
	equip_weapon(null)
	_buff_left.fill(0.0)
	_refresh_buff_mults()


func _buff_index(id: String) -> int:
	for i: int in _buffs.size():
		if _buffs[i].id == id:
			return i
	return -1


## Product of the multipliers of the active buffs on `stat` (1 without any).
func _buff_mult(stat: String) -> float:
	var m: float = 1.0
	for i: int in _buffs.size():
		if _buff_left[i] > 0.0 and _buffs[i].buff_stat == stat:
			m *= _buffs[i].buff_mult
	return m


func _refresh_buff_mults() -> void:
	_buff_move_mult = _buff_mult(PickupItem.STAT_MOVE_SPEED)
	_buff_cooldown_mult = _buff_mult(PickupItem.STAT_COOLDOWN)
	_buff_attack_mult = _buff_mult(PickupItem.STAT_ATTACK_SPEED)
	_buffs_running = 0
	for i: int in _buffs.size():
		if _buff_left[i] > 0.0:
			_buffs_running += 1


func _tick_buffs(delta: float) -> void:
	if _buffs_running == 0:
		return
	for i: int in _buffs.size():
		if _buff_left[i] > 0.0:
			_buff_left[i] = maxf(_buff_left[i] - delta, 0.0)
			if _buff_left[i] <= 0.0:
				_refresh_buff_mults()
				Log.event(PICKUP_LOG, "buff_end", {"id": _buffs[i].id})


## The range rings (RangeMarker, AttackMoveIndicator) follow get_attack_range().
func _resize_range_rings() -> void:
	var r: float = get_attack_range()
	var ring: TorusMesh = _marker.mesh as TorusMesh if _marker != null else null
	if ring != null:
		ring.inner_radius = r - MARKER_WIDTH
		ring.outer_radius = r
	var am: TorusMesh = _attack_move_ring.mesh as TorusMesh if _attack_move_ring != null else null
	if am != null:
		am.inner_radius = r - ATTACK_MOVE_RING_WIDTH
		am.outer_radius = r


func is_stealthed() -> bool:
	return _stealth_left > 0.0


func has_empowered_attack() -> bool:
	return _empowered_left > 0.0


## D-069 stacking: (move_speed stat + Heal bonus) x (1 + w_speed_bonus while W) x slow factor
## (x the goo slow, D-105).
func current_move_speed() -> float:
	var speed: float = _stat(STAT_MOVE_SPEED) + (_stat(STAT_HEAL_SPEED_BONUS) if _haste_left > 0.0 else 0.0)
	if _w_left > 0.0:
		speed *= 1.0 + kit.w_speed_bonus
	speed *= _buff_move_mult
	speed *= _grip if road_motion else floor_speed_factor
	speed *= _goo_factor
	return speed * _slow_factor if _slow_left > 0.0 else speed


## D-069: the W (Current) speed boost is on.
func is_w_active() -> bool:
	return _w_left > 0.0


## D-064: slows the player to `factor` x speed for `seconds`. A new slow during an
## active one renews it (latest factor and duration), it never multiplies.
func apply_slow(factor: float, seconds: float) -> void:
	_slow_factor = clampf(factor, 0.0, 1.0)
	_slow_left = maxf(seconds, 0.0)


func is_slowed() -> bool:
	return _slow_left > 0.0 or _goo_factor < 1.0


## D-105: the goo of the Kiting puddles (KitingHazards) sets her speed factor while she is
## gooed (1 = off). One factor: overlapping puddles never stack.
func set_goo_slow(factor: float) -> void:
	_goo_factor = clampf(factor, 0.0, 1.0)


## D-105: stuns her for `seconds` (renews to the longer of what is left and the new one):
## she does not move, attack or cast; move/attack orders given meanwhile are kept (the last
## wins) and carried out when it ends; abilities asked for meanwhile are dropped.
func apply_stun(seconds: float) -> void:
	if not _active or seconds <= 0.0:
		return
	_stun_left = maxf(_stun_left, seconds)
	_dash_left = 0.0
	_e_dash_active = false
	_ground_velocity = Vector3.ZERO
	_fx.show_stun(true)
	Log.event("combat", "player_stunned", {"seconds": seconds})
	Sfx.play("player_stunned", global_position)
	stunned.emit(seconds)


func is_stunned() -> bool:
	return _stun_left > 0.0


func get_stun_left() -> float:
	return _stun_left


## D-105: the E shield (Kiting) is up.
func is_e_shield_up() -> bool:
	return _e_shield_left > 0.0


func get_e_shield_left() -> float:
	return _e_shield_left


## D-064: pushes the player by `offset` (ground) over `seconds` (0 = at once). It is not a
## player command (no command_issued) and a new push replaces the one in progress.
func push(offset: Vector3, seconds: float) -> void:
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	if seconds <= 0.0:
		global_position += flat
		_push_left = 0.0
		return
	_push_velocity = flat / seconds
	_push_left = seconds


## D-079: cancels every motion in progress (move order, attack, dash, push, slide); used
## when the body is put back on the floor after falling in a hole.
func halt() -> void:
	stop()
	_dash_left = 0.0
	_push_left = 0.0
	_ground_velocity = Vector3.ZERO
	_carry_on = false
	_stagger_left = 0.0


func is_pushed() -> bool:
	return _push_left > 0.0


## D-097: takes off now on a ballistic arc: from `base` m (the top of the ramp) with a vertical
## speed `vy0` (m/s, the climb speed of the ramp) under a constant `gravity` (m/s^2);
## `control` = fraction of the move speed kept in the air. `lead` s of the arc are flown at
## once (she crossed the top of the ramp that long ago, inside this frame).
func jump(vy0: float, gravity: float, control: float, lead: float = 0.0, base: float = NAN) -> void:
	_in_air = true
	_air_t = maxf(lead, 0.0)
	_air_frames = 0
	_air_vy0 = vy0
	_air_g = maxf(gravity, 0.01)
	_air_base = maxf(global_position.y if is_nan(base) else base, 0.0)
	_air_floor = 0.0
	_air_control = control
	global_position.y = maxf(_arc_y(_air_t), 0.0)


## In the air: a jump arc (ramp, Space, the fall after the hook) or on the hook (pull + hang).
func is_airborne() -> bool:
	return _in_air or _hook_phase != HOOK_NONE


## Height of the arc `t` s after the takeoff.
func _arc_y(t: float) -> float:
	return _air_base + _air_vy0 * t - 0.5 * _air_g * t * t


func _tick_air(delta: float) -> void:
	if not _in_air:
		return
	var prev: float = global_position.y
	_air_t += delta
	_air_frames += 1
	var y: float = _arc_y(_air_t)
	var fall: float = maxf(prev - y, 0.0)
	if y - _air_floor <= fall * LAND_STEP_FRACTION + AIR_EPSILON:
		_in_air = false
		global_position.y = _air_floor
		return
	global_position.y = y


func _air_factor() -> float:
	if not _in_air:
		return 1.0
	return lerpf(1.0, _air_control, minf(float(_air_frames + 1) / float(AIR_EASE_FRAMES + 1), 1.0))


func is_dashing() -> bool:
	return _dash_left > 0.0


## D-092: true while the E dash is under way (the terrain lets her through solids).
func is_e_dashing() -> bool:
	return _e_dash_active and _dash_left > 0.0


# --- D-060 augments ---------------------------------------------------------

## Current value of an augment stat (AUGMENT_STATS): base + augments. 0 if unknown.
func get_stat(stat: String) -> float:
	var i: int = AUGMENT_STATS.find(stat)
	return _stat(i) if i >= 0 else 0.0


## Applies the effects of one augment once (stacks when applied again). Effects on
## stats outside AUGMENT_STATS are ignored; shield_hits adds charge(s) right away.
func apply_augment(aug: Resource) -> void:
	if aug == null:
		return
	var effects: Variant = aug.get("effects")
	if not effects is Array:
		return
	for v: Variant in effects as Array:
		if not v is Dictionary:
			continue
		var e: Dictionary = v as Dictionary
		var i: int = AUGMENT_STATS.find(str(e.get("stat", "")))
		if i < 0:
			continue
		var value: float = float(e.get("value", 0.0))
		match str(e.get("op", "")):
			Augment.OP_ADD:
				_stat_add[i] += value
				if i == STAT_SHIELD_HITS:
					_shield_charges += roundi(value)
			Augment.OP_MUL:
				_stat_mul[i] *= value


func get_shield_charges() -> int:
	return _shield_charges


## D-060: the mode freezes the player while an augment offer waits (movement,
## dash, cooldowns, effects and input stop; pending orders resume afterwards).
func set_frozen(frozen: bool) -> void:
	_frozen = frozen


func is_frozen() -> bool:
	return _frozen


func _stat(i: int) -> float:
	return (_stat_base(i) + _stat_add[i]) * _stat_mul[i]


func _stat_base(i: int) -> float:
	match i:
		STAT_MOVE_SPEED:
			return move_speed
		STAT_FLASH_COOLDOWN:
			return kit.flash_cooldown
		STAT_FLASH_DISTANCE:
			return kit.flash_distance
		STAT_Q_COOLDOWN:
			return kit.q_cooldown
		STAT_Q_DASH_DISTANCE:
			return kit.q_dash_distance
		STAT_HEAL_AMOUNT:
			return kit.heal_amount
		STAT_HEAL_COOLDOWN:
			return kit.heal_cooldown
		STAT_HEAL_SPEED_BONUS:
			return kit.heal_speed_bonus
		STAT_HEAL_SPEED_SECONDS:
			return kit.heal_speed_seconds
		STAT_BODY_RADIUS:
			return BODY_RADIUS
		STAT_COOLDOWN_MULT:
			return 1.0
	return 0.0


# --- abilities ---------------------------------------------------------------

## Q Slick Glide: dash q_dash_distance toward `point` (facing if `point` is on
## the player) and empower the next basic attack. During R, also stealth.
func cast_q(point: Vector3) -> void:
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_Q] > 0.0 or _falling:
		return
	_cooldowns[SLOT_Q] = _slot_cooldown(SLOT_Q)
	# D-056: like Vayne's Tumble, Q resets the basic-attack timer; the empowered
	# attack fires as soon as the dash ends (the dash blocks attacking).
	_cooldown_left = 0.0
	_e_dash_active = false
	_dash_dir = _ground_dir_to(point)
	_facing = _dash_dir
	_dash_left = _stat(STAT_Q_DASH_DISTANCE)
	_dash_speed = _dash_left / maxf(kit.q_dash_seconds, ARRIVE_EPSILON)
	_empowered_left = kit.q_empower_seconds
	if _r_left > 0.0:
		_set_stealth(kit.r_stealth_seconds)
	_model.play_special(ANIM_CAST_Q, kit.q_dash_seconds)
	_fx.glow(HeroFx.GLOW_WATER)
	Log.event("combat", "ability", {"slot": "q", "dir": [_dash_dir.x, _dash_dir.z]})
	Sfx.play("ability_q", global_position)
	Sfx.play("q_dash", global_position)
	ability_cast.emit("q")
	command_issued.emit()


## W Current (D-069): instant + w_speed_bonus move speed for w_duration. Does not touch
## the attack timer, the target, the move order, the other cooldowns or the passive count.
func cast_w() -> void:
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_W] > 0.0:
		return
	_cooldowns[SLOT_W] = _slot_cooldown(SLOT_W)
	_w_left = kit.w_duration
	_fx.show_w(true)
	_fx.glow(HeroFx.GLOW_WATER)
	Log.event("combat", "ability", {"slot": "w", "duration": kit.w_duration, "speed": current_move_speed()})
	Sfx.play("ability_w", global_position)
	ability_cast.emit("w")


## D-092 (Reflexo only) E dash: e_dash_distance toward `point` in e_dash_seconds, through
## barriers and other solids; the resolver keeps it on the road and out of solids.
func cast_e_dash(point: Vector3) -> void:
	if not e_dash_enabled or not _active or _stun_left > 0.0 or _cooldowns[SLOT_E] > 0.0 or _falling:
		return
	_cooldowns[SLOT_E] = _slot_cooldown(SLOT_E)
	var dir: Vector3 = _forward_dash_dir(point) if road_forward != Vector3.ZERO else _ground_dir_to(point)
	var from: Vector3 = global_position
	var to: Vector3 = from + dir * kit.e_dash_distance
	if e_dash_resolver.is_valid():
		to = e_dash_resolver.call(from, to)
	var move: Vector3 = to - from
	move.y = 0.0
	_facing = dir
	_e_dash_active = true
	_dash_dir = move.normalized() if move.length() > ARRIVE_EPSILON else dir
	_dash_left = move.length()
	_e_dash_total = _dash_left
	_e_dash_t = 0.0
	_dash_speed = 0.0
	_carry_setup()
	# D-099: the dash cancels the current order; she ends still and ready to act.
	stop()
	# Bug "o E ainda volta": it ends a barrier stagger too (never resumed after the dash).
	_stagger_left = 0.0
	_stagger_vec = Vector3.ZERO
	_model.play_dash(kit.e_dash_seconds)
	_fx.dash_trail(true)
	_fx.flash(from, to)
	Log.event("combat", "ability", {"slot": "e", "kind": "dash", "dir": [_dash_dir.x, _dash_dir.z]})
	Sfx.play("e_dash", from)
	ability_cast.emit("e")
	command_issued.emit()


## D-106: dash direction on the road: the forward tilted toward the cursor by its signed ground
## angle from the forward, clamped to E_DASH_MAX_TILT_DEG (positive toward the across axis).
## Cursor on her or straight behind: straight forward.
func _forward_dash_dir(point: Vector3) -> Vector3:
	var f: Vector3 = Vector3(road_forward.x, 0.0, road_forward.z).normalized()
	var side: Vector3 = Vector3(f.z, 0.0, -f.x)
	var to: Vector3 = point - global_position
	to.y = 0.0
	if to.length() <= ARRIVE_EPSILON:
		return f
	var a: float = atan2(to.dot(side), to.dot(f))
	if absf(a) > PI - deg_to_rad(E_DASH_BEHIND_DEG):
		return f
	var max_tilt: float = deg_to_rad(E_DASH_MAX_TILT_DEG)
	var t: float = clampf(a, -max_tilt, max_tilt)
	return f * cos(t) + side * sin(t)


## D-105 E Tide Shield (Kiting): a water bubble for e_shield_seconds that blocks every monster
## projectile that would reach her (fire shots, stunning bolts and a goo landing on her; the
## mode checks is_e_shield_up()). It does not stop melee swings nor puddles. `_target` is
## ignored (old calls with a target still raise the shield). The Reflexo E is cast_e_dash.
func cast_e(_target: Node3D = null) -> void:
	if e_dash_enabled or not _active or _stun_left > 0.0 or _cooldowns[SLOT_E] > 0.0:
		return
	_cooldowns[SLOT_E] = _slot_cooldown(SLOT_E)
	_e_shield_left = kit.e_shield_seconds
	_fx.show_shield(true)
	Log.event("combat", "ability", {"slot": "e", "kind": "shield", "seconds": kit.e_shield_seconds})
	Sfx.play("ability_e", global_position)
	ability_cast.emit("e")


## R Flood Hour: + r_bonus_ad attack damage for r_duration. D-106: with r_hook_enabled (Reflexo
## with the road) R is the hook instead (see _cast_hook).
func cast_r() -> void:
	if r_hook_enabled:
		_cast_hook()
		return
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_R] > 0.0:
		return
	_cooldowns[SLOT_R] = _slot_cooldown(SLOT_R)
	_r_left = kit.r_duration
	_fx.show_r(true)
	Log.event("combat", "ability", {"slot": "r"})
	Sfx.play("ability_r", global_position)
	ability_cast.emit("r")


# --- D-106 hook and jump ------------------------------------------------------------

## R on the road: caught on the ring nearest AHEAD within r_hook_range (ground distance), or the
## nearest one in reach when none is ahead; pulled to it, hangs, falls. R again lets go. No ring
## in reach: nothing happens and the cooldown is not spent.
func _cast_hook() -> void:
	if not _active:
		return
	if _hook_phase != HOOK_NONE:
		_release_hook()
		return
	if _cooldowns[SLOT_R] > 0.0 or is_stunned() or _falling:
		return
	var id: int = _pick_ring()
	if id < 0:
		return
	var rp: Vector3 = _ring_pos(id)
	if not rp.is_finite():
		return
	_cooldowns[SLOT_R] = _slot_cooldown(SLOT_R)
	stop()
	_dash_left = 0.0
	_push_left = 0.0
	_in_air = false
	_hook_ring = id
	_hook_phase = HOOK_PULL
	_hook_t = 0.0
	_hook_rel = global_position - rp
	_swing_setup(rp)
	var to: Vector3 = rp - global_position
	to.y = 0.0
	if to.length() > ARRIVE_EPSILON:
		_facing = to.normalized()
	_fx.glow(HeroFx.GLOW_WATER)
	_fx.hook_line(global_position + Vector3.UP * HOOK_HAND_HEIGHT, rp)
	Log.event("combat", "ability", {"slot": "r", "kind": "hook", "ring": id})
	Sfx.play("r_hook", global_position)
	ability_cast.emit("r")
	command_issued.emit()


## Ring to hook: nearest ahead (along road_forward) within reach, else the nearest in reach; -1.
func _pick_ring() -> int:
	if not hook_rings.is_valid():
		return -1
	var reach: float = kit.r_hook_range
	var best_ahead: int = -1
	var d_ahead: float = INF
	var best_any: int = -1
	var d_any: float = INF
	for v: Variant in hook_rings.call() as Array:
		var d: Dictionary = v as Dictionary
		if d == null:
			continue
		var q: Vector3 = d.get("position", Vector3.INF) as Vector3
		if not q.is_finite():
			continue
		var dist: float = _ground_distance(q)
		if dist > reach:
			continue
		var id: int = int(d.get("id", -1))
		if dist < d_any:
			d_any = dist
			best_any = id
		var ahead: float = (q - global_position).dot(road_forward)
		if ahead > 0.0 and dist < d_ahead:
			d_ahead = dist
			best_ahead = id
	return best_ahead if best_ahead >= 0 else best_any


func _ring_pos(id: int) -> Vector3:
	if id < 0 or not hook_ring_position.is_valid():
		return Vector3.INF
	return hook_ring_position.call(id) as Vector3


func is_hooked() -> bool:
	return _hook_phase != HOOK_NONE


func is_hanging() -> bool:
	return _hook_phase == HOOK_HANG


func get_hook_ring() -> int:
	return _hook_ring


## Hook timers (physics frame): pull for r_hook_pull_seconds, hang r_hook_hang_seconds, let go.
func _tick_hook(delta: float) -> void:
	var rp: Vector3 = _ring_pos(_hook_ring)
	if not rp.is_finite():
		_release_hook()
		return
	_hook_t += delta
	if _hook_phase == HOOK_PULL:
		if _hook_t >= kit.r_hook_pull_seconds - HOOK_EPSILON:
			_hook_phase = HOOK_HANG
			_hook_t = 0.0
	elif _hook_t >= kit.r_hook_hang_seconds - HOOK_EPSILON:
		_release_hook()
		return
	_place_on_hook(rp)


## The road moved the ring after she moved: she goes with it (called by the road every frame).
func sync_hook() -> void:
	if _hook_phase == HOOK_NONE:
		return
	var rp: Vector3 = _ring_pos(_hook_ring)
	if rp.is_finite():
		_place_on_hook(rp)


## Her place on the hook of the ring at `rp`: easing from where she was caught to the hang point.
func _place_on_hook(rp: Vector3) -> void:
	var k: float = 1.0
	if _hook_phase == HOOK_PULL:
		var u: float = clampf(_hook_t / maxf(kit.r_hook_pull_seconds, 0.001), 0.0, 1.0)
		k = 1.0 - (1.0 - u) * (1.0 - u)
	## D-109: the hang point swings like a pendulum (the pull eases to where the swing starts).
	var p: Vector3 = rp + _hook_rel * (1.0 - k) + _swing_offset() * k
	p.y = maxf(p.y, 0.0)
	global_position = p
	_fx.hook_line(p + Vector3.UP * HOOK_HAND_HEIGHT, rp)


## Lets go of the ring: falls from where she is under the fixed jump gravity (D-097). D-109: she
## leaves with the swing's momentum (its vertical speed and its horizontal speed in the air).
func _release_hook() -> void:
	var id: int = _hook_ring
	var swing: Vector3 = _swing_velocity() if _hook_phase == HOOK_HANG else Vector3.ZERO
	_hook_phase = HOOK_NONE
	_hook_ring = -1
	_fx.hide_hook_line()
	Log.event("combat", "hook_release", {"ring": id})
	jump(swing.y, maxf(kit.space_jump_gravity, 0.01), road_air_control, 0.0, global_position.y)
	_ground_velocity = Vector3(swing.x, 0.0, swing.z)


## Space on the road (D-106): a jump in place with the physics of the ramp jump (fixed gravity,
## apex space_jump_apex), only on the ground, off the hook, not stunned and off cooldown.
func cast_space_jump() -> void:
	if not space_jump_enabled or not _active or _frozen:
		return
	if is_airborne() or is_stunned() or _cooldowns[SLOT_JUMP] > 0.0 or _falling:
		return
	_cooldowns[SLOT_JUMP] = _slot_cooldown(SLOT_JUMP)
	var g: float = maxf(kit.space_jump_gravity, 0.01)
	jump(sqrt(2.0 * g * kit.space_jump_apex), g, road_air_control, 0.0, global_position.y)
	Log.event("combat", "ability", {"slot": "jump", "apex": kit.space_jump_apex})
	Sfx.play("space_jump", global_position)


## D Flash: instant blink to `point`, capped at flash_distance.
func cast_flash(point: Vector3) -> void:
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_D] > 0.0 or _falling:
		return
	_cooldowns[SLOT_D] = _slot_cooldown(SLOT_D)
	var reach: float = _stat(STAT_FLASH_DISTANCE)
	var to: Vector3 = point - global_position
	to.y = 0.0
	if to.length() > reach:
		to = to.normalized() * reach
	if to.length() > ARRIVE_EPSILON:
		_facing = to.normalized()
	_dash_left = 0.0
	var from: Vector3 = global_position
	global_position += to
	if terrain != null:
		global_position = terrain.blink_landing(from, global_position)
	# A blink is a jump: no interpolated smear between the two points.
	reset_physics_interpolation()
	_fx.flash(from, global_position)
	Log.event("combat", "ability", {"slot": "d", "to": [global_position.x, global_position.z]})
	Sfx.play("flash", global_position)
	ability_cast.emit("d")
	command_issued.emit()


## F Heal: + heal_amount hp (capped) and + heal_speed_bonus move speed for heal_speed_seconds.
func cast_heal() -> void:
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_F] > 0.0:
		return
	_cooldowns[SLOT_F] = _slot_cooldown(SLOT_F)
	hp = minf(hp + _stat(STAT_HEAL_AMOUNT), max_hp)
	_haste_left = _stat(STAT_HEAL_SPEED_SECONDS)
	_fx.heal()
	_fx.glow(HeroFx.GLOW_HEAL)
	Log.event("combat", "ability", {"slot": "f", "hp": hp})
	Sfx.play("heal", global_position)
	ability_cast.emit("f")


## Ignores enemy hits for `seconds` (e.g. right after a phase restart).
func grant_invulnerability(seconds: float) -> void:
	_invulnerable_left = maxf(_invulnerable_left, seconds)


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


func get_hits_taken() -> int:
	return _hits_taken


func command_move(point: Vector3) -> void:
	if not _active:
		return
	_attack_target = null
	_attack_moving = false
	_move_target = Vector3(point.x, 0.0, point.z)
	_path_i = 0
	_path.clear()
	if terrain != null:
		_move_target = terrain.find_path(global_position, _move_target, _path)
	_moving = true
	_pending_response = true
	command_issued.emit()


## D-039/D-053 attack-move to `point`: attacks the living enemy nearest to the
## point, at any distance; only with no living enemy walks there (and attacks the
## first enemy that comes within attack range on the way).
func command_attack_move(point: Vector3) -> void:
	if not _active:
		return
	var target: Unit = _pick_target_within(point, INF)
	if target != null:
		command_attack(target)
		return
	command_move(point)
	_attack_moving = true


func is_attack_move_armed() -> bool:
	return _attack_move_armed


## Walks into range of `target` and attacks it (same as right clicking it).
func command_attack(target: Unit) -> void:
	if not _active or target == null or target.is_dead():
		return
	_attack_target = target
	_moving = false
	_attack_moving = false
	_pending_response = true


## Called by any enemy damage that lands: auto attack, projectile or ability (D-025).
func take_hit(amount: float, source: String, kind: String = HIT_KIND_AUTO) -> void:
	if not _active or is_invulnerable():
		return
	if _shield_charges > 0:
		_shield_charges -= 1
		Log.event("combat", "hit_blocked", {"by": source, "kind": kind, "shields": _shield_charges})
		hit_blocked.emit(kind)
		return
	_hits_taken += 1
	hp = maxf(hp - amount, 0.0)
	_model.play_hit()
	Log.event("combat", "hit_taken", {"by": source, "dmg": amount, "hp": hp, "kind": kind})
	Sfx.play("player_hit", global_position)
	hit_taken.emit(amount, kind)


## Uses _input (not _unhandled_input) so overlay UI never swallows move orders;
## the HUD has no clickable controls.
func _input(event: InputEvent) -> void:
	if not _active or _frozen:
		return
	if event.is_action_pressed(ACTION_STOP):
		PerfProbe.mark_input(ACTION_STOP)
		stop()
		PerfProbe.mark_response(ACTION_STOP)
		get_viewport().set_input_as_handled()
		return
	if is_stunned():
		return
	if space_jump_enabled and event.is_action_pressed(ACTION_JUMP):
		cast_space_jump()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(ACTION_ATTACK_MOVE):
		_attack_move_armed = true
		get_viewport().set_input_as_handled()
		return
	if _handle_ability_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(ACTION_SELECT):
		_handle_select(event)
		return
	if not event.is_action_pressed(ACTION_MOVE):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null:
		return
	var hit: Variant = _ground_point(mb.position)
	if hit == null:
		return
	var point: Vector3 = hit
	_attack_move_armed = false
	PerfProbe.mark_input(ACTION_MOVE)
	var target: Unit = _pick_target(point)
	if target != null:
		command_attack(target)
	else:
		command_move(point)
	get_viewport().set_input_as_handled()


## Left click (action select): attack-move when A armed it (D-039); otherwise
## plain selection, never an attack.
func _handle_select(event: InputEvent) -> void:
	if not _attack_move_armed:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null:
		return
	var hit: Variant = _ground_point(mb.position)
	if hit == null:
		return
	var point: Vector3 = hit
	_attack_move_armed = false
	PerfProbe.mark_input(ACTION_MOVE)
	command_attack_move(point)
	get_viewport().set_input_as_handled()


## Q/W/E/R/D/F keys (D-004, D-032, D-069), aimed at the cursor. Returns true if handled.
func _handle_ability_input(event: InputEvent) -> bool:
	if event.is_action_pressed(ACTION_Q):
		cast_q(_aim_point(_stat(STAT_Q_DASH_DISTANCE)))
	elif event.is_action_pressed(ACTION_W):
		cast_w()
	elif event.is_action_pressed(ACTION_E) and e_dash_enabled:
		cast_e_dash(_aim_point(kit.e_dash_distance))
	elif event.is_action_pressed(ACTION_E):
		cast_e()
	elif event.is_action_pressed(ACTION_R):
		cast_r()
	elif event.is_action_pressed(ACTION_D):
		cast_flash(_aim_point(_stat(STAT_FLASH_DISTANCE)))
	elif event.is_action_pressed(ACTION_F):
		cast_heal()
	else:
		return false
	return true


## Cursor point on the ground; when there is none (no camera, ray parallel to
## the ground, cursor on the player) falls back to `reach` meters ahead.
func _aim_point(reach: float) -> Vector3:
	var cursor: Variant = _ground_point(get_viewport().get_mouse_position())
	if cursor != null:
		var p: Vector3 = cursor
		if _ground_distance(p) > ARRIVE_EPSILON:
			return p
	return global_position + _facing * reach


## Ground point (y = 0) under a screen position, or null.
func _ground_point(screen_pos: Vector2) -> Variant:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return null
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	if terrain != null:
		return terrain.pick(origin, dir)
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)


func _ground_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


## Unit ground direction from the player to `point`; facing when too close.
func _ground_dir_to(point: Vector3) -> Vector3:
	var to: Vector3 = point - global_position
	to.y = 0.0
	if to.length() <= ARRIVE_EPSILON:
		return _facing
	return to.normalized()


func _slot_index(slot: String) -> int:
	match slot:
		"q":
			return SLOT_Q
		"w":
			return SLOT_W
		"e":
			return SLOT_E
		"r":
			return SLOT_R
		"d":
			return SLOT_D
		"f":
			return SLOT_F
		"jump":
			return SLOT_JUMP
	return -1


func _set_hp(value: float) -> void:
	hp = value
	if _bar != null:
		_bar.set_ratio(hp / max_hp if max_hp > 0.0 else 0.0)


func _set_attack_move_armed(armed: bool) -> void:
	_attack_move_armed = armed
	if _attack_move_ring != null:
		_attack_move_ring.visible = armed and show_range_indicators


func _set_show_range_indicators(value: bool) -> void:
	show_range_indicators = value
	if _marker != null:
		_marker.visible = _elo_range_marker and value
	if _attack_move_ring != null:
		_attack_move_ring.visible = _attack_move_armed and value


func _set_stealth(seconds: float) -> void:
	_stealth_left = seconds
	if _model != null:
		_model.set_ghost(seconds > 0.0)


func _tick_kit(delta: float) -> void:
	for i: int in SLOT_COUNT:
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(_cooldowns[i] - delta, 0.0)
	if _r_left > 0.0:
		_r_left = maxf(_r_left - delta, 0.0)
		if _r_left <= 0.0:
			_fx.show_r(false)
	_haste_left = maxf(_haste_left - delta, 0.0)
	if _w_left > 0.0:
		_w_left = maxf(_w_left - delta, 0.0)
		if _w_left <= 0.0:
			_fx.show_w(false)
	if _e_shield_left > 0.0:
		_e_shield_left = maxf(_e_shield_left - delta, 0.0)
		if _e_shield_left <= 0.0:
			_fx.show_shield(false)
			Log.event("combat", "e_shield_end", {})
	_slow_left = maxf(_slow_left - delta, 0.0)
	_empowered_left = maxf(_empowered_left - delta, 0.0)
	if _buffs_running > 0:
		_tick_buffs(delta)
	if _stealth_left > 0.0:
		_stealth_left = maxf(_stealth_left - delta, 0.0)
		if _stealth_left <= 0.0:
			_set_stealth(0.0)


static func _ground_distance_between(a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length()


func _pick_target(point: Vector3) -> Unit:
	var best: Unit = _pick_target_within(point, PICK_RADIUS)
	var best_d: float = PICK_RADIUS if best == null else _ground_distance_between(best.global_position, point)
	for u: Unit in click_targets:
		if u == null or u.is_dead():
			continue
		var d: float = _ground_distance_between(u.global_position, point)
		if d <= best_d:
			best_d = d
			best = u
	return best


## Living target nearest to `point` within `radius` (ground distance), or null.
func _pick_target_within(point: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_d: float = radius
	for u: Unit in targets:
		if u.is_dead():
			continue
		var d: float = Vector2(u.global_position.x - point.x, u.global_position.z - point.z).length()
		if d <= best_d:
			best_d = d
			best = u
	return best


func _physics_process(delta: float) -> void:
	if _frozen:
		return
	var before: Vector3 = global_position
	_player_physics(delta)
	_tick_air(delta)
	if terrain != null:
		global_position = terrain.settle(before, global_position)
	if _active:
		_fx.tick(delta)
	# A hand-stepped simulation (BalanceRunner: mode disabled, can_process() false) skips
	# the purely visual model animation.
	if not can_process():
		return
	_model.face(_facing)
	_model.set_running(_w_left > 0.0)
	_model.set_airborne(is_airborne())
	_model.set_road_speed(road_run_speed)
	if road_motion:
		_lean_tick(delta)
	_model.tick(delta)


func _player_physics(delta: float) -> void:
	if not _active:
		return
	if _invulnerable_left > 0.0:
		_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	if _pending_response:
		_pending_response = false
		PerfProbe.mark_response(ACTION_MOVE)
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_tick_kit(delta)
	if _stun_left > 0.0:
		# D-105: stunned: she stays put; the orders wait for the end of the stun.
		_stun_left = maxf(_stun_left - delta, 0.0)
		_ground_velocity = Vector3.ZERO
		if _stun_left <= 0.0:
			_fx.show_stun(false)
		return
	if _hook_phase != HOOK_NONE:
		_tick_hook(delta)
		if _hook_phase != HOOK_NONE:
			_ground_velocity = Vector3.ZERO
		return
	if _push_left > 0.0:
		var push_step: float = minf(delta, _push_left)
		global_position += _push_velocity * push_step
		_push_left -= push_step
		_ground_velocity = Vector3.ZERO
		return
	if _dash_left > 0.0:
		var step: float
		if _e_dash_active and _carry_v > 0.0:
			step = _carry_dash_step(delta)
		elif _e_dash_active:
			# D-099: cubic ease-out, exact total: position(t) = total * (1 - (1 - t)^3).
			var prev: float = _e_dash_t
			_e_dash_t = minf(_e_dash_t + delta, kit.e_dash_seconds)
			step = _e_dash_total * (_ease_out(_e_dash_t / kit.e_dash_seconds) - _ease_out(prev / kit.e_dash_seconds))
			if _e_dash_t >= kit.e_dash_seconds:
				step = _dash_left
			step = minf(step, _dash_left)
		else:
			step = minf(_dash_speed * delta, _dash_left)
		global_position += _dash_dir * step
		_dash_left -= step
		_ground_velocity = Vector3.ZERO
		if _dash_left <= 0.0 and _carry_v > 0.0:
			_carry_on = true
			_carry_t = 0.0
		return
	if road_motion and _d109_motion(delta):
		return
	if _stun_left > 0.0:
		_ground_velocity = Vector3.ZERO
		return
	if _attack_target != null:
		if not is_instance_valid(_attack_target) or _attack_target.is_dead():
			_attack_target = null
		else:
			var to: Vector3 = _attack_target.global_position - global_position
			to.y = 0.0
			if to.length() <= get_attack_range():
				if _cooldown_left <= 0.0:
					_attack()
			else:
				_step_towards(_attack_target.global_position, delta)
			return
	if _attack_moving:
		var found: Unit = _pick_target_within(global_position, get_attack_range())
		if found != null:
			_attack_moving = false
			_moving = false
			_attack_target = found
			if _cooldown_left <= 0.0:
				_attack()
			return
	if road_motion and not (floor_inertia > 0.0 and not _in_air):
		_step_road(delta)
		return
	if floor_inertia > 0.0:
		_slide(delta)
		return
	var start: Vector3 = global_position
	if _moving and _step_towards(_path[_path_i] if _path_i < _path.size() else _move_target, delta):
		if _path_i < _path.size():
			_path_i += 1
		else:
			_moving = false
			_attack_moving = false
	if delta > 0.0:
		_ground_velocity = Vector3(global_position.x - start.x, 0.0, global_position.z - start.z) / delta


static func _ease_out(k: float) -> float:
	var r: float = 1.0 - clampf(k, 0.0, 1.0)
	return 1.0 - r * r * r


## D-079 wet floor: the ground velocity only eases toward the commanded one,
## v = v_wanted + (v - v_wanted) * floor_inertia ^ delta, so the body slides when it stops
## and keeps going forward for a while when it turns.
func _slide(delta: float) -> void:
	var wanted: Vector3 = Vector3.ZERO
	if _moving:
		var point: Vector3 = _path[_path_i] if _path_i < _path.size() else _move_target
		var to: Vector3 = point - global_position
		to.y = 0.0
		var dist: float = to.length()
		var speed: float = current_move_speed()
		if dist <= maxf(ARRIVE_EPSILON, speed * delta):
			if _path_i < _path.size():
				_path_i += 1
			else:
				_moving = false
				_attack_moving = false
		else:
			_facing = to / dist
			wanted = _facing * speed
	_ground_velocity = wanted + (_ground_velocity - wanted) * pow(floor_inertia, delta)
	if wanted == Vector3.ZERO and _ground_velocity.length_squared() < SLIDE_REST_SPEED * SLIDE_REST_SPEED:
		_ground_velocity = Vector3.ZERO
	global_position += _ground_velocity * delta


## Moves toward `point` on the ground; returns true when arrived.
func _step_towards(point: Vector3, delta: float) -> bool:
	var to: Vector3 = point - global_position
	to.y = 0.0
	var dist: float = to.length()
	if dist <= ARRIVE_EPSILON:
		return true
	_facing = to / dist
	var step: float = current_move_speed() * _air_factor() * delta
	if step >= dist:
		global_position += to
		return true
	global_position += to * (step / dist)
	return false


## One basic attack = one homing shot (HeroFx); on arrival one take_damage call with
## the total (Q bonus and W true damage included), see _shot_arrived.
func _attack() -> void:
	var target: Unit = _attack_target
	_cooldown_left = get_attack_interval()
	var dmg: float = attack_damage()
	var empowered: bool = _empowered_left > 0.0
	if empowered:
		_empowered_left = 0.0
		dmg += kit.q_bonus_damage
	if target != _w_target:
		_w_target = target
		_w_stacks = 0
	_w_stacks += 1
	var proc: bool = _w_stacks >= kit.w_hits_to_proc
	if proc:
		_w_stacks = 0
		dmg += kit.w_true_damage
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	if to.length() > ARRIVE_EPSILON:
		_facing = to.normalized()
	_model.face(_facing)
	# D-072: the shot leaves this frame (D-031), so the clip starts at its release.
	_model.play_attack(_cooldown_left, true)
	_fx.fire_attack(target, dmg, proc, empowered, get_attack_projectile_speed())


## HeroFx: a shot reached its living target.
func _shot_arrived(_kind: int, target: Unit, dmg: float, proc: bool) -> void:
	Log.event("combat", "player_attack_landed", {"target": str(target.name), "dmg": dmg, "w_proc": proc})
	Sfx.play("player_attack", target.global_position)
	attack_landed.emit(target)
	if _weapon_aoe > 0.0:
		_splash(target, dmg)
	target.take_damage(dmg, true)


## D-093 cannon: every other living target within the weapon's aoe_radius (ground) of
## `center` takes the same damage (backwards: a death leaves the shared list).
func _splash(center: Unit, dmg: float) -> void:
	var c: Vector3 = center.global_position
	if can_process():
		_fx.splash(c, _weapon_aoe)
	var i: int = targets.size() - 1
	while i >= 0:
		var u: Unit = targets[i] if i < targets.size() else null
		i -= 1
		if u == null or u == center or u.is_dead():
			continue
		if _ground_distance_between(u.global_position, c) <= _weapon_aoe:
			u.take_damage(dmg, true)


func _attach_fx_fallback() -> void:
	if _fx != null and is_inside_tree() and get_parent() != null:
		_fx.attach(get_parent())


## Tiny copies of the stealth model and of every fx mesh, drawn for PREWARM_FRAMES
## frames at load (compiles the transparent/skinned pipelines before play).
func _build_prewarm() -> void:
	_prewarm = Node3D.new()
	_prewarm.name = PREWARM_NODE
	var ghost: Node3D = MODEL.instantiate() as Node3D
	ghost.scale = Vector3.ONE * HeroFx.PREWARM_SCALE
	ghost.position = Vector3(0.0, HeroFx.FLIGHT_HEIGHT, 0.0)
	_prewarm.add_child(ghost)
	for n: Node in ghost.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.apply_ghost_to(ghost)
	_prewarm.add_child(_fx.build_prewarm())
	add_child(_prewarm)
	_prewarm_frames = PREWARM_FRAMES
	set_process(true)


func _process(_delta: float) -> void:
	if _prewarm_frames > 0:
		_prewarm_frames -= 1
		if _prewarm_frames <= 0 and _prewarm != null:
			_prewarm.queue_free()
			_prewarm = null
	if _prewarm == null:
		set_process(false)


func _exit_tree() -> void:
	if _fx != null:
		_fx.free_unattached()


# --- D-109 motion on the road (Reflexo with the road on; tests/CONTRATO_levas_reflexo.md) ---
# Everything below only runs with road_motion (set by the mode with the road on): Kiting and the
# Reflexo without the road keep the instant D-033 movement.

const GRIP_NONE: int = 0
const GRIP_HOLD: int = 1
const GRIP_ON: int = 2
const GRIP_RELEASE: int = 3
## The body lean follows its target with this time constant (s); its target mixes the speed
## (fraction of the full speed) and the acceleration along the facing (fraction of the most).
const LEAN_SECONDS: float = 0.08
const LEAN_SPEED_SHARE: float = 0.6
const LEAN_ACCEL_SHARE: float = 0.4
## Sticky floor grabs her when her center is this fraction of the body radius from it.
const STICKY_TOUCH_FRACTION: float = 0.5
const MOTION_EPSILON: float = 0.000001
## Close enough to the clicked point (m): she brakes into it instead of stopping short.
const MOTION_ARRIVE: float = 0.001

## D-109: short acceleration/braking, lean, momentum in the air, sticky grip, barrier stagger,
## hole fall, hook pendulum and dash carry. `floor_probe` (x, z, pad) -> bool: sticky floor within
## `pad` of the point (set by the mode with the road on).
var road_motion: bool = false
var floor_probe: Callable = Callable()
var _accel_seconds: float = 0.12
var _decel_seconds: float = 0.08
var _lean_max: float = 8.0
var _air_steer: float = 0.3
var _sticky_hold: float = 0.2
var _sticky_release: float = 0.6
var _sticky_target: float = 0.6
## Speed multiplier of the sticky floor as she feels it (eases in and out; 1 = free).
var _grip: float = 1.0
var _grip_phase: int = GRIP_NONE
var _grip_t: float = 0.0
var _lean_deg: float = 0.0
var _prev_velocity: Vector3 = Vector3.ZERO
## E dash carry: speed at the end of the dash (m/s, 0 = no carry), dash and carry times (whole
## physics frames), carry under way and its time.
var _carry_v: float = 0.0
var _carry_dash_seconds: float = 0.0
var _carry_seconds: float = 0.0
var _carry_on: bool = false
var _carry_t: float = 0.0
## Barrier stagger: push left (s), its length and the whole push.
var _stagger_left: float = 0.0
var _stagger_total: float = 0.001
var _stagger_vec: Vector3 = Vector3.ZERO
## Sinking in a hole (the terrain moves her and gives the hit afterwards).
var _falling: bool = false
## Hook pendulum: the along-road axis and the side she came from.
var _swing_axis: Vector3 = Vector3(0.0, 0.0, 1.0)
var _swing_sign: float = 1.0


## The mode turns the road motion on with the numbers of the road table.
func setup_road_motion(t: TerrenoReflexoTable) -> void:
	road_motion = true
	_accel_seconds = maxf(t.move_accel_seconds, 0.001)
	_decel_seconds = maxf(t.move_decel_seconds, 0.001)
	_lean_max = t.lean_max_deg
	_air_steer = t.air_steer
	_sticky_hold = t.sticky_hold_factor
	_sticky_release = maxf(t.sticky_release_seconds, 0.001)
	_sticky_target = t.sticky_factor


func is_carrying() -> bool:
	return _carry_on


func is_staggered() -> bool:
	return _stagger_left > 0.0


func is_falling() -> bool:
	return _falling


## Ground velocity now (m/s, D-109 momentum).
func get_ground_velocity() -> Vector3:
	return _ground_velocity


## Barrier stagger: pushed by `offset` (ground) over `seconds`; the move order is cancelled.
func begin_stagger(offset: Vector3, seconds: float) -> void:
	stop()
	_carry_on = false
	_ground_velocity = Vector3.ZERO
	_stagger_vec = Vector3(offset.x, 0.0, offset.z)
	_stagger_total = maxf(seconds, 0.001)
	_stagger_left = _stagger_total


## Hole: she stops and sinks (the terrain moves her) until end_fall().
func begin_fall() -> void:
	halt()
	_falling = true


func end_fall() -> void:
	_falling = false


## Stagger, fall and dash carry take the frame (true); the walk is _step_road.
func _d109_motion(delta: float) -> bool:
	_update_grip(delta)
	if _falling:
		_ground_velocity = Vector3.ZERO
		return true
	if _stagger_left > 0.0:
		_stagger_step(delta)
		return true
	if _carry_on:
		_carry_step(delta)
		return true
	return false


## Walk with momentum: the velocity eases to the commanded one (accelerating in
## move_accel_seconds, braking in move_decel_seconds, x air_steer in the air, where no command
## keeps the momentum); it brakes to stop on the clicked point without passing it.
func _step_road(delta: float) -> void:
	var full: float = current_move_speed()
	var wanted: Vector3 = Vector3.ZERO
	var point: Vector3 = Vector3.ZERO
	var dist: float = 0.0
	var final: bool = false
	if _moving:
		final = _path_i >= _path.size()
		point = _move_target if final else _path[_path_i]
		var to: Vector3 = point - global_position
		to.y = 0.0
		dist = to.length()
		if dist <= (MOTION_ARRIVE if final else ARRIVE_EPSILON):
			if final:
				_moving = false
				_attack_moving = false
				if not _in_air:
					_ground_velocity = Vector3.ZERO
			else:
				_path_i += 1
			return
		_facing = to / dist
		var cap: float = full * (_air_control if _in_air else 1.0)
		if final and not _in_air:
			## Discrete braking: the speed can still drop to 0 (a x dt per frame) within `dist`.
			var a: float = full / _decel_seconds
			cap = minf(cap, a * (sqrt(0.25 * delta * delta + 2.0 * dist / a) - 0.5 * delta))
		wanted = _facing * cap
	if not (_in_air and wanted == Vector3.ZERO):
		var braking: bool = wanted == Vector3.ZERO or _ground_velocity.dot(wanted) < 0.0 \
			or wanted.length_squared() < _ground_velocity.length_squared()
		var rate: float = full / (_decel_seconds if braking else _accel_seconds)
		if _in_air:
			rate *= _air_steer
		_ground_velocity = _ground_velocity.move_toward(wanted, rate * delta)
	var step: Vector3 = _ground_velocity * delta
	if _moving and step.length() >= dist:
		if final:
			global_position += Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
			_moving = false
			_attack_moving = false
			if not _in_air:
				_ground_velocity = Vector3.ZERO
			return
		_path_i += 1
	global_position += step


## Sticky floor: grabs her (sticky_hold_factor) when she steps on it, lets go little by little
## up to sticky_factor over sticky_release_seconds; off it, back to full speed over the same time.
func _update_grip(delta: float) -> void:
	var on: bool = floor_speed_factor < 1.0 and not _in_air
	if on:
		_sticky_target = floor_speed_factor
	match _grip_phase:
		GRIP_NONE:
			if on or _sticky_touch(delta, STICKY_TOUCH_FRACTION):
				_grip_phase = GRIP_ON if on else GRIP_HOLD
				_grip = _sticky_hold
				_grip_t = 0.0
				_ground_velocity = _ground_velocity.limit_length(current_move_speed())
		GRIP_HOLD:
			if on:
				_grip_phase = GRIP_ON
				_grip_t = 0.0
			elif not _sticky_touch(0.0, 1.0):
				_grip_phase = GRIP_RELEASE
		GRIP_ON:
			if not on:
				_grip_phase = GRIP_RELEASE
			else:
				_grip_t += delta
				var u: float = clampf(_grip_t / _sticky_release, 0.0, 1.0)
				_grip = _sticky_hold + (_sticky_target - _sticky_hold) * u * u
		GRIP_RELEASE:
			if on:
				_grip_phase = GRIP_ON
				var span: float = maxf(_sticky_target - _sticky_hold, MOTION_EPSILON)
				_grip_t = _sticky_release * sqrt(clampf((_grip - _sticky_hold) / span, 0.0, 1.0))
			else:
				_grip = minf(_grip + (1.0 - _sticky_target) / _sticky_release * delta, 1.0)
				if _grip >= 1.0:
					_grip_phase = GRIP_NONE


## Sticky floor within `fraction` x body radius of where this frame's step takes her center
## (`delta` 0 = where she is).
func _sticky_touch(delta: float, fraction: float) -> bool:
	if not floor_probe.is_valid() or _in_air:
		return false
	var q: Vector3 = global_position + _ground_velocity * delta
	return bool(floor_probe.call(q.x, q.z, BODY_RADIUS * fraction))


func _stagger_step(delta: float) -> void:
	var u0: float = 1.0 - _stagger_left / _stagger_total
	_stagger_left = maxf(_stagger_left - delta, 0.0)
	if _stagger_left < MOTION_EPSILON:
		_stagger_left = 0.0
	var u1: float = 1.0 - _stagger_left / _stagger_total
	global_position += _stagger_vec * ((1.0 - (1.0 - u1) * (1.0 - u1)) - (1.0 - (1.0 - u0) * (1.0 - u0)))
	_ground_velocity = Vector3.ZERO


## E dash with the road: the dash eases out to the carry speed at its end (exact distance in
## whole frames), then the carry slows to a stop over e_dash_carry_seconds (steps never grow).
func _carry_setup() -> void:
	_carry_on = false
	_carry_v = 0.0
	## In the air the dash keeps the arc and there is no ground to carry her on.
	if not road_motion or _in_air or kit.e_dash_carry_distance <= 0.0 or kit.e_dash_carry_seconds <= 0.0:
		return
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	_carry_dash_seconds = maxf(ceilf(kit.e_dash_seconds / dt - HOOK_EPSILON) * dt, dt)
	_carry_seconds = maxf(ceilf(kit.e_dash_carry_seconds / dt - HOOK_EPSILON) * dt, dt)
	_carry_v = minf(2.0 * kit.e_dash_carry_distance / _carry_seconds, 0.5 * _e_dash_total / _carry_dash_seconds)


func _carry_dash_pos(t: float) -> float:
	var k: float = clampf(t / _carry_dash_seconds, 0.0, 1.0)
	return _carry_v * minf(t, _carry_dash_seconds) + (_e_dash_total - _carry_v * _carry_dash_seconds) * _ease_out(k)


func _carry_dash_step(delta: float) -> float:
	var prev: float = _e_dash_t
	_e_dash_t = minf(_e_dash_t + delta, _carry_dash_seconds)
	if _e_dash_t >= _carry_dash_seconds - MOTION_EPSILON:
		return _dash_left
	return minf(_carry_dash_pos(_e_dash_t) - _carry_dash_pos(prev), _dash_left)


func _carry_pos(t: float) -> float:
	return _carry_v * t - _carry_v / (2.0 * _carry_seconds) * t * t


func _carry_step(delta: float) -> void:
	var t0: float = _carry_t
	_carry_t = minf(_carry_t + delta, _carry_seconds)
	global_position += _dash_dir * (_carry_pos(_carry_t) - _carry_pos(t0))
	_ground_velocity = Vector3.ZERO
	if _carry_t >= _carry_seconds - MOTION_EPSILON:
		_carry_on = false


## Hook pendulum: in the plane along the road, starting on the side she came from.
func _swing_setup(rp: Vector3) -> void:
	var axis: Vector3 = Vector3(-road_forward.x, 0.0, -road_forward.z)
	_swing_axis = axis.normalized() if axis.length_squared() > MOTION_EPSILON else Vector3(0.0, 0.0, 1.0)
	_swing_sign = 1.0 if (global_position - rp).dot(_swing_axis) >= 0.0 else -1.0


## Swing angle now (from the vertical, signed along the axis); the pull aims at its start.
func _swing_angle() -> float:
	var t: float = _hook_t if _hook_phase == HOOK_HANG else 0.0
	var w: float = TAU / maxf(kit.r_hook_swing_period, 0.01)
	return _swing_sign * deg_to_rad(kit.r_hook_swing_deg) * cos(w * t)


func _swing_offset() -> Vector3:
	var a: float = _swing_angle()
	return _swing_axis * (HOOK_HANG_DROP * sin(a)) + Vector3.DOWN * (HOOK_HANG_DROP * cos(a))


## Velocity of the swing now (horizontal along the axis + vertical).
func _swing_velocity() -> Vector3:
	var w: float = TAU / maxf(kit.r_hook_swing_period, 0.01)
	var a: float = _swing_angle()
	var da: float = -_swing_sign * deg_to_rad(kit.r_hook_swing_deg) * w * sin(w * _hook_t)
	return _swing_axis * (HOOK_HANG_DROP * cos(a) * da) + Vector3.UP * (HOOK_HANG_DROP * sin(a) * da)


## Body lean toward the motion and run pace on the moving road (purely visual).
func _lean_tick(delta: float) -> void:
	var full: float = maxf(current_move_speed(), 0.01)
	var v: Vector3 = Vector3(_ground_velocity.x, 0.0, _ground_velocity.z)
	var target: float = 0.0
	if not is_airborne() and not _falling:
		var acc: float = (v - _prev_velocity).dot(_facing) / maxf(delta, MOTION_EPSILON)
		target = _lean_max * (LEAN_SPEED_SHARE * clampf(v.length() / full, 0.0, 1.0)
			+ LEAN_ACCEL_SHARE * clampf(acc * _accel_seconds / full, -1.0, 1.0))
	_prev_velocity = v
	_lean_deg = clampf(_lean_deg + (target - _lean_deg) * minf(delta / LEAN_SECONDS, 1.0), -_lean_max, _lean_max)
	_model.set_move_lean(_lean_deg)
	var rel: Vector3 = v + road_forward * road_run_speed
	rel.y = 0.0
	_model.set_ground_pace(rel.length())
