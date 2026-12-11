class_name ReflexoTerrain
extends Node3D
## D-085 (replaces the ramps/plateau and the "terrain changing per round" of the D-079): the
## Reflexo floor is a road running in one fixed direction (ROAD_DIRECTION, speed per elo).
## Elements (hole, wet floor, sticky floor, barrier, ramp) are born at the horizon
## (s = -spawn_distance), ride the road toward the heroine and end past the near edge; seeing
## them come is the warning (D-055). The heroine is never dragged: only her commands (and a
## barrier pushing her) move her. Ramps launch her in a jump; in the air she ignores the
## ground elements. The blockers (holes, barriers) always leave a free corridor across the
## road. Child "TerrenoDinamico" of the mode; numbers and materials in
## res://data/terreno_reflexo.tres. Pooled nodes, no allocation per frame (D-002).
## Axes: s = along (point . direction), c = across (point . (-dir.z, dir.x)).
## Contract: tests/CONTRATO_terreno_reflexo.md.

const NODE_NAME: String = "TerrenoDinamico"
const ROAD_NODE: String = "Estrada"
const ROAD_UNIFORM: StringName = &"road_offset"
const ROAD_LAG: StringName = &"road_lag"
const TYPE_HOLE: String = "buraco"
const TYPE_WET: String = "molhado"
const TYPE_STICKY: String = "pegajoso"
const TYPE_BARRIER: String = "barreira"
const TYPE_RAMP: String = "rampa"
const TYPES: PackedStringArray = [TYPE_HOLE, TYPE_WET, TYPE_STICKY, TYPE_BARRIER, TYPE_RAMP]
const FLOOR_NORMAL: String = "normal"
const SETTING_AUTO: String = "auto"
const SETTING_MANUAL: String = "manual"
const SETTING_OFF: String = "off"
## Half side of the Reflexo play area (36 x 36 m).
const ARENA_HALF: float = 18.0
## The road runs toward +Z: from the top of the screen down to the camera (the Reflexo camera
## with the road looks along -Z, see reflexo_mode.gd).
const ROAD_DIRECTION: Vector3 = Vector3(0.0, 0.0, 1.0)
## The road mesh goes this far past the spawn / despawn lines (m), and this wide on each
## side past the road edges (shoulders drawn by the same shader).
const ROAD_MARGIN: float = 8.0
const SHOULDER: float = 14.0
## Guard rails along both road edges: offset past the edge, width and height (m).
const RAIL_NODE: String = "Guardas"
const RAIL_OFFSET: float = 0.35
const RAIL_WIDTH: float = 0.3
const RAIL_HEIGHT: float = 0.45
const RAIL_SHADE: Color = Palette.ARENA_CHAO
const RAIL_GLOW_ENERGY: float = 0.7
## Violet like the road edge lines (road.gdshader edge_color).
const RAIL_GLOW: Color = Palette.CRISTAL_ACENTO
## Heights of the layers: road, flat elements, their details, their rims. All under the
## enemy hazard warnings (ReflexoSkill.AREA_HEIGHT = 0.02), which must stay visible on top.
const ROAD_Y: float = 0.004
const FLAT_Y: float = 0.009
const DETAIL_Y: float = 0.012
const RIM_Y: float = 0.015
## Placement at the horizon: random tries, then a scan with this step (m), and the free
## space kept between two elements (m).
const PLACE_TRIES: int = 48
const PLACE_STEP: float = 0.25
const SPAWN_SPACING: float = 0.3
## Extra width kept on top of escape_gap_min when placing a blocker (m).
const GAP_MARGIN: float = 0.05
## Respawn this much past the body radius (m).
const RESPAWN_MARGIN: float = 0.03
## Pool: slots built up front in "auto" (elements alive at once at the fastest schedule + spare).
const SLOT_SPARE: int = 2
const MAX_SLOTS: int = 40
## Collision slack (m).
const TOUCH_EPS: float = 0.0005
## Looks: rim/edge widths (m), hole walls, wet ripples, sticky bubbles, barrier stripes, ramp
## chevrons (fractions of the footprint). Ripples and bubbles stay few and faint: the floor is
## calm, the element itself (color + edge) is what reads.
const RIM_WIDTH: float = 0.14
const EDGE_WIDTH: float = 0.1
const PIT_WALL: float = 0.45
const PIT_GLOW: float = 0.45
const RIPPLES: Array[Vector3] = [
	Vector3(-0.16, -0.1, 0.14), Vector3(0.2, 0.18, 0.1),
]
const RIPPLE_WIDTH: float = 0.012
const RIPPLE_ALPHA: float = 0.18
const RIPPLE_PULSE_HZ: float = 0.5
const GOO_BUBBLES: Array[Vector3] = [
	Vector3(-0.24, -0.2, 0.07), Vector3(0.26, 0.1, 0.08), Vector3(-0.08, 0.26, 0.06),
]
const SEGMENTS: int = 16
const GOO_LIGHTEN: float = 0.1
const EDGE_LIGHTEN: float = 0.5
const EDGE_ENERGY: float = 1.6
const STRIPE_COUNT: int = 5
const STRIPE_SLANT: float = 0.35
const STRIPE_COLOR: Color = Palette.NEUTRO_ESCURO
const BARRIER_GLOW: Color = Palette.CRISTAL_BASE
const BARRIER_GLOW_LIGHTEN: float = 0.4
const BARRIER_GLOW_ENERGY: float = 2.6
const BARRIER_TOP_SHADE: float = 1.0
const BARRIER_SIDE_SHADE: float = 0.78
const BARRIER_LIP: float = 0.07
const RAMP_GLOW_ENERGY: float = 2.4
const RAMP_SLOPE_SHADE: float = 1.0
const RAMP_SIDE_SHADE: float = 0.55
const RAMP_BACK_SHADE: float = 0.4
## Chevrons up the ramp: v (0 front .. 1 top) of each chevron, arm reach (fraction of the
## width), chevron height and thickness (fraction of the slope).
const CHEVRONS: PackedFloat32Array = [0.12, 0.4, 0.68]
const CHEVRON_REACH: float = 0.3
const CHEVRON_RISE: float = 0.16
const CHEVRON_THICK: float = 0.08
const SURFACE_LIFT: float = 0.012
## Shadow disc under the heroine in the air (where she will land): radius on the ground and
## at the apex, opacity.
const SHADOW_NODE: String = "SombraSalto"
const SHADOW_RADIUS: float = 0.55
const SHADOW_RADIUS_HIGH: float = 0.3
const SHADOW_ALPHA: float = 0.5
const SHADOW_RING: Color = Palette.ALCANCE
## Thin, dim ring (fraction of the radius kept inside it; emission under the glow threshold).
const SHADOW_RING_INNER: float = 0.93
const SHADOW_RING_ENERGY: float = 0.6
const GLOW_PULSE_HZ: float = 1.2
const GLOW_PULSE: float = 0.25


