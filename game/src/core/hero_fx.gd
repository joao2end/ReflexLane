class_name HeroFx
extends RefCounted
## Projectiles and ability effects of the heroine (D-031, D-013: discreet, readable,
## ally/water palette). Shared by every mode that uses the Player:
##   <mode>/PlayerProjectiles: basic attack shots (homing, they never miss) and the
##     E bolt (Tide Lance); damage/knockback happen on arrival (Player._shot_arrived).
##   <mode>/Effects: RBuff (follows her while R is active), FlashFx* and HealFx* (short),
##     WCurrent + WWake* (D-069: water ring at her feet and a pooled wake of shrinking
##     drops behind her while W is active).
## D-073: every shot carries a ProjectileVfx (water energy bolt: glowing core, ribbon
## trail, sparks) and every arrival shows a ProjectileImpact from a small pool in Effects.
## D-002: every node, mesh and material is created up front; idle pooled nodes are
## hidden. tick() only moves nodes and compares numbers (no allocation per frame).

const PROJECTILES_NODE: String = "PlayerProjectiles"
const EFFECTS_NODE: String = "Effects"
const KIND_ATTACK: int = 0
const KIND_E: int = 1
## Attack shots kept ready (more are added only if this many fly at once).
const ATTACK_POOL: int = 3
const FLIGHT_HEIGHT: float = 1.0
## Shots start this far in front of her (m, on the ground).
const MUZZLE_OFFSET: float = 0.35
## Size of the shot visual (x the ProjectileVfx base size); impacts are a bit bigger.
const SHOT_VFX_SIZE: float = 0.6
const LANCE_VFX_SIZE: float = 0.75
const IMPACT_SIZE_FACTOR: float = 0.9
## Q-empowered shot: scale of the whole shot (contract: > 1.2x the normal one).
const EMPOWERED_SCALE: float = 1.8
## Hit flashes kept ready (the oldest is reused when all are busy).
const IMPACT_POOL: int = 3
const LANCE_RADIUS: float = 0.07
const LANCE_LENGTH: float = 1.0
const LANCE_HEAD_RADIUS: float = 0.14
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

var projectiles_root: Node3D
var effects_root: Node3D

var _player: Player
var _shots: Array[Shot] = []
var _r_fx: Node3D
var _flash_from: Node3D
var _flash_to: Node3D
var _heal_fx: Node3D
var _impacts: ProjectileImpacts
var _r_on: bool = false
var _r_time: float = 0.0
var _flash_left: float = 0.0
var _heal_left: float = 0.0
var _w_ring: Node3D
var _w_on: bool = false
var _w_spawn_left: float = 0.0
var _w_next: int = 0
var _wakes: Array[Node3D] = []
var _wake_left: PackedFloat32Array = PackedFloat32Array()
var _wake_mesh: CylinderMesh
var _w_mat: StandardMaterial3D
var _wake_mat: StandardMaterial3D

var _lance_mesh: CylinderMesh
var _lance_head_mesh: SphereMesh
var _lance_mat: StandardMaterial3D
var _r_mat: StandardMaterial3D
var _flash_mat: StandardMaterial3D
var _heal_mat: StandardMaterial3D


## One flying projectile (pooled: the node stays in PlayerProjectiles, hidden when idle).
class Shot extends RefCounted:
	var node: Node3D
	var core: MeshInstance3D
	var lance: Node3D
	var vfx: ProjectileVfx
	var style: int = ProjectileVfx.STYLE_HERO
	var kind: int = 0
	var target: Unit
	var speed: float = 0.0
	var damage: float = 0.0
	var proc: bool = false
	var active: bool = false


