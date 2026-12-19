class_name HeroFx
extends RefCounted
## Projectiles and ability effects of the heroine (D-031, D-013: discreet, readable,
## ally/water palette). Shared by every mode that uses the Player:
##   <mode>/PlayerProjectiles: basic attack shots (homing, they never miss); damage
##     happens on arrival (Player._shot_arrived).
##   <mode>/Effects: RBuff (follows her while R is active), FlashFx* and HealFx* (short),
##     WCurrent + WWake* (D-069: water ring at her feet and a pooled wake of shrinking
##     drops behind her while W is active), EShield (D-105: water bubble around her while the
##     Kiting E shield is up) and StunFx (D-105: spinning sparks over her head while stunned).
## D-073: every shot carries a ProjectileVfx (water energy bolt: glowing core, ribbon
## trail, sparks) and every arrival shows a ProjectileImpact from a small pool in Effects.
## D-002: every node, mesh and material is created up front; idle pooled nodes are
## hidden. tick() only moves nodes and compares numbers (no allocation per frame).

const PROJECTILES_NODE: String = "PlayerProjectiles"
const EFFECTS_NODE: String = "Effects"
const KIND_ATTACK: int = 0
## Attack shots kept ready (more are added only if this many fly at once).
const ATTACK_POOL: int = 3
const FLIGHT_HEIGHT: float = 1.0
## Without a held weapon (test doubles): shots start this far in front of her (m, on the ground).
const MUZZLE_OFFSET: float = 0.35
## D-126: weapon whose shot/sound is used before any set_weapon(), and the sound event prefix.
const DEFAULT_WEAPON: String = "jato_agua"
const SHOT_EVENT_PREFIX: String = "hero_shot_"
const BASE_SHOT_EVENT: String = "hero_shot"
## Size of the shot visual (x the ProjectileVfx base size); impacts are a bit bigger.
const SHOT_VFX_SIZE: float = 0.6
const IMPACT_SIZE_FACTOR: float = 0.9
## Q-empowered shot: scale of the whole shot (contract: > 1.2x the normal one).
const EMPOWERED_SCALE: float = 1.8
## Hit flashes kept ready (the oldest is reused when all are busy).
const IMPACT_POOL: int = 3
## D-105 E shield: a water bubble (water_bubble.gdshader: clear middle, bright fresnel edge,
## ripple) with a ring at her feet;
## it breathes slowly and the ring spins.
const SHIELD_RADIUS: float = 1.05
const SHIELD_HEIGHT: float = 0.95
const SHIELD_FLAT: float = 0.92
const SHIELD_ALPHA: float = 0.05
const SHIELD_ENERGY: float = 1.4
const BUBBLE_SHADER: Shader = preload("res://src/core/water_bubble.gdshader")
const SHIELD_RING_RADIUS: float = 1.0
const SHIELD_RING_WIDTH: float = 0.07
const SHIELD_PULSE_HZ: float = 2.0
const SHIELD_PULSE: float = 0.04
const SHIELD_SPIN: float = 1.6
## D-105 stun: sparks circling over her head plus a thin ring.
const STUN_HEIGHT: float = 2.05
const STUN_RING_RADIUS: float = 0.42
const STUN_RING_WIDTH: float = 0.06
const STUN_SPARKS: int = 3
const STUN_SPARK_RADIUS: float = 0.12
const STUN_SPIN: float = 7.0
const STUN_ENERGY: float = 2.5
const SEGMENTS: int = 12
const RINGS: int = 6
const RING_SEGMENTS: int = 32
const RING_SIDES: int = 6
## R buff: thin ring at her feet that breathes slowly.
const R_RING_RADIUS: float = 0.75
const R_RING_WIDTH: float = 0.06
const R_RING_HEIGHT: float = 0.05
const R_PULSE_HZ: float = 1.5
const R_PULSE_AMOUNT: float = 0.08
const R_ALPHA: float = 0.8
## Flash: ring that opens at the origin and at the destination.
const FLASH_SECONDS: float = 0.4
const FLASH_RING_RADIUS: float = 0.6
const FLASH_RING_WIDTH: float = 0.08
const FLASH_START_SCALE: float = 0.5
const FLASH_END_SCALE: float = 1.6
## Heal: ring that rises from her feet.
const HEAL_SECONDS: float = 0.6
const HEAL_RING_RADIUS: float = 0.6
const HEAL_RING_WIDTH: float = 0.06
const HEAL_RISE: float = 1.4
const FX_ALPHA: float = 0.75
## D-093 cannon splash ring (unit radius, scaled to the weapon's aoe_radius) and impact.
const SPLASH_SECONDS: float = 0.35
const SPLASH_RING_WIDTH: float = 0.08
const SPLASH_START_SCALE: float = 0.3
const SPLASH_IMPACT_SIZE: float = 1.4
## D-069 W (Current): ring at the feet plus a wake of flat drops left behind her.
const W_RING_RADIUS: float = 0.55
const W_RING_WIDTH: float = 0.05
const W_RING_ALPHA: float = 0.6
const W_SPIN_SPEED: float = 4.0
const W_WAKE_POOL: int = 10
const W_WAKE_RADIUS: float = 0.24
const W_WAKE_THICKNESS: float = 0.01
const W_WAKE_HEIGHT: float = 0.03
const W_WAKE_ALPHA: float = 0.5
## Seconds between two drops and how long one lives (pool >= lifetime / interval).
const W_WAKE_INTERVAL: float = 0.05
const W_WAKE_SECONDS: float = 0.45
const W_WAKE_END_SCALE: float = 0.15
## Prewarm: rendered frames the tiny copies stay on screen at load (shader/pipeline compile).
const PREWARM_SCALE: float = 0.01
## D-132 running trail (group "rastro_corrida"): ONE CPUParticles3D at her feet with thin
## ground-colored flecks that fade and shrink; it only emits while she moves (RastroCorridaParams).
const GROUP_TRAIL: StringName = &"rastro_corrida"
const TRAIL_NODE: String = "RastroCorrida"
const TRAIL_HEIGHT: float = 0.06
const TRAIL_SPREAD_DEG: float = 50.0
const TRAIL_GRAVITY: float = -1.2
const TRAIL_RADIUS: float = 0.18
## D-072 ability glow (group "ability_glow"): a short emissive burst around her chest
## when she casts Q, W or Heal (the W ring and R buff stay separate).
const GROUP_GLOW: StringName = &"ability_glow"
const GLOW_POOL: int = 3
const GLOW_WATER: int = 0
const GLOW_HEAL: int = 1
const GLOW_SECONDS: float = 0.45
const GLOW_RADIUS: float = 0.45
const GLOW_HEIGHT: float = 0.9
## The burst is a flat lens (Y squash) so it rings her waist instead of hiding her.
const GLOW_FLAT: float = 0.22
const GLOW_START_SCALE: float = 0.4
const GLOW_PEAK_SCALE: float = 1.7
const GLOW_ALPHA: float = 0.28
const GLOW_ENERGY: float = 1.8

