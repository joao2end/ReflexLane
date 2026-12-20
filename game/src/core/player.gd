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
## D-155: a mouse order was accepted (right click or attack-move click): kind "mover" or
## "ataque", the clicked ground point and the attacked enemy (null without one). Only the mouse
## orders emit it: command_move/command_attack called directly (bots, simulations) do not.
signal order_marked(kind: String, point: Vector3, target: Node3D)
## D-157: a permanent upgrade stack was added (upgrade id, its stacks now).
signal upgrade_added(id: String, stacks: int)

const BODY_RADIUS: float = 0.4
## Heroine model (D-041, art/blender/assets/heroina.py).
const MODEL: PackedScene = preload("res://assets/models/heroina.glb")
const ANIM_CAST_Q: StringName = &"cast_q"
## How close (m, on the ground) a right click must be to a unit to target it.
const PICK_RADIUS: float = 1.2
## Health bar height above the player's feet (m); the heroine is ~1.8 m tall.
const BAR_HEIGHT: float = 2.15
## D-039 indicator: ring at the attack range shown while A is armed (always, any difficulty level:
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
## D-155: kinds of order_marked (ClickFeedback.KIND_MOVE / KIND_ATTACK).
const ORDER_MOVE: String = "mover"
const ORDER_ATTACK: String = "ataque"
const HIT_KIND_AUTO: String = "auto"
const ACTION_Q: StringName = &"ability_q"
const ACTION_W: StringName = &"ability_w"
const ACTION_E: StringName = &"ability_e"
const ACTION_R: StringName = &"ability_r"
const ACTION_D: StringName = &"spell_d"
const ACTION_F: StringName = &"spell_f"
## D-116: keys 1 and 2 swap between the loadout weapons.
const ACTION_WEAPON_1: StringName = &"weapon_1"
const ACTION_WEAPON_2: StringName = &"weapon_2"
## D-158: weapon 3 (3rd slot).
const ACTION_WEAPON_3: StringName = &"weapon_3"
const KIT_PATH: String = "res://data/kit_jogavel.tres"
## Physics layer value of the map walls (layer 2, TerrainMap.build_collision).
const WALL_LAYER: int = 2
const DEFAULT_FACING: Vector3 = Vector3(0.0, 0.0, -1.0)
const STEALTH_ALPHA: float = 0.35
## Rendered frames the shader prewarm copies (stealth model, projectiles, effects) stay
## on screen at load, so their pipelines compile before play (bug 2).
const PREWARM_FRAMES: int = 3
## D-160: rendering, the copies stay longer (still and moving frames, compilations settling).
const PREWARM_FRAMES_RENDERED: int = 10
const PREWARM_NODE: String = "Prewarm"
## Cooldown slots (cooldown_remaining accepts "q", "w", "e", "r", "d", "f").
const SLOT_Q: int = 0
const SLOT_E: int = 1
const SLOT_R: int = 2
const SLOT_D: int = 3
const SLOT_F: int = 4
const SLOT_W: int = 5
const SLOT_COUNT: int = 6
## Slot key of each SLOT_* index.
const SLOT_KEYS: PackedStringArray = ["q", "e", "r", "d", "f", "w"]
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
## D-067: extra hits of max life (base 0).
const STAT_MAX_HITS_BONUS: int = 13
## D-157/D-158: the progression (drops, tomes, cards, items) never takes the attack speed past
## this factor nor the cooldowns below this one.
const ATTACK_FACTOR_MAX: float = 1.5
const COOLDOWN_FACTOR_MIN: float = 0.6
## D-158 phase 3: seeds of the critical-hit and dodge rolls.
const CRIT_SEED: int = 1583
const DODGE_SEED: int = 1584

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
## Last ray of _ground_point (D-117: click picking on relief).
var _click_ray_origin: Vector3 = Vector3.ZERO
var _click_ray_dir: Vector3 = Vector3.ZERO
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
## D-120: the equipped weapon's model in her right hand (pool).
var _held: HeldWeapon
## D-130: right-arm overlay (weapon held at her side; stretch/aim on the shot).
var _arm: HeroArm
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
## D-064: temporary slow. Renews, never stacks: one factor, one timer.
var _slow_factor: float = 1.0
var _slow_left: float = 0.0
## D-060: the mode paused the match (augment choice): no movement, cooldowns or input.
var _frozen: bool = false
## D-074: walkable map of the mode (null = open flat ground). Moves follow its paths
## around obstacles and over ramps, and the body stands on its ground height.
var terrain: TerrainMap = null
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
## D-118: terrain of the Kiting (set by the mode); with it the walk plays footsteps by ground.
var footstep_field: TerrainField = null
var _footsteps: Footsteps
## D-083: the mode decides whether the heroine's range/aim indicators (RangeMarker,
## AttackMoveIndicator) may show; applied live and kept across configure().
var show_range_indicators: bool = true:
	set = _set_show_range_indicators