## One road element (pooled with its node).
class Patch:
	extends RefCounted
	var id: int = -1
	var type: String = ""
	## Center along / across the road, size across (width) and along (depth).
	var s: float = 0.0
	var c: float = 0.0
	var width: float = 0.0
	var depth: float = 0.0
	var rect: Rect2 = Rect2()
	var node: MeshInstance3D


var _table: TerrenoReflexoTable
var _params: TerrenoReflexoParams
var _setting: String = SETTING_OFF
var _player: Player
var _gate: Callable
var _on_hit: Callable
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bag: Array[String] = []
var _live: Array[Patch] = []
var _free: Array[Patch] = []
var _slots: int = 0
var _next_id: int = 0
var _round: int = 1
var _speed: float = 0.0
var _offset: float = 0.0
var _time: float = 0.0
var _spawn_frames_left: int = 0
## Physics frame of the setup; the first schedule tick counts the frames since then (the mode
## may be added before or during a physics frame: same schedule either way).
var _setup_frame: int = -1
var _dir2: Vector2 = Vector2(ROAD_DIRECTION.x, ROAD_DIRECTION.z)
var _cross2: Vector2 = Vector2(-ROAD_DIRECTION.z, ROAD_DIRECTION.x)
var _basis: Basis = Basis.IDENTITY
var _road: MeshInstance3D
var _road_mat: ShaderMaterial
## Physics interpolation: road advance of the last physics frame (drawn lag, see _process).
var _last_step: float = 0.0
## Shared meshes per type (built at the data footprint) and that footprint (width, depth).
var _meshes: Dictionary = {}
var _dims: Dictionary = {}
var _extra_mats: Array[Material] = []
var _ripple_mat: StandardMaterial3D
var _barrier_glow: StandardMaterial3D
var _ramp_glow: StandardMaterial3D
var _shadow: MeshInstance3D
## Heroine state: ramp under her (-1 = none) and whether she was in the air last frame.
var _ramp_id: int = -1
var _was_air: bool = false


## `gate` () -> bool: the match is running (false = paused / over, nothing moves).
## `on_hit` (id: int, type: String, rect: Rect2, respawn: Vector3): the heroine fell in a hole
## or was crushed by a barrier at the edge, and was put back on the floor.
## `speed_override` >= 0 replaces the road speed of the elo.
func setup(player: Player, setting: String, elo: String, seed_value: int, speed_override: float,
		gate: Callable, on_hit: Callable) -> void:
	name = NODE_NAME
	_player = player
	_gate = gate
	_on_hit = on_hit
	_setting = setting if setting in [SETTING_AUTO, SETTING_MANUAL] else SETTING_OFF
	_table = TerrenoReflexoTable.load_table()
	_params = TerrenoReflexoTable.params_in(_table, elo)
	if _table == null or _params == null:
		_setting = SETTING_OFF
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	set_physics_process(_setting != SETTING_OFF)
	if _setting == SETTING_OFF:
		return
	_speed = speed_override if speed_override >= 0.0 else _params.road_speed
	var x_axis: Vector3 = Vector3.UP.cross(ROAD_DIRECTION).normalized()
	_basis = Basis(x_axis, Vector3.UP, ROAD_DIRECTION)
	_dims = {
		TYPE_HOLE: Vector2(_table.hole_size, _table.hole_size),
		TYPE_WET: Vector2(_table.wet_size, _table.wet_size),
		TYPE_STICKY: Vector2(_table.sticky_size, _table.sticky_size),
		TYPE_BARRIER: Vector2(_table.barrier_width, _table.barrier_depth),
		TYPE_RAMP: Vector2(_table.ramp_width, _table.ramp_length),
	}
	_build_road()
	_build_shared()
	_spawn_frames_left = _frames(_table.first_spawn_seconds)
	_setup_frame = Engine.get_physics_frames()
	if _setting == SETTING_AUTO:
		for i: int in _auto_slots():
			_free.append(_new_slot())


func get_setting() -> String:
	return _setting


func get_road_offset() -> float:
	return _offset


func get_road_speed() -> float:
	return _speed


func get_road_direction() -> Vector3:
	return ROAD_DIRECTION


## Materials shown during the match (prewarm list of the mode).
func shared_materials() -> Array:
	var out: Array = []
	if _setting == SETTING_OFF:
		return out
	out.append_array([_road_mat, _table.wet_material, _table.sticky_material, _table.hole_material,
		_table.hole_rim_material, _table.barrier_material, _table.ramp_material])
	out.append_array(_extra_mats)
	return out


# --- API --------------------------------------------------------------------------

## An element of `type` centered at `center` (y ignored), live now and riding the road.
## `size` > 0: side of the squares or width across of barrier/ramp. -1 with "off" or an
## unknown type.
func add(type: String, center: Vector3, size: float = -1.0) -> int:
	if _setting == SETTING_OFF or not TYPES.has(type):
		return -1
	var d: Vector2 = _dims[type]
	var width: float = d.x
	var depth: float = d.y
	if size > 0.0:
		width = size
		if type != TYPE_BARRIER and type != TYPE_RAMP:
			depth = size
	var p2: Vector2 = Vector2(center.x, center.z)
	return _spawn_at(type, p2.dot(_dir2), p2.dot(_cross2), width, depth)


## Round `r` started (D-068): the "auto" schedule speeds up.
func on_round(r: int) -> void:
	_round = r


func patches() -> Array:
	var out: Array = []
	for p: Patch in _live:
		out.append({"id": p.id, "type": p.type, "rect": p.rect, "node": p.node})
	return out