var projectiles_root: Node3D
var effects_root: Node3D

var _player: Player
var _shots: Array[Shot] = []
## Ticks completed (advances at the end of tick()); see Shot.launch_tick.
var _tick_count: int = 0
## D-126: the equipped weapon's projectile style, sound event and muzzle ("Boca" node).
var _weapon_style: int = ProjectileVfx.STYLE_W_JATO
var _shot_event: String = SHOT_EVENT_PREFIX + DEFAULT_WEAPON
var _muzzle: Node3D = null
## The hand bone holding the weapon: a shot launched this frame follows the muzzle until the
## pose of that frame is applied (the attack clip starts on the launch frame).
var _hand: BoneAttachment3D = null
var _skel: Skeleton3D = null
var _r_fx: Node3D
var _flash_from: Node3D
var _flash_to: Node3D
var _heal_fx: Node3D
var _impacts: ProjectileImpacts
var _particles: ParticleFx
## D-144: the mode's pool of effect lights (null outside a mode).
var _lights: DynamicLights
var _r_on: bool = false
var _r_time: float = 0.0
var _flash_left: float = 0.0
var _heal_left: float = 0.0
## D-093 cannon splash: a ring that opens to the area radius around the hit.
var _splash_fx: Node3D
var _splash_left: float = 0.0
var _splash_radius: float = 1.0
var _w_ring: Node3D
var _w_on: bool = false
var _w_spawn_left: float = 0.0
var _w_next: int = 0
var _wakes: Array[Node3D] = []
var _wake_left: PackedFloat32Array = PackedFloat32Array()
var _wake_mesh: CylinderMesh
var _w_mat: StandardMaterial3D
var _wake_mat: StandardMaterial3D
var _trail: CPUParticles3D
var _trail_mat: StandardMaterial3D
var _trail_params: RastroCorridaParams
var _trail_prev: Vector3 = Vector3.ZERO
var _trail_has_prev: bool = false
var _glows: Array[Node3D] = []
var _glow_meshes: Array[MeshInstance3D] = []
var _glow_left: PackedFloat32Array = PackedFloat32Array()
var _glow_next: int = 0
var _glow_mesh: SphereMesh
var _glow_water_mat: StandardMaterial3D
var _glow_heal_mat: StandardMaterial3D

var _shield_fx: Node3D
var _shield_ring: MeshInstance3D
var _shield_bubble: MeshInstance3D
var _shield_on: bool = false
var _shield_time: float = 0.0
var _shield_mesh: SphereMesh
var _shield_mat: ShaderMaterial
var _shield_ring_mat: StandardMaterial3D
var _stun_fx: Node3D
var _stun_on: bool = false
var _stun_mesh: SphereMesh
var _stun_mat: StandardMaterial3D
var _stun_ring_mat: StandardMaterial3D
var _r_mat: StandardMaterial3D
var _flash_mat: StandardMaterial3D
var _heal_mat: StandardMaterial3D


## One flying projectile (pooled: the node stays in PlayerProjectiles, hidden when idle).
class Shot extends RefCounted:
	var node: Node3D
	var vfx: ProjectileVfx
	var style: int = ProjectileVfx.STYLE_HERO
	var kind: int = 0
	var target: Unit
	var speed: float = 0.0
	var damage: float = 0.0
	var proc: bool = false
	var empowered: bool = false
	## D-158 phase 3: the attack rolled a critical hit (damage already multiplied).
	var crit: bool = false
	## Physics frame of the launch: the skeleton pose of that frame re-snaps it (D-126).
	var launched_at: int = -1
	## HeroFx.tick count at the launch: during that tick the shot stays on the muzzle (D-126).
	## Counted by HeroFx itself, not by Engine frames, so a hand-stepped simulation
	## (BalanceRunner: many steps in one engine frame) still lets the shot fly.
	var launch_tick: int = -1
	var active: bool = false
	## D-116: the weapon that fired it (Disco: pierce + return; Orbe: jumps; Lanca: slow).
	var weapon: WeaponDef = null
	## D-116 Disco: flies to `end` (leg 0) then back to her (leg 1); who it hit on each leg.
	var disc: bool = false
	var leg: int = 0
	var end: Vector3 = Vector3.ZERO
	var hit_out: Array[Unit] = []
	var hit_back: Array[Unit] = []
	## D-116 Orbe: jumps left, the jump number of this flight (0 = the attack) and who it hit.
	var hops_left: int = 0
	var hop: int = 0
	var hit_chain: Array[Unit] = []


