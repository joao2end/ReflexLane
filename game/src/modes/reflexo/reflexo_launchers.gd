class_name ReflexoLaunchers
extends Node3D
## D-095: visible origin of the Reflexo hazards with the road on. A horizon gate past the
## spawn line of the road (pylons, crossbeam and one emitter per lane, emissive) launches the
## hazards that travel along the road: during the warning a carrier (ProjectileVfx fireball /
## energy orb) flies from the emitter of the lane down the road to `from`, arriving by the end of
## the warning; from there the hazard goes on as before. The area hazards (GROUNDED: circle,
## anel, cone) fall from the sky: the carrier starts high and out of view and drops in a
## ballistic arc onto the ground mark, landing on the strike frame. Warning times and the impact
## frame do not change (D-055/D-064). Gate and carriers are built in setup() and pooled (D-002).
## Contract: tests/CONTRATO_perigos_reflexo.md, section "D-095".

const NODE_NAME: String = "Lancadores"
## Carriers in the pool (every type at once fits; past that the oldest flight is reused).
const CARRIERS: int = 12
## The gate stands this far (m) past the spawn line of the road, emitters this high (m): at
## the top edge of the road camera view (or above it) wherever the heroine is on the road.
const GATE_BEYOND: float = 30.0
const EMITTER_HEIGHT: float = 3.0
## Gate look (m): pylons at the road edges, crossbeam on top, emitter rings per lane.
const PYLON_WIDTH: float = 1.2
const PYLON_HEIGHT: float = 7.0
const PYLON_OUTSIDE: float = 1.0
const BEAM_HEIGHT: float = 0.6
const BEAM_Y: float = 6.2
const STRIP_WIDTH: float = 0.25
const RING_RADIUS: float = 1.1
const RING_TUBE: float = 0.22
const DEPTH: float = 1.2
## Traveller carrier: arrives at this height (m) over `from` (the hazard flight height).
const ARRIVE_HEIGHT: float = 1.0
## Sky carrier: starts this far (m, up the road from the landing point, toward the gate) and
## this high (m): above the top edge of the road camera view; it comes over the horizon and
## drops onto the mark. Lands with its center this high (m).
const SKY_BACK: float = 50.0
const SKY_HEIGHT: float = 9.0
const LAND_HEIGHT: float = 0.15
## Carrier sizes (x the ProjectileVfx base size): read from the horizon.
const TRAVEL_SIZE: float = 1.6
const SKY_SIZE: float = 2.2
## Gate glow.
const GLOW_ENERGY: float = 3.0
const METAL: Color = Palette.NEUTRO_ESCURO

static var _box: BoxMesh
static var _torus: TorusMesh
static var _metal_material: StandardMaterial3D
static var _glow_material: StandardMaterial3D
static var _ring_material: StandardMaterial3D
## Carrier looks: copies of the ProjectileVfx core/trail of each style drawn after the fog of
## war (like the warnings, D-078): the carriers fly where the fog covers (horizon, sky).
static var _core_mats: Dictionary = {}
static var _trail_mats: Dictionary = {}

var _terrain: ReflexoTerrain
var _emitters: PackedVector3Array = PackedVector3Array()
var _anchors: Array[Node3D] = []
var _vfx: Array[ProjectileVfx] = []
var _skills: Array[ReflexoSkill] = []
var _ids: PackedInt32Array = PackedInt32Array()
var _sky: Array[bool] = []
var _landed: Array[bool] = []
var _start: PackedVector3Array = PackedVector3Array()
var _end: PackedVector3Array = PackedVector3Array()
var _order: PackedInt64Array = PackedInt64Array()
var _launches: int = 0
## D-113: how far the gate was moved after her (set_follow).
var _shift: Vector3 = Vector3.ZERO


static func _ensure_shared() -> void:
	if _box != null:
		return
	_box = BoxMesh.new()
	_box.size = Vector3.ONE
	_torus = TorusMesh.new()
	_torus.inner_radius = RING_RADIUS - RING_TUBE
	_torus.outer_radius = RING_RADIUS
	_torus.rings = 24
	_torus.ring_segments = 8
	_metal_material = StandardMaterial3D.new()
	_metal_material.albedo_color = METAL
	_metal_material.metallic = 0.7
	_metal_material.roughness = 0.35
	_glow_material = Arena.material(Palette.TIME_INIMIGO, true)
	_glow_material.emission_enabled = true
	_glow_material.emission = Palette.TIME_INIMIGO
	_glow_material.emission_energy_multiplier = GLOW_ENERGY
	_ring_material = Arena.material(Palette.TIME_INIMIGO.lerp(Color.WHITE, 0.35), true)
	_ring_material.emission_enabled = true
	_ring_material.emission = Palette.TIME_INIMIGO
	_ring_material.emission_energy_multiplier = GLOW_ENERGY
	for m: StandardMaterial3D in [_glow_material, _ring_material]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = FogOfWar.WARNING_RENDER_PRIORITY
	for style: int in ReflexoSkill.VFX_STYLES:
		var core: Material = ProjectileVfx.core_material(style).duplicate()
		core.render_priority = FogOfWar.WARNING_RENDER_PRIORITY
		_core_mats[style] = core
		var trail: Material = ProjectileVfx.trail_material(style).duplicate()
		trail.render_priority = FogOfWar.WARNING_RENDER_PRIORITY
		_trail_mats[style] = trail