func floor_type(x: float, z: float) -> String:
	var found: String = FLOOR_NORMAL
	var rank: int = 0
	for p: Patch in _live:
		if not _inside(p.rect, x, z):
			continue
		var r: int = _floor_rank(p.type)
		if r > rank:
			rank = r
			found = p.type
	return found


func ground_height(x: float, z: float) -> float:
	var h: float = 0.0
	if _table == null:
		return h
	var s: float = Vector2(x, z).dot(_dir2)
	for p: Patch in _live:
		if p.type != TYPE_RAMP or not _inside(p.rect, x, z):
			continue
		var front: float = p.s + p.depth * 0.5
		h = maxf(h, clampf((front - s) / maxf(p.depth, 0.001), 0.0, 1.0) * _table.ramp_height)
	return h


func is_walkable(x: float, z: float) -> bool:
	if absf(x) >= ARENA_HALF or absf(z) >= ARENA_HALF:
		return false
	return not _blocked_at(x, z, 0.0)


# --- per frame -----------------------------------------------------------------------

## Bug "estrada travada": the elements move on physics frames and are drawn interpolated
## (physics_interpolation), one physics frame behind. road_offset stays the physics value
## (contract); the per-instance road_lag puts the drawn pattern where the elements are drawn.
func _process(_delta: float) -> void:
	if _road == null:
		return
	var lag: float = 0.0
	if get_tree().physics_interpolation:
		lag = _last_step * (1.0 - Engine.get_physics_interpolation_fraction())
	_road.set_instance_shader_parameter(ROAD_LAG, lag)


func _physics_process(delta: float) -> void:
	_last_step = 0.0
	if _gate.is_valid() and not bool(_gate.call()):
		return
	_time += delta
	var step: float = _speed * delta
	_offset += step
	_last_step = step
	_road_mat.set_shader_parameter(ROAD_UNIFORM, fposmod(_offset, _table.road_tile_length))
	_ripple_mat.albedo_color.a = RIPPLE_ALPHA * (0.75 + 0.25 * sin(_time * TAU * RIPPLE_PULSE_HZ))
	var pulse: float = 1.0 + GLOW_PULSE * sin(_time * TAU * GLOW_PULSE_HZ)
	_barrier_glow.emission_energy_multiplier = BARRIER_GLOW_ENERGY * pulse
	_ramp_glow.emission_energy_multiplier = RAMP_GLOW_ENERGY * pulse
	_unblock_player()
	var shift: Vector2 = _dir2 * step
	var shift3: Vector3 = ROAD_DIRECTION * step
	var i: int = _live.size() - 1
	while i >= 0:
		var p: Patch = _live[i]
		p.s += step
		p.rect.position += shift
		p.node.position += shift3
		if p.s - p.depth * 0.5 > _table.despawn_distance:
			_end(i)
		i -= 1
	if _setting == SETTING_AUTO:
		if _setup_frame >= 0:
			_spawn_frames_left -= Engine.get_physics_frames() - _setup_frame
			_setup_frame = -1
		else:
			_spawn_frames_left -= 1
		if _spawn_frames_left <= 0:
			_spawn_auto()
			_spawn_frames_left += _frames(_interval(_round))
	_update_player()


## The heroine after she moved this frame (she is processed before us) and the road moved.
func _update_player() -> void:
	if _player == null:
		return
	var air: bool = _player.is_airborne()
	if _was_air and not air:
		_landed()
	_was_air = air
	_shadow.visible = air
	if air:
		_ramp_id = -1
		_player.floor_speed_factor = 1.0
		_player.floor_inertia = 0.0
		var pos_air: Vector3 = _player.global_position
		var k: float = clampf(pos_air.y / maxf(_table.jump_apex, 0.01), 0.0, 1.0)
		var r: float = lerpf(SHADOW_RADIUS, SHADOW_RADIUS_HIGH, k)
		_shadow.position = Vector3(pos_air.x, RIM_Y, pos_air.z)
		_shadow.scale = Vector3(r, 1.0, r)
		return
	_road_push()
	var pos: Vector3 = _player.global_position
	if floor_type(pos.x, pos.z) == TYPE_HOLE:
		_fall(pos)
		pos = _player.global_position
	var ramp: Patch = _ramp_at(pos.x, pos.z)
	if ramp != null:
		_ramp_id = ramp.id
		_player.global_position.y = ground_height(pos.x, pos.z)
	elif _ramp_id >= 0:
		_left_ramp(pos)
	else:
		_player.global_position.y = 0.0
	var kind: String = floor_type(pos.x, pos.z)
	_player.floor_speed_factor = _table.sticky_factor if kind == TYPE_STICKY else 1.0
	_player.floor_inertia = _table.wet_inertia if kind == TYPE_WET else 0.0


# --- heroine on the road -------------------------------------------------------------

## She walked into a barrier (before the road moves): out by the shortest way.
func _unblock_player() -> void:
	if _player == null or _player.is_airborne():
		return
	var body: float = Player.BODY_RADIUS
	for p: Patch in _live:
		if p.type != TYPE_BARRIER:
			continue
		var pos: Vector3 = _player.global_position
		var p2: Vector2 = Vector2(pos.x, pos.z)
		if _rect_dist(p2, p.rect) >= body - TOUCH_EPS:
			continue
		var out: Vector2 = _push_out(p2, p.rect, body)
		_player.global_position = Vector3(out.x, pos.y, out.y)


## The road brought a barrier onto her: pushed along the road to its front; crushed against
## the near edge of the play area = one hit, put beside the barrier.
func _road_push() -> void:
	var body: float = Player.BODY_RADIUS
	for p: Patch in _live:
		if p.type != TYPE_BARRIER:
			continue
		var pos: Vector3 = _player.global_position
		var p2: Vector2 = Vector2(pos.x, pos.z)
		if _rect_dist(p2, p.rect) >= body - TOUCH_EPS:
			continue
		var s_new: float = p.s + p.depth * 0.5 + body
		if s_new > ARENA_HALF - body:
			_crushed(p, pos)
			continue
		var c: float = p2.dot(_cross2)
		var to: Vector2 = _dir2 * s_new + _cross2 * c
		_player.global_position = Vector3(to.x, pos.y, to.y)