func _init(player: Player) -> void:
	_player = player
	_build_resources()
	projectiles_root = _root(PROJECTILES_NODE)
	effects_root = _root(EFFECTS_NODE)
	for i: int in ATTACK_POOL:
		_new_shot(KIND_ATTACK)
	_r_fx = _ring_fx("RBuff", R_RING_RADIUS, R_RING_WIDTH, _r_mat)
	_flash_from = _ring_fx("FlashFxFrom", FLASH_RING_RADIUS, FLASH_RING_WIDTH, _flash_mat)
	_flash_to = _ring_fx("FlashFxTo", FLASH_RING_RADIUS, FLASH_RING_WIDTH, _flash_mat)
	_heal_fx = _ring_fx("HealFx", HEAL_RING_RADIUS, HEAL_RING_WIDTH, _heal_mat)
	_splash_fx = _ring_fx("SplashFx", 1.0, SPLASH_RING_WIDTH, _flash_mat)
	_impacts = ProjectileImpacts.new(IMPACT_POOL)
	_impacts.name = "Impacts"
	effects_root.add_child(_impacts)
	_particles = ParticleFx.new(effects_root)  # D-142
	_w_ring = _ring_fx("WCurrent", W_RING_RADIUS, W_RING_WIDTH, _w_mat)
	_wake_left.resize(W_WAKE_POOL)
	_wake_left.fill(0.0)
	for i: int in W_WAKE_POOL:
		var mi: MeshInstance3D = _mesh(_wake_mesh, _wake_mat)
		mi.name = "WWake%d" % i
		mi.visible = false
		effects_root.add_child(mi)
		_wakes.append(mi)
	_build_trail_and_glow()
	_build_shield_and_stun()


## Puts the containers under `parent` (the mode). Call from the mode's _ready.
func attach(parent: Node) -> void:
	for r: Node3D in [projectiles_root, effects_root]:
		if r.get_parent() == null:
			parent.add_child(r)


## Frees the containers when nobody took them (Player outside a mode).
func free_unattached() -> void:
	for r: Node3D in [projectiles_root, effects_root]:
		if r.get_parent() == null:
			r.free()


# --- projectiles -----------------------------------------------------------------

## D-116: `weapon` (the WeaponDef in her hand, or null) decides the flight: a Disco flies in a
## line to `reach` and back through enemies, an Orbe jumps up to `bounces` times after the hit.
func fire_attack(target: Unit, damage: float, proc: bool, empowered: bool, speed: float,
		weapon: WeaponDef = null, reach: float = 0.0, bounces: int = 0, crit: bool = false) -> void:
	var s: Shot = _idle_shot(KIND_ATTACK, _weapon_style)
	s.damage = damage
	s.crit = crit
	s.proc = proc
	s.empowered = empowered
	s.node.scale = Vector3.ONE * (EMPOWERED_SCALE if empowered else 1.0)
	s.style = _weapon_style
	s.weapon = weapon
	s.disc = weapon != null and weapon.pierce
	s.leg = 0
	s.hit_out.clear()
	s.hit_back.clear()
	s.hops_left = bounces
	s.hop = 0
	s.hit_chain.clear()
	_launch(s, target, speed)
	if s.disc:
		var from: Vector3 = _player.global_position
		var dir: Vector3 = target.global_position - from
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.0001 else _player._facing
		s.end = Vector3(from.x + dir.x * reach, s.node.position.y, from.z + dir.z * reach)
	# D-058/D-126: one per launched basic-attack projectile, the equipped weapon's own sound.
	Sfx.play(_shot_event, _player.global_position)


## D-126: the shot of weapon `id` (style and sound from the data; "padrao" = jato_agua) leaves
## from `muzzle` (the "Boca" of the model in her hand; null = in front of her body).
func set_weapon(id: String, muzzle: Node3D) -> void:
	var key: String = DEFAULT_WEAPON if id == "padrao" or id == "" else id
	var models: ItemModels = ItemModels.load_default()
	var entry: Dictionary = models.get_weapon(key) if models != null else {}
	_weapon_style = ProjectileVfx.style_from_id(str(entry.get(ItemModels.KEY_PROJECTILE, "")))
	_shot_event = SHOT_EVENT_PREFIX + key
	if not Sfx.has_event(_shot_event):
		_shot_event = BASE_SHOT_EVENT
	_muzzle = muzzle
	_bind_hand(muzzle)


## Listens to the skeleton that carries `muzzle` (through its BoneAttachment3D).
func _bind_hand(muzzle: Node3D) -> void:
	var att: BoneAttachment3D = null
	var n: Node = muzzle
	while n != null and att == null:
		att = n as BoneAttachment3D
		n = n.get_parent()
	var skel: Skeleton3D = att.get_parent() as Skeleton3D if att != null else null
	if skel != _skel:
		if _skel != null and is_instance_valid(_skel) and _skel.skeleton_updated.is_connected(_on_pose):
			_skel.skeleton_updated.disconnect(_on_pose)
		if skel != null:
			skel.skeleton_updated.connect(_on_pose)
	_skel = skel
	_hand = att if skel != null else null


## The skeleton applied a new pose: shots launched this frame stay on the muzzle (D-126).
func _on_pose() -> void:
	for s: Shot in _shots:
		if s.active and s.launched_at == Engine.get_physics_frames():
			s.node.position = _muzzle_now()