## Materials of the gate (mode prewarm list; the carriers use ReflexoSkill.VFX_STYLES).
static func shared_materials() -> Array[Material]:
	_ensure_shared()
	var out: Array[Material] = [_metal_material, _glow_material, _ring_material]
	for style: int in ReflexoSkill.VFX_STYLES:
		out.append(_core_mats[style] as Material)
		out.append(_trail_mats[style] as Material)
	return out


## Style of the carrier of `type` (one of ReflexoSkill.VFX_STYLES).
static func style_of(type: String) -> int:
	match type:
		ReflexoSkill.TYPE_ORBE:
			return ProjectileVfx.STYLE_VOID
		ReflexoSkill.TYPE_BOLHA:
			return ProjectileVfx.STYLE_BUBBLE
	return ProjectileVfx.STYLE_FLAME


static func is_sky(type: String) -> bool:
	return bool(ReflexoSkill.GROUNDED.get(type, false))


## Builds the gate (spawn line + GATE_BEYOND past it) and the carrier pool.
func setup(terrain: ReflexoTerrain, spawn_distance: float) -> void:
	_ensure_shared()
	name = NODE_NAME
	_terrain = terrain
	var s: float = -spawn_distance - GATE_BEYOND
	var half: float = terrain.half_road()
	var dir: Vector3 = terrain.get_road_direction()
	var yaw: float = atan2(dir.x, dir.z)
	var span: float = 2.0 * (half + PYLON_OUTSIDE)
	for side: float in [-1.0, 1.0]:
		var c: float = side * (half + PYLON_OUTSIDE)
		_part("Pylon", _box, _metal_material, terrain.road_point(s, c) + Vector3.UP * PYLON_HEIGHT * 0.5,
			Vector3(PYLON_WIDTH, PYLON_HEIGHT, DEPTH), yaw)
		_part("PylonStrip", _box, _glow_material,
			terrain.road_point(s + DEPTH * 0.5 + 0.02, c - side * PYLON_WIDTH * 0.25) + Vector3.UP * PYLON_HEIGHT * 0.5,
			Vector3(STRIP_WIDTH, PYLON_HEIGHT * 0.9, 0.05), yaw)
	_part("Beam", _box, _metal_material, terrain.road_point(s, 0.0) + Vector3.UP * BEAM_Y,
		Vector3(span + PYLON_WIDTH, BEAM_HEIGHT * 2.0, DEPTH), yaw)
	_part("BeamStrip", _box, _glow_material, terrain.road_point(s + DEPTH * 0.5 + 0.02, 0.0) + Vector3.UP * BEAM_Y,
		Vector3(span, STRIP_WIDTH, 0.05), yaw)
	for i: int in terrain.get_lane_count():
		var at: Vector3 = terrain.road_point(s, terrain.get_lane_center(i)) + Vector3.UP * EMITTER_HEIGHT
		_emitters.append(at)
		var ring: MeshInstance3D = _part("Emitter%d" % i, _torus, _ring_material, at, Vector3.ONE, yaw)
		ring.rotation = Vector3(PI * 0.5, yaw, 0.0)
	for k: int in CARRIERS:
		var a: Node3D = Node3D.new()
		a.name = "Carrier%d" % k
		a.visible = false
		add_child(a)
		var v: ProjectileVfx = ProjectileVfx.new()
		a.add_child(v)
		## Leaves the pooled look on one of the prewarmed styles (not the hero default).
		v.launch(null, ProjectileVfx.STYLE_FLAME, TRAVEL_SIZE, Vector3.ZERO)
		v.stop()
		_restyle(v, ProjectileVfx.STYLE_FLAME)
		_anchors.append(a)
		_vfx.append(v)
		_skills.append(null)
		_ids.append(-1)
		_sky.append(false)
		_landed.append(false)
		_start.append(Vector3.ZERO)
		_end.append(Vector3.ZERO)
		_order.append(0)