func _crushed(p: Patch, pos: Vector3) -> void:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	var body: float = Player.BODY_RADIUS
	var off: float = body + RESPAWN_MARGIN
	var lim: float = ARENA_HALF - off
	var s: float = minf(p2.dot(_dir2), lim)
	var best: Vector2 = Vector2.INF
	var best_d: float = INF
	for side: float in [p.c - p.width * 0.5 - off, p.c + p.width * 0.5 + off]:
		var q: Vector2 = _dir2 * s + _cross2 * side
		if not _respawn_ok(q):
			continue
		var d: float = q.distance_to(p2)
		if d < best_d:
			best_d = d
			best = q
	if best == Vector2.INF:
		best = Vector2(clampf(p2.x, -lim, lim), clampf(p2.y, -lim, lim))
	_put_back(p, Vector3(best.x, 0.0, best.y))


## She is in a hole: back to the nearest walkable point at >= body radius from it that is
## not in its way (its sides or behind it), stopped; one hit.
func _fall(pos: Vector3) -> void:
	var hole: Patch = null
	for p: Patch in _live:
		if p.type == TYPE_HOLE and _inside(p.rect, pos.x, pos.z):
			hole = p
			break
	if hole == null:
		return
	var p2: Vector2 = Vector2(pos.x, pos.z)
	var s: float = p2.dot(_dir2)
	var c: float = p2.dot(_cross2)
	var off: float = Player.BODY_RADIUS + RESPAWN_MARGIN
	var lim: float = ARENA_HALF - off
	var best: Vector2 = Vector2.INF
	var best_d: float = INF
	for k: int in 3:
		var qs: float = s
		var qc: float = c
		match k:
			0: qc = hole.c - hole.width * 0.5 - off
			1: qc = hole.c + hole.width * 0.5 + off
			2: qs = hole.s - hole.depth * 0.5 - off
		var q: Vector2 = _dir2 * qs + _cross2 * qc
		if not _respawn_ok(q):
			continue
		var d: float = q.distance_to(p2)
		if d < best_d:
			best_d = d
			best = q
	if best == Vector2.INF:
		best = Vector2(clampf(p2.x, -lim, lim), clampf(p2.y, -lim, lim))
	_put_back(hole, Vector3(best.x, 0.0, best.y))


func _put_back(p: Patch, spot: Vector3) -> void:
	_player.halt()
	_player.global_position = spot
	_player.reset_physics_interpolation()
	_ramp_id = -1
	if _on_hit.is_valid():
		_on_hit.call(p.id, p.type, p.rect, spot)


func _respawn_ok(q: Vector2) -> bool:
	var lim: float = ARENA_HALF - Player.BODY_RADIUS
	if absf(q.x) > lim or absf(q.y) > lim:
		return false
	return not _blocked_at(q.x, q.y, Player.BODY_RADIUS)


## Her center left the ramp she was on: over the top or a side = jump; off the front = no.
func _left_ramp(pos: Vector3) -> void:
	var ramp: Patch = _find(_ramp_id)
	_ramp_id = -1
	var s: float = Vector2(pos.x, pos.z).dot(_dir2)
	if ramp == null or s > ramp.s + ramp.depth * 0.5:
		_player.global_position.y = 0.0
		return
	_player.jump(_table.jump_seconds, _table.jump_apex, _table.air_control)
	_was_air = true
	Log.event("reflexo", "jump", {"id": ramp.id, "pos": [pos.x, pos.z], "seconds": _table.jump_seconds})


func _landed() -> void:
	var pos: Vector3 = _player.global_position
	Log.event("reflexo", "land", {"pos": [pos.x, pos.z], "floor": floor_type(pos.x, pos.z)})


func _ramp_at(x: float, z: float) -> Patch:
	for p: Patch in _live:
		if p.type == TYPE_RAMP and _inside(p.rect, x, z):
			return p
	return null


func _find(id: int) -> Patch:
	for p: Patch in _live:
		if p.id == id:
			return p
	return null


func _blocked_at(x: float, z: float, pad: float) -> bool:
	for p: Patch in _live:
		if (p.type == TYPE_HOLE or p.type == TYPE_BARRIER) and _inside(p.rect.grow(pad), x, z):
			return true
	return false


# --- schedule and placement ----------------------------------------------------------

func _interval(r: int) -> float:
	return maxf(_params.spawn_interval * pow(_table.turn_interval_factor, float(r - 1)), _table.min_spawn_interval)