func _init(player: Player) -> void:
	_player = player
	_build_resources()
	projectiles_root = _root(PROJECTILES_NODE)
	effects_root = _root(EFFECTS_NODE)
	for i: int in ATTACK_POOL:
		_new_shot(KIND_ATTACK)
	_new_shot(KIND_E)
	_r_fx = _ring_fx("RBuff", R_RING_RADIUS, R_RING_WIDTH, _r_mat)
	_flash_from = _ring_fx("FlashFxFrom", FLASH_RING_RADIUS, FLASH_RING_WIDTH, _flash_mat)
	_flash_to = _ring_fx("FlashFxTo", FLASH_RING_RADIUS, FLASH_RING_WIDTH, _flash_mat)
	_heal_fx = _ring_fx("HealFx", HEAL_RING_RADIUS, HEAL_RING_WIDTH, _heal_mat)
	_impacts = ProjectileImpacts.new(IMPACT_POOL)
	_impacts.name = "Impacts"
	effects_root.add_child(_impacts)
	_w_ring = _ring_fx("WCurrent", W_RING_RADIUS, W_RING_WIDTH, _w_mat)
	_wake_left.resize(W_WAKE_POOL)
	_wake_left.fill(0.0)
	for i: int in W_WAKE_POOL:
		var mi: MeshInstance3D = _mesh(_wake_mesh, _wake_mat)
		mi.name = "WWake%d" % i
		mi.visible = false
		effects_root.add_child(mi)
		_wakes.append(mi)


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

func fire_attack(target: Unit, damage: float, proc: bool, empowered: bool, speed: float) -> void:
	var s: Shot = _idle_shot(KIND_ATTACK)
	s.damage = damage
	s.proc = proc
	s.node.scale = Vector3.ONE * (EMPOWERED_SCALE if empowered else 1.0)
	s.style = ProjectileVfx.STYLE_HERO_STRONG if empowered else ProjectileVfx.STYLE_HERO
	_launch(s, target, speed)
	Sfx.play("hero_shot", _player.global_position)  # D-058: one per launched basic-attack projectile


func fire_e(target: Unit, speed: float) -> void:
	var s: Shot = _idle_shot(KIND_E)
	_launch(s, target, speed)


## Hides every projectile and effect (phase restart, D-037).
func clear() -> void:
	for s: Shot in _shots:
		_finish(s)
	show_r(false)
	_impacts.clear()
	_flash_left = 0.0
	_heal_left = 0.0
	_flash_from.visible = false
	_flash_to.visible = false
	_heal_fx.visible = false
	show_w(false)
	for i: int in W_WAKE_POOL:
		_wake_left[i] = 0.0
		_wakes[i].visible = false


func active_shots() -> int:
	var n: int = 0
	for s: Shot in _shots:
		if s.active:
			n += 1
	return n


# --- effects ---------------------------------------------------------------------

func show_r(on: bool) -> void:
	_r_on = on
	_r_time = 0.0
	_r_fx.visible = on
	if on:
		_follow(_r_fx, R_RING_HEIGHT)


func flash(from: Vector3, to: Vector3) -> void:
	_flash_left = FLASH_SECONDS
	_flash_from.position = Vector3(from.x, R_RING_HEIGHT, from.z)
	_flash_to.position = Vector3(to.x, R_RING_HEIGHT, to.z)
	_flash_from.scale = Vector3.ONE * FLASH_START_SCALE
	_flash_to.scale = Vector3.ONE * FLASH_START_SCALE
	_flash_from.visible = true
	_flash_to.visible = true


func heal() -> void:
	_heal_left = HEAL_SECONDS
	_heal_fx.visible = true
	_follow(_heal_fx, R_RING_HEIGHT)


## D-069: water ring at the feet and wake drops while W is active (drops already
## left behind keep shrinking after it ends).
func show_w(on: bool) -> void:
	_w_on = on
	_w_ring.visible = on
	_w_spawn_left = 0.0
	if on:
		_follow(_w_ring, W_WAKE_HEIGHT)


func is_w_shown() -> bool:
	return _w_on


# --- per frame -------------------------------------------------------------------