## D-011/D-026: what the difficulty level (its calibration row) says about the RangeMarker (combined with show_range_indicators).
var _elo_range_marker: bool = true
## D-093/D-116: weapon id when nothing else is equipped (the Jato d'Agua of the arsenal).
const DEFAULT_WEAPON_ID: String = "jato_agua"
## D-116: armor id when none was set (the kit of D-031... = Traje da Mare).
const DEFAULT_ARMOR_ID: String = "traje_mare"
const WEAPON_LOG: String = "weapon"
## D-116: the armor worn (null = Traje da Mare) and the abilities of the other armors.
var _armor: ArmorDef = null
var _armor_kit: HeroArmor = null
## D-116: weapons of the loadout (key 1 = slot 0, key 2 = slot 1), the slot in her hand and the
## upgrade levels per weapon id (mission 9).
var _loadout: Array[PickupItem] = []
var _weapon_slot: int = 0
var _weapon_levels: Dictionary = {}
## D-159: the outfit of the 4 armors on her bones (pool); the visible one is the armor worn, and
## its belt emblem ("ArmorDetail") is the D-116 detail in the armor colour.
var _outfit: HeroOutfit
const PICKUP_LOG: String = "pickup"
## D-093 (Kiting collectibles): equipped weapon (null = default) and its multipliers.
var _weapon: PickupItem = null
var _weapon_range_mult: float = 1.0
var _weapon_speed_mult: float = 1.0
var _weapon_damage_mult: float = 1.0
var _weapon_projectile_mult: float = 1.0
var _weapon_aoe: float = 0.0
## D-157 permanent upgrades of the match: one entry per upgrade id ever picked and its stacks.
var _upgrades: Array[PickupItem] = []
var _upgrade_stacks: PackedInt32Array = PackedInt32Array()
## Cached factors of the upgrades (recomputed only when a stack is added or reset), so the
## per-frame stat queries cost nothing extra.
var _up_move_mult: float = 1.0
var _up_cooldown_mult: float = 1.0
var _up_attack_mult: float = 1.0
## D-158: damage tome factor and the max hp tome factor applied now (max_hp already holds it).
var _up_damage_mult: float = 1.0
var _up_hp_mult: float = 1.0
## D-158: weapon upgrade cards, "weapon_id:stat" -> factor (dano, cadencia, alcance).
var _card_mult: Dictionary = {}
## D-158 phase 3: summed (capped) bonuses of the passive items of the match (LootParams stat ->
## value), pushed by KitingLoot; cached factors of the ones read every frame.
var _item_bonus: Dictionary = {}
var _item_move_mult: float = 1.0
var _item_attack_mult: float = 1.0
var _item_cooldown_mult: float = 1.0
var _item_damage_mult: float = 1.0
var _item_hp_mult: float = 1.0
## D-158 phase 3: own seeded RNGs of the critical hits and the dodges (deterministic).
var _crit_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _dodge_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## D-158 phase 3: called with (amount, kind) before a hit counts; true = the hit is cancelled
## (second chance of the items). Set by KitingLoot.
var hit_guard: Callable = Callable()


func _init() -> void:
	_crit_rng.seed = CRIT_SEED
	_dodge_rng.seed = DODGE_SEED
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
	_held = HeldWeapon.attach(_model.model, get_weapon_id())
	if _held != null:
		_model.add_meshes(_held.slot)
		_arm = HeroArm.attach(_model)
	_outfit = HeroOutfit.attach(_model.model, get_armor_id())
	if _outfit != null:
		for n: Node3D in _outfit.all_pieces():
			_model.add_meshes(n)
		if _outfit.emblem != null:
			_model.add_meshes(_outfit.emblem)
		_paint_armor_detail()
	UnitRim.apply(_model.model, Palette.TIME_ALIADO)  # D-104: team-colored rim overlay
	_model.face(_facing)
	_ghost_materials = _model.build_ghost_materials(STEALTH_ALPHA)
	_fx = HeroFx.new(self)
	_sync_fx_weapon()
	_footsteps = Footsteps.new(load(FootstepParams.PATH) as FootstepParams)
	_attach_fx_fallback.call_deferred()
	_build_prewarm()
	var marker_mat: StandardMaterial3D = Arena.material(Palette.ALCANCE, true)
	# D-117: drawn over the relief (no depth test), never cut by higher ground around her.
	marker_mat.no_depth_test = true
	marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker.material_override = marker_mat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.position = Vector3(0.0, MARKER_HEIGHT, 0.0)
	_elo_range_marker = _marker.visible
	_marker.visible = false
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


## D-160: the shader prewarm copies are gone (the mode hands the match over only then).
func is_prewarm_done() -> bool:
	return _prewarm == null


## D-166: unit ground direction she faces (the minimap arrow).
func get_facing() -> Vector3:
	return _facing


func get_fx() -> HeroFx:
	return _fx


## Animated model of the heroine (D-072).
func get_model() -> UnitModel:
	return _model


func configure(p: EloParams) -> void:
	max_hp = p.player_max_hp * _up_hp_mult * _item_hp_mult
	hp = max_hp
	move_speed = p.player_move_speed
	base_attack_damage = p.player_attack_damage
	attack_range = p.player_attack_range
	attack_cooldown = p.player_attack_cooldown
	var ring: TorusMesh = TorusMesh.new()
	_marker.mesh = ring
	_elo_range_marker = p.show_range_markers
	_marker.visible = _attack_move_armed and show_range_indicators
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
	_e_shield_left = 0.0
	_stun_left = 0.0
	_goo_factor = 1.0
	_set_stealth(0.0)
	if _armor_kit != null:
		_armor_kit.reset()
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
			base = kit.e_shield_cooldown
		SLOT_R:
			base = kit.r_cooldown
		SLOT_D:
			base = _stat(STAT_FLASH_COOLDOWN)
		SLOT_F:
			base = _stat(STAT_HEAL_COOLDOWN)
		SLOT_W:
			base = kit.w_cooldown
	if _armor_kit == null:
		return base * _stat(STAT_COOLDOWN_MULT) * _cooldown_factor()
	# D-116: Q/W/E/R of the armor (Q only replaces the kit's base; augments still apply).
	var slot: String = SLOT_KEYS[i]
	var own: float = _armor_kit.base_cooldown(slot)
	if own >= 0.0:
		base = own
	return base * _stat(STAT_COOLDOWN_MULT) * _cooldown_factor() * _armor_kit.cooldown_mult(slot)


## D-157 tomes/drops x D-158 items on the cooldowns, never below COOLDOWN_FACTOR_MIN.
func _cooldown_factor() -> float:
	if _item_cooldown_mult == 1.0:
		return _up_cooldown_mult  # the D-157 drops/tomes alone already stop at their cap
	return maxf(_up_cooldown_mult * _item_cooldown_mult, COOLDOWN_FACTOR_MIN)