func _spawn_auto() -> void:
	if _bag.is_empty():
		for t: String in _params.types:
			if TYPES.has(t):
				_bag.append(t)
		for i: int in range(_bag.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var tmp: String = _bag[i]
			_bag[i] = _bag[j]
			_bag[j] = tmp
	if _bag.is_empty():
		return
	var type: String = _bag.pop_back()
	var d: Vector2 = _dims[type]
	var s: float = -_table.spawn_distance
	_spawn_at(type, s, _pick_across(type, s, d.x, d.y), d.x, d.y)


## Across position of a new element at `s`: inside the road, not touching a live element, and
## (blockers) leaving the free corridor. Random tries, then a scan; never fails to answer.
func _pick_across(type: String, s: float, width: float, depth: float) -> float:
	var lim: float = maxf(ARENA_HALF - width * 0.5, 0.0)
	for i: int in PLACE_TRIES:
		var c: float = _rng.randf_range(-lim, lim)
		if _place_ok(type, s, c, width, depth, true):
			return c
	var n: int = floori(2.0 * lim / PLACE_STEP) + 1
	var start: int = _rng.randi_range(0, maxi(n - 1, 0))
	for strict: bool in [true, false]:
		for k: int in n:
			var c: float = -lim + PLACE_STEP * float((start + k) % n)
			if _place_ok(type, s, c, width, depth, strict):
				return c
	return _rng.randf_range(-lim, lim)


## `strict`: also no element touching (the corridor rule is always kept).
func _place_ok(type: String, s: float, c: float, width: float, depth: float, strict: bool) -> bool:
	var r: Rect2 = _rect(s, c, width, depth)
	if strict:
		var grown: Rect2 = r.grow(SPAWN_SPACING)
		for p: Patch in _live:
			if grown.intersects(p.rect, true):
				return false
	if type != TYPE_HOLE and type != TYPE_BARRIER:
		return true
	return _widest_gap(c - width * 0.5, c + width * 0.5) >= _table.escape_gap_min + GAP_MARGIN


## Widest free interval across the road for the player center, with the live blockers and
## one more blocker [extra_lo, extra_hi], each grown by the body radius (no allocation).
func _widest_gap(extra_lo: float, extra_hi: float) -> float:
	var body: float = Player.BODY_RADIUS
	var lo: float = -ARENA_HALF + body
	var hi: float = ARENA_HALF - body
	var best: float = 0.0
	var n: int = _live.size()
	## Candidate gap starts: the low end and every blocker's high end (index n = extra).
	for k: int in n + 2:
		var x0: float = lo
		if k <= n:
			var a: Vector2 = _blocker_span(k, extra_lo, extra_hi, body)
			if a == Vector2.INF:
				continue
			x0 = a.y
		if x0 >= hi:
			continue
		var next: float = hi
		var covered: bool = false
		for j: int in n + 1:
			var b: Vector2 = _blocker_span(j, extra_lo, extra_hi, body)
			if b == Vector2.INF:
				continue
			if b.x < x0 and b.y > x0:
				covered = true
				break
			if b.x >= x0:
				next = minf(next, b.x)
		if not covered:
			best = maxf(best, maxf(next, x0) - x0)
	return best


## Span across (grown by `body`) of blocker `k` (k < live count: a live element, k == count:
## the extra one); INF for a live element that is not a blocker.
func _blocker_span(k: int, extra_lo: float, extra_hi: float, body: float) -> Vector2:
	if k >= _live.size():
		return Vector2(extra_lo - body, extra_hi + body)
	var p: Patch = _live[k]
	if p.type != TYPE_HOLE and p.type != TYPE_BARRIER:
		return Vector2.INF
	return Vector2(p.c - p.width * 0.5 - body, p.c + p.width * 0.5 + body)


func _spawn_at(type: String, s: float, c: float, width: float, depth: float) -> int:
	var p: Patch = _take_slot()
	p.id = _next_id
	_next_id += 1
	p.type = type
	p.s = s
	p.c = c
	p.width = width
	p.depth = depth
	p.rect = _rect(s, c, width, depth)
	var dims: Vector2 = _dims[type]
	var center: Vector2 = p.rect.get_center()
	p.node.mesh = _meshes[type]
	p.node.transform = Transform3D(_basis.scaled_local(Vector3(width / dims.x, 1.0, depth / dims.y)),
		Vector3(center.x, 0.0, center.y))
	p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if type == TYPE_BARRIER or type == TYPE_RAMP \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.node.visible = true
	p.node.reset_physics_interpolation()
	_live.append(p)
	Log.event("reflexo", "terrain_spawn", {"id": p.id, "type": type, "rect": _rect_arr(p.rect), "round": _round})
	return p.id


func _end(index: int) -> void:
	var p: Patch = _live[index]
	Log.event("reflexo", "terrain_end", {"id": p.id, "type": p.type})
	if p.id == _ramp_id:
		_ramp_id = -1
	_live.remove_at(index)
	p.node.visible = false
	_free.append(p)


func _rect(s: float, c: float, width: float, depth: float) -> Rect2:
	var center: Vector2 = _dir2 * s + _cross2 * c
	var ext: Vector2 = Vector2(absf(_dir2.x) * depth + absf(_cross2.x) * width,
		absf(_dir2.y) * depth + absf(_cross2.y) * width)
	return Rect2(center - ext * 0.5, ext)


func _frames(seconds: float) -> int:
	return maxi(ceili(seconds * float(Engine.physics_ticks_per_second) - 0.0001), 1)


## Elements alive at once at the fastest schedule (+ spare), capped.
func _auto_slots() -> int:
	var depth: float = 0.0
	for t: String in _dims:
		depth = maxf(depth, (_dims[t] as Vector2).y)
	if _speed <= 0.0:
		return MAX_SLOTS
	var travel: float = (_table.spawn_distance + _table.despawn_distance + depth) / _speed
	return clampi(ceili(travel / maxf(_table.min_spawn_interval, 0.05)) + SLOT_SPARE, 1, MAX_SLOTS)


# --- pool, road and meshes ---------------------------------------------------------

func _take_slot() -> Patch:
	if _free.is_empty():
		return _new_slot()
	return _free.pop_back()


func _new_slot() -> Patch:
	var p: Patch = Patch.new()
	p.node = MeshInstance3D.new()
	p.node.name = "Elemento%d" % _slots
	_slots += 1
	p.node.visible = false
	add_child(p.node)
	return p


func _build_road() -> void:
	_road_mat = _table.road_material.duplicate() as ShaderMaterial
	_road_mat.set_shader_parameter(&"tile_length", _table.road_tile_length)
	_road_mat.set_shader_parameter(&"half_width", ARENA_HALF)
	_road_mat.set_shader_parameter(&"arena_half", ARENA_HALF)
	var length: float = 2.0 * (maxf(_table.spawn_distance, _table.despawn_distance) + ROAD_MARGIN)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(2.0 * (ARENA_HALF + SHOULDER), length)
	_road = MeshInstance3D.new()
	_road.name = ROAD_NODE
	_road.mesh = plane
	_road.material_override = _road_mat
	_road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_road.transform = Transform3D(_basis, Vector3(0.0, ROAD_Y, 0.0))
	add_child(_road)
	## Guard rails: dark low walls with a glowing top along both edges, the whole road long.
	var rails: ArrayMesh = ArrayMesh.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gst: SurfaceTool = SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz: float = length * 0.5
	for side: float in [-1.0, 1.0]:
		var x0: float = side * (ARENA_HALF + RAIL_OFFSET)
		var x1: float = side * (ARENA_HALF + RAIL_OFFSET + RAIL_WIDTH)
		_box(st, Vector3(minf(x0, x1), 0.0, -hz), Vector3(maxf(x0, x1), RAIL_HEIGHT, hz), 1.0, 0.7)
		_box(gst, Vector3(minf(x0, x1) - 0.02, RAIL_HEIGHT, -hz), Vector3(maxf(x0, x1) + 0.02, RAIL_HEIGHT + 0.06, hz), 1.0, 1.0)
	st.commit(rails)
	var rail_mat: StandardMaterial3D = StandardMaterial3D.new()
	rail_mat.vertex_color_use_as_albedo = true
	rail_mat.albedo_color = RAIL_SHADE
	rail_mat.metallic = 0.6
	rail_mat.roughness = 0.35
	rails.surface_set_material(0, rail_mat)
	gst.commit(rails)
	var rail_glow: StandardMaterial3D = _glow(RAIL_GLOW, RAIL_GLOW_ENERGY)
	rails.surface_set_material(1, rail_glow)
	_shadow = MeshInstance3D.new()
	_shadow.name = SHADOW_NODE
	_shadow.mesh = _disc()
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.visible = false
	add_child(_shadow)
	var rail_mi: MeshInstance3D = MeshInstance3D.new()
	rail_mi.name = RAIL_NODE
	rail_mi.mesh = rails
	rail_mi.transform = Transform3D(_basis, Vector3.ZERO)
	add_child(rail_mi)
	_extra_mats.append(rail_mat)
	_extra_mats.append(rail_glow)


func _build_shared() -> void:
	var t: TerrenoReflexoTable = _table
	_ripple_mat = _tint(t.wet_material.emission.lerp(Color.WHITE, EDGE_LIGHTEN), RIPPLE_ALPHA)
	var pit_mat: StandardMaterial3D = StandardMaterial3D.new()
	pit_mat.vertex_color_use_as_albedo = true
	pit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pit_mat.render_priority = -1
	var goo_mat: StandardMaterial3D = t.sticky_material.duplicate() as StandardMaterial3D
	goo_mat.albedo_color = t.sticky_material.albedo_color.lightened(GOO_LIGHTEN)
	goo_mat.roughness = 0.25
	var wet_edge: StandardMaterial3D = _glow(t.wet_material.emission.lerp(Color.WHITE, EDGE_LIGHTEN), EDGE_ENERGY)
	var sticky_edge: StandardMaterial3D = _glow(t.sticky_material.emission.lerp(Color.WHITE, EDGE_LIGHTEN), EDGE_ENERGY)
	var stripe_mat: StandardMaterial3D = StandardMaterial3D.new()
	stripe_mat.albedo_color = STRIPE_COLOR
	stripe_mat.roughness = 0.6
	stripe_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_barrier_glow = _glow(BARRIER_GLOW.lightened(BARRIER_GLOW_LIGHTEN), BARRIER_GLOW_ENERGY)
	_ramp_glow = _glow(Palette.ALCANCE, RAMP_GLOW_ENERGY)
	_extra_mats.append_array([_ripple_mat, pit_mat, goo_mat, wet_edge, sticky_edge, stripe_mat, _barrier_glow, _ramp_glow])
	var hole: Vector2 = _dims[TYPE_HOLE]
	_meshes[TYPE_HOLE] = _flat_mesh(hole, t.hole_material, [
		[_pit_walls(hole, t.hole_rim_material.emission * PIT_GLOW, t.hole_material.albedo_color), pit_mat],
		[_frame(hole, RIM_WIDTH, RIM_Y), t.hole_rim_material],
	])
	var wet: Vector2 = _dims[TYPE_WET]
	_meshes[TYPE_WET] = _flat_mesh(wet, t.wet_material, [
		[_rings(wet), _ripple_mat], [_frame(wet, EDGE_WIDTH, RIM_Y), wet_edge],
	])
	var sticky: Vector2 = _dims[TYPE_STICKY]
	_meshes[TYPE_STICKY] = _flat_mesh(sticky, t.sticky_material, [
		[_bubbles(sticky), goo_mat], [_frame(sticky, EDGE_WIDTH, RIM_Y), sticky_edge],
	])
	_meshes[TYPE_BARRIER] = _barrier_mesh(_dims[TYPE_BARRIER], t.barrier_height, t.barrier_material, stripe_mat, _barrier_glow)
	_meshes[TYPE_RAMP] = _ramp_mesh(_dims[TYPE_RAMP], t.ramp_height, t.ramp_material, _ramp_glow)


## Unit shadow disc (dark, soft edge) with a thin glowing ring: where the jump lands.
func _disc() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid: Color = Palette.NEUTRO_ESCURO
	mid.a = SHADOW_ALPHA
	var rim: Color = Palette.NEUTRO_ESCURO
	rim.a = 0.0
	for i: int in SEGMENTS * 2:
		var a0: float = TAU * float(i) / float(SEGMENTS * 2)
		var a1: float = TAU * float(i + 1) / float(SEGMENTS * 2)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		_tri_c(st, Vector3.ZERO, mid, d0 * 0.7, mid, d1 * 0.7, mid, Vector3.UP)
		_tri_c(st, d0 * 0.7, mid, d0, rim, d1, rim, Vector3.UP)
		_tri_c(st, d0 * 0.7, mid, d1, rim, d1 * 0.7, mid, Vector3.UP)
	st.commit(mesh)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = -1
	mesh.surface_set_material(0, mat)
	var gst: SurfaceTool = SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	gst.set_color(Color.WHITE)
	for i: int in SEGMENTS * 2:
		var a0: float = TAU * float(i) / float(SEGMENTS * 2)
		var a1: float = TAU * float(i + 1) / float(SEGMENTS * 2)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		_quad(gst, d0, d1, d1 * SHADOW_RING_INNER, d0 * SHADOW_RING_INNER, Vector3.UP)
	gst.commit(mesh)
	var ring: StandardMaterial3D = _glow(SHADOW_RING, SHADOW_RING_ENERGY)
	mesh.surface_set_material(1, ring)
	_extra_mats.append(mat)
	_extra_mats.append(ring)
	return mesh


## Flat element: the body plane (material `mat`) plus [vertex arrays, material] layers.
static func _flat_mesh(size: Vector2, mat: Material, layers: Array) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var hx: float = size.x * 0.5
	var hz: float = size.y * 0.5
	_quad(st, Vector3(-hx, FLAT_Y, -hz), Vector3(hx, FLAT_Y, -hz), Vector3(hx, FLAT_Y, hz), Vector3(-hx, FLAT_Y, hz), Vector3.UP)
	st.commit(mesh)
	mesh.surface_set_material(0, mat)
	for layer: Array in layers:
		var lst: SurfaceTool = layer[0] as SurfaceTool
		lst.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, layer[1] as Material)
	return mesh