## World position of the muzzle with the skeleton's current pose (the BoneAttachment3D
## itself only follows on the skeleton's update).
func _muzzle_now() -> Vector3:
	if _hand == null or not is_instance_valid(_skel) or not _hand.is_inside_tree():
		return _muzzle.global_position
	var bone: int = _hand.get_bone_idx()
	if bone < 0:
		return _muzzle.global_position
	var hand: Transform3D = _skel.global_transform * _skel.get_bone_global_pose(bone)
	return hand * (_hand.global_transform.affine_inverse() * _muzzle.global_position)


## D-142: the GPU particle emitters.
func get_particles() -> ParticleFx:
	return _particles


## D-144: shots and impacts light the ground through `pool`.
func set_lights(pool: DynamicLights) -> void:
	_lights = pool
	_impacts.lights = pool


func get_weapon_style() -> int:
	return _weapon_style


## Hides every projectile and effect (phase restart, D-037).
func clear() -> void:
	for s: Shot in _shots:
		_finish(s)
	show_r(false)
	_impacts.clear()
	_particles.stop_all()
	_flash_left = 0.0
	_heal_left = 0.0
	_flash_from.visible = false
	_flash_to.visible = false
	_heal_fx.visible = false
	_splash_left = 0.0
	_splash_fx.visible = false
	show_w(false)
	for i: int in W_WAKE_POOL:
		_wake_left[i] = 0.0
		_wakes[i].visible = false
	_trail.emitting = false
	_trail_has_prev = false
	for i: int in GLOW_POOL:
		_glow_left[i] = 0.0
		_glows[i].visible = false
	show_shield(false)
	show_stun(false)


func active_shots() -> int:
	var n: int = 0
	for s: Shot in _shots:
		if s.active:
			n += 1
	return n


# --- effects ---------------------------------------------------------------------

func show_r(on: bool) -> void:
	_r_on = on
	_particles.start_continuous(&"r", on, _player.global_position)
	_r_time = 0.0
	_r_fx.visible = on
	if on:
		_follow(_r_fx, R_RING_HEIGHT)
		_r_fx.reset_physics_interpolation()


func flash(from: Vector3, to: Vector3) -> void:
	_flash_left = FLASH_SECONDS
	_flash_from.position = Vector3(from.x, R_RING_HEIGHT, from.z)
	_flash_to.position = Vector3(to.x, R_RING_HEIGHT, to.z)
	_flash_from.scale = Vector3.ONE * FLASH_START_SCALE
	_flash_to.scale = Vector3.ONE * FLASH_START_SCALE
	_flash_from.visible = true
	_flash_to.visible = true
	_flash_from.reset_physics_interpolation()
	_flash_to.reset_physics_interpolation()


## D-093 cannon hit: a ring opening to `radius` (m) around `at` and a big impact.
func splash(at: Vector3, radius: float) -> void:
	_splash_left = SPLASH_SECONDS
	_splash_radius = maxf(radius, 0.1)
	_splash_fx.position = Vector3(at.x, R_RING_HEIGHT, at.z)
	_splash_fx.scale = Vector3.ONE * (_splash_radius * SPLASH_START_SCALE)
	_splash_fx.visible = true
	_splash_fx.reset_physics_interpolation()
	_impacts.spawn(at, _weapon_style, SPLASH_IMPACT_SIZE)


func heal() -> void:
	_heal_left = HEAL_SECONDS
	_heal_fx.visible = true
	_follow(_heal_fx, R_RING_HEIGHT)


## D-069: water ring at the feet and wake drops while W is active (drops already
## left behind keep shrinking after it ends).
func show_w(on: bool) -> void:
	_w_on = on
	_particles.start_continuous(&"w", on, _player.global_position)
	_w_ring.visible = on
	_w_spawn_left = 0.0
	if on:
		_follow(_w_ring, W_WAKE_HEIGHT)


func is_w_shown() -> bool:
	return _w_on


## D-105: the water bubble of the Kiting E shield.
func show_shield(on: bool) -> void:
	_shield_on = on
	if on:
		_particles.burst_ability(&"e", _player.global_position)
	_shield_time = 0.0
	_shield_fx.visible = on
	if on:
		_follow(_shield_fx, 0.0)
		_shield_fx.reset_physics_interpolation()


## D-105: sparks over her head while stunned.
func show_stun(on: bool) -> void:
	_stun_on = on
	_stun_fx.visible = on
	if on:
		_follow(_stun_fx, STUN_HEIGHT)
		_stun_fx.reset_physics_interpolation()


## Materials of the D-105 effects (mode prewarm lists).
func shield_and_stun_materials() -> Array[Material]:
	return [_shield_mat, _shield_ring_mat, _stun_mat, _stun_ring_mat]


## D-072: short emissive burst around her (GLOW_WATER for Q/W, GLOW_HEAL for Heal).
func glow(kind: int) -> void:
	var i: int = _glow_next
	_glow_next = (_glow_next + 1) % GLOW_POOL
	_glow_meshes[i].material_override = _glow_heal_mat if kind == GLOW_HEAL else _glow_water_mat
	_glow_left[i] = GLOW_SECONDS
	_glows[i].scale = Vector3(GLOW_START_SCALE, GLOW_START_SCALE * GLOW_FLAT, GLOW_START_SCALE)
	_follow(_glows[i], GLOW_HEIGHT)
	_glows[i].visible = true


# --- per frame -------------------------------------------------------------------

