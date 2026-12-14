class_name ReflexoSkill
extends Node3D
## One enemy skill of the Reflexo mode (D-051): a telegraphed warning in enemy red
## (line for skillshot/dash, circle for area) whose fill grows until the impact,
## then the projectile / charge travels (circle: detonates). D-064 "bolha": a
## translucent slow bubble waits at `from` during its warning, then drifts to `to`. D-064 "leque":
## N thin bolts fanned out from `from` around the direction to `to`, one telegraph line each,
## resolved as ONE hazard (the mode checks every bolt's swept segment). D-064 "orbe": a wide,
## slow translucent void-violet orb waits at `from` over a wide ground corridor, then rolls
## to `to` (the mode pushes the player on a hit). D-064 "anel": the warning outlines the final
## radius around `to`, then a translucent enemy-red band (anel_width wide) grows from the
## center to that radius; only the band hurts (the mode checks it). D-064 "cone": a wedge
## (circular sector) from the vertex `from` toward `to`, outlined on the ground; its fill grows
## from the vertex to the reach during the warning and the sweep strikes at once at the end
## (the mode checks the body against the wedge). The wedge meshes are unit-radius ArrayMesh
## fans built once per (opening, reach) and shared by every pooled skill; each launch only
## rotates/scales them. D-064 "bumerangue": the whole line from `from` to the tip
## (bumerangue_range along `from -> to`) shows on the ground from the warning until the
## projectile is back; a spinning V blade flies out to the tip and back along the same line
## (two passes; the mode checks both swept segments and resolves once). Pure state + visuals:
## the mode advances it, checks hits against the player and pools the nodes
## (no allocation per skill after the first ones, D-002).

const TYPE_SKILLSHOT: String = "skillshot"
const TYPE_CIRCLE: String = "circle"
const TYPE_DASH: String = "dash"
const TYPE_BOLHA: String = "bolha"
const TYPE_LEQUE: String = "leque"
const TYPE_ORBE: String = "orbe"
const TYPE_ANEL: String = "anel"
const TYPE_CONE: String = "cone"
const TYPE_BUMERANGUE: String = "bumerangue"
const TYPES: PackedStringArray = [TYPE_SKILLSHOT, TYPE_CIRCLE, TYPE_DASH, TYPE_BOLHA, TYPE_LEQUE, TYPE_ORBE,
	TYPE_ANEL, TYPE_CONE, TYPE_BUMERANGUE]
## D-085: hazards that only hit on the ground (areas on the floor): a heroine in the air
## (ramp jump) dodges them. The flying ones still hit her in the air. Every type declares it.
const GROUNDED: Dictionary = {
	TYPE_SKILLSHOT: false, TYPE_CIRCLE: true, TYPE_DASH: false, TYPE_BOLHA: false, TYPE_LEQUE: false,
	TYPE_ORBE: false, TYPE_ANEL: true, TYPE_CONE: true, TYPE_BUMERANGUE: false,
}
## Leque: most bolts one fan holds (parts are built once per pooled node).
const LEQUE_MAX_BOLTS: int = 5