## Seconds until `slot` ("q", "w", "e", "r", "d", "f") can be used again; 0 = ready.
## D-116 Vento: the Q is ready while it has a charge (else: time to the next charge).
func cooldown_remaining(slot: String) -> float:
	var i: int = _slot_index(slot)
	if i < 0:
		return 0.0
	if i == SLOT_Q and _armor_kit != null and _armor_kit.has_charges() and _armor_kit.get_q_charges() > 0:
		return 0.0
	return _cooldowns[i]


## Seconds until the next basic attack can fire; 0 = ready.
func attack_cooldown_remaining() -> float:
	return _cooldown_left


## D-093: (base + R bonus) x weapon damage_mult (Q bonus and W true damage add outside).
func attack_damage() -> float:
	return ((base_attack_damage + (kit.r_bonus_ad if _r_left > 0.0 else 0.0)) * _weapon_damage_mult
			* _up_damage_mult * _card_factor(LevelingParams.STAT_DAMAGE) * _item_damage_mult)


# --- D-093 collectible weapons and buffs ----------------------------------------

## D-093: attack_range x weapon range_mult.
func get_attack_range() -> float:
	return attack_range * _weapon_range_mult * _card_factor(LevelingParams.STAT_RANGE)


## D-093: seconds between basic attacks: attack_cooldown / (weapon x "attack_speed" buff).
func get_attack_interval() -> float:
	# D-158: drops/tomes x cards (their data caps give at most 1.5x) x items, locked at
	# ATTACK_FACTOR_MAX once the items count (the weapon's own speed apart).
	var prog: float = _up_attack_mult * _card_factor(LevelingParams.STAT_RATE)
	if _item_attack_mult != 1.0:
		prog = minf(prog * _item_attack_mult, ATTACK_FACTOR_MAX)
	return attack_cooldown / (_weapon_speed_mult * prog)


func get_attack_projectile_speed() -> float:
	return kit.attack_projectile_speed * _weapon_projectile_mult


## D-093: area radius (m) of the weapon's hit; 0 = single target.
func get_attack_aoe_radius() -> float:
	return _weapon_aoe


func get_weapon() -> PickupItem:
	return _weapon


func get_weapon_id() -> String:
	return _weapon.id if _weapon != null else DEFAULT_WEAPON_ID


## D-093: equips `item` (null = default weapon, the Jato d'Agua), replacing the one in her hand.
func equip_weapon(item: Resource) -> void:
	var w: PickupItem = item as PickupItem
	var from: String = get_weapon_id()
	if _apply_weapon(w):
		Log.event(PICKUP_LOG, "weapon_change", {"from": from, "to": get_weapon_id()})


## Puts `w` in her hand (model, shot style, numbers); false when that weapon was already there.
func _apply_weapon(w: PickupItem) -> bool:
	var same: bool = (w.id if w != null else DEFAULT_WEAPON_ID) == get_weapon_id()
	_weapon = w
	_weapon_range_mult = w.range_mult if w != null else 1.0
	_weapon_speed_mult = maxf(w.attack_speed_mult, 0.01) if w != null else 1.0
	_weapon_damage_mult = w.damage_mult if w != null else 1.0
	_weapon_projectile_mult = w.projectile_speed_mult if w != null else 1.0
	_weapon_aoe = w.aoe_radius if w != null else 0.0
	if same:
		return false
	if _held != null:
		_held.show_weapon(get_weapon_id())
	_sync_fx_weapon()
	_resize_range_rings()
	return true


# --- D-116: loadout (armor + up to 2 weapons) -------------------------------------------

## The armor (ArmorDef; null = Traje da Mare): its kit numbers and its abilities.
func set_armor(armor: Resource) -> void:
	_armor = armor as ArmorDef
	if _armor != null and _armor.kit != null:
		kit = _armor.kit
	_armor_kit = HeroArmor.create(self, _armor) if _armor != null and _armor.id != DEFAULT_ARMOR_ID else null
	if _outfit != null:
		_outfit.show_armor(get_armor_id())
	_paint_armor_detail()


func get_armor_id() -> String:
	return _armor.id if _armor != null else DEFAULT_ARMOR_ID


func get_armor() -> ArmorDef:
	return _armor


## The weapons of the loadout (PickupItem / WeaponDef, nulls dropped); weapon 1 goes to her hand.
func set_weapons(defs: Array) -> void:
	_loadout.clear()
	for d: Variant in defs:
		var w: PickupItem = d as PickupItem
		if w != null:
			_loadout.append(w)
	_weapon_slot = 0
	_apply_weapon(_loadout[0] if not _loadout.is_empty() else null)


## D-158: the weapon card adds `def` to the loadout (the hand does not change); false when it is
## already there or the loadout is full (`slots` > 0: the player's weapon slots; never past
## Arsenal.max_weapons).
func add_weapon(def: Resource, slots: int = 0) -> bool:
	var w: PickupItem = def as PickupItem
	if w == null or get_weapon_ids().has(w.id):
		return false
	if _loadout.is_empty():
		var a: Arsenal = Arsenal.get_default()
		var cur: PickupItem = _weapon if _weapon != null else a.get_weapon(get_weapon_id())
		if cur != null:
			_loadout.append(cur)
	var cap: int = Arsenal.get_default().max_weapons
	if slots > 0:
		cap = mini(cap, slots)
	if _loadout.size() >= cap:
		return false
	_loadout.append(w)
	Log.event(WEAPON_LOG, "added", {"id": w.id, "slot": _loadout.size() - 1})
	return true