## Moves the shots (arrivals call Player._shot_arrived) and animates the effects.
func tick(delta: float) -> void:
	for s: Shot in _shots:
		if s.active:
			_advance(s, delta)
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
	_tick_w(delta)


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
		[_lance_mesh, _lance_mat], [_lance_head_mesh, _lance_mat],
		[_ring_mesh_of(_r_fx), _r_mat], [_ring_mesh_of(_flash_from), _flash_mat],
		[_ring_mesh_of(_heal_fx), _heal_mat], [_ring_mesh_of(_w_ring), _w_mat],
		[_wake_mesh, _wake_mat],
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
		_impacts.spawn(t.global_position, s.style, _vfx_size(s) * IMPACT_SIZE_FACTOR)
		_finish(s)
		_player._shot_arrived(s.kind, t, s.damage, s.proc)
		return
	s.node.position += to * (step / dist)
	if s.kind == KIND_E:
		_orient(s.node, to)


func _launch(s: Shot, target: Unit, speed: float) -> void:
	var from: Vector3 = _player.global_position
	var dir: Vector3 = target.global_position - from
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		dir = dir.normalized()
	from += dir * MUZZLE_OFFSET
	s.node.position = Vector3(from.x, FLIGHT_HEIGHT, from.z)
	s.target = target
	s.speed = maxf(speed, 0.1)
	s.active = true
	s.node.visible = true
	if s.kind == KIND_E:
		_orient(s.node, dir)
	var anchor: Node3D = s.core if s.kind == KIND_E else s.node
	var start: Vector3 = s.node.position
	if s.kind == KIND_E:
		start += s.node.basis * s.core.position
	s.vfx.launch(anchor, s.style, _vfx_size(s), start)


func _finish(s: Shot) -> void:
	s.active = false
	s.target = null
	s.node.visible = false
	s.vfx.stop()


static func _vfx_size(s: Shot) -> float:
	if s.kind == KIND_E:
		return LANCE_VFX_SIZE
	return SHOT_VFX_SIZE * (EMPOWERED_SCALE if s.style == ProjectileVfx.STYLE_HERO_STRONG else 1.0)


func _idle_shot(kind: int) -> Shot:
	for s: Shot in _shots:
		if not s.active and s.kind == kind:
			return s
	return _new_shot(kind)


func _new_shot(kind: int) -> Shot:
	var s: Shot = Shot.new()
	s.kind = kind
	s.node = Node3D.new()
	s.node.name = ("Shot%d" if kind == KIND_ATTACK else "Lance%d") % _shots.size()
	s.node.visible = false
	if kind == KIND_ATTACK:
		s.style = ProjectileVfx.STYLE_HERO
	else:
		s.style = ProjectileVfx.STYLE_HERO_LANCE
		s.lance = Node3D.new()
		s.lance.name = "Lance"
		var shaft: MeshInstance3D = _mesh(_lance_mesh, _lance_mat)
		# Cylinder axis is Y; lay it along -Z (the node's forward).
		shaft.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		s.lance.add_child(shaft)
		var head: MeshInstance3D = _mesh(_lance_head_mesh, _lance_mat)
		head.position = Vector3(0.0, 0.0, -LANCE_LENGTH * 0.5)
		s.lance.add_child(head)
		s.node.add_child(s.lance)
		s.core = head
	s.vfx = ProjectileVfx.new()
	s.node.add_child(s.vfx)
	projectiles_root.add_child(s.node)
	_shots.append(s)
	return s


static func _orient(n: Node3D, dir: Vector3) -> void:
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		return
	n.rotation = Vector3(0.0, atan2(-flat.x, -flat.z), 0.0)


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
	_lance_head_mesh = _sphere(LANCE_HEAD_RADIUS)
	_lance_mesh = CylinderMesh.new()
	_lance_mesh.top_radius = LANCE_RADIUS * 0.4
	_lance_mesh.bottom_radius = LANCE_RADIUS
	_lance_mesh.height = LANCE_LENGTH
	_lance_mesh.radial_segments = SEGMENTS
	_lance_mesh.rings = 1
	_lance_mat = Arena.material(Palette.AGUA_ACENTO, true)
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