## Heights above the ground of the telegraph layers (avoid z-fighting).
const AREA_HEIGHT: float = 0.02
const FILL_HEIGHT: float = 0.03
const EDGE_HEIGHT: float = 0.04
const LAYER_THICKNESS: float = 0.01
const EDGE_WIDTH: float = 0.08
const AREA_ALPHA: float = 0.18
const FILL_ALPHA: float = 0.42
const EDGE_ALPHA: float = 0.9
const RING_SEGMENTS: int = 48
## Smallest scale used for an empty fill (a zero scale breaks the basis).
const MIN_SCALE: float = 0.001
## Skillshot projectile: glowing sphere flying at this height, radius = width x factor.
const PROJECTILE_HEIGHT: float = 1.0
const PROJECTILE_RADIUS_FACTOR: float = 0.4
const GLOW_ENERGY: float = 2.0
## Dash: a block that charges along the line.
const CHARGE_HEIGHT: float = 0.9
const CHARGE_LENGTH: float = 1.4
const CHARGE_WIDTH_FACTOR: float = 0.7
## Bolha: light translucent sphere (reads over every arena floor), center this many radii up.
const BUBBLE_HEIGHT_FACTOR: float = 1.0
const BUBBLE_ALPHA: float = 0.55
const BUBBLE_GLOW_ENERGY: float = 0.5
## The bubble path telegraph is tinted like the bubble (not enemy red) and fainter.
const BUBBLE_PATH_AREA_ALPHA: float = 0.07
const BUBBLE_PATH_FILL_ALPHA: float = 0.14
const BUBBLE_SEGMENTS: int = 24
const BUBBLE_RINGS: int = 12
## Leque bolt: an elongated glowing dart, radius = width x factor, this many radii long.
const BOLT_RADIUS_FACTOR: float = 0.35
const BOLT_LENGTH_FACTOR: float = 5.0
## Leque telegraph: thin bright center line on each bolt lane (m wide).
const BOLT_CORE_WIDTH: float = 0.06
## Orbe: heavy translucent void-violet sphere (never enemy red), center this many radii up,
## with a brighter inner core; its ground corridor is tinted like the orb.
const ORB_HEIGHT_FACTOR: float = 1.0
const ORB_ALPHA: float = 0.62
const ORB_GLOW_ENERGY: float = 1.6
## The orb shell is the void violet lightened toward white (reads over the violet corridor).
const ORB_LIGHTEN: float = 0.35
const ORB_CORE_FACTOR: float = 0.45
const ORB_CORE_ALPHA: float = 0.8
const ORB_CORE_GLOW_ENERGY: float = 2.2
const ORB_PATH_AREA_ALPHA: float = 0.1
const ORB_PATH_FILL_ALPHA: float = 0.16
const ORB_SEGMENTS: int = 32
const ORB_RINGS: int = 16
## Anel band: a TorusMesh with outer radius 1 scaled by the front radius R. Its hole has to
## stay anel_width wide while R grows, so the band picks (per frame, no allocation) the shared
## torus whose thickness ratio (outer - inner) / outer is closest to anel_width / R:
## WAVE_LEVELS meshes from ratio 1 (a full disc) down by WAVE_LEVEL_STEP each.
const WAVE_LEVELS: int = 16
const WAVE_LEVEL_STEP: float = 0.86
const WAVE_ALPHA: float = 0.5
const WAVE_GLOW_ENERGY: float = 0.8
const WAVE_HEIGHT: float = 0.05
const WAVE_SIDES: int = 4
## Thin bright line on the front of the band, and the final-radius outline (dimmer while
## the band grows: it marks where safety starts).
const WAVE_EDGE_HEIGHT: float = 0.06
const RING_OUTLINE_ALPHA: float = 0.55
## Anel warning (unlike the circle, the inside is not where it hits): a faint area, the
## bright final-radius outline and a center core that fills up to the band width.
const RING_AREA_ALPHA: float = 0.08
## Cone: triangles of the wedge fan (unit radius) and its outline width on the ground (m).
const CONE_SEGMENTS: int = 24
const CONE_OUTLINE_WIDTH: float = 0.1
## Bumerangue blade: two flat arms (a V) around a glowing core, spinning around the vertical.
## Arm length = width x factor; the core sits on the projectile position.
## In flight the full fill is hidden (it would swallow the red blade): the faint lane and
## the bright edges stay until the blade is back. The blade is enemy red lightened toward white.
const BLADE_ARM_FACTOR: float = 1.3
const BLADE_ARM_WIDTH: float = 0.34
const BLADE_THICKNESS: float = 0.14
const BLADE_HALF_ANGLE: float = deg_to_rad(50.0)
const BLADE_CORE_RADIUS: float = 0.26
const BLADE_SPIN: float = 16.0
const BLADE_LIGHTEN: float = 0.45
const BLADE_GLOW_ENERGY: float = 2.4
## D-073: flight visuals (ProjectileVfx: glowing core, ribbon trail, sparks), one per
## projectile in flight (skillshot, orbe, bolha: 1; leque: one per bolt). The skillshot fireball
## replaces the plain sphere; the dart, orb and bubble bodies stay and carry a core inside.
## Sizes are x the ProjectileVfx base size, per unit of the skill size.
const VFX_SKILLSHOT_FACTOR: float = PROJECTILE_RADIUS_FACTOR / ProjectileVfx.CORE_RADIUS
const VFX_DART_FACTOR: float = BOLT_RADIUS_FACTOR * 1.6 / ProjectileVfx.CORE_RADIUS
const VFX_ORB_FACTOR: float = ORB_CORE_FACTOR * 1.3 / ProjectileVfx.CORE_RADIUS
const VFX_BUBBLE_FACTOR: float = 0.35 / ProjectileVfx.CORE_RADIUS
const VFX_STYLES: PackedInt32Array = [ProjectileVfx.STYLE_FLAME, ProjectileVfx.STYLE_VOID,
	ProjectileVfx.STYLE_BUBBLE]
## Seconds the end of the warning counts as reached (float accumulation).
const TIME_EPSILON: float = 0.0001

static var _box_mesh: BoxMesh
static var _disc_mesh: CylinderMesh
static var _ring_mesh: TorusMesh
static var _sphere_mesh: SphereMesh
static var _area_material: StandardMaterial3D
static var _fill_material: StandardMaterial3D
static var _edge_material: StandardMaterial3D
static var _body_material: StandardMaterial3D
static var _bubble_mesh: SphereMesh
static var _bubble_material: StandardMaterial3D
static var _bubble_area_material: StandardMaterial3D
static var _bubble_fill_material: StandardMaterial3D
static var _bubble_edge_material: StandardMaterial3D
static var _orb_mesh: SphereMesh
static var _orb_material: StandardMaterial3D
static var _orb_core_material: StandardMaterial3D
static var _orb_area_material: StandardMaterial3D
static var _orb_fill_material: StandardMaterial3D
static var _orb_edge_material: StandardMaterial3D
static var _wave_meshes: Array[TorusMesh] = []
static var _wave_ratios: PackedFloat32Array = PackedFloat32Array()
static var _wave_material: StandardMaterial3D
static var _outline_material: StandardMaterial3D
static var _ring_area_material: StandardMaterial3D
static var _blade_material: StandardMaterial3D
## Cone meshes by Vector2(opening deg, reach m): [fan, outline] (built once, shared).
static var _cone_meshes: Dictionary = {}

var id: int = -1
var type: String = TYPE_SKILLSHOT
var origin: Vector3 = Vector3.ZERO
var target: Vector3 = Vector3.ZERO
var warn_seconds: float = 1.0
var speed: float = 1.0
## Line width (skillshot/dash) or circle radius.
var size: float = 1.0
## Game time since the warning.
var elapsed: float = 0.0
## Physics frame of the warning and of the player's first command after it (-1 = none).
var warn_frame: int = 0
var reaction_frame: int = -1
## D-095: launch point of the hazard with the road on (ReflexoLaunchers); INF = none.
var launch_origin: Vector3 = Vector3.INF

