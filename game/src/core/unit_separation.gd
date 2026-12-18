class_name UnitSeparation
extends Node
## Keeps living bodies from standing on top of each other (D-059,
## tests/CONTRATO_separacao_unidades.md). Each mode attaches one; it runs once per
## physics frame AFTER every unit and the hero moved (high process_physics_priority)
## and pushes every overlapping pair apart on the ground (XZ) until they are at
## least the sum of their radii apart.
## O(n^2) pairwise over the mode's living lists (n <= ~20, D-002). No per-frame
## allocation: the scratch arrays only grow.
## Mass decides who moves: the hero is light (walking into a crowd she is pushed
## back and slides along it, she cannot walk through), a stunned or knocked back
## unit is heavy, and the hero is immovable while dashing (Q keeps its length and
## shoves bodies aside). Flash may land on a body; the next frame resolves it.
## Optional arena bounds: the push never moves a body past them (a body that was
## already outside is not pushed further out).

## Runs after the default priority (0) of the hero, units and the mode.
const PHYSICS_ORDER: int = 100
## Relaxation passes per frame (each pass resolves every overlapping pair).
const ITERATIONS: int = 6
## Below this distance two bodies are "on the same point": push along a fixed
## per-pair direction so they still separate deterministically.
const SAME_POINT_EPSILON: float = 0.0001
## Golden angle (rad): spreads the fixed directions of coincident pairs.
const GOLDEN_ANGLE: float = 2.399963
const PAIR_SPREAD_A: int = 31
const PAIR_SPREAD_B: int = 17
## Relative masses (bigger moves less).
const MASS_HERO: float = 1.0
const MASS_UNIT: float = 2.0
const MASS_HELD: float = 8.0

## When false the step does nothing.
var enabled: bool = true
var hero: Player
## Shared arrays of the mode (Array[Unit], read only): living units.
var groups: Array = []
## Bodies that are not Unit and their radii.
var extras: Array[Node3D] = []
var extra_radii: PackedFloat32Array = PackedFloat32Array()
## Arena bounds on the ground (center x/z, half size); INF = no bounds.
var bounds_center: Vector2 = Vector2.ZERO
var bounds_half: Vector2 = Vector2(INF, INF)
## D-074: walkable map (optional): the push never moves a body onto an unwalkable point.
var terrain: TerrainMap = null

var _nodes: Array[Node3D] = []
var _pos: PackedVector2Array = PackedVector2Array()
var _orig: PackedVector2Array = PackedVector2Array()
var _radius: PackedFloat32Array = PackedFloat32Array()
var _inv_mass: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0


## Adds a separation step under `mode`. `groups` are the mode's living unit arrays.
static func attach(mode: Node, the_hero: Player, unit_groups: Array) -> UnitSeparation:
	var s: UnitSeparation = UnitSeparation.new()
	s.name = "UnitSeparation"
	s.hero = the_hero
	s.groups = unit_groups
	s.process_physics_priority = PHYSICS_ORDER
	mode.add_child(s)
	return s


func add_extra(body: Node3D, radius: float) -> void:
	extras.append(body)
	extra_radii.append(radius)


func set_bounds(center: Vector3, size: Vector2) -> void:
	bounds_center = Vector2(center.x, center.z)
	bounds_half = size * 0.5


func _physics_process(_delta: float) -> void:
	if enabled:
		step()


## One separation step over the current bodies (also callable directly).
func step() -> void:
	_count = 0
	# D-116 Vento W: she walks through the units (neither pushes nor is pushed).
	if hero != null and hero.is_inside_tree() and not hero.passes_through_units():
		_add(hero, Player.BODY_RADIUS, 0.0 if hero.is_dashing() else 1.0 / MASS_HERO)
	for list: Array in groups:
		for v: Variant in list:
			var u: Unit = v as Unit
			if u == null or u.is_dead() or not u.is_inside_tree():
				continue
			var held: bool = u.is_stunned() or u.is_knocked_back()
			_add(u, u.body_radius(), 1.0 / (MASS_HELD if held else MASS_UNIT))
	for i: int in extras.size():
		var e: Node3D = extras[i]
		if e != null and is_instance_valid(e) and e.is_inside_tree():
			_add(e, extra_radii[i], 1.0 / MASS_UNIT)
	if _count < 2:
		return
	for _it: int in ITERATIONS:
		if not _relax():
			break
	for i: int in _count:
		var p: Vector2 = _pos[i]
		if p != _orig[i]:
			if terrain != null and not terrain.is_walkable(p.x, p.y) and terrain.is_walkable(_orig[i].x, _orig[i].y):
				continue
			var n: Node3D = _nodes[i]
			n.global_position = Vector3(p.x, n.global_position.y, p.y)


func _add(n: Node3D, radius: float, inv_mass: float) -> void:
	if _count >= _nodes.size():
		var cap: int = _count + 8
		_nodes.resize(cap)
		_pos.resize(cap)
		_orig.resize(cap)
		_radius.resize(cap)
		_inv_mass.resize(cap)
	var g: Vector3 = n.global_position
	_nodes[_count] = n
	_pos[_count] = Vector2(g.x, g.z)
	_orig[_count] = _pos[_count]
	_radius[_count] = radius
	_inv_mass[_count] = inv_mass
	_count += 1


## One pass over every pair; returns true if anything moved.
func _relax() -> bool:
	var moved: bool = false
	for i: int in _count:
		for j: int in range(i + 1, _count):
			var need: float = _radius[i] + _radius[j]
			var d: Vector2 = _pos[j] - _pos[i]
			var d2: float = d.length_squared()
			if d2 >= need * need:
				continue
			var len: float = sqrt(d2)
			var dir: Vector2
			if len > SAME_POINT_EPSILON:
				dir = d / len
			else:
				dir = Vector2.from_angle(float(i * PAIR_SPREAD_A + j * PAIR_SPREAD_B) * GOLDEN_ANGLE)
			var wi: float = _inv_mass[i]
			var wj: float = _inv_mass[j]
			if wi + wj <= 0.0:
				wi = 1.0
				wj = 1.0
			var corr: Vector2 = dir * ((need - len) / (wi + wj))
			_pos[i] = _clamp(i, _pos[i] - corr * wi)
			_pos[j] = _clamp(j, _pos[j] + corr * wj)
			moved = true
	return moved


## Keeps body `i` inside the bounds (minus its radius), or no further out than it started.
func _clamp(i: int, p: Vector2) -> Vector2:
	if bounds_half.x == INF:
		return p
	var o: Vector2 = _orig[i]
	var hx: float = bounds_half.x - _radius[i]
	var hz: float = bounds_half.y - _radius[i]
	var lo_x: float = minf(bounds_center.x - hx, o.x)
	var hi_x: float = maxf(bounds_center.x + hx, o.x)
	var lo_z: float = minf(bounds_center.y - hz, o.y)
	var hi_z: float = maxf(bounds_center.y + hz, o.y)
	return Vector2(clampf(p.x, lo_x, hi_x), clampf(p.y, lo_z, hi_z))