## Moves the shots (arrivals call Player._shot_arrived) and animates the effects.
func tick(delta: float) -> void:
	for s: Shot in _shots:
		if s.active:
			_advance(s, delta)
	_tick_count += 1
	# A hand-stepped simulation (BalanceRunner: can_process() false) only needs the shots.
	if not _player.can_process():
		return
	if _r_on:
		_r_time += delta
		_follow(_r_fx, R_RING_HEIGHT)
		var pulse: float = 1.0 + R_PULSE_AMOUNT * sin(_r_time * TAU * R_PULSE_HZ)
		_r_fx.scale = Vector3(pulse, 1.0, pulse)
	if _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
		var k: float = 1.0 - _flash_left / FLASH_SECONDS
		var sc: float = lerpf(FLASH_START_SCALE, FLASH_END_SCALE, k)
		_flash_from.scale = Vector3(sc, 1.0, sc)
		_flash_to.scale = Vector3(sc, 1.0, sc)
		if _flash_left <= 0.0:
			_flash_from.visible = false
			_flash_to.visible = false
	if _heal_left > 0.0:
		_heal_left = maxf(_heal_left - delta, 0.0)
		var h: float = 1.0 - _heal_left / HEAL_SECONDS
		_follow(_heal_fx, R_RING_HEIGHT + HEAL_RISE * h)
		var hs: float = 1.0 - 0.4 * h
		_heal_fx.scale = Vector3(hs, 1.0, hs)
		if _heal_left <= 0.0:
			_heal_fx.visible = false
	if _splash_left > 0.0:
		_splash_left = maxf(_splash_left - delta, 0.0)
		var ks: float = lerpf(SPLASH_START_SCALE, 1.0, 1.0 - _splash_left / SPLASH_SECONDS) * _splash_radius
		_splash_fx.scale = Vector3(ks, 1.0, ks)
		if _splash_left <= 0.0:
			_splash_fx.visible = false
	_tick_w(delta)
	_tick_shield_and_stun(delta)
	_tick_trail(delta)
	_tick_glow(delta)
	_particles.tick(delta, _player.global_position)


## D-132: the trail follows her feet and emits only while her ground speed is above the
## threshold (position difference; nothing is allocated).
func _tick_trail(delta: float) -> void:
	var p: Vector3 = _player.global_position
	var moving: bool = false
	if _trail_has_prev and delta > 0.0:
		var d: Vector3 = p - _trail_prev
		d.y = 0.0
		moving = d.length() / delta > _trail_params.speed_threshold
	_trail_prev = p
	_trail_has_prev = true
	_trail.position = Vector3(p.x, p.y + TRAIL_HEIGHT, p.z)
	if _trail.emitting != moving:
		_trail.emitting = moving


## Glows follow her, swell then fade out (scale) and hide.
func _tick_glow(delta: float) -> void:
	for i: int in GLOW_POOL:
		if _glow_left[i] <= 0.0:
			continue
		_glow_left[i] = maxf(_glow_left[i] - delta, 0.0)
		var k: float = 1.0 - _glow_left[i] / GLOW_SECONDS
		var sc: float = lerpf(GLOW_START_SCALE, GLOW_PEAK_SCALE, sqrt(k)) * (1.0 - k * k * k)
		var n: Node3D = _glows[i]
		n.scale = Vector3(sc, sc * GLOW_FLAT, sc)
		_follow(n, GLOW_HEIGHT)
		if _glow_left[i] <= 0.0:
			n.visible = false


func _tick_w(delta: float) -> void:
	if _w_on:
		_follow(_w_ring, W_WAKE_HEIGHT)
		_w_ring.rotation.y = wrapf(_w_ring.rotation.y + W_SPIN_SPEED * delta, 0.0, TAU)
		_w_spawn_left -= delta
		if _w_spawn_left <= 0.0:
			_w_spawn_left = W_WAKE_INTERVAL
			var n: Node3D = _wakes[_w_next]
			_wake_left[_w_next] = W_WAKE_SECONDS
			_follow(n, W_WAKE_HEIGHT)
			n.scale = Vector3.ONE
			n.visible = true
			_w_next = (_w_next + 1) % W_WAKE_POOL
	for i: int in W_WAKE_POOL:
		if _wake_left[i] <= 0.0:
			continue
		_wake_left[i] = maxf(_wake_left[i] - delta, 0.0)
		var k: float = _wake_left[i] / W_WAKE_SECONDS
		var sc: float = lerpf(W_WAKE_END_SCALE, 1.0, k)
		_wakes[i].scale = Vector3(sc, 1.0, sc)
		if _wake_left[i] <= 0.0:
			_wakes[i].visible = false


## Tiny copies of every projectile/effect mesh+material, drawn for a few frames at
## load so their shaders and pipelines compile before play. The caller parents and
## frees it.
func build_prewarm() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "FxPrewarm"
	var pairs: Array = [
		[_shield_mesh, _shield_mat], [_shield_ring.mesh, _shield_ring_mat],
		[_stun_mesh, _stun_mat], [_ring_mesh_of(_stun_fx), _stun_ring_mat],
		[_ring_mesh_of(_r_fx), _r_mat], [_ring_mesh_of(_flash_from), _flash_mat],
		[_ring_mesh_of(_heal_fx), _heal_mat], [_ring_mesh_of(_w_ring), _w_mat],
		[_wake_mesh, _wake_mat],
		[_glow_mesh, _glow_water_mat], [_glow_mesh, _glow_heal_mat],
	]
	for pair: Array in pairs:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = pair[0] as Mesh
		mi.material_override = pair[1] as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * PREWARM_SCALE
		mi.position = Vector3(0.0, FLIGHT_HEIGHT, 0.0)
		root.add_child(mi)
	var vfx: Node3D = Node3D.new()
	vfx.name = "ProjectileFx"
	vfx.scale = Vector3.ONE * PREWARM_SCALE
	vfx.position = Vector3(0.0, FLIGHT_HEIGHT, 0.0)
	ProjectileVfx.add_prewarm_copies(vfx, ProjectileVfx.HERO_STYLES)
	root.add_child(vfx)
	return root