var _dir: Vector3 = Vector3.FORWARD
var _length: float = 0.0
## Distance the front traveled along the line (0 during the warning).
var _traveled: float = 0.0
var _area_line: MeshInstance3D
var _fill_line: MeshInstance3D
var _edge_left: MeshInstance3D
var _edge_right: MeshInstance3D
var _area_disc: MeshInstance3D
var _fill_disc: MeshInstance3D
var _ring: MeshInstance3D
var _projectile: MeshInstance3D
var _charge: MeshInstance3D
var _bubble: MeshInstance3D
var _orb: MeshInstance3D
var _orb_core: MeshInstance3D
## Leque: bolts in this fan, angle of each from the center direction (rad), one pivot per bolt
## (rotated by its angle) holding its lane, fill, core line and dart.
var bolt_count: int = 0
var _bolt_angles: PackedFloat32Array = PackedFloat32Array()
var _bolt_dirs: PackedVector3Array = PackedVector3Array()
var _bolt_pivots: Array[Node3D] = []
var _bolt_areas: Array[MeshInstance3D] = []
var _bolt_fills: Array[MeshInstance3D] = []
var _bolt_cores: Array[MeshInstance3D] = []
var _bolt_darts: Array[MeshInstance3D] = []
## Anel: width of the band behind the front, front radius now and at the previous step,
## and whether the expansion started on the last advance (the mode plays its sound).
var band_width: float = 0.0
var front: float = 0.0
var front_before: float = 0.0
var burst_now: bool = false
var _wave: MeshInstance3D
var _wave_edge: MeshInstance3D
## Cone: opening (total, rad) and the wedge area, growing fill and bright outline.
var cone_angle: float = 0.0
var _cone_area: MeshInstance3D
var _cone_fill: MeshInstance3D
var _cone_edge: MeshInstance3D
## Bumerangue: distance flown so far (0 .. 2 x reach), the tip, whether it turned on the last
## advance (the mode plays its sound) and the first pair in the swept list that belongs to
## the return (0 = all return; 1 = the step crossed the tip; 2 = all outward).
var _path: float = 0.0
var tip: Vector3 = Vector3.ZERO
var turned_now: bool = false
var return_pair: int = 2
var _blade: Node3D
var _blade_core: MeshInstance3D
## D-073: flight visuals (index 0 also serves skillshot/orbe/bolha) and whether they started.
var _vfx: Array[ProjectileVfx] = []
var _vfx_on: bool = false


func _init() -> void:
	if _box_mesh == null:
		_build_shared()
	name = "Skill"
	_area_line = _part("AreaLine", _box_mesh, _area_material)
	_fill_line = _part("FillLine", _box_mesh, _fill_material)
	_edge_left = _part("EdgeLeft", _box_mesh, _edge_material)
	_edge_right = _part("EdgeRight", _box_mesh, _edge_material)
	_area_disc = _part("AreaDisc", _disc_mesh, _area_material)
	_fill_disc = _part("FillDisc", _disc_mesh, _fill_material)
	_ring = _part("Ring", _ring_mesh, _edge_material)
	_projectile = _part("Projectile", _sphere_mesh, _body_material)
	_charge = _part("Charge", _box_mesh, _body_material)
	_bubble = _part("Bubble", _bubble_mesh, _bubble_material)
	_orb = _part("Orb", _orb_mesh, _orb_material)
	_orb_core = _part("OrbCore", _orb_mesh, _orb_core_material)
	_wave = _part("Wave", _wave_meshes[0], _wave_material)
	_wave_edge = _part("WaveEdge", _ring_mesh, _edge_material)
	_cone_area = _part("ConeArea", null, _area_material)
	_cone_fill = _part("ConeFill", null, _fill_material)
	_cone_edge = _part("ConeEdge", null, _edge_material)
	_blade = Node3D.new()
	_blade.name = "Blade"
	add_child(_blade)
	_blade_core = _part("BladeCore", _sphere_mesh, _blade_material, _blade)
	for side: float in [-1.0, 1.0]:
		var arm: MeshInstance3D = _part("BladeArm", _box_mesh, _blade_material, _blade)
		arm.rotation = Vector3(0.0, side * BLADE_HALF_ANGLE, 0.0)
	_bolt_angles.resize(LEQUE_MAX_BOLTS)
	_bolt_dirs.resize(LEQUE_MAX_BOLTS)
	for i: int in LEQUE_MAX_BOLTS:
		var pivot: Node3D = Node3D.new()
		pivot.name = "Bolt%d" % i
		add_child(pivot)
		_bolt_pivots.append(pivot)
		_bolt_areas.append(_part("Area", _box_mesh, _area_material, pivot))
		_bolt_fills.append(_part("Fill", _box_mesh, _fill_material, pivot))
		_bolt_cores.append(_part("Core", _box_mesh, _edge_material, pivot))
		_bolt_darts.append(_part("Dart", _sphere_mesh, _body_material, pivot))
	for i: int in LEQUE_MAX_BOLTS:
		var v: ProjectileVfx = ProjectileVfx.new()
		v.name = "Vfx%d" % i
		add_child(v)
		_vfx.append(v)