## D-158: factor of the weapon upgrade card `stat` (dano, cadencia, alcance) on `weapon_id`.
func set_weapon_card_mult(weapon_id: String, stat: String, mult: float) -> void:
	_card_mult["%s:%s" % [weapon_id, stat]] = mult
	if stat == LevelingParams.STAT_RANGE:
		_resize_range_rings()


func _card_factor(stat: String) -> float:
	if _card_mult.is_empty():
		return 1.0
	return float(_card_mult.get("%s:%s" % [get_weapon_id(), stat], 1.0))


func get_weapon_ids() -> Array:
	var out: Array = []
	for w: PickupItem in _loadout:
		out.append(w.id)
	if out.is_empty():
		out.append(get_weapon_id())
	return out


## Swaps to the loadout weapon of `slot` (0 or 1) right away: no cooldown and the basic attack
## timer untouched. A missing slot, or the weapon already in her hand, does nothing.
func select_weapon(slot: int) -> void:
	if slot < 0 or slot >= _loadout.size():
		return
	var w: PickupItem = _loadout[slot]
	if slot == _weapon_slot and w.id == get_weapon_id():
		return
	var from: String = get_weapon_id()
	_weapon_slot = slot
	_apply_weapon(w)
	Log.event(WEAPON_LOG, "switch", {"from": from, "to": get_weapon_id(), "slot": slot})


func get_weapon_slot() -> int:
	return _weapon_slot


## Upgrade levels per weapon id ({"orbe_ricochete": 1}).
func set_weapon_levels(levels: Dictionary) -> void:
	_weapon_levels = levels.duplicate()


## D-116 Orbe: jumps of the weapon in her hand (+ the upgrade levels).
func get_attack_bounces() -> int:
	var extra: int = roundi(get_item_bonus(LootParams.STAT_BOUNCE))  # D-158 phase 3
	var w: WeaponDef = _weapon as WeaponDef
	if w == null or w.bounces <= 0:
		return extra
	return w.bounces + int(_weapon_levels.get(w.id, 0)) * w.bounce_bonus_per_level + extra


## D-158 phase 3: reach (m) of the jumps: the weapon's own, else the items' (LootParams).
func get_bounce_radius(weapon: WeaponDef) -> float:
	if weapon != null and weapon.bounces > 0:
		return weapon.bounce_radius
	var lp: LootParams = LootParams.get_default()
	return lp.bounce_radius if lp != null else 0.0


## D-158 phase 3: damage factor per jump: the weapon's own, else the items' (LootParams).
func get_bounce_damage_mult(weapon: WeaponDef) -> float:
	if weapon != null and weapon.bounces > 0:
		return weapon.bounce_damage_mult
	var lp: LootParams = LootParams.get_default()
	return lp.bounce_damage_mult if lp != null else 1.0


# --- D-158 phase 3: passive items ---------------------------------------------------------

## The summed, capped bonuses of the items (stat -> value), from KitingLoot. Max hp goes up (or
## down) by the change and the current hp by the same amount.
func set_item_bonuses(bonus: Dictionary) -> void:
	_item_bonus = bonus.duplicate()
	_item_move_mult = 1.0 + get_item_bonus(LootParams.STAT_MOVE)
	_item_attack_mult = 1.0 + get_item_bonus(LootParams.STAT_ATTACK)
	_item_cooldown_mult = 1.0 - get_item_bonus(LootParams.STAT_COOLDOWN)
	_item_damage_mult = 1.0 + get_item_bonus(LootParams.STAT_DAMAGE)
	var hp_mult: float = 1.0 + get_item_bonus(LootParams.STAT_HP)
	if not is_equal_approx(hp_mult, _item_hp_mult):
		var before: float = max_hp
		max_hp = max_hp / _item_hp_mult * hp_mult
		_item_hp_mult = hp_mult
		hp = clampf(hp + (max_hp - before), 0.0, max_hp)


func get_item_bonus(stat: String) -> float:
	return float(_item_bonus.get(stat, 0.0))


func get_crit_chance() -> float:
	return clampf(get_item_bonus(LootParams.STAT_CRIT), 0.0, 1.0)


func get_crit_mult() -> float:
	var lp: LootParams = LootParams.get_default()
	return (lp.crit_mult_base if lp != null else 1.5) + get_item_bonus(LootParams.STAT_CRIT_DAMAGE)


func get_extra_shots() -> int:
	return roundi(get_item_bonus(LootParams.STAT_EXTRA_SHOT))


func get_dodge_chance() -> float:
	return clampf(get_item_bonus(LootParams.STAT_DODGE), 0.0, 1.0)


## D-158 phase 3: shield charges from the items, never past `cap` (charges she already had over
## it stay).
func add_item_shields(n: int, cap: int) -> void:
	if n <= 0:
		return
	_shield_charges = maxi(_shield_charges, mini(_shield_charges + n, cap))


## D-158 phase 3: at least `n` shield charges (the shell at each phase start).
func ensure_shields(n: int) -> void:
	_shield_charges = maxi(_shield_charges, n)


## D-116 Vento: Q charges left (0 for the other armors).
func get_q_charges() -> int:
	return _armor_kit.get_q_charges() if _armor_kit != null else 0


## D-116 Vento W: the separation (D-059) neither pushes her nor is pushed by her.
func passes_through_units() -> bool:
	return _armor_kit != null and _armor_kit.passes_through_units()


## D-116 Vento E: ignores hits, shots, stun and slow.
func is_immune() -> bool:
	return _armor_kit != null and _armor_kit.is_immune()


## D-116: a monster shot passed close without hitting (the mode calls it; Vento passive).
func on_near_miss() -> void:
	if _armor_kit != null:
		_armor_kit.on_near_miss()


## D-116: what her E shield does to a shot it blocks ("" plain block, "reflect", "bolt").
func get_block_reaction() -> String:
	return _armor_kit.block_reaction() if _armor_kit != null else HeroArmor.BLOCK_NONE