# --- internals -------------------------------------------------------------------

func _advance(s: Shot, delta: float) -> void:
	# D-126: the launch frame shows the shot at the tip of the weapon; it flies from the next.
	if s.launch_tick == _tick_count:
		return
	if s.disc:
		_advance_disc(s, delta)
		return
	var t: Unit = s.target
	if not is_instance_valid(t) or t.is_dead() or not t.is_inside_tree():
		_finish(s)
		return
	var goal: Vector3 = t.global_position + Vector3(0.0, FLIGHT_HEIGHT, 0.0)
	var to: Vector3 = goal - s.node.position
	var dist: float = to.length()
	var step: float = s.speed * delta
	if dist <= step:
		s.node.position = goal
		_impact_at(s, t.global_position)
		var weapon: WeaponDef = s.weapon
		var hop: int = s.hop
		if hop == 0:
			_finish(s)
			_player._shot_arrived(s.kind, t, s.damage, s.proc, s.empowered, weapon, s.crit)
		else:
			_finish(s)
			_player._shot_bounced(t, hop, weapon)
		_bounce(s, t, weapon, hop)
		return
	s.node.position += to * (step / dist)


## D-116 Orbe: after the hit on `t`, the next jump (a fresh flight from `t` to the nearest living
## enemy not hit yet within bounce_radius), while jumps are left.
func _bounce(s: Shot, t: Unit, weapon: WeaponDef, hop: int) -> void:
	if s.hops_left <= 0:
		return
	var hit: Array[Unit] = s.hit_chain.duplicate()
	hit.append(t)
	var next: Unit = _player._next_bounce(t.global_position, _player.get_bounce_radius(weapon), hit)
	if next == null:
		return
	var n: Shot = _idle_shot(KIND_ATTACK, s.style)
	n.style = s.style
	n.weapon = weapon
	n.disc = false
	n.damage = 0.0
	n.crit = false
	n.proc = false
	n.empowered = false
	n.node.scale = Vector3.ONE
	n.hops_left = s.hops_left - 1
	n.hop = hop + 1
	n.hit_chain = hit
	_launch(n, next, s.speed, t.global_position + Vector3(0.0, FLIGHT_HEIGHT, 0.0))


## D-116 Disco: a straight line to `end` then back to her; every living enemy within
## pierce_width + its body of the path takes the hit once per leg (the target of the attack, on
## the way out, counts as the attack landing).
func _advance_disc(s: Shot, delta: float) -> void:
	var goal: Vector3 = s.end
	if s.leg == 1:
		var h: Vector3 = _player.global_position
		goal = Vector3(h.x, s.node.position.y, h.z)
	var from: Vector3 = s.node.position
	var to: Vector3 = goal - from
	to.y = 0.0
	var dist: float = to.length()
	var step: float = s.speed * delta
	var arrived: bool = dist <= step
	var at: Vector3 = goal if arrived else from + to * (step / dist)
	s.node.position = Vector3(at.x, from.y, at.z)
	_disc_hits(s, from, s.node.position)
	if not s.active or not arrived:
		return
	if s.leg == 0:
		s.leg = 1
	else:
		_finish(s)


func _disc_hits(s: Shot, a: Vector3, b: Vector3) -> void:
	var width: float = s.weapon.pierce_width if s.weapon != null else 0.0
	var list: Array[Unit] = s.hit_out if s.leg == 0 else s.hit_back
	var i: int = _player.targets.size() - 1
	while i >= 0:
		var u: Unit = _player.targets[i] if i < _player.targets.size() else null
		i -= 1
		if u == null or u.is_dead() or list.has(u):
			continue
		if HeroArmor._seg_dist(Vector3(u.global_position.x, 0.0, u.global_position.z), Vector3(a.x, 0.0, a.z),
				Vector3(b.x, 0.0, b.z)) > width + u.body_radius():
			continue
		list.append(u)
		_impact_at(s, u.global_position)
		if s.leg == 0 and u == s.target:
			_player._shot_arrived(s.kind, u, s.damage, s.proc, s.empowered, s.weapon, s.crit)
		else:
			_player._shot_pierced(u, s.damage, s.weapon)
		if not s.active:
			return


func _impact_at(s: Shot, at: Vector3) -> void:
	if _player.can_process():
		_impacts.spawn(at, s.style, _vfx_size(s) * IMPACT_SIZE_FACTOR * ProjectileVfx.impact_size_of(s.style))
		_particles.burst_impact(at)


## D-116: a small hit flash of the weapon's style at `at` (chained hits of the Relampago).
func hit_flash(at: Vector3) -> void:
	_impacts.spawn(at, _weapon_style, SHOT_VFX_SIZE * IMPACT_SIZE_FACTOR * ProjectileVfx.impact_size_of(_weapon_style))