## Shared area/fill/edge/body materials (same objects every skill uses; mode prewarm lists).
static func shared_materials() -> Array[Material]:
	if _box_mesh == null:
		_build_shared()
	return [_area_material, _fill_material, _edge_material, _body_material, _bubble_material,
		_bubble_area_material, _bubble_fill_material, _bubble_edge_material, _orb_material,
		_orb_core_material, _orb_area_material, _orb_fill_material, _orb_edge_material,
		_wave_material, _outline_material, _ring_area_material, _blade_material]


## D-095: ground marks (areas, lines, edges, outlines) at alpha x `k` of their base (the
## mode sets it in _ready: more discreet with the road on, 1 with terrain "off").
static func set_mark_alpha(k: float) -> void:
	if _box_mesh == null:
		_build_shared()
	var marks: Array = [
		[_area_material, AREA_ALPHA], [_fill_material, FILL_ALPHA], [_edge_material, EDGE_ALPHA],
		[_bubble_area_material, BUBBLE_PATH_AREA_ALPHA], [_bubble_fill_material, BUBBLE_PATH_FILL_ALPHA],
		[_bubble_edge_material, EDGE_ALPHA], [_orb_area_material, ORB_PATH_AREA_ALPHA],
		[_orb_fill_material, ORB_PATH_FILL_ALPHA], [_orb_edge_material, EDGE_ALPHA],
		[_outline_material, RING_OUTLINE_ALPHA], [_ring_area_material, RING_AREA_ALPHA],
	]
	for pair: Array in marks:
		var m: StandardMaterial3D = pair[0] as StandardMaterial3D
		var c: Color = m.albedo_color
		c.a = float(pair[1]) * k
		m.albedo_color = c


## Glowing enemy red of the cone strike flash (shared; in shared_materials for prewarm).
static func strike_material() -> StandardMaterial3D:
	if _box_mesh == null:
		_build_shared()
	return _wave_material


static func _build_shared() -> void:
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3.ONE
	_disc_mesh = CylinderMesh.new()
	_disc_mesh.top_radius = 1.0
	_disc_mesh.bottom_radius = 1.0
	_disc_mesh.height = LAYER_THICKNESS
	_disc_mesh.radial_segments = RING_SEGMENTS
	_disc_mesh.rings = 1
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 1.0 - EDGE_WIDTH * 0.5
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = RING_SEGMENTS
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 1.0
	_sphere_mesh.height = 2.0
	_sphere_mesh.radial_segments = 12
	_sphere_mesh.rings = 6
	_area_material = _translucent(Palette.TIME_INIMIGO, AREA_ALPHA)
	_fill_material = _translucent(Palette.TIME_INIMIGO, FILL_ALPHA)
	_edge_material = _translucent(Palette.TIME_INIMIGO, EDGE_ALPHA)
	_bubble_area_material = _translucent(Palette.AGUA_BASE, BUBBLE_PATH_AREA_ALPHA)
	_bubble_fill_material = _translucent(Palette.AGUA_BASE, BUBBLE_PATH_FILL_ALPHA)
	_bubble_edge_material = _translucent(Palette.AGUA_BASE, EDGE_ALPHA)
	_body_material = Arena.material(Palette.TIME_INIMIGO, true)
	_body_material.emission_enabled = true
	_body_material.emission = Palette.TIME_INIMIGO
	_body_material.emission_energy_multiplier = GLOW_ENERGY
	_bubble_mesh = SphereMesh.new()
	_bubble_mesh.radius = 1.0
	_bubble_mesh.height = 2.0
	_bubble_mesh.radial_segments = BUBBLE_SEGMENTS
	_bubble_mesh.rings = BUBBLE_RINGS
	var bc: Color = Palette.AGUA_ACENTO
	bc.a = BUBBLE_ALPHA
	_bubble_material = Arena.material(bc, true)
	_bubble_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bubble_material.emission_enabled = true
	_bubble_material.emission = Palette.AGUA_BASE
	_bubble_material.emission_energy_multiplier = BUBBLE_GLOW_ENERGY
	_orb_mesh = SphereMesh.new()
	_orb_mesh.radius = 1.0
	_orb_mesh.height = 2.0
	_orb_mesh.radial_segments = ORB_SEGMENTS
	_orb_mesh.rings = ORB_RINGS
	_orb_material = _glowing(Palette.VAZIO_BASE.lerp(Color.WHITE, ORB_LIGHTEN), ORB_ALPHA, Palette.VAZIO_BASE, ORB_GLOW_ENERGY)
	_orb_core_material = _glowing(Palette.CRISTAL_ACENTO, ORB_CORE_ALPHA, Palette.VAZIO_ACENTO,
		ORB_CORE_GLOW_ENERGY)
	_orb_area_material = _translucent(Palette.VAZIO_BASE, ORB_PATH_AREA_ALPHA)
	_orb_fill_material = _translucent(Palette.VAZIO_BASE, ORB_PATH_FILL_ALPHA)
	_orb_edge_material = _translucent(Palette.VAZIO_ACENTO, EDGE_ALPHA)
	_wave_material = _glowing(Palette.TIME_INIMIGO, WAVE_ALPHA, Palette.TIME_INIMIGO, WAVE_GLOW_ENERGY)
	_wave_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_outline_material = _translucent(Palette.TIME_INIMIGO, RING_OUTLINE_ALPHA)
	_ring_area_material = _translucent(Palette.TIME_INIMIGO, RING_AREA_ALPHA)
	_blade_material = Arena.material(Palette.TIME_INIMIGO.lerp(Color.WHITE, BLADE_LIGHTEN), true)
	_blade_material.emission_enabled = true
	_blade_material.emission = Palette.TIME_INIMIGO
	_blade_material.emission_energy_multiplier = BLADE_GLOW_ENERGY
	var ratio: float = 1.0
	for i: int in WAVE_LEVELS:
		var t: TorusMesh = TorusMesh.new()
		t.outer_radius = 1.0
		t.inner_radius = 1.0 - ratio
		t.rings = RING_SEGMENTS
		t.ring_segments = WAVE_SIDES
		_wave_meshes.append(t)
		_wave_ratios.append(ratio)
		ratio *= WAVE_LEVEL_STEP