func _part(part_name: String, mesh: Mesh, mat: Material, at: Vector3, size: Vector3, yaw: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	mi.rotation = Vector3(0.0, yaw, 0.0)
	mi.scale = size
	add_child(mi)
	return mi


## D-113: on the built track the gate stays ahead of the heroine: it is moved `ds` m along the
## road from where setup() built it (the flying carriers are placed in world space every frame).
func set_follow(ds: float) -> void:
	_shift = _terrain.get_road_direction() * ds
	position = _shift


## Launch point of skill `s` (world): the emitter of the lane of `from` for the travellers;
## high up the road over the landing point for the ones that fall from the sky.
func origin_for(s: ReflexoSkill) -> Vector3:
	if is_sky(s.type):
		var land: Vector3 = land_point(s)
		return land - _terrain.get_road_direction() * SKY_BACK + Vector3.UP * SKY_HEIGHT
	var lane: int = _terrain.lane_at(_terrain.across(s.origin))
	return _emitters[lane] + _shift if lane < _emitters.size() else s.origin + Vector3.UP * EMITTER_HEIGHT


## Ground point where a sky carrier lands: the center (circle, anel) or the vertex (cone).
static func land_point(s: ReflexoSkill) -> Vector3:
	var p: Vector3 = s.origin if s.type == ReflexoSkill.TYPE_CONE else s.target
	return Vector3(p.x, LAND_HEIGHT, p.z)


## Starts the carrier of `s` at its origin (visible now, the frame of the warning).
func launch(s: ReflexoSkill) -> Vector3:
	var o: Vector3 = origin_for(s)
	var k: int = _free_slot()
	var sky: bool = is_sky(s.type)
	_skills[k] = s
	_ids[k] = s.id
	_sky[k] = sky
	_landed[k] = false
	_start[k] = o
	_end[k] = land_point(s) if sky else Vector3(s.origin.x, ARRIVE_HEIGHT, s.origin.z)
	_launches += 1
	_order[k] = _launches
	var a: Node3D = _anchors[k]
	a.global_position = o
	a.visible = true
	a.reset_physics_interpolation()
	var style: int = style_of(s.type)
	_vfx[k].launch(a, style, SKY_SIZE if sky else TRAVEL_SIZE, o)
	_restyle(_vfx[k], style)
	return o


static func _restyle(v: ProjectileVfx, style: int) -> void:
	v.get_core().material_override = _core_mats[style] as Material
	v.get_trail().material_override = _trail_mats[style] as Material


func _free_slot() -> int:
	var oldest: int = 0
	for k: int in _ids.size():
		if _ids[k] < 0:
			return k
		if _order[k] < _order[oldest]:
			oldest = k
	_release(oldest)
	return oldest


## Carrier of hazard `id` while it flies (null once it is back in the pool).
func carrier_of(id: int) -> Node3D:
	for k: int in _ids.size():
		if _ids[k] == id and id >= 0:
			return _anchors[k]
	return null


## Moves every carrier after the skills advanced this frame (`delta` = physics step).
func tick(delta: float) -> void:
	for k: int in _ids.size():
		if _ids[k] < 0:
			continue
		var s: ReflexoSkill = _skills[k]
		var live: bool = s != null and is_instance_valid(s) and s.is_inside_tree() and s.id == _ids[k]
		if _sky[k]:
			_tick_sky(k, s, live)
		elif not live or not s.is_warning():
			_release(k)
		else:
			## Arrives at `from` on the last frame of the warning; fast out, easing in.
			var t: float = clampf(s.elapsed / maxf(s.warn_seconds - delta - ReflexoSkill.TIME_EPSILON, 0.001), 0.0, 1.0)
			var e: float = 1.0 - (1.0 - t) * (1.0 - t)
			_anchors[k].global_position = _start[k].lerp(_end[k], e)


## Ballistic drop: across linear in time, height start x (1 - t^2) (no vertical speed at the
## top): always going down and closer, an arc over the chord. Lands on the strike frame.
func _tick_sky(k: int, s: ReflexoSkill, live: bool) -> void:
	if _landed[k]:
		_release(k)
		return
	var t: float = 1.0
	if live and s.is_warning():
		t = clampf(s.elapsed / maxf(s.warn_seconds, 0.001), 0.0, 1.0)
	var a: Vector3 = _start[k]
	var b: Vector3 = _end[k]
	var p: Vector3 = a.lerp(b, t)
	p.y = lerpf(b.y, a.y, 1.0 - t * t)
	_anchors[k].global_position = p
	if t >= 1.0:
		_landed[k] = true


func _release(k: int) -> void:
	_ids[k] = -1
	_skills[k] = null
	_anchors[k].visible = false
	_vfx[k].stop()


## Hides every carrier (match over).
func clear() -> void:
	for k: int in _ids.size():
		if _ids[k] >= 0:
			_release(k)