## `from` (D-116 Orbe jump): where the flight starts instead of the muzzle.
func _launch(s: Shot, target: Unit, speed: float, from: Vector3 = Vector3.INF) -> void:
	var jump: bool = from != Vector3.INF
	s.node.position = from if jump else _muzzle_point(target)
	s.launched_at = -1 if jump else Engine.get_physics_frames()
	# A hand-stepped simulation (BalanceRunner: can_process() false) has no pose to show the
	# shot on, so it flies from the launch tick, as before D-126.
	s.launch_tick = _tick_count if _player.can_process() and not jump else -1
	s.target = target
	s.speed = maxf(speed, 0.1)
	s.active = true
	s.node.visible = true
	s.node.reset_physics_interpolation()
	if _player.can_process():
		s.vfx.launch(s.node, s.style, _vfx_size(s), s.node.position)
		s.vfx.aim(target.global_position + Vector3(0.0, FLIGHT_HEIGHT, 0.0) - s.node.position)
		if _lights != null:
			_lights.follow(&"projectile_hero", s.node)


## D-126: where the basic attack leaves: the tip of the weapon in her hand ("Boca"); without
## one (no skeleton, test doubles) or with no posed model (hand-stepped simulation:
## BalanceRunner, can_process() false, the skeleton never updates) a point in front of her body.
func _muzzle_point(target: Unit) -> Vector3:
	if _muzzle != null and _muzzle.is_inside_tree() and _player.can_process():
		return _muzzle_now()
	var from: Vector3 = _player.global_position
	var dir: Vector3 = target.global_position - from
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		dir = dir.normalized()
	from += dir * MUZZLE_OFFSET
	return Vector3(from.x, FLIGHT_HEIGHT, from.z)


func _finish(s: Shot) -> void:
	s.active = false
	s.launched_at = -1
	s.launch_tick = -1
	s.target = null
	s.node.visible = false
	s.vfx.stop()
	if _lights != null:
		_lights.release_for(s.node)


static func _vfx_size(s: Shot) -> float:
	var strong: bool = s.empowered or s.style == ProjectileVfx.STYLE_HERO_STRONG
	return SHOT_VFX_SIZE * ProjectileVfx.size_of(s.style) * (EMPOWERED_SCALE if strong else 1.0)


## An idle shot of `kind`, preferring one that last flew with `style` (its visual already wears
## that style's shared materials: pool per style, D-126); a new one only when all are busy.
func _idle_shot(kind: int, style: int = -1) -> Shot:
	var any: Shot = null
	for s: Shot in _shots:
		if not s.active and s.kind == kind:
			if s.style == style:
				s.crit = false
				return s
			if any == null:
				any = s
	var out: Shot = any if any != null else _new_shot(kind)
	out.crit = false
	return out


func _new_shot(kind: int) -> Shot:
	var s: Shot = Shot.new()
	s.kind = kind
	s.node = Node3D.new()
	s.node.name = "Shot%d" % _shots.size()
	s.node.visible = false
	s.style = ProjectileVfx.STYLE_HERO
	s.vfx = ProjectileVfx.new()
	s.node.add_child(s.vfx)
	projectiles_root.add_child(s.node)
	_shots.append(s)
	return s


func _follow(n: Node3D, height: float) -> void:
	var p: Vector3 = _player.global_position
	n.position = Vector3(p.x, height, p.z)


func _ring_fx(node_name: String, radius: float, width: float, mat: StandardMaterial3D) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	n.visible = false
	var t: TorusMesh = TorusMesh.new()
	t.inner_radius = radius - width
	t.outer_radius = radius
	t.rings = RING_SEGMENTS
	t.ring_segments = RING_SIDES
	var mi: MeshInstance3D = _mesh(t, mat)
	mi.name = "Ring"
	n.add_child(mi)
	effects_root.add_child(n)
	return n


static func _ring_mesh_of(n: Node3D) -> Mesh:
	return (n.get_child(0) as MeshInstance3D).mesh


static func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _root(node_name: String) -> Node3D:
	var r: Node3D = Node3D.new()
	r.name = node_name
	# World coordinates for the children whatever the mode's transform.
	r.top_level = true
	return r


func _build_resources() -> void:
	_r_mat = _alpha_material(Palette.AGUA_BASE, R_ALPHA)
	_flash_mat = _alpha_material(Palette.AGUA_ACENTO, FX_ALPHA)
	_heal_mat = _alpha_material(Palette.VIDA, FX_ALPHA)
	_w_mat = _alpha_material(Palette.AGUA_ACENTO, W_RING_ALPHA)
	_wake_mat = _alpha_material(Palette.AGUA_BASE, W_WAKE_ALPHA)
	_wake_mesh = CylinderMesh.new()
	_wake_mesh.top_radius = W_WAKE_RADIUS
	_wake_mesh.bottom_radius = W_WAKE_RADIUS
	_wake_mesh.height = W_WAKE_THICKNESS
	_wake_mesh.radial_segments = SEGMENTS
	_wake_mesh.rings = 1


## D-072 ability glows (hidden pool) and the D-132 running trail.
func _build_trail_and_glow() -> void:
	_build_trail()
	_glow_mesh = _sphere(GLOW_RADIUS)
	_glow_water_mat = _glow_material(Palette.AGUA_BASE)
	_glow_heal_mat = _glow_material(Palette.VIDA)
	_glow_left.resize(GLOW_POOL)
	_glow_left.fill(0.0)
	for i: int in GLOW_POOL:
		var n: Node3D = Node3D.new()
		n.name = "AbilityGlow%d" % i
		n.visible = false
		n.add_to_group(GROUP_GLOW)
		var mi: MeshInstance3D = _mesh(_glow_mesh, _glow_water_mat)
		n.add_child(mi)
		effects_root.add_child(n)
		_glows.append(n)
		_glow_meshes.append(mi)