## Translucent body material with its own glow (bubble/orb style).
static func _glowing(color: Color, alpha: float, glow: Color, energy: float) -> StandardMaterial3D:
	var c: Color = color
	c.a = alpha
	var m: StandardMaterial3D = Arena.material(c, true)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = energy
	return m


static func _translucent(color: Color, alpha: float) -> StandardMaterial3D:
	var c: Color = color
	c.a = alpha
	var m: StandardMaterial3D = Arena.material(c, true)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	## D-078: warnings (areas, lines, edges, rings) draw after the fog, never dimmed by it.
	m.render_priority = FogOfWar.WARNING_RENDER_PRIORITY
	return m


## Cone: [fan, outline] meshes for an opening of `angle_deg` and a reach of `reach` m, built
## on first use and shared (the mode calls it in _ready so nothing is built mid-match).
## Both lie on the ground plane, vertex at the origin, axis along +Z, unit radius: scale by
## the reach. The outline is CONE_OUTLINE_WIDTH m wide at that reach, inside the wedge.
static func cone_meshes(angle_deg: float, reach: float) -> Array[ArrayMesh]:
	var key: Vector2 = Vector2(angle_deg, reach)
	var cached: Variant = _cone_meshes.get(key)
	if cached != null:
		return cached as Array[ArrayMesh]
	var half: float = deg_to_rad(angle_deg) * 0.5
	var w: float = CONE_OUTLINE_WIDTH / maxf(reach, CONE_OUTLINE_WIDTH * 2.0)
	var fan: PackedVector3Array = PackedVector3Array()
	var rim: PackedVector3Array = PackedVector3Array()
	for i: int in CONE_SEGMENTS:
		var a0: float = -half + 2.0 * half * float(i) / float(CONE_SEGMENTS)
		var a1: float = -half + 2.0 * half * float(i + 1) / float(CONE_SEGMENTS)
		var p0: Vector3 = Vector3(sin(a0), 0.0, cos(a0))
		var p1: Vector3 = Vector3(sin(a1), 0.0, cos(a1))
		fan.append_array([Vector3.ZERO, p0, p1])
		## Arc band from radius 1 - w to 1.
		var q0: Vector3 = p0 * (1.0 - w)
		var q1: Vector3 = p1 * (1.0 - w)
		rim.append_array([q0, p0, p1, q0, p1, q1])
	## Side edges: quads w wide inside each edge line; their inner lines meet on the axis.
	var tip: Vector3 = Vector3(0.0, 0.0, w / sin(half))
	for side: float in [-1.0, 1.0]:
		var e: Vector3 = Vector3(side * sin(half), 0.0, cos(half))
		var n: Vector3 = Vector3(-side * cos(half), 0.0, sin(half))
		var far_in: Vector3 = e + n * w
		rim.append_array([Vector3.ZERO, e, far_in, Vector3.ZERO, far_in, tip])
	var out: Array[ArrayMesh] = [_flat_mesh(fan), _flat_mesh(rim)]
	_cone_meshes[key] = out
	return out


## One-surface triangle mesh on the ground plane (normals up).
static func _flat_mesh(verts: PackedVector3Array) -> ArrayMesh:
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _part(part_name: String, mesh: Mesh, mat: Material, parent: Node = self) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## D-110/D-002: runs every flight visual once in each style and stops it (a skill pooled at
## setup, inside the tree), so its first flight in the match builds nothing.
func warm_vfx() -> void:
	for v: ProjectileVfx in _vfx:
		for st: int in VFX_STYLES:
			v.launch(null, st, 1.0, Vector3.ZERO)
			v.stop()