## Square frame of width `w` inside the footprint, at height `y`.
static func _frame(size: Vector2, w: float, y: float) -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var ox: float = size.x * 0.5
	var oz: float = size.y * 0.5
	var ix: float = ox - w
	var iz: float = oz - w
	var outer: Array[Vector3] = [Vector3(-ox, y, -oz), Vector3(ox, y, -oz), Vector3(ox, y, oz), Vector3(-ox, y, oz)]
	var inner: Array[Vector3] = [Vector3(-ix, y, -iz), Vector3(ix, y, -iz), Vector3(ix, y, iz), Vector3(-ix, y, iz)]
	for k: int in 4:
		var n: int = (k + 1) % 4
		_quad(st, outer[k], outer[n], inner[n], inner[k], Vector3.UP)
	return st


## Hole walls: a band from the rim (color `edge`) fading to the dark bottom, fake depth.
static func _pit_walls(size: Vector2, edge: Color, deep: Color) -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var ox: float = size.x * 0.5
	var oz: float = size.y * 0.5
	var w: float = minf(PIT_WALL, minf(ox, oz) * 0.5)
	var ix: float = ox - w
	var iz: float = oz - w
	var y: float = DETAIL_Y
	var outer: Array[Vector3] = [Vector3(-ox, y, -oz), Vector3(ox, y, -oz), Vector3(ox, y, oz), Vector3(-ox, y, oz)]
	var inner: Array[Vector3] = [Vector3(-ix, y, -iz), Vector3(ix, y, -iz), Vector3(ix, y, iz), Vector3(-ix, y, iz)]
	var lit: Color = edge
	lit.a = 1.0
	var dark: Color = deep
	dark.a = 0.0
	for k: int in 4:
		var n: int = (k + 1) % 4
		_tri_c(st, outer[k], lit, outer[n], lit, inner[n], dark, Vector3.UP)
		_tri_c(st, outer[k], lit, inner[n], dark, inner[k], dark, Vector3.UP)
	return st