func get_block_damage() -> float:
	return _armor_kit.block_damage() if _armor_kit != null else 0.0


## D-116/D-159: the armor's colour on her, the belt emblem of the outfit ("ArmorDetail").
func _paint_armor_detail() -> void:
	if _outfit == null:
		return
	var a: Arsenal = Arsenal.get_default()
	var def: ArmorDef = _armor if _armor != null else (a.get_armor(DEFAULT_ARMOR_ID) if a != null else null)
	if def != null:
		_outfit.paint_emblem(def.color)


## D-159: the outfit worn (pool of the 4 armors' pieces on her bones).
func get_outfit() -> HeroOutfit:
	return _outfit


## D-126: the shot of the equipped weapon (style, sound) leaves from its "Boca".
func _sync_fx_weapon() -> void:
	if _fx == null:
		return
	var id: String = get_weapon_id()
	_fx.set_weapon(id, _held.muzzle_of(id) if _held != null else null)


## D-157: adds one permanent stack of the upgrade `item` (velocidade, ataque, recarga).
func add_upgrade(item: Resource) -> void:
	var u: PickupItem = item as PickupItem
	if u == null:
		return
	var i: int = _upgrade_index(u.id)
	if i < 0:
		_upgrades.append(u)
		_upgrade_stacks.append(0)
		i = _upgrades.size() - 1
	_upgrade_stacks[i] += 1
	_refresh_upgrade_mults()
	Log.event(PICKUP_LOG, "upgrade", {"id": u.id, "stacks": _upgrade_stacks[i], "bonus": u.bonus_for(_upgrade_stacks[i])})
	upgrade_added.emit(u.id, _upgrade_stacks[i])


## D-157: stacks of the upgrade `id` (0 without any).
func get_upgrade_stacks(id: String) -> int:
	var i: int = _upgrade_index(id)
	return _upgrade_stacks[i] if i >= 0 else 0


## D-157: current bonus (fraction) of the upgrade `id`.
func get_upgrade_bonus(id: String) -> float:
	var i: int = _upgrade_index(id)
	return _upgrades[i].bonus_for(_upgrade_stacks[i]) if i >= 0 else 0.0


## D-157: a new match starts without stacks.
func reset_upgrades() -> void:
	_upgrade_stacks.fill(0)
	_refresh_upgrade_mults()


## D-037 phase restart. D-116: the loadout and the weapon in her hand stay; D-157: the
## upgrade stacks stay too (nothing to reset).
func reset_pickups() -> void:
	pass


func _upgrade_index(id: String) -> int:
	for i: int in _upgrades.size():
		if _upgrades[i].id == id:
			return i
	return -1


## Sum of the bonuses of the upgrades on `stat`.
func _upgrade_bonus(stat: String) -> float:
	var b: float = 0.0
	for i: int in _upgrades.size():
		if _upgrades[i].buff_stat == stat:
			b += _upgrades[i].bonus_for(_upgrade_stacks[i])
	return b


## D-158 pressure: every upgrade / tome stack of the match (drops and cards).
func get_total_upgrade_stacks() -> int:
	var n: int = 0
	for s: int in _upgrade_stacks:
		n += s
	return n


## D-158: summed bonus (fraction) of the upgrades and tomes on `stat` (PickupItem.STAT_*).
func get_upgrade_stat_bonus(stat: String) -> float:
	return _upgrade_bonus(stat)


func _refresh_upgrade_mults() -> void:
	_up_move_mult = 1.0 + _upgrade_bonus(PickupItem.STAT_MOVE_SPEED)
	_up_cooldown_mult = 1.0 - _upgrade_bonus(PickupItem.STAT_COOLDOWN)
	_up_attack_mult = 1.0 + _upgrade_bonus(PickupItem.STAT_ATTACK_SPEED)
	_up_damage_mult = 1.0 + _upgrade_bonus(PickupItem.STAT_DAMAGE)
	# D-158 vida tome: max hp x (1 + bonus); the current hp goes up by the same amount.
	var hp_mult: float = 1.0 + _upgrade_bonus(PickupItem.STAT_MAX_HP)
	if not is_equal_approx(hp_mult, _up_hp_mult):
		var before: float = max_hp
		max_hp = max_hp / _up_hp_mult * hp_mult
		_up_hp_mult = hp_mult
		hp = clampf(hp + (max_hp - before), 0.0, max_hp)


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
	speed *= _up_move_mult * _item_move_mult
	if _armor_kit != null:
		speed *= _armor_kit.speed_mult()
		if _armor_kit.ignores_crowd_control():
			return speed  # D-116 Pedra R / Vento E: no slow, no goo
	speed *= _goo_factor
	return speed * _slow_factor if _slow_left > 0.0 else speed


## D-069: the W (Current) speed boost is on (D-116: the armor's W).
func is_w_active() -> bool:
	return _w_left > 0.0 or (_armor_kit != null and _armor_kit.is_w_active())


## D-064: slows the player to `factor` x speed for `seconds`. A new slow during an
## active one renews it (latest factor and duration), it never multiplies.
func apply_slow(factor: float, seconds: float) -> void:
	if _armor_kit != null and _armor_kit.ignores_crowd_control():
		return
	_slow_factor = clampf(factor, 0.0, 1.0)
	_slow_left = maxf(seconds, 0.0)


func is_slowed() -> bool:
	if _armor_kit != null and _armor_kit.ignores_crowd_control():
		return false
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
	if _armor_kit != null and _armor_kit.ignores_crowd_control():
		return  # D-116 Vento E / Pedra R
	_stun_left = maxf(_stun_left, seconds)
	_dash_left = 0.0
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
	return _e_shield_left > 0.0 or (_armor_kit != null and _armor_kit.is_shield_up())


func get_e_shield_left() -> float:
	return maxf(_e_shield_left, _armor_kit.shield_left() if _armor_kit != null else 0.0)