## Sets up a skill (call before add_child). `skill_size`: width or radius. Leque:
## `fan_count` bolts spread over `fan_spread_deg` degrees (ignored by the other types).
## Anel: `skill_size` = final radius, `skill_speed` = front speed (m/s), `ring_band` = band width.
## Cone: `skill_size` = reach, `wedge_deg` = total opening (degrees).
## Bumerangue: `skill_size` = width, `reach` = distance from `from` to the tip.
func launch(skill_id: int, skill_type: String, from: Vector3, to: Vector3, warn: float,
		skill_speed: float, skill_size: float, frame: int, fan_count: int = 0,
		fan_spread_deg: float = 0.0, ring_band: float = 0.0, wedge_deg: float = 0.0,
		reach: float = 0.0) -> void:
	id = skill_id
	type = skill_type
	origin = Vector3(from.x, 0.0, from.z)
	target = Vector3(to.x, 0.0, to.z)
	warn_seconds = warn
	speed = skill_speed
	size = skill_size
	elapsed = 0.0
	warn_frame = frame
	reaction_frame = -1
	launch_origin = Vector3.INF
	_traveled = 0.0
	band_width = ring_band
	front = 0.0
	front_before = 0.0
	burst_now = false
	_path = 0.0
	turned_now = false
	return_pair = 2
	_blade.visible = false
	_vfx_on = false
	for v: ProjectileVfx in _vfx:
		v.stop()
	var ring: bool = type == TYPE_ANEL
	_wave.visible = false
	_wave_edge.visible = false
	_ring.material_override = _edge_material
	_area_disc.material_override = _ring_area_material if ring else _area_material
	var fan: bool = type == TYPE_LEQUE
	bolt_count = clampi(fan_count, 1, LEQUE_MAX_BOLTS) if fan else 0
	var line: bool = is_line()
	var cone: bool = is_cone()
	var single: bool = line and not fan
	_area_line.visible = single
	_fill_line.visible = single
	_edge_left.visible = single
	_edge_right.visible = single
	var disc: bool = not line and not cone
	_area_disc.visible = disc
	_fill_disc.visible = disc
	_ring.visible = disc
	_cone_area.visible = cone
	_cone_fill.visible = cone
	_cone_edge.visible = cone
	_projectile.visible = false
	_charge.visible = false
	var bubble: bool = type == TYPE_BOLHA
	var orb: bool = type == TYPE_ORBE
	_bubble.visible = bubble
	_orb.visible = orb
	_orb_core.visible = orb
	var area: StandardMaterial3D = _area_material
	var fill_mat: StandardMaterial3D = _fill_material
	var edge: StandardMaterial3D = _edge_material
	if bubble:
		area = _bubble_area_material
		fill_mat = _bubble_fill_material
		edge = _bubble_edge_material
	elif orb:
		area = _orb_area_material
		fill_mat = _orb_fill_material
		edge = _orb_edge_material
	_area_line.material_override = area
	_fill_line.material_override = fill_mat
	_edge_left.material_override = edge
	_edge_right.material_override = edge
	if cone:
		_setup_cone(wedge_deg)
	elif line:
		var d: Vector3 = target - origin
		_length = d.length()
		_dir = d / _length if _length > 0.0 else Vector3.FORWARD
		if is_boomerang():
			_length = reach
		tip = origin + _dir * _length
		position = origin
		rotation = Vector3(0.0, atan2(_dir.x, _dir.z), 0.0)
		var width: float = line_width()
		_setup_bolts(deg_to_rad(fan_spread_deg))
		_place_strip(_area_line, 0.0, _length, width, AREA_HEIGHT)
		var half: float = (width - EDGE_WIDTH) * 0.5
		_place_strip(_edge_left, 0.0, _length, EDGE_WIDTH, EDGE_HEIGHT, -half)
		_place_strip(_edge_right, 0.0, _length, EDGE_WIDTH, EDGE_HEIGHT, half)
	else:
		_length = 0.0
		position = target
		rotation = Vector3.ZERO
		_setup_bolts(0.0)
		_area_disc.position = Vector3(0.0, AREA_HEIGHT, 0.0)
		_area_disc.scale = Vector3(size, 1.0, size)
		_ring.position = Vector3(0.0, EDGE_HEIGHT, 0.0)
		_ring.scale = Vector3(size, LAYER_THICKNESS, size)
	if type == TYPE_BOLHA:
		_place_bubble()
	elif type == TYPE_ORBE:
		_place_orb()
	elif is_boomerang():
		_shape_blade()
	_update_fill()
	reset_physics_interpolation()


## Travelers (skillshot, dash, bolha, leque, orbe) move along from -> to; the circle detonates
## in place, the anel grows in place and the cone strikes in place.
func is_line() -> bool:
	return type != TYPE_CIRCLE and type != TYPE_ANEL and type != TYPE_CONE


func is_cone() -> bool:
	return type == TYPE_CONE


## Cone: vertex at `origin`, axis toward `target`, reach `size`. Outline and area at full
## reach; the fill scales with the warning (_update_fill).
func _setup_cone(wedge_deg: float) -> void:
	cone_angle = deg_to_rad(wedge_deg)
	var d: Vector3 = target - origin
	_dir = d.normalized() if d.length_squared() > 0.0 else Vector3.FORWARD
	_length = 0.0
	position = origin
	rotation = Vector3(0.0, atan2(_dir.x, _dir.z), 0.0)
	_setup_bolts(0.0)
	var meshes: Array[ArrayMesh] = cone_meshes(wedge_deg, size)
	_cone_area.mesh = meshes[0]
	_cone_fill.mesh = meshes[0]
	_cone_edge.mesh = meshes[1]
	_cone_area.position = Vector3(0.0, AREA_HEIGHT, 0.0)
	_cone_area.scale = Vector3(size, 1.0, size)
	_cone_edge.position = Vector3(0.0, EDGE_HEIGHT, 0.0)
	_cone_edge.scale = Vector3(size, 1.0, size)


## Cone: the vertex and the unit axis (ground) of the wedge.
func axis_dir() -> Vector3:
	return _dir


func is_ring() -> bool:
	return type == TYPE_ANEL


## Anel: true once the front reached the final radius.
func finished_expanding() -> bool:
	return is_ring() and not is_warning() and front >= size


## Distance from the hazard center (line axis / circle or bubble center) that touches.
func contact_radius() -> float:
	return size if type == TYPE_CIRCLE or type == TYPE_BOLHA or type == TYPE_ORBE or type == TYPE_ANEL 		else size * 0.5


## Width of the telegraphed path on the ground.
func line_width() -> float:
	return contact_radius() * 2.0


func is_warning() -> bool:
	return elapsed + TIME_EPSILON < warn_seconds