## Wet floor ripple rings.
static func _rings(size: Vector2) -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var k: float = minf(size.x, size.y)
	for r: Vector3 in RIPPLES:
		var c: Vector3 = Vector3(r.x * size.x, DETAIL_Y, r.y * size.y)
		for i: int in SEGMENTS * 2:
			var a0: float = TAU * float(i) / float(SEGMENTS * 2)
			var a1: float = TAU * float(i + 1) / float(SEGMENTS * 2)
			var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0)) * k
			var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1)) * k
			_quad(st, c + d0 * (r.z + RIPPLE_WIDTH), c + d1 * (r.z + RIPPLE_WIDTH), c + d1 * r.z, c + d0 * r.z, Vector3.UP)
	return st


## Sticky floor goo bubbles (flat discs).
static func _bubbles(size: Vector2) -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var k: float = minf(size.x, size.y)
	for b: Vector3 in GOO_BUBBLES:
		var c: Vector3 = Vector3(b.x * size.x, DETAIL_Y, b.y * size.y)
		for i: int in SEGMENTS:
			var a0: float = TAU * float(i) / float(SEGMENTS)
			var a1: float = TAU * float(i + 1) / float(SEGMENTS)
			_tri(st, c, c + Vector3(cos(a0), 0.0, sin(a0)) * b.z * k, c + Vector3(cos(a1), 0.0, sin(a1)) * b.z * k, Vector3.UP)
	return st


## Barrier: a solid block (barrier_material, shaded per face), dark hazard stripes on the
## faces along the road and a glowing lip on the top edges.
static func _barrier_mesh(size: Vector2, height: float, mat: Material, stripe: Material, glow: Material) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var hx: float = size.x * 0.5
	var hz: float = size.y * 0.5
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(-hx, 0.0, -hz), Vector3(hx, height, hz), BARRIER_TOP_SHADE, BARRIER_SIDE_SHADE)
	st.commit(mesh)
	mesh.surface_set_material(0, mat)
	## Stripes: slanted bands on the front (+z) and back (-z) faces.
	var sst: SurfaceTool = SurfaceTool.new()
	sst.begin(Mesh.PRIMITIVE_TRIANGLES)
	sst.set_color(Color.WHITE)
	var band: float = size.x / float(STRIPE_COUNT * 2)
	var y0: float = height * 0.12
	var y1: float = height * 0.82
	var slant: float = (y1 - y0) * STRIPE_SLANT
	for face: float in [1.0, -1.0]:
		var z: float = (hz + 0.004) * face
		for i: int in STRIPE_COUNT:
			var x0: float = -hx + band * (2.0 * float(i) + 0.5)
			var a: Vector3 = Vector3(clampf(x0, -hx, hx), y0, z)
			var b: Vector3 = Vector3(clampf(x0 + band, -hx, hx), y0, z)
			var c: Vector3 = Vector3(clampf(x0 + band + slant, -hx, hx), y1, z)
			var d: Vector3 = Vector3(clampf(x0 + slant, -hx, hx), y1, z)
			_quad(sst, a, b, c, d, Vector3(0.0, 0.0, face))
	sst.commit(mesh)
	mesh.surface_set_material(1, stripe)
	## Glowing lip: a thin bar along both long top edges and a band at the base.
	var gst: SurfaceTool = SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lip: float = BARRIER_LIP
	for face: float in [1.0, -1.0]:
		var z0: float = face * hz
		var z1: float = face * (hz + lip * 0.5)
		_box(gst, Vector3(-hx - lip * 0.5, height - lip, minf(z0, z1) - lip * 0.5),
			Vector3(hx + lip * 0.5, height + lip * 0.5, maxf(z0, z1)), 1.0, 1.0)
	gst.commit(mesh)
	mesh.surface_set_material(2, glow)
	return mesh