func is_dashing() -> bool:
	return _dash_left > 0.0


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
	if _armor_kit != null:
		if _active and _stun_left <= 0.0:
			_armor_kit.cast_q(point)
		return
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_Q] > 0.0:
		return
	_cooldowns[SLOT_Q] = _slot_cooldown(SLOT_Q)
	# D-056: like Vayne's Tumble, Q resets the basic-attack timer; the empowered
	# attack fires as soon as the dash ends (the dash blocks attacking).
	_cooldown_left = 0.0
	_dash_dir = _ground_dir_to(point)
	_facing = _dash_dir
	_dash_left = _stat(STAT_Q_DASH_DISTANCE)
	_dash_speed = _dash_left / maxf(kit.q_dash_seconds, ARRIVE_EPSILON)
	_empowered_left = kit.q_empower_seconds
	if _r_left > 0.0:
		_set_stealth(kit.r_stealth_seconds)
	_model.play_special(ANIM_CAST_Q, kit.q_dash_seconds)
	_fx.glow(HeroFx.GLOW_WATER)
	_fx.get_particles().burst_ability(&"q", global_position)
	Log.event("combat", "ability", {"slot": "q", "dir": [_dash_dir.x, _dash_dir.z]})
	Sfx.play("ability_q", global_position)
	Sfx.play("q_dash", global_position)
	ability_cast.emit("q")
	command_issued.emit()


## W Current (D-069): instant + w_speed_bonus move speed for w_duration. Does not touch
## the attack timer, the target, the move order, the other cooldowns or the passive count.
func cast_w() -> void:
	if _armor_kit != null:
		if _active and _stun_left <= 0.0:
			_armor_kit.cast_w()
		return
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_W] > 0.0:
		return
	_cooldowns[SLOT_W] = _slot_cooldown(SLOT_W)
	_w_left = kit.w_duration
	_fx.show_w(true)
	_fx.glow(HeroFx.GLOW_WATER)
	Log.event("combat", "ability", {"slot": "w", "duration": kit.w_duration, "speed": current_move_speed()})
	Sfx.play("ability_w", global_position)
	ability_cast.emit("w")



## D-105 E Tide Shield (Kiting): a water bubble for e_shield_seconds that blocks every monster
## projectile that would reach her (fire shots, stunning bolts and a goo landing on her; the
## mode checks is_e_shield_up()). It does not stop melee swings nor puddles. `_target` is
## ignored (old calls with a target still raise the shield). D-116: other armors use `target`
## (Vento E: a Vector3 point or a node, the direction of the step).
func cast_e(target: Variant = null) -> void:
	if _armor_kit != null:
		if _active and _stun_left <= 0.0:
			_armor_kit.cast_e(target)
		return
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_E] > 0.0:
		return
	_cooldowns[SLOT_E] = _slot_cooldown(SLOT_E)
	_e_shield_left = kit.e_shield_seconds
	_fx.show_shield(true)
	Log.event("combat", "ability", {"slot": "e", "kind": "shield", "seconds": kit.e_shield_seconds})
	Sfx.play("ability_e", global_position)
	ability_cast.emit("e")


## R Flood Hour: + r_bonus_ad attack damage for r_duration.
func cast_r() -> void:
	if _armor_kit != null:
		if _active and _stun_left <= 0.0:
			_armor_kit.cast_r()
		return
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_R] > 0.0:
		return
	_cooldowns[SLOT_R] = _slot_cooldown(SLOT_R)
	_r_left = kit.r_duration
	_fx.show_r(true)
	Log.event("combat", "ability", {"slot": "r"})
	Sfx.play("ability_r", global_position)
	ability_cast.emit("r")



## D Flash: instant blink to `point`, capped at flash_distance.
func cast_flash(point: Vector3) -> void:
	if not _active or _stun_left > 0.0 or _cooldowns[SLOT_D] > 0.0:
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
	# A blink teleports: no interpolated smear between the two points.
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


## D-116 (HeroArmor): a dash of `distance` m toward `point` in `seconds` (blocks attacking while
## it lasts; the separation cannot shorten it, D-059).
func _start_dash(point: Vector3, distance: float, seconds: float) -> void:
	_dash_dir = _ground_dir_to(point)
	_facing = _dash_dir
	_dash_left = distance
	_dash_speed = distance / maxf(seconds, ARRIVE_EPSILON)
	_model.play_special(ANIM_CAST_Q, seconds)
	_fx.get_particles().burst_ability(&"q", global_position)


## D-116 (HeroArmor): instant blink of `distance` m toward `point` (like Flash, never into a wall).
func _blink(point: Vector3, distance: float) -> void:
	var dir: Vector3 = _ground_dir_to(point)
	_facing = dir
	_dash_left = 0.0
	var from: Vector3 = global_position
	global_position += dir * distance
	if terrain != null:
		global_position = terrain.blink_landing(from, global_position)
	reset_physics_interpolation()
	_fx.flash(from, global_position)


## D-116 (HeroArmor): log, sound and signals of a cast of `slot`.
func _announce_cast(slot: String) -> void:
	_fx.glow(HeroFx.GLOW_WATER)
	Log.event("combat", "ability", {"slot": slot, "armor": get_armor_id()})
	Sfx.play("ability_" + slot, global_position)
	ability_cast.emit(slot)
	if slot == "q":
		Sfx.play("q_dash", global_position)
		command_issued.emit()