## D-132: the single particle system (alive from the start, so its material compiles at load).
func _build_trail() -> void:
	var prm: RastroCorridaParams = RastroCorridaParams.get_default()
	_trail_params = prm
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.albedo_texture = _dot_texture()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(prm.size, prm.size)
	quad.material = _trail_mat
	var ramp: Gradient = Gradient.new()
	var c0: Color = prm.color
	c0.a = prm.start_alpha
	var c1: Color = prm.color
	c1.a = 0.0
	ramp.offsets = PackedFloat32Array([0.0, 1.0])
	ramp.colors = PackedColorArray([c0, c1])
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, prm.end_scale))
	_trail = CPUParticles3D.new()
	_trail.name = TRAIL_NODE
	_trail.add_to_group(GROUP_TRAIL)
	_trail.emitting = false
	_trail.amount = prm.amount
	_trail.lifetime = prm.lifetime
	_trail.local_coords = false
	_trail.mesh = quad
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.color = prm.color
	_trail.color_ramp = ramp
	_trail.scale_amount_curve = curve
	_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = TRAIL_RADIUS
	_trail.direction = Vector3.UP
	_trail.spread = TRAIL_SPREAD_DEG
	_trail.initial_velocity_min = prm.speed_min
	_trail.initial_velocity_max = prm.speed_max
	_trail.gravity = Vector3(0.0, TRAIL_GRAVITY, 0.0)
	effects_root.add_child(_trail)


## Soft round dot: white center fading to transparent at the edge (alpha shapes the round fleck).
static func _dot_texture() -> GradientTexture2D:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE.lerp(Color.TRANSPARENT, 0.4), Color.TRANSPARENT])
	var t: GradientTexture2D = GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t


static func _glow_material(color: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = _alpha_material(color, GLOW_ALPHA)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = GLOW_ENERGY
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


static func _sphere(radius: float) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = SEGMENTS
	s.rings = RINGS
	return s


static func _alpha_material(color: Color, alpha: float) -> StandardMaterial3D:
	var c: Color = color
	c.a = alpha
	var m: StandardMaterial3D = Arena.material(c, true)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## D-105: the shield bubble + ring and the stun sparks + ring, built once, hidden.
func _build_shield_and_stun() -> void:
	_shield_mesh = _sphere(SHIELD_RADIUS)
	_shield_mesh.radial_segments = 24
	_shield_mesh.rings = 12
	_shield_mat = ShaderMaterial.new()
	_shield_mat.shader = BUBBLE_SHADER
	_shield_mat.set_shader_parameter(&"tint", Palette.AGUA_BASE)
	_shield_mat.set_shader_parameter(&"edge", Palette.AGUA_ACENTO)
	_shield_mat.set_shader_parameter(&"base_alpha", SHIELD_ALPHA)
	_shield_mat.set_shader_parameter(&"energy", SHIELD_ENERGY)
	_shield_ring_mat = _glow_material(Palette.AGUA_ACENTO)
	_shield_ring_mat.albedo_color.a = 0.7
	_shield_fx = Node3D.new()
	_shield_fx.name = "EShield"
	_shield_fx.visible = false
	_shield_bubble = _mesh(_shield_mesh, _shield_mat)
	_shield_bubble.name = "Bubble"
	_shield_bubble.position = Vector3(0.0, SHIELD_HEIGHT, 0.0)
	_shield_bubble.scale = Vector3(1.0, SHIELD_FLAT, 1.0)
	_shield_fx.add_child(_shield_bubble)
	var t: TorusMesh = TorusMesh.new()
	t.inner_radius = SHIELD_RING_RADIUS - SHIELD_RING_WIDTH
	t.outer_radius = SHIELD_RING_RADIUS
	t.rings = RING_SEGMENTS
	t.ring_segments = RING_SIDES
	_shield_ring = _mesh(t, _shield_ring_mat)
	_shield_ring.name = "Ring"
	_shield_ring.position = Vector3(0.0, R_RING_HEIGHT, 0.0)
	_shield_fx.add_child(_shield_ring)
	effects_root.add_child(_shield_fx)
	_stun_mesh = _sphere(STUN_SPARK_RADIUS)
	_stun_mesh.radial_segments = 8
	_stun_mesh.rings = 4
	_stun_mat = _glow_material(Palette.VAZIO_ACENTO.lerp(Color.WHITE, 0.3))
	_stun_mat.albedo_color.a = 0.95
	_stun_mat.emission_energy_multiplier = STUN_ENERGY
	_stun_ring_mat = _alpha_material(Palette.VAZIO_ACENTO, FX_ALPHA)
	_stun_fx = _ring_fx("StunFx", STUN_RING_RADIUS, STUN_RING_WIDTH, _stun_ring_mat)
	for i: int in STUN_SPARKS:
		var spark: MeshInstance3D = _mesh(_stun_mesh, _stun_mat)
		spark.name = "Spark%d" % i
		var a: float = TAU * float(i) / float(STUN_SPARKS)
		spark.position = Vector3(cos(a), 0.05, sin(a)) * STUN_RING_RADIUS
		_stun_fx.add_child(spark)


func _tick_shield_and_stun(delta: float) -> void:
	if _shield_on:
		_shield_time += delta
		_follow(_shield_fx, 0.0)
		var k: float = 1.0 + SHIELD_PULSE * sin(_shield_time * TAU * SHIELD_PULSE_HZ)
		_shield_bubble.scale = Vector3(k, k * SHIELD_FLAT, k)
		_shield_ring.rotation.y = wrapf(_shield_ring.rotation.y + SHIELD_SPIN * delta, 0.0, TAU)
	if _stun_on:
		_follow(_stun_fx, STUN_HEIGHT)
		_stun_fx.rotation.y = wrapf(_stun_fx.rotation.y + STUN_SPIN * delta, 0.0, TAU)