## Ramp: a wedge rising from the front (+z, height 0) to the back (-z, `height`), across
## `size.x`, along `size.y`; glowing chevrons up the slope and glowing slope edges.
static func _ramp_mesh(size: Vector2, height: float, mat: Material, glow: Material) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var hx: float = size.x * 0.5
	var hz: float = size.y * 0.5
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fl: Vector3 = Vector3(-hx, 0.0, hz)
	var fr: Vector3 = Vector3(hx, 0.0, hz)
	var bl: Vector3 = Vector3(-hx, 0.0, -hz)
	var br: Vector3 = Vector3(hx, 0.0, -hz)
	var tl: Vector3 = Vector3(-hx, height, -hz)
	var tr: Vector3 = Vector3(hx, height, -hz)
	var slope_n: Vector3 = Vector3(0.0, size.y, height).normalized()
	st.set_color(_gray(RAMP_SLOPE_SHADE))
	_quad(st, fl, fr, tr, tl, slope_n)
	st.set_color(_gray(RAMP_BACK_SHADE))
	_quad(st, bl, br, tr, tl, Vector3(0.0, 0.0, -1.0))
	st.set_color(_gray(RAMP_SIDE_SHADE))
	_tri(st, fl, bl, tl, Vector3.LEFT)
	_tri(st, fr, br, tr, Vector3.RIGHT)
	st.commit(mesh)
	mesh.surface_set_material(0, mat)
	var gst: SurfaceTool = SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	gst.set_color(Color.WHITE)
	var lift: Vector3 = slope_n * SURFACE_LIFT
	## Chevrons pointing up the slope (toward the back).
	for v: float in CHEVRONS:
		for side: float in [-1.0, 1.0]:
			var tip0: Vector2 = Vector2(0.0, v + CHEVRON_RISE)
			var arm0: Vector2 = Vector2(side * CHEVRON_REACH, v)
			var a: Vector3 = _on_slope(arm0, hx, hz, height) + lift
			var b: Vector3 = _on_slope(arm0 + Vector2(0.0, CHEVRON_THICK), hx, hz, height) + lift
			var c: Vector3 = _on_slope(tip0 + Vector2(0.0, CHEVRON_THICK), hx, hz, height) + lift
			var d: Vector3 = _on_slope(tip0, hx, hz, height) + lift
			_quad(gst, a, b, c, d, slope_n)
	## Edges: both sides of the slope and the top lip.
	var e: float = EDGE_WIDTH / maxf(size.x, 0.01)
	for side: float in [-1.0, 1.0]:
		var u0: float = side * 0.5
		var u1: float = side * (0.5 - e)
		_quad(gst, _on_slope(Vector2(u0, 0.0), hx, hz, height) + lift, _on_slope(Vector2(u1, 0.0), hx, hz, height) + lift,
			_on_slope(Vector2(u1, 1.0), hx, hz, height) + lift, _on_slope(Vector2(u0, 1.0), hx, hz, height) + lift, slope_n)
	var lip: float = EDGE_WIDTH * 1.5 / maxf(size.y, 0.01)
	_quad(gst, _on_slope(Vector2(-0.5, 1.0 - lip), hx, hz, height) + lift, _on_slope(Vector2(0.5, 1.0 - lip), hx, hz, height) + lift,
		_on_slope(Vector2(0.5, 1.0), hx, hz, height) + lift, _on_slope(Vector2(-0.5, 1.0), hx, hz, height) + lift, slope_n)
	gst.commit(mesh)
	mesh.surface_set_material(1, glow)
	return mesh


## Point of the ramp slope at (u across in -0.5..0.5 of the width, v 0 front .. 1 top).
static func _on_slope(uv: Vector2, hx: float, hz: float, height: float) -> Vector3:
	return Vector3(uv.x * 2.0 * hx, uv.y * height, hz - uv.y * 2.0 * hz)


## Closed box from `lo` to `hi` (no bottom), top shaded `top`, sides `side` (vertex color).
static func _box(st: SurfaceTool, lo: Vector3, hi: Vector3, top: float, side: float) -> void:
	var t: Color = _gray(top)
	var s: Color = _gray(side)
	st.set_color(t)
	_quad(st, Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3.UP)
	st.set_color(s)
	_quad(st, Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3.BACK)
	_quad(st, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3.FORWARD)
	_quad(st, Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z), Vector3.LEFT)
	_quad(st, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z), Vector3.RIGHT)


## Quad a-b-c-d (a convex loop in either order) facing `n`.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)


## Triangle facing `n` (wound clockwise as seen from that side, Godot's front face).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.add_vertex(a)
	if (b - a).cross(c - a).dot(n) > 0.0:
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(b)
		st.add_vertex(c)


static func _tri_c(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color, n: Vector3) -> void:
	st.set_normal(n)
	st.set_color(ca)
	st.add_vertex(a)
	if (b - a).cross(c - a).dot(n) > 0.0:
		st.set_color(cc)
		st.add_vertex(c)
		st.set_color(cb)
		st.add_vertex(b)
	else:
		st.set_color(cb)
		st.add_vertex(b)
		st.set_color(cc)
		st.add_vertex(c)


## Opaque gray of brightness `k` (vertex shade).
static func _gray(k: float) -> Color:
	return Color.WHITE.darkened(1.0 - clampf(k, 0.0, 1.0))


static func _tint(c: Color, alpha: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var col: Color = c
	col.a = alpha
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = -1
	return m


static func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var col: Color = c
	col.a = 1.0
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Floor priority under a point: hole > barrier > ramp > sticky > wet.
static func _floor_rank(type: String) -> int:
	match type:
		TYPE_HOLE:
			return 5
		TYPE_BARRIER:
			return 4
		TYPE_RAMP:
			return 3
		TYPE_STICKY:
			return 2
		TYPE_WET:
			return 1
	return 0


## Point `p` moved out of `r` grown by `body` by the shortest way.
static func _push_out(p: Vector2, r: Rect2, body: float) -> Vector2:
	var q: Vector2 = Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	if q != p:
		return q + (p - q).normalized() * body
	var left: float = p.x - r.position.x
	var right: float = r.end.x - p.x
	var top: float = p.y - r.position.y
	var bottom: float = r.end.y - p.y
	var m: float = minf(minf(left, right), minf(top, bottom))
	if m == left:
		return Vector2(r.position.x - body, p.y)
	if m == right:
		return Vector2(r.end.x + body, p.y)
	if m == top:
		return Vector2(p.x, r.position.y - body)
	return Vector2(p.x, r.end.y + body)


static func _rect_dist(p: Vector2, r: Rect2) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz: float = maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dz).length()


static func _inside(r: Rect2, x: float, z: float) -> bool:
	return x >= r.position.x and x <= r.end.x and z >= r.position.y and z <= r.end.y


static func _rect_arr(r: Rect2) -> Array:
	return [r.position.x, r.position.y, r.size.x, r.size.y]