## D-116: a small hit flash at `at` (chained hits, bounces), only when drawing.
func _fx_hit(at: Vector3) -> void:
	if can_process():
		_fx.hit_flash(at)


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
	# D-158 phase 3: the items' dodge ignores the hit (not counted).
	var dodge: float = get_dodge_chance()
	if dodge > 0.0 and _dodge_rng.randf() < dodge:
		Log.event("combat", "hit_dodged", {"by": source, "kind": kind})
		return
	if _armor_kit != null:
		# D-116: Vento E ignores it, Pedra passive ignores one every n s, Pedra W takes less.
		amount = _armor_kit.filter_hit(amount, source, kind)
		if amount < 0.0:
			return
	if _shield_charges > 0:
		_shield_charges -= 1
		Log.event("combat", "hit_blocked", {"by": source, "kind": kind, "shields": _shield_charges})
		hit_blocked.emit(kind)
		return
	if hit_guard.is_valid() and bool(hit_guard.call(amount, kind)):
		return  # D-158 phase 3: second chance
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
		order_marked.emit(ORDER_ATTACK, point, target)
	else:
		command_move(point)
		order_marked.emit(ORDER_MOVE, point, null)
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
	var target: Unit = _pick_target_within(point, INF)  # the enemy D-053 will pick
	command_attack_move(point)
	order_marked.emit(ORDER_ATTACK, point, target)
	get_viewport().set_input_as_handled()


## D-155: the enemy the right click at `screen_pos` would attack (same rule as the click), or
## null (inactive player, no ground under the cursor, no enemy near it). Drives the cursor.
func pick_target_at_screen(screen_pos: Vector2) -> Unit:
	if not _active:
		return null
	var hit: Variant = _ground_point(screen_pos)
	if hit == null:
		return null
	return _pick_target(hit as Vector3)


## Q/W/E/R/D/F keys (D-004, D-032, D-069), aimed at the cursor. Returns true if handled.
func _handle_ability_input(event: InputEvent) -> bool:
	if event.is_action_pressed(ACTION_Q):
		cast_q(_aim_point(_stat(STAT_Q_DASH_DISTANCE)))
	elif event.is_action_pressed(ACTION_W):
		cast_w()
	elif event.is_action_pressed(ACTION_E):
		# D-116: the Vento E steps toward the cursor.
		cast_e(_aim_point(1.0) if _armor_kit != null else null)
	elif event.is_action_pressed(ACTION_R):
		cast_r()
	elif event.is_action_pressed(ACTION_D):
		cast_flash(_aim_point(_stat(STAT_FLASH_DISTANCE)))
	elif event.is_action_pressed(ACTION_F):
		cast_heal()
	elif event.is_action_pressed(ACTION_WEAPON_1):
		select_weapon(0)
	elif event.is_action_pressed(ACTION_WEAPON_2):
		select_weapon(1)
	elif event.is_action_pressed(ACTION_WEAPON_3):
		select_weapon(2)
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
	_click_ray_origin = origin
	_click_ray_dir = dir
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
	return -1


func _set_hp(value: float) -> void:
	hp = value
	if _bar != null:
		_bar.set_ratio(hp / max_hp if max_hp > 0.0 else 0.0)


func _set_attack_move_armed(armed: bool) -> void:
	_attack_move_armed = armed
	# D-131: the max-range circle shows only while A is armed (at every difficulty level).
	if _marker != null:
		_marker.visible = armed and show_range_indicators
	if _attack_move_ring != null:
		_attack_move_ring.visible = armed and show_range_indicators


func _set_show_range_indicators(value: bool) -> void:
	show_range_indicators = value
	if _marker != null:
		_marker.visible = _attack_move_armed and value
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
	if _stealth_left > 0.0:
		_stealth_left = maxf(_stealth_left - delta, 0.0)
		if _stealth_left <= 0.0:
			_set_stealth(0.0)
	if _armor_kit != null:
		_armor_kit.tick(delta)


