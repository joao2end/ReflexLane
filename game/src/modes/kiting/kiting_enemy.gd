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

var _player: Player
var _cooldown_left: float = 0.0
var _windup_left: float = -1.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _repath_left: float = 0.0


func configure(p: EloParams, player: Player) -> void:
	max_hp = p.enemy_max_hp
	move_speed = p.enemy_move_speed
	attack_damage = p.enemy_attack_damage
	attack_cooldown = p.enemy_attack_cooldown
	attack_windup = p.enemy_attack_windup
	_player = player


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
	move_speed = p.enemy_move_speed * p.boss_speed_mult
	_scale_windup(p.boss_windup_mult)


func is_boss() -> bool:
	return has_meta(BOSS_META) and bool(get_meta(BOSS_META))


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
	if not is_boss():
		super._death_finished()
		return
	_death_left = -1.0
	var parent: Node = get_parent()
	if parent != null:
		parent.remove_child(self)


func is_winding_up() -> bool:
	return _windup_left >= 0.0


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


func _unit_physics(delta: float) -> void:
	if not active or passive or _dead or _player == null:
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
	var before: Vector3 = global_position
	var goal: Vector3 = _player.global_position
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