## Advances the game time. Line skills: fills `swept` with the segment the front
## swept this step [start, end] (left empty while warning). Circle: always empty.
func advance(delta: float, swept: PackedVector3Array) -> void:
	swept.clear()
	elapsed += delta
	_update_fill()
	if is_ring():
		_advance_ring()
		return
	if is_warning() or not is_line():
		return
	if is_boomerang():
		_advance_boomerang(swept)
		return
	var before: float = _traveled
	_traveled = minf((elapsed - warn_seconds) * speed, _length)
	swept.append(origin + _dir * before)
	swept.append(origin + _dir * _traveled)
	if type == TYPE_BOLHA:
		_place_bubble()
		_start_vfx()
		return
	if type == TYPE_ORBE:
		## In flight the full fill would swallow the orb: only the faint corridor stays.
		_fill_line.visible = false
		_place_orb()
		_start_vfx()
		return
	if type == TYPE_LEQUE:
		swept.clear()
		var r: float = size * BOLT_RADIUS_FACTOR
		for i: int in bolt_count:
			## In flight the full fill would hide the darts: only the faint lane and core stay.
			_bolt_fills[i].visible = false
			swept.append(origin + _bolt_dirs[i] * before)
			swept.append(origin + _bolt_dirs[i] * _traveled)
			var dart: MeshInstance3D = _bolt_darts[i]
			dart.visible = true
			dart.scale = Vector3(r, r, r * BOLT_LENGTH_FACTOR)
			dart.position = Vector3(0.0, PROJECTILE_HEIGHT, _traveled)
		_start_vfx()
		return
	var body: MeshInstance3D = _projectile if type == TYPE_SKILLSHOT else _charge
	## D-073: the skillshot body is the fireball (the hidden sphere only anchors it).
	body.visible = type != TYPE_SKILLSHOT
	if type == TYPE_SKILLSHOT:
		var r: float = size * PROJECTILE_RADIUS_FACTOR
		body.scale = Vector3(r, r, r)
		body.position = Vector3(0.0, PROJECTILE_HEIGHT, _traveled)
		_start_vfx()
	else:
		body.scale = Vector3(size * CHARGE_WIDTH_FACTOR, CHARGE_HEIGHT, CHARGE_LENGTH)
		body.position = Vector3(0.0, CHARGE_HEIGHT * 0.5, maxf(_traveled - CHARGE_LENGTH * 0.5, 0.0))


## D-073: on the first flight step, the flight visuals start on their bodies (once per launch).
func _start_vfx() -> void:
	if _vfx_on:
		return
	_vfx_on = true
	match type:
		TYPE_SKILLSHOT:
			_vfx[0].launch(_projectile, ProjectileVfx.STYLE_FLAME, size * VFX_SKILLSHOT_FACTOR,
				_projectile.global_position)
		TYPE_LEQUE:
			for i: int in bolt_count:
				_vfx[i].launch(_bolt_darts[i], ProjectileVfx.STYLE_FLAME, size * VFX_DART_FACTOR,
					_bolt_darts[i].global_position)
		TYPE_ORBE:
			_vfx[0].launch(_orb_core, ProjectileVfx.STYLE_VOID, size * VFX_ORB_FACTOR,
				_orb_core.global_position)
		TYPE_BOLHA:
			_vfx[0].launch(_bubble, ProjectileVfx.STYLE_BUBBLE, size * VFX_BUBBLE_FACTOR,
				_bubble.global_position)


## D-073: ProjectileVfx style of the hit flash of this skill, or -1 (not a projectile).
func impact_style() -> int:
	match type:
		TYPE_SKILLSHOT, TYPE_LEQUE:
			return ProjectileVfx.STYLE_FLAME
		TYPE_ORBE:
			return ProjectileVfx.STYLE_VOID
		TYPE_BOLHA:
			return ProjectileVfx.STYLE_BUBBLE
	return -1


func impact_size() -> float:
	match type:
		TYPE_SKILLSHOT:
			return size * VFX_SKILLSHOT_FACTOR * 1.3
		TYPE_LEQUE:
			return size * VFX_DART_FACTOR * 1.5
		TYPE_ORBE:
			return size * VFX_ORB_FACTOR * 1.3
	return size * VFX_BUBBLE_FACTOR * 1.6


## Bumerangue: out to the tip, then back along the same line. Swept segments: one per pass the
## step touched (two when it crossed the tip); `return_pair` marks where the return starts.
func _advance_boomerang(swept: PackedVector3Array) -> void:
	var before: float = _path
	_path = minf((elapsed - warn_seconds) * speed, 2.0 * _length)
	_traveled = _length - absf(_length - _path)
	var at_before: Vector3 = origin + _dir * (_length - absf(_length - before))
	var at_now: Vector3 = origin + _dir * _traveled
	turned_now = before < _length and _path >= _length
	if before < _length and _path > _length:
		swept.append(at_before)
		swept.append(tip)
		swept.append(tip)
		swept.append(at_now)
		return_pair = 1
	else:
		swept.append(at_before)
		swept.append(at_now)
		return_pair = 0 if before >= _length else 2
	_fill_line.visible = false
	_blade.visible = true
	_blade.position = Vector3(0.0, PROJECTILE_HEIGHT, _traveled)
	_blade.rotation = Vector3(0.0, fmod(elapsed * BLADE_SPIN, TAU), 0.0)