static func _ground_distance_between(a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length()


func _pick_target(point: Vector3) -> Unit:
	var best: Unit = null
	var best_d: float = PICK_RADIUS
	for list: Array in [targets, click_targets]:
		for u: Unit in list:
			if u == null or u.is_dead():
				continue
			var d: float = _click_distance(u, point)
			if d <= best_d:
				best_d = d
				best = u
	return best


## D-117: ground distance from `u` to the click, measured where the click ray crosses the
## plane of the unit's feet (on relief the ground under the cursor can be far above or below
## the unit, so a click on its body would land far from its feet); the plain ground point
## counts too.
func _click_distance(u: Unit, point: Vector3) -> float:
	var d: float = _ground_distance_between(u.global_position, point)
	if _click_ray_dir == Vector3.ZERO:
		return d
	var hit: Variant = Plane(Vector3.UP, u.global_position.y).intersects_ray(_click_ray_origin, _click_ray_dir)
	if hit == null:
		return d
	return minf(d, _ground_distance_between(u.global_position, hit as Vector3))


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
	_model.tick(delta)
	if _arm != null:
		_arm.tick(delta)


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
		if _stun_left <= 0.0:
			_fx.show_stun(false)
		return
	if _dash_left > 0.0:
		var step: float = minf(_dash_speed * delta, _dash_left)
		global_position += _dash_dir * step
		_dash_left -= step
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
	if _moving and _step_towards(_path[_path_i] if _path_i < _path.size() else _move_target, delta):
		if _path_i < _path.size():
			_path_i += 1
		else:
			_moving = false
			_attack_moving = false


## Moves toward `point` on the ground; returns true when arrived.
func _step_towards(point: Vector3, delta: float) -> bool:
	var to: Vector3 = point - global_position
	to.y = 0.0
	var dist: float = to.length()
	if dist <= ARRIVE_EPSILON:
		return true
	_facing = to / dist
	var step: float = current_move_speed() * delta
	if step >= dist:
		global_position += to
		return true
	global_position += to * (step / dist)
	_play_footstep(delta)
	return false


## D-118: one footstep sound per stride walked (only walking: not Flash, Q, stun or pause).
func _play_footstep(delta: float) -> void:
	if footstep_field == null:
		return
	var ev: String = _footsteps.tick(delta, current_move_speed(), footstep_field.type_at(global_position.x, global_position.z))
	if ev != "":
		_fx.get_particles().burst_step(global_position)
		Sfx.play(ev, global_position)


## One basic attack = one homing shot (HeroFx); on arrival one take_damage call with
## the total (Q bonus and W true damage included), see _shot_arrived.
func _attack() -> void:
	var target: Unit = _attack_target
	_cooldown_left = get_attack_interval()
	var dmg: float = attack_damage()
	# D-158 phase 3: critical hit of the items (own RNG; only rolled with some chance).
	var crit: bool = false
	var cc: float = get_crit_chance()
	if cc > 0.0 and _crit_rng.randf() < cc:
		crit = true
		dmg *= get_crit_mult()
	var empowered: bool = _empowered_left > 0.0
	if empowered:
		_empowered_left = 0.0
		dmg += kit.q_bonus_damage
	var proc: bool = false
	if _armor_kit == null:  # D-116: the Ressaca is the Traje's passive only
		if target != _w_target:
			_w_target = target
			_w_stacks = 0
		_w_stacks += 1
		proc = _w_stacks >= kit.w_hits_to_proc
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
	# D-130: the arm is already stretched/aimed on this frame (the shot leaves from the tip).
	if _arm != null:
		_arm.release(_held.pose_of(get_weapon_id()))
	_fx.fire_attack(target, dmg, proc, empowered, get_attack_projectile_speed(), _weapon as WeaponDef,
		get_attack_range(), get_attack_bounces(), crit)
	_fire_extra_shots(target)
	Metricas.add_count(MetricsRecorder.C_PROJECTILES_FIRED)  # D-150


## HeroFx: a shot reached its living target (D-116: or the Disco reached the one it was thrown at).
func _shot_arrived(_kind: int, target: Unit, dmg: float, proc: bool, empowered: bool = false,
		weapon: WeaponDef = null, crit: bool = false) -> void:
	Log.event("combat", "player_attack_landed", {"target": str(target.name), "dmg": dmg, "w_proc": proc,
		"crit": crit})
	Sfx.play("player_attack", target.global_position)
	attack_landed.emit(target)
	if _weapon_aoe > 0.0:
		_splash(target, dmg)
	target.take_damage(dmg, true)
	_weapon_effect(target, weapon)
	if _armor_kit != null:
		_armor_kit.on_attack_landed(target, empowered)


## D-116 Disco: another enemy on its line (or any one on the way back) takes the hit.
func _shot_pierced(target: Unit, dmg: float, weapon: WeaponDef) -> void:
	Log.event("combat", "player_attack_pierced", {"target": str(target.name), "dmg": dmg})
	target.take_damage(dmg, true)
	_weapon_effect(target, weapon)


## D-116 Orbe: jump `hop` (1 = the first jump) lands on `target`.
func _shot_bounced(target: Unit, hop: int, weapon: WeaponDef) -> void:
	var mult: float = get_bounce_damage_mult(weapon)
	var dmg: float = attack_damage() * pow(mult, hop)
	Log.event("combat", "player_attack_bounced", {"target": str(target.name), "dmg": dmg, "hop": hop})
	target.take_damage(dmg, true)


## D-158 phase 3 (tiro_extra): each attack also fires at up to get_extra_shots() other living
## enemies within her attack range (the nearest first) with extra_shot_damage_mult of the damage.
func _fire_extra_shots(main: Unit) -> void:
	var n: int = get_extra_shots()
	if n <= 0:
		return
	var lp: LootParams = LootParams.get_default()
	var mult: float = lp.extra_shot_damage_mult if lp != null else 0.5
	var reach: float = get_attack_range()
	var picked: Array[Unit] = [main]
	for k: int in n:
		var best: Unit = null
		var best_d: float = INF
		for u: Unit in targets:
			if u == null or u.is_dead() or picked.has(u) or not u.is_inside_tree():
				continue
			var d: float = _ground_distance(u.global_position)
			if d <= reach + u.body_radius() and d < best_d:
				best_d = d
				best = u
		if best == null:
			return
		picked.append(best)
		_fx.fire_attack(best, attack_damage() * mult, false, false, get_attack_projectile_speed(),
			_weapon as WeaponDef, get_attack_range(), 0)


## D-116 Lanca: the hit slows the target (renewed, never stacked).
func _weapon_effect(target: Unit, weapon: WeaponDef) -> void:
	if weapon != null and weapon.slow_factor < 1.0 and not target.is_dead():
		target.apply_slow(weapon.slow_factor, weapon.slow_seconds)


## D-116 Orbe: the nearest living enemy not hit yet within `radius` (centre to centre) of `from`.
func _next_bounce(from: Vector3, radius: float, hit: Array[Unit]) -> Unit:
	var best: Unit = null
	var best_d: float = radius
	for u: Unit in targets:
		if u == null or u.is_dead() or hit.has(u):
			continue
		var d: float = _ground_distance_between(u.global_position, from)
		if d <= best_d:
			best_d = d
			best = u
	return best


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
	_model.add_prewarm_copies(ghost)
	_prewarm.add_child(_fx.build_prewarm())
	add_child(_prewarm)
	_prewarm_frames = PREWARM_FRAMES if DisplayServer.get_name() == "headless" else PREWARM_FRAMES_RENDERED
	set_process(true)


func _process(_delta: float) -> void:
	if _prewarm_frames > 0:
		_prewarm_frames -= 1
		if _prewarm != null:  # D-160: still and moving (motion vectors) frames
			_prewarm.position.x = Prewarm.JIGGLE if (_prewarm_frames & 1) == 1 else 0.0
		if _prewarm_frames <= 0 and _prewarm != null:
			_prewarm.queue_free()
			_prewarm = null
	if _prewarm == null:
		set_process(false)


func _exit_tree() -> void:
	if _fx != null:
		_fx.free_unattached()