## Anel: the front grows at `speed` up to `size` after the warning; the band follows it.
func _advance_ring() -> void:
	burst_now = false
	if is_warning():
		return
	if not _wave.visible:
		burst_now = true
		_wave.visible = true
		_wave_edge.visible = true
		_area_disc.visible = false
		_fill_disc.visible = false
		_ring.material_override = _outline_material
	front_before = front
	front = minf((elapsed - warn_seconds) * speed, size)
	var r: float = maxf(front, MIN_SCALE)
	var want: float = minf(band_width / r, 1.0)
	var best: int = 0
	for i: int in WAVE_LEVELS:
		if absf(_wave_ratios[i] - want) < absf(_wave_ratios[best] - want):
			best = i
	_wave.mesh = _wave_meshes[best]
	_wave.position = Vector3(0.0, WAVE_HEIGHT, 0.0)
	_wave.scale = Vector3(r, LAYER_THICKNESS, r)
	_wave_edge.position = Vector3(0.0, WAVE_EDGE_HEIGHT, 0.0)
	_wave_edge.scale = Vector3(r, LAYER_THICKNESS, r)


## Leque: bolt angles evenly spaced from -spread/2 to +spread/2 (center = direction to
## `target`); each pivot is turned by its angle, its lane laid along its local +Z.
func _setup_bolts(spread: float) -> void:
	for i: int in LEQUE_MAX_BOLTS:
		var on: bool = i < bolt_count
		_bolt_pivots[i].visible = on
		_bolt_darts[i].visible = false
		_bolt_fills[i].visible = true
		if not on:
			continue
		var a: float = 0.0
		if bolt_count > 1:
			a = -spread * 0.5 + spread * float(i) / float(bolt_count - 1)
		_bolt_angles[i] = a
		_bolt_dirs[i] = _dir.rotated(Vector3.UP, a)
		_bolt_pivots[i].rotation = Vector3(0.0, a, 0.0)
		_place_strip(_bolt_areas[i], 0.0, _length, size, AREA_HEIGHT)
		_place_strip(_bolt_cores[i], 0.0, _length, BOLT_CORE_WIDTH, EDGE_HEIGHT)


## The bubble sits on the path at the traveled distance (0 during the warning).
func _place_bubble() -> void:
	_bubble.scale = Vector3(size, size, size)
	_bubble.position = Vector3(0.0, size * BUBBLE_HEIGHT_FACTOR, _traveled)


## The orb rolls on the path at the traveled distance (0 during the warning).
func _place_orb() -> void:
	var y: float = size * ORB_HEIGHT_FACTOR
	_orb.scale = Vector3(size, size, size)
	_orb.position = Vector3(0.0, y, _traveled)
	var core: float = size * ORB_CORE_FACTOR
	_orb_core.scale = Vector3(core, core, core)
	_orb_core.position = Vector3(0.0, y, _traveled)


func is_boomerang() -> bool:
	return type == TYPE_BUMERANGUE


## Bumerangue: the V arms sized by the width (elbow behind the core, tips forward).
func _shape_blade() -> void:
	var arm: float = size * BLADE_ARM_FACTOR
	var r: float = BLADE_CORE_RADIUS
	_blade_core.scale = Vector3(r, r, r)
	_blade_core.position = Vector3.ZERO
	for k: int in range(1, _blade.get_child_count()):
		var mi: MeshInstance3D = _blade.get_child(k) as MeshInstance3D
		mi.scale = Vector3(BLADE_ARM_WIDTH, BLADE_THICKNESS, arm)
		mi.position = Vector3(0.0, 0.0, -arm * 0.25) + mi.basis.z.normalized() * arm * 0.5
	_blade.position = Vector3(0.0, PROJECTILE_HEIGHT, 0.0)
	_blade.rotation = Vector3.ZERO
	_blade.visible = true


## Ground direction of travel from `origin` to `target` (line skills).
func travel_dir() -> Vector3:
	return _dir


## True once the line front reached the end (line skills only).
func finished_travel() -> bool:
	if is_boomerang():
		return not is_warning() and _path >= 2.0 * _length
	return is_line() and not is_warning() and _traveled >= _length


## The warning fill grows from empty to full at the impact moment.
func _update_fill() -> void:
	var t: float = clampf(elapsed / warn_seconds, 0.0, 1.0) if warn_seconds > 0.0 else 1.0
	if type == TYPE_CONE:
		var reach: float = maxf(size * t, MIN_SCALE)
		_cone_fill.position = Vector3(0.0, FILL_HEIGHT, 0.0)
		_cone_fill.scale = Vector3(reach, 1.0, reach)
	elif type == TYPE_LEQUE:
		var fill: float = maxf(_length * t, MIN_SCALE)
		for i: int in bolt_count:
			_place_strip(_bolt_fills[i], 0.0, fill, size, FILL_HEIGHT)
	elif is_line():
		_place_strip(_fill_line, 0.0, maxf(_length * t, MIN_SCALE), line_width(), FILL_HEIGHT)
	else:
		var full: float = band_width if is_ring() else size
		var r: float = maxf(full * t, MIN_SCALE)
		_fill_disc.position = Vector3(0.0, FILL_HEIGHT, 0.0)
		_fill_disc.scale = Vector3(r, 1.0, r)


## Flat strip along local +Z from `start` for `length` m, `width` wide, `side` m to the side.
func _place_strip(mi: MeshInstance3D, start: float, length: float, width: float, height: float,
		side: float = 0.0) -> void:
	mi.position = Vector3(side, height, start + length * 0.5)
	mi.scale = Vector3(width, LAYER_THICKNESS, maxf(length, MIN_SCALE))
