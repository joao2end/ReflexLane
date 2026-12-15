class_name ReflexoTerrain
extends Node3D
## D-085 (replaces the ramps/plateau and the "terrain changing per round" of the D-079): the
## Reflexo floor is a road running in one fixed direction (ROAD_DIRECTION). Elements (hole,
## wet floor, sticky floor, barrier, ramp) are born at the horizon (s = -spawn_distance), ride
## the road toward the heroine and end past the near edge; seeing them come is the warning
## (D-055). The heroine is never dragged: only her commands (and a barrier pushing her) move
## her. Ramps launch her in a jump; in the air she ignores the ground elements.
## D-088: the road starts slow and speeds up every round up to a top speed, and slows down for
## a few seconds after a hit; it has lane_count lanes of lane_width (D-090: centered, guard
## rails at the edges, off the road is not walkable); the "auto" elements come in hand-made
## patterns (res://data/padroes_reflexo.tres) covering whole lanes, one new type at a time,
## each row arriving at the heroine line on the beat of the soundtrack (D-080), rows at least
## one interval (time) apart; a ramp comes right in front of a blocker. busy_lanes() lets the
## automatic hazards avoid the lane of an obstacle arriving at the same moment.
## Child "TerrenoDinamico" of the mode; numbers and materials in
## res://data/terreno_reflexo.tres. Pooled nodes, no allocation per frame (D-002).
## Axes: s = along (point . direction), c = across (point . (-dir.z, dir.x)).
## Contract: tests/CONTRATO_terreno_reflexo.md.

const NODE_NAME: String = "TerrenoDinamico"
const ROAD_NODE: String = "Estrada"
const ROAD_UNIFORM: StringName = &"road_offset"
const LANE_UNIFORM: StringName = &"lane_count"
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
## side past the arena (shoulders drawn by the same shader). D-091: the perspective camera sees
## the road up to near the horizon, so it runs far past the spawn line.
const ROAD_MARGIN: float = 60.0
const SHOULDER: float = 14.0
## Guard rails along both road edges: offset past the edge, width and height (m).
const RAIL_NODE: String = "Guardas"
const RAIL_OFFSET: float = 0.12
const RAIL_WIDTH: float = 0.3
const RAIL_HEIGHT: float = 0.45
## D-104 (estilo B): the rails are low ancient stone curbs (pedra_bloco) with a cyan rune
## strip along their top (agua_base, like the road edge rune lines in road.gdshader).
const RAIL_SHADE: Color = Palette.PEDRA_BLOCO
const RAIL_SIDE_SHADE: float = 0.92
const RAIL_ROUGHNESS: float = 0.88
const RAIL_GLOW_ENERGY: float = 1.4
const RAIL_GLOW: Color = Palette.AGUA_BASE
## Rune strip: this fraction of the rail width, this tall on top of the rail.
const RAIL_RUNE_WIDTH: float = 0.4
const RAIL_RUNE_HEIGHT: float = 0.03
## Heights of the layers: road, flat elements, their details, their rims. All under the
## enemy hazard warnings (ReflexoSkill.AREA_HEIGHT = 0.02), which must stay visible on top.
const ROAD_Y: float = 0.004
const FLAT_Y: float = 0.009
const DETAIL_Y: float = 0.012
const RIM_Y: float = 0.015
## Most lanes of a road (lane masks fit in this many bits).
const MAX_LANES: int = 5
## Chunks of one pattern row at most.
const MAX_ROW_CHUNKS: int = 8
## Free road (m) kept between two rows in the same lane, and between the blockers of two rows
## (more than two body radii: two rows of blockers never make one wall).
const ROW_SPACING: float = 0.3
const WALL_SPACING: float = 1.0
## Rest between two patterns, in intervals (on top of the one interval between rows; 0 = none).
const PATTERN_GAP_ROWS: int = 0
## Normal patterns played between two introductions of a new type.
const NORMALS_BETWEEN_INTROS: int = 1
## The front of a row is placed this much past its exact spot: it crosses the heroine line on
## the planned frame despite float sums.
const ARRIVE_EPS: float = 0.0001
## Seconds of road speed predicted ahead (arrivals on the beat, lanes busy for hazards).
const PREDICT_SECONDS: float = 40.0
## Grid points tried when placing a row in time; frames between failed tries.
const PLAN_MAX_STEPS: int = 400
## Same slack the mode uses on round ends (float sums of the clock).
const ROUND_EPS: float = 0.0001
## Respawn this much past the body radius (m).
const RESPAWN_MARGIN: float = 0.03
## D-109: the barrier stagger push is checked against holes/barriers/road edge every this many m.
const STAGGER_PROBE: float = 0.02
## Points along the D-109 dash carry checked against the barriers that keep coming.
const CARRY_PROBES: int = 4
## Pool: slots built up front in "auto" (rows alive at the slowest road x chunks + spare).
const SLOT_SPARE: int = 2
const MAX_SLOTS: int = 52
## Collision slack (m).
const TOUCH_EPS: float = 0.0005
## D-091: highest point of a ramp (m) she can walk onto from its side; higher = solid wall.
const RAMP_STEP_MAX: float = 0.2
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
const SHADOW_ALPHA: float = 0.85
## D-091: the shadow fades with the height (opacity multiplier at the apex; 1 on the ground)
## and grows back / sharpens as she comes down.
const SHADOW_FADE_HIGH: float = 0.35
const SHADOW_CORE: Color = Color.BLACK
const SHADOW_RING: Color = Palette.ALCANCE
## Thin, dim ring (fraction of the radius kept inside it; emission under the glow threshold).
const SHADOW_RING_INNER: float = 0.88
const SHADOW_RING_ENERGY: float = 0.6
## D-091 landing dust: a soft light ring on the ground that spreads from DUST_RADIUS to
## DUST_RADIUS_END (m) and fades out over DUST_SECONDS.
const DUST_NODE: String = "PoeiraPouso"
const DUST_RADIUS: float = 0.35
const DUST_RADIUS_END: float = 1.4
const DUST_SECONDS: float = 0.35
const DUST_ALPHA: float = 0.55
const DUST_COLOR: Color = Palette.NEUTRO_CLARO
const GLOW_PULSE_HZ: float = 1.2
const GLOW_PULSE: float = 0.25
## D-106 rings floating over the road (the R hook catches them): pooled under RINGS_NODE, one
## glowing cyan hoop node (agua_base, D-104) per ring facing the road, plus one MultiMesh of faint
## marks on the ground under them (placed on every drawn frame under the drawn hoops).
const RINGS_NODE: String = "Argolas"
const RING_MARKS_NODE: String = "Marcas"
const RING_POOL: int = 8
const RING_TUBE: float = 0.09
const RING_GLOW_ENERGY: float = 2.4
const RING_MARK_RADIUS: float = 0.45
const RING_MARK_ALPHA: float = 0.3
## The hoop sways (yaw, rad) and bobs (m) a little so it reads as floating.
const RING_SWAY: float = 0.35
const RING_SWAY_HZ: float = 0.35
const RING_BOB: float = 0.05
const RING_BOB_HZ: float = 0.8
## Free ground (m, on top of the body radius) kept between the spot under a ring and any element.
const RING_CLEAR: float = 0.3
## Two rings never closer than this (m, on the ground).
const RING_SPACING: float = 3.0
## "auto": where a ring is born (m past the spawn line toward the heroine, tried in order), the
## first one (fraction of ring_interval_max after first_spawn_seconds) and the next ones
## (fraction of ring_interval_max after the last; the rest is slack for a busy horizon).
const RING_SPAWN_BACK: PackedFloat32Array = [0.5, 1.25, 2.0, 2.5]
const RING_FIRST_MIN: float = 0.3
const RING_FIRST_MAX: float = 0.55
const RING_GAP_MIN: float = 0.45
const RING_GAP_MAX: float = 0.7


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
	## Lanes it covers (bit i = lane i) and the music time its front crossed the heroine line.
	var lanes: int = 0
	var arrived_t: float = -INF
	## D-109: pattern sequence it came from (-1 = added by hand).
	var seq: int = -1
	## D-113: index in the built track (-1 = not a track element).
	var tidx: int = -1
	var node: MeshInstance3D


## D-106: one floating ring (pooled with its nodes).
class Ring:
	extends RefCounted
	var id: int = -1
	## Along / across the road and height of the center.
	var s: float = 0.0
	var c: float = 0.0
	var y: float = 0.0
	## Index of its mark in the marks MultiMesh.
	var slot: int = 0
	## D-113: index in the built track's rings (-1 = not a track ring).
	var tidx: int = -1
	var node: MeshInstance3D


var _table: TerrenoReflexoTable
var _params: TerrenoReflexoParams
var _setting: String = SETTING_OFF
var _player: Player
var _gate: Callable
var _on_hit: Callable
var _beat: BeatClock
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _live: Array[Patch] = []
var _free: Array[Patch] = []
var _slots: int = 0
var _next_id: int = 0
var _round: int = 1
var _speed: float = 0.0
var _offset: float = 0.0
var _time: float = 0.0
var _dt: float = 1.0 / 60.0
var _dir2: Vector2 = Vector2(ROAD_DIRECTION.x, ROAD_DIRECTION.z)
var _cross2: Vector2 = Vector2(-ROAD_DIRECTION.z, ROAD_DIRECTION.x)
var _basis: Basis = Basis.IDENTITY
var _road: MeshInstance3D
var _road_mat: ShaderMaterial
## Physics interpolation: road advance of the last physics frame (drawn lag, see _on_drawn_frame).
var _last_step: float = 0.0
## Shared meshes per type (built at the data footprint) and that footprint (width, depth).
var _meshes: Dictionary = {}
var _dims: Dictionary = {}
var _extra_mats: Array[Material] = []
var _ripple_mat: StandardMaterial3D
var _barrier_glow: StandardMaterial3D
var _ramp_glow: StandardMaterial3D
var _shadow: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _shadow_ring: StandardMaterial3D
var _dust: MeshInstance3D
var _dust_mat: StandardMaterial3D
var _dust_left: float = 0.0
## D-109: hole she is sinking into (-1 = none), its frames left and the frames of the whole fall.
var _fall_id: int = -1
var _fall_left: int = 0
var _fall_frames: int = 1
var _fall_from: Vector3 = Vector3.ZERO
## Heroine state: ramp under her (-1 = none) and whether she was in the air last frame.
var _ramp_id: int = -1
var _was_air: bool = false
## D-091: her ground position at the end of the last frame (ramp walls only stop her walking in).
var _prev_p2: Vector2 = Vector2.INF
## D-088 lanes: count, width and half width of the road (m).
var _lanes: int = 3
var _lane_w: float = 4.0
var _half_road: float = 6.0
## D-088 speed: fixed speed (scenario key road_speed, >= 0) or -1 = the curve; round timing;
## last hit (music time) and the speed multiplier at that moment; a hit waiting to apply.
var _fixed: float = -1.0
var _round_seconds: float = 0.0
var _rounds_total: int = 0
var _round_start_t: float = 0.0
var _hit_t: float = -INF
var _hit_from: float = 1.0
var _hit_pending: bool = false
## Frame index of the match (music time of frame j = j x dt) and the predicted road
## offset of the next frames (ring: _odo[j % size] for j in [_rf, _ring_end]).
var _rf: int = 0
## Physics frame of the setup (the first tick counts the frames since then; -1 after it).
var _setup_frame: int = -1
var _odo: PackedFloat64Array = PackedFloat64Array()
## Predicted speed of each of those frames (rows are placed by an in-order sum of these: the
## same schedule whatever frame the ring was built on).
var _spd: PackedFloat64Array = PackedFloat64Array()
var _ring_end: int = -1
var _ring_ok: bool = false
## D-088 patterns usable by this elo: {id, intro, types, rows: [{row, types, lanes}]}.
var _patterns: Array[Dictionary] = []
var _seen: Dictionary = {}
var _normals_since_intro: int = 0
var _pat: Dictionary = {}
var _pat_pos: int = 0
var _pat_seq: int = -1
var _pat_last_row: int = 0
## The row on its way: content, rows of rest before it, planned arrival (music time) and the
## along coordinate of its front (moves with the road even before anything spawned).
var _row_loaded: bool = false
var _row_planned: bool = false
var _row_any: bool = false
var _row_num: int = 0
var _row_gap: int = 0
var _row_n: int = 0
var _row_type: Array[String] = []
var _row_lanes: PackedInt32Array = PackedInt32Array()
var _row_done: PackedByteArray = PackedByteArray()
var _row_t: float = 0.0
var _row_front: float = 0.0
var _last_t: float = -INF
var _lane_rear: PackedFloat64Array = PackedFloat64Array()
var _ramp_gap: float = 0.0
## D-106 rings: live ones, the free pool, their root node, ids, materials and the "auto" timing
## (own random stream: the patterns of a seed stay the same).
var _ring_live: Array[Ring] = []
var _rings_free: Array[Ring] = []
var _ring_root: Node3D
var _next_ring_id: int = 0
var _ring_mat: StandardMaterial3D
var _ring_mark_mat: StandardMaterial3D
var _ring_marks: MultiMesh
var _ring_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ring_next_t: float = INF


## `gate` () -> bool: the match is running (false = paused / over, nothing moves).
## `on_hit` (id: int, type: String, rect: Rect2, respawn: Vector3): the heroine fell in a hole
## or was crushed by a barrier at the edge, and was put back on the floor.
## `speed_override` >= 0 fixes the road speed (no curve, no slowdown after a hit).
## `beat`: the beat grid of the soundtrack (D-080) the obstacles arrive on; the match frames
## (and so the music time, the sum of the fixed physics deltas) are counted here.
func setup(player: Player, setting: String, elo: String, seed_value: int, speed_override: float,
		gate: Callable, on_hit: Callable, beat: BeatClock = null) -> void:
	name = NODE_NAME
	_player = player
	_gate = gate
	_on_hit = on_hit
	_beat = beat if beat != null else BeatClock.from_params(MusicDirector.get_params())
	_dt = 1.0 / float(Engine.physics_ticks_per_second)
	_setting = setting if setting in [SETTING_AUTO, SETTING_MANUAL] else SETTING_OFF
	_table = TerrenoReflexoTable.load_table()
	_params = TerrenoReflexoTable.params_in(_table, elo)
	if _table == null or _params == null:
		_setting = SETTING_OFF
	_seed_value = seed_value
	if seed_value >= 0:
		_rng.seed = seed_value
		_ring_rng.seed = seed_value + 1
	else:
		_rng.randomize()
		_ring_rng.randomize()
	set_physics_process(_setting != SETTING_OFF)
	if _setting == SETTING_OFF:
		return
	_fixed = speed_override
	_lanes = clampi(_params.lane_count, 1, MAX_LANES)
	_lane_w = _table.lane_width
	_half_road = float(_lanes) * _lane_w * 0.5
	## D-097: the blocker sits ramp_follow_max behind the top of its ramp (she is above it on
	## the ramp: it never pushes her; she takes off from the top).
	_ramp_gap = _table.ramp_follow_max
	_speed = _speed_at(0.0)
	var x_axis: Vector3 = Vector3.UP.cross(ROAD_DIRECTION).normalized()
	_basis = Basis(x_axis, Vector3.UP, ROAD_DIRECTION)
	_dims = {
		TYPE_HOLE: Vector2(_table.hole_size, _table.hole_size),
		TYPE_WET: Vector2(_table.wet_size, _table.wet_size),
		TYPE_STICKY: Vector2(_table.sticky_size, _table.sticky_size),
		TYPE_BARRIER: Vector2(_table.barrier_width, _table.barrier_depth),
		TYPE_RAMP: Vector2(_table.ramp_width, _table.ramp_length),
	}
	_row_type.resize(MAX_ROW_CHUNKS)
	_row_lanes.resize(MAX_ROW_CHUNKS)
	_row_done.resize(MAX_ROW_CHUNKS)
	_lane_rear.resize(MAX_LANES)
	_build_road()
	_build_shared()
	_build_rings()
	_setup_frame = Engine.get_physics_frames()
	if _setting == SETTING_AUTO:
		_load_patterns()
		_odo.resize(_frames(PREDICT_SECONDS))
		_spd.resize(_odo.size())
		for i: int in _auto_slots():
			_free.append(_new_slot())


## D-068: round length and count of the match (the speed curve and the arrivals plan ahead).
func set_rounds(round_seconds: float, rounds_total: int) -> void:
	_round_seconds = round_seconds
	_rounds_total = rounds_total
	_ring_ok = false


func get_setting() -> String:
	return _setting


func get_road_offset() -> float:
	return _offset


func get_road_speed() -> float:
	return _speed


func get_road_direction() -> Vector3:
	return ROAD_DIRECTION


func get_lane_count() -> int:
	return _lanes


func get_lane_width() -> float:
	return _lane_w


## Across coordinate of the center of lane `i` (lane 0 on the negative side).
func get_lane_center(i: int) -> float:
	return -_half_road + (float(i) + 0.5) * _lane_w


## Lane under the across coordinate `c` (off the road = the edge lane).
func lane_at(c: float) -> int:
	return clampi(floori((c + _half_road) / _lane_w), 0, _lanes - 1)


## Ground point at `s` along the road and `c` across.
func road_point(s: float, c: float) -> Vector3:
	var p: Vector2 = _dir2 * s + _cross2 * c
	return Vector3(p.x, 0.0, p.y)


func along(p: Vector3) -> float:
	return Vector2(p.x, p.z).dot(_dir2)


func across(p: Vector3) -> float:
	return Vector2(p.x, p.z).dot(_cross2)


func half_road() -> float:
	return _half_road


func no_stack_seconds() -> float:
	return _table.no_stack_seconds if _table != null else 0.0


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
	var c: float = p2.dot(_cross2)
	return _spawn_at(type, p2.dot(_dir2), c - width * 0.5, c + width * 0.5, depth, -1, "", -1, -1)


## Round `r` started (D-068): logged with the elements. With set_rounds() the speed curve
## counts the rounds on the frames of this node (same schedule whatever frame the mode was
## added on); without it, the curve steps up here.
func on_round(r: int) -> void:
	_round = r
	if _round_seconds <= 0.0:
		_round_start_t = _frame_time()
		_ring_ok = false


## Any hit of the heroine (D-088): the road slows down for a while (not with a fixed speed).
func on_hit() -> void:
	_hit_pending = true
	_wave_hits += 1
	_wave_hit()


## Lanes (mask) of the obstacles (elements that are not ramps) arriving at the heroine line
## between music times t0 and t1 (D-088 item 5: hazards do not stack on them).
func busy_lanes(t0: float, t1: float) -> int:
	if _setting == SETTING_OFF:
		return 0
	var line: float = _table.hero_line
	var mask: int = 0
	for p: Patch in _live:
		if p.type == TYPE_RAMP:
			continue
		var front: float = p.s + p.depth * 0.5
		var ta: float = p.arrived_t if front >= line else _arrival_time(line - front)
		if ta >= t0 and ta <= t1:
			mask |= p.lanes
	if _row_planned:
		var ta_row: float = _arrival_time(line - _row_front)
		if ta_row >= t0 and ta_row <= t1:
			for k: int in _row_n:
				if _row_done[k] == 0 and _row_type[k] != TYPE_RAMP:
					mask |= _row_lanes[k]
	return mask


## D-106: a ring live now with its center at `center` (y = height), riding the road; -1 with "off".
func add_ring(center: Vector3) -> int:
	if _setting == SETTING_OFF:
		return -1
	var p2: Vector2 = Vector2(center.x, center.z)
	return _spawn_ring(p2.dot(_dir2), p2.dot(_cross2), center.y)


## D-106: the live rings, [{id, position (center now)}].
func get_rings() -> Array:
	var out: Array = []
	for r: Ring in _ring_live:
		out.append({"id": r.id, "position": _ring_center(r)})
	return out


## Center of ring `id` now; INF when it is not live.
func ring_position(id: int) -> Vector3:
	for r: Ring in _ring_live:
		if r.id == id:
			return _ring_center(r)
	return Vector3.INF


## D-106: a hazard aimed at `target` that lands in `seconds` does not fall under a ring: false when
## the ground under a live ring will be closer than `clearance` to it by then.
func ring_clear(target: Vector3, seconds: float, clearance: float) -> bool:
	var t2: Vector2 = Vector2(target.x, target.z)
	var ahead: Vector2 = _dir2 * (_speed * maxf(seconds, 0.0))
	for r: Ring in _ring_live:
		if (_dir2 * r.s + _cross2 * r.c + ahead).distance_to(t2) < clearance:
			return false
	return true


func patches() -> Array:
	var out: Array = []
	for p: Patch in _live:
		out.append({"id": p.id, "type": p.type, "rect": p.rect, "node": p.node})
	return out


## D-109: sticky floor within `pad` m of the point (she steps on it).
func sticky_near(x: float, z: float, pad: float) -> bool:
	for p: Patch in _live:
		if p.type == TYPE_STICKY and _rect_dist(Vector2(x, z), p.rect) <= pad:
			return true
	return false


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


## Inside the play area, on the road (D-090: guard rails at the edges) and not on a hole or
## a barrier.
func is_walkable(x: float, z: float) -> bool:
	if _track != null:
		## D-113: the whole built track (not only the active elements), no play-area square.
		var q: Vector2 = Vector2(x, z)
		if absf(q.dot(_cross2)) >= _half_road:
			return false
		return not _track.blocked_at(_origin - q.dot(_dir2), q.dot(_cross2), 0.0) and not _blocked_at(x, z, 0.0)
	if absf(x) >= ARENA_HALF or absf(z) >= ARENA_HALF:
		return false
	if _setting != SETTING_OFF and absf(Vector2(x, z).dot(_cross2)) >= _half_road:
		return false
	return not _blocked_at(x, z, 0.0)


# --- per frame -----------------------------------------------------------------------

## Bug "estrada travada" (D-091): the elements move on physics frames and are drawn
## interpolated (physics_interpolation), up to one physics frame behind. road_offset stays the
## physics value (contract); on every drawn frame the road mesh itself (not interpolated) is
## put back by the same lag, so the drawn pattern moves with the drawn elements. Runs on the
## tree's process_frame signal: before any _process, with this frame's interpolation fraction.
func _on_drawn_frame() -> void:
	if _road == null:
		return
	var lag: float = 0.0
	if get_tree().physics_interpolation:
		lag = _last_step * (1.0 - Engine.get_physics_interpolation_fraction())
	_road.position = _road_base + ROAD_DIRECTION * -lag + Vector3(0.0, ROAD_Y, 0.0)
	## D-097: the jump shadow is put under the heroine as she is drawn (not interpolated on its
	## own: no slide from an old spot, never a step behind her).
	## D-106: the ground marks under the drawn rings.
	for r: Ring in _ring_live:
		var o: Vector3 = r.node.get_global_transform_interpolated().origin
		_ring_marks.set_instance_transform(r.slot, Transform3D(Basis.IDENTITY, Vector3(o.x, RIM_Y, o.z)))
	if _shadow.visible and _player != null:
		var hp: Vector3 = _player.get_global_transform_interpolated().origin
		_shadow.global_position = Vector3(hp.x, ground_height(hp.x, hp.z) + RIM_Y, hp.z)


func _physics_process(delta: float) -> void:
	_last_step = 0.0
	if _gate.is_valid() and not bool(_gate.call()):
		if _player != null:
			_player.road_run_speed = 0.0
		return
	_time += delta
	## Frame index of the match: the first tick counts the frames since the setup (the mode may
	## be added before or during a physics frame: same schedule either way), then one per tick
	## while running (paused frames do not count, like the match clock).
	if _setup_frame >= 0:
		_rf = Engine.get_physics_frames() - _setup_frame
		_setup_frame = -1
	else:
		_rf += 1
	if _track != null:
		_track_frame(delta)
		return
	if _levas != null:
		_tick_waves()
	_apply_hit()
	_speed = _speed_at(float(_rf) * _dt)
	var step: float = _speed * delta
	_offset += step
	_last_step = step
	_road_mat.set_shader_parameter(ROAD_UNIFORM, fposmod(_offset, _table.road_tile_length))
	_ripple_mat.albedo_color.a = RIPPLE_ALPHA * (0.75 + 0.25 * sin(_time * TAU * RIPPLE_PULSE_HZ))
	var pulse: float = 1.0 + GLOW_PULSE * sin(_time * TAU * GLOW_PULSE_HZ)
	_barrier_glow.emission_energy_multiplier = BARRIER_GLOW_ENERGY * pulse
	_ramp_glow.emission_energy_multiplier = RAMP_GLOW_ENERGY * pulse
	_guard_player()
	_unblock_player()
	var shift: Vector2 = _dir2 * step
	var shift3: Vector3 = ROAD_DIRECTION * step
	var line: float = _table.hero_line
	var now: float = float(_rf) * _dt
	var i: int = _live.size() - 1
	while i >= 0:
		var p: Patch = _live[i]
		var front: float = p.s + p.depth * 0.5
		p.s += step
		p.rect.position += shift
		p.node.position += shift3
		if front < line and front + step >= line:
			p.arrived_t = now
		if p.s - p.depth * 0.5 > _table.despawn_distance:
			_end(i)
		i -= 1
	_move_rings(step, shift3)
	if _setting == SETTING_AUTO:
		_advance_auto(step)
		_advance_rings()
	if _player != null:
		_player.sync_hook()
	_update_player()
	if _player != null:
		_prev_p2 = Vector2(_player.global_position.x, _player.global_position.z)
	_apply_hit()
	if _setting == SETTING_AUTO and not _ring_ok:
		_refresh_ring()


## D-088 "auto": the predicted road ahead, the row on its way and the next one.
func _advance_auto(step: float) -> void:
	if _row_planned:
		_row_front += step
	if not _ring_ok:
		_refresh_ring()
	else:
		var size: int = _odo.size()
		while _ring_end < _rf + size - 1:
			var j: int = _ring_end + 1
			_spd[j % size] = _speed_at(float(j) * _dt)
			_odo[j % size] = _odo[(j - 1) % size] + _spd[j % size] * _dt
			_ring_end = j
	if not _row_loaded and (_levas != null or float(_rf) * _dt + ROUND_EPS >= _table.first_spawn_seconds):
		_row_loaded = _next_row()
	if _row_loaded and not _row_planned:
		_row_planned = _plan_row()
	if _row_planned:
		_spawn_row()


## The heroine after she moved this frame (she is processed before us) and the road moved.
func _update_player() -> void:
	if _player == null:
		return
	var air: bool = _player.is_airborne()
	if _was_air and not air:
		_landed()
	_tick_dust()
	_was_air = air
	_shadow.visible = air
	_player.road_run_speed = _speed
	if _fall_id >= 0:
		_fall_tick()
		return
	if air:
		_ramp_id = -1
		_player.floor_speed_factor = 1.0
		_player.floor_inertia = 0.0
		var pos_air: Vector3 = _player.global_position
		var k: float = clampf(pos_air.y / maxf(_table.jump_apex, 0.01), 0.0, 1.0)
		var r: float = lerpf(SHADOW_RADIUS, SHADOW_RADIUS_HIGH, k)
		var floor_y: float = ground_height(pos_air.x, pos_air.z)
		_shadow.position = Vector3(pos_air.x, floor_y + RIM_Y, pos_air.z)
		_shadow.scale = Vector3(r, 1.0, r)
		var fade: float = lerpf(1.0, SHADOW_FADE_HIGH, clampf((pos_air.y - floor_y) / maxf(_table.jump_apex, 0.01), 0.0, 1.0))
		_shadow_mat.albedo_color.a = fade
		_shadow_ring.albedo_color.a = fade
		return
	var dashing: bool = _player.is_e_dashing()
	if not dashing and _track == null:
		_road_push()
	var pos: Vector3 = _player.global_position
	if not dashing and floor_type(pos.x, pos.z) == TYPE_HOLE:
		_start_fall(pos)
		return
	## D-100: on a ramp since last frame (still on it or leaving over its top now), her climb
	## this frame is capped first.
	if _ramp_id >= 0:
		var was_on: Patch = _find(_ramp_id)
		if was_on != null:
			pos = _cap_climb(was_on, pos)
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


# --- D-088 speed curve -----------------------------------------------------------------

## Match time of the physics frame under way, called by the mode before this node ticks
## (frame index x dt).
func _frame_time() -> float:
	return float(_rf + 1) * _dt


## Speed of round `r` with no hit: min(road_speed + step x (r - 1), road_speed_max).
func _round_speed(r: int) -> float:
	return minf(_params.road_speed + _params.road_speed_step * float(maxi(r - 1, 0)), _params.road_speed_max)


## Road speed at music time `t` (now or ahead): the round speed, eased in over
## speed_ease_seconds after each round start, times the slowdown of the last hit.
func _speed_at(t: float) -> float:
	if _fixed >= 0.0:
		return _fixed
	if _levas != null:
		return _wave_speed_at(t)
	return _turn_speed_at(t) * _hit_mult(t)


func _turn_speed_at(t: float) -> float:
	var r: int = _round
	var start: float = _round_start_t
	if _round_seconds > 0.0:
		r = floori((t + ROUND_EPS) / _round_seconds) + 1
		if _rounds_total > 0:
			r = mini(r, _rounds_total)
		start = float(r - 1) * _round_seconds
	var v: float = _round_speed(r)
	var tau: float = t - start
	var ease: float = _table.speed_ease_seconds
	if r > 1 and tau < ease - ROUND_EPS:
		v = lerpf(_round_speed(r - 1), v, clampf(tau / maxf(ease, 0.001), 0.0, 1.0))
	return v


## Slowdown after the last hit: eases to hit_slow_factor in speed_ease_seconds, holds until
## hit_slow_seconds, comes back to 1 in hit_recover_seconds.
func _hit_mult(t: float) -> float:
	if _hit_t == -INF:
		return 1.0
	var h: float = t - _hit_t
	var f: float = _table.hit_slow_factor
	var ease: float = _table.speed_ease_seconds
	var slow: float = _table.hit_slow_seconds
	var rec: float = _table.hit_recover_seconds
	if h < 0.0:
		return _hit_from
	if h < ease:
		return lerpf(_hit_from, f, h / maxf(ease, 0.001))
	if h < slow:
		return f
	if h < slow + rec:
		return lerpf(f, 1.0, (h - slow) / maxf(rec, 0.001))
	return 1.0


func _apply_hit() -> void:
	if not _hit_pending:
		return
	_hit_pending = false
	## D-109: with the waves a hit drops one step of the next wave instead of slowing the road
	## (the planned arrivals never slip into a breather).
	if _fixed >= 0.0 or _levas != null:
		return
	var t: float = float(_rf) * _dt
	_hit_from = _hit_mult(t)
	_hit_t = t
	_ring_ok = false


# --- heroine on the road -------------------------------------------------------------

## D-090: the guard rails keep her center inside the road (walking, dashing or flashing).
func _guard_player() -> void:
	if _player == null:
		return
	var pos: Vector3 = _player.global_position
	var p2: Vector2 = Vector2(pos.x, pos.z)
	var c: float = p2.dot(_cross2)
	var lim: float = _half_road - Player.BODY_RADIUS
	var to: Vector2 = p2
	if absf(c) > lim:
		to += _cross2 * (signf(c) * lim - c)
	## Bug "o E ainda volta": one front limit for walking, the dash and its carry.
	var s: float = to.dot(_dir2)
	if s < -_front_limit():
		to += _dir2 * (-_front_limit() - s)
	if to != p2:
		_player.global_position = Vector3(to.x, pos.y, to.y)


## D-092: where the E dash from `from` aimed at `to` ends: kept on the road and in the arena
## (her center, body clear of the edges); if it would end inside a barrier, just past it
## along the dash line. Holes are not checked here (only where she ends counts, afterwards).
## Bug "o E ainda volta": with the road on, the end (and the D-109 carry after it) is never
## behind the start along the road and never past the front limit (the same one walking has,
## _front_limit); at the limit the dash goes nowhere instead of backward.
func dash_destination(from: Vector3, to: Vector3) -> Vector3:
	var body: float = Player.BODY_RADIUS
	var road: bool = _setting != SETTING_OFF
	var f2: Vector2 = Vector2(from.x, from.z)
	var s_from: float = f2.dot(_dir2)
	var d: Vector2 = Vector2(to.x - from.x, to.z - from.z)
	var dir_ok: bool = d.length() > ARRIVE_EPS
	if dir_ok:
		d = d.normalized()
	var carry: float = _dash_carry() if road and dir_ok else 0.0
	var q: Vector2 = _clamp_dash_end(Vector2(to.x, to.z), body, d, carry, s_from)
	if dir_ok and _player != null and not _player.is_airborne():
		## D-106 (bug "o dash volta"): the barriers ride the road during the dash; the end is
		## resolved against where they will be when it ends (past them on the horizon side).
		## Bug "o E ainda volta": with the road moving, the same for the D-109 carry after it
		## (she moves on along `d` while they keep coming): each point of the carry against
		## where they are then. A carry stopped at a barrier would be dragged back by it; with
		## the road stopped the carry just stops at the contact (D-109).
		var t_dash: float = _dash_frames_seconds()
		var t_carry: float = _carry_frames_seconds() if carry > 0.0 else 0.0
		var probes: Array[Vector2] = [Vector2(0.0, t_dash)]
		if carry > 0.0 and _speed > ARRIVE_EPS:
			for k: int in range(1, CARRY_PROBES + 1):
				var u: float = float(k) / float(CARRY_PROBES)
				probes.append(Vector2(carry * (2.0 * u - u * u), t_dash + t_carry * u))
		for _i: int in 6:
			var moved: bool = false
			for p: Patch in _live:
				if p.type != TYPE_BARRIER:
					continue
				for pr: Vector2 in probes:
					var at: Vector2 = q + d * pr.x
					var rect: Rect2 = Rect2(p.rect.position + _dir2 * (_speed * pr.y), p.rect.size)
					if _rect_dist(at, rect) >= body - TOUCH_EPS:
						continue
					var g: Rect2 = rect.grow(body)
					var t: float = INF
					if absf(d.x) > ARRIVE_EPS:
						t = minf(t, ((g.end.x if d.x > 0.0 else g.position.x) - at.x) / d.x)
					if absf(d.y) > ARRIVE_EPS:
						t = minf(t, ((g.end.y if d.y > 0.0 else g.position.y) - at.y) / d.y)
					if t < INF:
						q = _clamp_dash_end(q + d * (maxf(t, 0.0) + RESPAWN_MARGIN * 0.2), body, d, carry, s_from)
						moved = true
			if not moved:
				break
	return Vector3(q.x, to.y, q.y)


## Physics frames the E dash lasts, in seconds (the road moves once per frame).
func _dash_frames_seconds() -> float:
	var secs: float = _player.kit.e_dash_seconds if _player.kit != null else 0.0
	return float(ceili(secs / _dt - ROUND_EPS)) * _dt


## D-109: physics frames the dash carry lasts, in seconds.
func _carry_frames_seconds() -> float:
	var secs: float = _player.kit.e_dash_carry_seconds if _player != null and _player.kit != null else 0.0
	return float(ceili(secs / _dt - ROUND_EPS)) * _dt


## D-109: most the dash carry adds along the dash line (0 without it).
func _dash_carry() -> float:
	if _player == null or _player.kit == null or not _player.road_motion or _player.is_airborne():
		return 0.0
	if _player.kit.e_dash_carry_seconds <= 0.0:
		return 0.0
	return maxf(_player.kit.e_dash_carry_distance, 0.0)


## Road on: how far ahead of the camera line (m, along -s) her center may go, walking, dashing
## or carried: the horizon where the elements are born, body clear of it.
func _front_limit() -> float:
	if _track != null:
		## D-113: the end of the track (and its last breather).
		return _track.length + _track.breather_len - _origin - Player.BODY_RADIUS
	return (_table.spawn_distance if _table != null else ARENA_HALF) - Player.BODY_RADIUS


## End of a dash along `d` (unit) from s = `s_from`: road off, the arena square; road on, the
## rails and the front limit for the end plus `carry` m more along `d`; never behind `s_from`
## (toward the camera).
func _clamp_dash_end(q: Vector2, body: float, d: Vector2, carry: float, s_from: float) -> Vector2:
	if _setting == SETTING_OFF:
		return _clamp_dash(q, body)
	var c: float = q.dot(_cross2)
	var rail: float = _half_road - body
	q += _cross2 * (clampf(c, -rail, rail) - c)
	var k: float = d.dot(_dir2)
	var front: float = -_front_limit()
	var s_far: float = q.dot(_dir2) + carry * k
	if s_far < front and k < -ARRIVE_EPS:
		q += d * ((front - s_far) / k)
	var s: float = q.dot(_dir2)
	if s > s_from:
		q += _dir2 * (s_from - s)
	return q


func _clamp_dash(q: Vector2, body: float) -> Vector2:
	var lim: float = ARENA_HALF - body
	q = Vector2(clampf(q.x, -lim, lim), clampf(q.y, -lim, lim))
	if _setting != SETTING_OFF:
		var c: float = q.dot(_cross2)
		var rail: float = _half_road - body
		q += _cross2 * (clampf(c, -rail, rail) - c)
	return q


## She walked into a barrier (before the road moves): out by the shortest way. D-091: the sides
## and the back of a ramp are solid too: walking onto a ramp she is not on yet only works where
## it is low (up the slope from its front edge), never by stepping up onto its high part.
func _unblock_player() -> void:
	if _player == null or _player.is_airborne() or _player.is_e_dashing() or _player.is_falling():
		return
	var body: float = Player.BODY_RADIUS
	for p: Patch in _live:
		if p.type == TYPE_RAMP:
			_ramp_wall(p)
			continue
		if p.type != TYPE_BARRIER:
			continue
		var pos: Vector3 = _player.global_position
		var p2: Vector2 = Vector2(pos.x, pos.z)
		if _rect_dist(p2, p.rect) >= body - TOUCH_EPS or _above_barrier(pos):
			continue
		var out: Vector2 = _push_out(p2, p.rect, body)
		if _player.is_carrying() and _speed > ARRIVE_EPS and (out - p2).dot(_dir2) > 0.0:
			## Bug "o E ainda volta": like the dash, the carry on a moving road is never pushed
			## toward the camera: out over the barrier's horizon side, and the carry stops there.
			out = p2 + _dir2 * (_span_min(p.rect) - body - TOUCH_EPS - p2.dot(_dir2))
		_player.global_position = Vector3(out.x, pos.y, out.y)
		_stagger(p, out, out - p2)


## D-109: she walked into barrier `p` (put back at `at`, pushed out along `normal`): a short
## stagger away from it, shortened so the body never ends in a hole, another barrier or off the
## road; the move order is cancelled. The dash carry just stops at the contact (no stagger).
func _stagger(p: Patch, at: Vector2, normal: Vector2) -> void:
	if _player.is_carrying():
		_player.halt()
		return
	if _player.is_staggered() or normal.length_squared() < TOUCH_EPS * TOUCH_EPS:
		return
	var n: Vector2 = normal.normalized()
	var reach: float = _stagger_room(p, at, n, _table.barrier_knockback)
	var push: Vector2 = n * reach
	_player.begin_stagger(Vector3(push.x, 0.0, push.y), _table.barrier_stagger_seconds)
	Log.event("reflexo", "stagger", {"id": p.id, "push": [push.x, push.y]})


## How far (<= `want` m) the body can be pushed from `at` along `n` staying on the road and clear
## of holes and of the other barriers.
func _stagger_room(hit: Patch, at: Vector2, n: Vector2, want: float) -> float:
	var body: float = Player.BODY_RADIUS
	var d: float = 0.0
	while d < want:
		var next: float = minf(d + STAGGER_PROBE, want)
		var q: Vector2 = at + n * next
		var qs: float = q.dot(_dir2)
		if absf(q.dot(_cross2)) > _half_road - body or qs < -_front_limit():
			break
		if _track == null and qs > ARENA_HALF - body:
			break
		var clear: bool = true
		for o: Patch in _live:
			if o == hit or (o.type != TYPE_HOLE and o.type != TYPE_BARRIER):
				continue
			if _rect_dist(q, o.rect) < body + RESPAWN_MARGIN:
				clear = false
				break
		if not clear:
			break
		d = next
	return d


## D-091: her center walked onto ramp `p` (not the one she is on; she was off it last frame)
## where it is higher than a step: back out over the nearest side or back edge (her height
## never jumps). A ramp put right under her is not a wall (she rides it as before).
func _ramp_wall(p: Patch) -> void:
	if p.id == _ramp_id:
		return
	var pos: Vector3 = _player.global_position
	if not _inside(p.rect, pos.x, pos.z) or _inside(p.rect, _prev_p2.x, _prev_p2.y):
		return
	var p2: Vector2 = Vector2(pos.x, pos.z)
	var s: float = p2.dot(_dir2)
	var c: float = p2.dot(_cross2)
	var front: float = p.s + p.depth * 0.5
	if (front - s) / maxf(p.depth, 0.001) * _table.ramp_height <= RAMP_STEP_MAX:
		return
	var out_s: float = s
	var out_c: float = c
	var lo: float = c - (p.c - p.width * 0.5)
	var hi: float = (p.c + p.width * 0.5) - c
	var back: float = s - (p.s - p.depth * 0.5)
	if back <= lo and back <= hi:
		out_s = p.s - p.depth * 0.5 - TOUCH_EPS
	elif lo <= hi:
		out_c = p.c - p.width * 0.5 - TOUCH_EPS
	else:
		out_c = p.c + p.width * 0.5 + TOUCH_EPS
	var to: Vector2 = _dir2 * out_s + _cross2 * out_c
	_player.global_position = Vector3(to.x, pos.y, to.y)


## The road brought a barrier onto her: pushed along the road to its front; crushed against
## the near edge of the play area = one hit, put beside the barrier.
func _road_push() -> void:
	var body: float = Player.BODY_RADIUS
	for p: Patch in _live:
		if p.type != TYPE_BARRIER:
			continue
		var pos: Vector3 = _player.global_position
		var p2: Vector2 = Vector2(pos.x, pos.z)
		if _rect_dist(p2, p.rect) >= body - TOUCH_EPS or _above_barrier(pos):
			continue
		var s_new: float = p.s + p.depth * 0.5 + body
		if s_new > ARENA_HALF - body:
			_crushed(p, pos)
			continue
		var c: float = p2.dot(_cross2)
		var to: Vector2 = _dir2 * s_new + _cross2 * c
		_player.global_position = Vector3(to.x, pos.y, to.y)


## D-100: fastest she goes up ramp `p` (road + her walking, m/s along the road): the climb
## speed (slope x this) never passes jump_vy_max, so the takeoff off the top does not either.
func _climb_max(p: Patch) -> float:
	var slope: float = _table.ramp_height / maxf(p.depth, 0.001)
	return _table.jump_vy_max / maxf(slope, 0.001)


## D-100: walking up the ramp she is on, her own speed against the road is cut so the climb
## stays under _climb_max (standing still the road alone never passes it).
func _cap_climb(p: Patch, pos: Vector3) -> Vector3:
	if _prev_p2 == Vector2.INF:
		return pos
	var p2: Vector2 = Vector2(pos.x, pos.z)
	var s_prev: float = _prev_p2.dot(_dir2)
	var s_now: float = p2.dot(_dir2)
	var allowed: float = maxf(_climb_max(p) - _speed, 0.0) * _dt
	if s_prev - s_now <= allowed:
		return pos
	var to: Vector2 = p2 + _dir2 * ((s_prev - allowed) - s_now)
	_player.global_position = Vector3(to.x, pos.y, to.y)
	return _player.global_position


## D-097: high on a ramp she is above the barriers (one right behind the ramp never pushes,
## carries or crushes her while she climbs).
func _above_barrier(pos: Vector3) -> bool:
	return pos.y >= _table.barrier_height - TOUCH_EPS


func _crushed(p: Patch, pos: Vector3) -> void:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	var body: float = Player.BODY_RADIUS
	var off: float = body + RESPAWN_MARGIN
	var s: float = minf(p2.dot(_dir2), ARENA_HALF - off)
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
		## A barrier across the whole road (D-112: skill stretch on the 22,5 m road) has no free
		## side: past it (horizon side), so the next frame does not crush her again and again.
		var past: Vector2 = _dir2 * (p.s - p.depth * 0.5 - off) + _cross2 * p2.dot(_cross2)
		best = past if _respawn_ok(past) else _clamp_to_road(p2)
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
	_fall_out(hole, pos)


## Back from hole `hole` for a fall at `pos` (see _fall).
func _fall_out(hole: Patch, pos: Vector3) -> void:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	var s: float = p2.dot(_dir2)
	var c: float = p2.dot(_cross2)
	var off: float = Player.BODY_RADIUS + RESPAWN_MARGIN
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
		best = _clamp_to_road(p2)
	_put_back(hole, Vector3(best.x, 0.0, best.y))


## D-109: she stepped into a hole: the fall starts (logged now); the hit and the way back of the
## D-085 come hole_fall_seconds later (_fall_tick).
func _start_fall(pos: Vector3) -> void:
	for p: Patch in _live:
		if p.type == TYPE_HOLE and _inside(p.rect, pos.x, pos.z):
			_fall_id = p.id
			_fall_from = pos
			_fall_frames = maxi(_frames(_table.hole_fall_seconds), 1)
			_fall_left = _fall_frames
			_ramp_id = -1
			_player.begin_fall()
			_player.floor_speed_factor = 1.0
			_player.floor_inertia = 0.0
			Log.event("reflexo", "fall", {"id": p.id})
			return


## Sinking: she rides the road with the hole and goes down hole_fall_depth; at the end, the hit
## and the way back (out of its path).
func _fall_tick() -> void:
	var hole: Patch = _find(_fall_id)
	var pos: Vector3 = _player.global_position
	if hole != null:
		pos += ROAD_DIRECTION * _last_step
	_fall_left -= 1
	var u: float = 1.0 - float(_fall_left) / float(_fall_frames)
	pos.y = -_table.hole_fall_depth * u * u
	_player.global_position = pos
	if _fall_left > 0 and hole != null:
		return
	_fall_id = -1
	_player.end_fall()
	_player.global_position.y = 0.0
	if hole != null:
		## The way back of the D-085 from where she stepped in (nearest walkable spot out of the
		## hole's path), not from where the hole carried her while she sank.
		_fall_out(hole, _fall_from)
	else:
		_put_back_lost(pos)


## The hole ended under her during the fall (past the end of the road): back on the road, a hit.
func _put_back_lost(pos: Vector3) -> void:
	var q: Vector2 = _clamp_to_road(Vector2(pos.x, pos.z))
	_player.halt()
	_player.global_position = Vector3(q.x, 0.0, q.y)
	_player.reset_physics_interpolation()
	if _on_hit.is_valid():
		_on_hit.call(-1, TYPE_HOLE, Rect2(), _player.global_position)


func _put_back(p: Patch, spot: Vector3) -> void:
	_player.halt()
	_player.global_position = spot
	_player.reset_physics_interpolation()
	_ramp_id = -1
	if _on_hit.is_valid():
		_on_hit.call(p.id, p.type, p.rect, spot)


## A respawn spot: inside the road and the play area (body clear of the edges), not on a
## blocker.
func _respawn_ok(q: Vector2) -> bool:
	var body: float = Player.BODY_RADIUS
	if absf(q.dot(_cross2)) > _half_road - body:
		return false
	## D-113: the built track has no play-area square (the road goes on as she walks it).
	if _track == null and absf(q.dot(_dir2)) > ARENA_HALF - body:
		return false
	return not _blocked_at(q.x, q.y, body)


func _clamp_to_road(p2: Vector2) -> Vector2:
	var off: float = Player.BODY_RADIUS + RESPAWN_MARGIN
	var s: float = p2.dot(_dir2)
	if _track == null:
		s = clampf(s, -ARENA_HALF + off, ARENA_HALF - off)
	var c: float = clampf(p2.dot(_cross2), -_half_road + off, _half_road - off)
	return _dir2 * s + _cross2 * c


## Her center left the ramp she was on: over the top or a side = jump; off the front = no.
func _left_ramp(pos: Vector3) -> void:
	var ramp: Patch = _find(_ramp_id)
	_ramp_id = -1
	var s: float = Vector2(pos.x, pos.z).dot(_dir2)
	if ramp == null or s > ramp.s + ramp.depth * 0.5:
		_player.global_position.y = 0.0
		return
	## D-097: a ballistic arc under the constant jump_gravity, launched with the climb speed
	## of the ramp (slope x her speed up it: the road plus her own walking against it). Over the
	## top she crossed it inside this frame: that part of the arc is flown at once (no frame
	## stopped, no kick up); off a side she leaves at the height she was at.
	var slope: float = _table.ramp_height / maxf(ramp.depth, 0.001)
	var walked: float = 0.0
	if _prev_p2 != Vector2.INF:
		walked = (_prev_p2.dot(_dir2) - s) / _dt
	var climb: float = clampf(_speed + walked, 0.0, _climb_max(ramp))
	var vy0: float = slope * climb
	var top: float = ramp.s - ramp.depth * 0.5
	var base: float = clampf((ramp.s + ramp.depth * 0.5 - s) / maxf(ramp.depth, 0.001), 0.0, 1.0) * _table.ramp_height
	var lead: float = 0.0
	if s < top and climb > 0.0:
		lead = clampf((top - s) / climb, 0.0, _dt)
	var gravity: float = _table.jump_gravity
	_player.jump(vy0, gravity, _table.air_control, lead, base)
	_was_air = true
	var secs: float = (vy0 + sqrt(vy0 * vy0 + 2.0 * gravity * base)) / maxf(gravity, 0.01) - lead
	Log.event("reflexo", "jump", {"id": ramp.id, "pos": [pos.x, pos.z], "seconds": secs})


func _landed() -> void:
	var pos: Vector3 = _player.global_position
	_dust_left = DUST_SECONDS
	_dust.position = Vector3(pos.x, RIM_Y, pos.z)
	_dust.visible = true
	_dust.reset_physics_interpolation()
	Log.event("reflexo", "land", {"pos": [pos.x, pos.z], "floor": floor_type(pos.x, pos.z)})


## D-091 landing dust: spreads and fades, then hides (one pooled node).
func _tick_dust() -> void:
	if _dust_left <= 0.0:
		return
	_dust_left = maxf(_dust_left - _dt, 0.0)
	var u: float = 1.0 - _dust_left / DUST_SECONDS
	var r: float = lerpf(DUST_RADIUS, DUST_RADIUS_END, 1.0 - (1.0 - u) * (1.0 - u))
	_dust.scale = Vector3(r, 1.0, r)
	_dust_mat.albedo_color.a = DUST_ALPHA * (1.0 - u)
	if _dust_left <= 0.0:
		_dust.visible = false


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


# --- D-088 patterns, rows on the beat ------------------------------------------------

func _interval(r: int) -> float:
	return maxf(_params.spawn_interval * pow(_table.turn_interval_factor, float(r - 1)), _table.min_spawn_interval)


## The patterns of the library usable by this elo (its lane count, only its types), rows
## sorted.
func _load_patterns() -> void:
	var lib: PadroesReflexo = PadroesReflexo.load_library()
	if lib == null:
		return
	for v: Variant in lib.patterns:
		var p: Dictionary = v as Dictionary
		if p == null or int(p.get("lane_count", 0)) != _lanes:
			continue
		var types: PackedStringArray = PackedStringArray()
		var by_row: Dictionary = {}
		var ok: bool = true
		for cv: Variant in p.get("chunks", []) as Array:
			var ch: Dictionary = cv as Dictionary
			var t: String = str(ch.get("type", ""))
			if not _params.types.has(t) or not TYPES.has(t):
				ok = false
				break
			if not types.has(t):
				types.append(t)
			var r: int = int(ch.get("row", 0))
			if not by_row.has(r):
				by_row[r] = {"row": r, "types": [] as Array[String], "lanes": PackedInt32Array()}
			var row: Dictionary = by_row[r]
			if (row["types"] as Array).size() >= MAX_ROW_CHUNKS:
				continue
			(row["types"] as Array).append(t)
			var lanes: PackedInt32Array = row["lanes"]
			lanes.append(int(ch.get("lanes", 0)))
			row["lanes"] = lanes
		if not ok or by_row.is_empty():
			continue
		var keys: Array = by_row.keys()
		keys.sort()
		var rows: Array[Dictionary] = []
		for k: Variant in keys:
			rows.append(by_row[k])
		var blocked: int = 0
		for row: Dictionary in rows:
			var mask: int = 0
			for k: int in (row["types"] as Array).size():
				if str((row["types"] as Array)[k]) in [TYPE_HOLE, TYPE_BARRIER]:
					mask |= (row["lanes"] as PackedInt32Array)[k]
			blocked = maxi(blocked, _popcount(mask))
		_patterns.append({"id": str(p.get("id", "")), "intro": str(p.get("intro", "")), "types": types, "rows": rows,
			"need_index": NEEDS.find(str(p.get("needs", ""))), "blocked": blocked})


## Next pattern: the introduction of the next new type (D-088: one new type at a time, in the
## order of the elo's types) after NORMALS_BETWEEN_INTROS normal patterns, otherwise a random
## normal pattern made only of types already seen.
func _pick_pattern() -> Dictionary:
	var intro: Dictionary = {}
	for t: String in _params.types:
		if _seen.has(t):
			continue
		for p: Dictionary in _patterns:
			if str(p["intro"]) != t:
				continue
			var ready: bool = true
			for pt: String in p["types"] as PackedStringArray:
				if pt != t and not _seen.has(pt):
					ready = false
			if ready:
				intro = p
				break
		if not intro.is_empty():
			break
	## D-097: no ramp while the road is slowed by a hit (launched slower, the jump would fall
	## short of the blocker behind the ramp): its introduction waits, normals without ramps.
	var slowed: bool = _hit_mult(float(_rf) * _dt) < 1.0 - ROUND_EPS
	if slowed and not intro.is_empty() and (intro["types"] as PackedStringArray).has(TYPE_RAMP):
		intro = {}
	var normals: Array[Dictionary] = []
	for p: Dictionary in _patterns:
		if str(p["intro"]) != "" or int(p["need_index"]) >= 0:
			continue
		if slowed and (p["types"] as PackedStringArray).has(TYPE_RAMP):
			continue
		var known: bool = true
		for pt: String in p["types"] as PackedStringArray:
			if not _seen.has(pt):
				known = false
		if known:
			normals.append(p)
	if not intro.is_empty() and (_normals_since_intro >= NORMALS_BETWEEN_INTROS or normals.is_empty()):
		_normals_since_intro = 0
		for pt: String in intro["types"] as PackedStringArray:
			_seen[pt] = true
		return intro
	if normals.is_empty():
		return {}
	_normals_since_intro += 1
	return normals[_rng.randi_range(0, normals.size() - 1)]


## Loads the next row (of this pattern, or the first of the next pattern).
func _next_row() -> bool:
	if _pat.is_empty() or _pat_pos >= (_pat["rows"] as Array).size():
		var p: Dictionary = _pick_pattern() if _levas == null else _pick_wave_pattern()
		if p.is_empty():
			return false
		_pat = p
		_pat_pos = 0
		_pat_seq += 1
		_row_gap = 1 + PATTERN_GAP_ROWS
		_pat_last_row = 0
	var row: Dictionary = (_pat["rows"] as Array)[_pat_pos]
	_pat_pos += 1
	_row_num = int(row["row"])
	if _pat_pos > 1:
		_row_gap = _row_num - _pat_last_row
	_pat_last_row = _row_num
	var types: Array = row["types"]
	var lanes: PackedInt32Array = row["lanes"]
	_row_n = mini(types.size(), MAX_ROW_CHUNKS)
	_row_need = int(_pat.get("need_index", -1))
	_row_wave = _plan_wave
	for k: int in _row_n:
		_row_type[k] = str(types[k])
		_row_lanes[k] = lanes[k]
		_row_done[k] = 0
	_row_any = false
	_row_planned = false
	return true


## Places the loaded row in time: the first grid point of the beat at least one interval per
## row after the last row, late enough to be born at the horizon, with free road behind the
## rows already out (same lane, and between blockers). False when the prediction ring does not
## reach it yet (tries again next frame).
func _plan_row() -> bool:
	var line: float = _table.hero_line
	var dmin: float = INF
	var blockers: bool = false
	for k: int in _row_n:
		if _row_type[k] == TYPE_RAMP:
			continue
		dmin = minf(dmin, (_dims[_row_type[k]] as Vector2).y)
		blockers = blockers or _row_type[k] == TYPE_HOLE or _row_type[k] == TYPE_BARRIER
	if dmin == INF:
		return false
	var jf: int = _frame_reaching(line + _table.spawn_distance - dmin * 0.5 + ARRIVE_EPS)
	if jf < 0:
		return false
	var t_min: float = float(jf + 1) * _dt
	if _last_t > -INF:
		t_min = maxf(t_min, _last_t + float(_row_gap) * _row_interval() - ROUND_EPS)
	if _levas != null:
		t_min = maxf(t_min, _need_ready_t())
	## Rear of what is already on each lane, and of the blockers (wall spacing).
	var blocker_rear: float = INF
	for i: int in MAX_LANES:
		_lane_rear[i] = INF
	for p: Patch in _live:
		var rear: float = p.s - p.depth * 0.5
		for i: int in _lanes:
			if p.lanes & (1 << i):
				_lane_rear[i] = minf(_lane_rear[i], rear)
		if p.type == TYPE_HOLE or p.type == TYPE_BARRIER:
			blocker_rear = minf(blocker_rear, rear)
	var ramp_reach: float = _ramp_gap + _table.ramp_length
	var t: float = _beat.next_grid_time(t_min)
	var size: int = _spd.size()
	var sum_j: int = _rf
	var dist: float = 0.0
	for n: int in PLAN_MAX_STEPS:
		var j: int = roundi(t / _dt)
		if j > _ring_end:
			return false
		## D-109: rows arrive inside a wave, never in a breather.
		if _levas != null:
			var fit: int = _wave_fit_frame(j)
			if fit > j:
				t = _beat.next_grid_time(float(fit) * _dt - ROUND_EPS)
				while roundi(t / _dt) < fit:
					t += _beat.grid_seconds()
				continue
		while sum_j < j:
			sum_j += 1
			dist += _spd[sum_j % size] * _dt
		var front: float = line - dist + ARRIVE_EPS
		var fits: bool = not blockers or blocker_rear - front >= WALL_SPACING
		for k: int in _row_n:
			if not fits:
				break
			var reach: float = front + (ramp_reach if _row_type[k] == TYPE_RAMP else 0.0)
			for i: int in _lanes:
				if (_row_lanes[k] & (1 << i)) and _lane_rear[i] - reach < ROW_SPACING:
					fits = false
			## D-106: never under a ring (rings and rows ride the road together).
			if fits and not _ring_live.is_empty() and _row_under_ring(k, front):
				fits = false
		if fits:
			_row_t = t
			_row_front = front
			if _levas != null:
				_row_wave = _wave_of_frame(j)
			return true
		t += _beat.grid_seconds()
	return false


## Spawns the elements of the planned row whose center reached the horizon (the shallow ones
## first: every front is the row front); a ramp comes with the blocker it sits in front of.
func _spawn_row() -> void:
	var horizon: float = -_table.spawn_distance
	var left: int = 0
	for k: int in _row_n:
		if _row_done[k] != 0:
			continue
		var t: String = _row_type[k]
		if t == TYPE_RAMP:
			left += 1
			continue
		var depth: float = (_dims[t] as Vector2).y
		if _row_front - depth * 0.5 < horizon - 0.000001:
			left += 1
			continue
		_spawn_chunk(k, _row_front - depth * 0.5, depth)
		if t == TYPE_HOLE or t == TYPE_BARRIER:
			for q: int in _row_n:
				if _row_done[q] == 0 and _row_type[q] == TYPE_RAMP and (_row_lanes[q] & _row_lanes[k]) == _row_lanes[q]:
					_spawn_chunk(q, _row_front + _ramp_gap + _table.ramp_length * 0.5, _table.ramp_length)
	if left > 0:
		for k: int in _row_n:
			if _row_done[k] == 0 and _row_type[k] != TYPE_RAMP:
				return
	## Only ramps without a blocker left (not in the library): dropped.
	_row_loaded = false
	_row_planned = false
	_last_t = _row_t
	if _row_need >= 0:
		_need_last_t[_row_need] = _row_t
		if NEEDS[_row_need] == NEED_HOOK:
			_spawn_need_ring()


## Ground rectangle chunk `k` of the loaded row covers when the row front is at `front`.
func _chunk_rect(k: int, front: float) -> Rect2:
	var lanes: int = _row_lanes[k]
	var lo: int = 0
	while lo < _lanes and not (lanes & (1 << lo)):
		lo += 1
	var hi: int = _lanes - 1
	while hi > lo and not (lanes & (1 << hi)):
		hi -= 1
	var s_lo: float = front - (_dims[_row_type[k]] as Vector2).y
	var s_hi: float = front
	if _row_type[k] == TYPE_RAMP:
		s_lo = front + _ramp_gap
		s_hi = s_lo + _table.ramp_length
	var a: Vector2 = _dir2 * s_lo + _cross2 * (-_half_road + float(lo) * _lane_w)
	var b: Vector2 = _dir2 * s_hi + _cross2 * (-_half_road + float(hi + 1) * _lane_w)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (a - b).abs())


func _row_under_ring(k: int, front: float) -> bool:
	var rect: Rect2 = _chunk_rect(k, front)
	var clear: float = Player.BODY_RADIUS + RING_CLEAR
	for r: Ring in _ring_live:
		if _rect_dist(_dir2 * r.s + _cross2 * r.c, rect) < clear:
			return true
	return false


func _spawn_chunk(k: int, s: float, depth: float) -> void:
	var lanes: int = _row_lanes[k]
	var lo: int = 0
	while lo < _lanes and not (lanes & (1 << lo)):
		lo += 1
	var hi: int = _lanes - 1
	while hi > lo and not (lanes & (1 << hi)):
		hi -= 1
	_spawn_at(_row_type[k], s, -_half_road + float(lo) * _lane_w, -_half_road + float(hi + 1) * _lane_w, depth,
		lanes, str(_pat["id"]), _pat_seq, _row_num)
	_row_done[k] = 1
	_row_any = true


# --- D-088 prediction of the road ahead ------------------------------------------------

## Rebuilds the predicted road offset of the next PREDICT_SECONDS from now (after a hit or a
## change of timing); a row not out yet is placed in time again.
func _refresh_ring() -> void:
	var size: int = _odo.size()
	if size == 0:
		return
	_odo[_rf % size] = _offset
	_spd[_rf % size] = _speed
	for k: int in range(1, size):
		var j: int = _rf + k
		_spd[j % size] = _speed_at(float(j) * _dt)
		_odo[j % size] = _odo[(j - 1) % size] + _spd[j % size] * _dt
	_ring_end = _rf + size - 1
	_ring_ok = true
	if _row_planned and not _row_any:
		_row_planned = false


## First frame (> now) by which the road will have run `dist` m from now; -1 beyond the ring.
func _frame_reaching(dist: float) -> int:
	if not _ring_ok or _odo.is_empty():
		return -1
	var size: int = _odo.size()
	var base: float = _odo[_rf % size]
	if _odo[_ring_end % size] - base < dist:
		return -1
	var lo: int = _rf + 1
	var hi: int = _ring_end
	while lo < hi:
		var mid: int = (lo + hi) >> 1
		if _odo[mid % size] - base >= dist:
			hi = mid
		else:
			lo = mid + 1
	return lo


## Music time at which the road will have run `dist` m (INF if not predicted).
func _arrival_time(dist: float) -> float:
	if dist <= 0.0:
		return float(_rf) * _dt
	var j: int = _frame_reaching(dist)
	if j >= 0:
		return float(j) * _dt
	if _speed > 0.0 and _setting == SETTING_MANUAL:
		return float(_rf) * _dt + dist / _speed
	return INF


func _spawn_at(type: String, s: float, c_lo: float, c_hi: float, depth: float, lanes: int,
		pattern: String, seq: int, row: int) -> int:
	var p: Patch = _take_slot()
	p.id = _next_id
	_next_id += 1
	p.type = type
	p.s = s
	p.c = (c_lo + c_hi) * 0.5
	p.width = c_hi - c_lo
	p.depth = depth
	p.lanes = lanes if lanes > 0 else _lanes_of(c_lo, c_hi)
	p.arrived_t = -INF
	p.seq = seq
	var a: Vector2 = _dir2 * (s - depth * 0.5) + _cross2 * c_lo
	var b: Vector2 = _dir2 * (s + depth * 0.5) + _cross2 * c_hi
	p.rect = Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (a - b).abs())
	var dims: Vector2 = _dims[type]
	var center: Vector2 = p.rect.get_center()
	p.node.mesh = _meshes[type]
	p.node.transform = Transform3D(_basis.scaled_local(Vector3(p.width / dims.x, 1.0, depth / dims.y)),
		Vector3(center.x, 0.0, center.y))
	p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if type == TYPE_BARRIER or type == TYPE_RAMP \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.node.visible = true
	p.node.reset_physics_interpolation()
	_live.append(p)
	var data: Dictionary = {"id": p.id, "type": type, "rect": _rect_arr(p.rect), "round": _round}
	if pattern != "":
		data["pattern"] = pattern
		data["pattern_seq"] = seq
		data["row"] = row
		data["lanes"] = lanes
	if _levas != null:
		data["wave"] = _row_wave if pattern != "" else maxi(_wave, _wave_first)
		if pattern != "" and _row_need >= 0:
			data["needs"] = NEEDS[_row_need]
	Log.event("reflexo", "terrain_spawn", data)
	return p.id


## Lanes whose inside the across span [c_lo, c_hi] touches.
func _lanes_of(c_lo: float, c_hi: float) -> int:
	var mask: int = 0
	for i: int in _lanes:
		var lo: float = -_half_road + float(i) * _lane_w
		if c_lo < lo + _lane_w - 0.01 and c_hi > lo + 0.01:
			mask |= 1 << i
	return mask


func _end(index: int) -> void:
	var p: Patch = _live[index]
	Log.event("reflexo", "terrain_end", {"id": p.id, "type": p.type})
	if p.id == _ramp_id:
		_ramp_id = -1
	if p.tidx >= 0:
		_track_patch[p.tidx] = null
		p.tidx = -1
	_live.remove_at(index)
	p.node.visible = false
	_free.append(p)


func _frames(seconds: float) -> int:
	return maxi(ceili(seconds * float(Engine.physics_ticks_per_second) - 0.0001), 1)


## Elements alive at once: rows on the road at the slowest speed (after a hit) times the most
## chunks of a row of this elo's patterns, + spare, capped.
func _auto_slots() -> int:
	var depth: float = 0.0
	for t: String in _dims:
		depth = maxf(depth, (_dims[t] as Vector2).y)
	var chunks: int = 1
	for p: Dictionary in _patterns:
		for row: Dictionary in p["rows"] as Array[Dictionary]:
			chunks = maxi(chunks, (row["types"] as Array).size())
	var v: float = (_fixed if _fixed >= 0.0 else _params.road_speed) * _table.hit_slow_factor
	if v <= 0.0:
		return MAX_SLOTS
	var length: float = _table.spawn_distance + _table.despawn_distance + depth + _table.ramp_length
	var rows: int = ceili(length / maxf(v * _interval(1), 0.5)) + 2
	return clampi(rows * chunks + SLOT_SPARE, 1, MAX_SLOTS)


# --- D-106 rings ------------------------------------------------------------------

func _ring_center(r: Ring) -> Vector3:
	return road_point(r.s, r.c) + Vector3.UP * r.y


func _spawn_ring(s: float, c: float, y: float) -> int:
	var r: Ring = null
	if not _rings_free.is_empty():
		r = _rings_free.pop_back()
	else:
		## Pool full: the ring furthest down the road (not the one she hangs from) is reused.
		var hooked: int = _player.get_hook_ring() if _player != null else -1
		var best: int = -1
		for i: int in _ring_live.size():
			if _ring_live[i].id != hooked and (best < 0 or _ring_live[i].s > _ring_live[best].s):
				best = i
		if best < 0:
			return -1
		_end_ring(best)
		r = _rings_free.pop_back()
	r.id = _next_ring_id
	_next_ring_id += 1
	r.s = s
	r.c = c
	r.y = y
	r.node.position = _ring_center(r)
	r.node.visible = true
	r.node.reset_physics_interpolation()
	_ring_live.append(r)
	var at: Vector3 = r.node.position
	Log.event("reflexo", "ring_spawn", {"id": r.id, "pos": [at.x, at.y, at.z]})
	return r.id


func _end_ring(index: int) -> void:
	var r: Ring = _ring_live[index]
	Log.event("reflexo", "ring_end", {"id": r.id})
	if r.tidx >= 0:
		_track_ring[r.tidx] = null
		r.tidx = -1
	_ring_live.remove_at(index)
	r.node.visible = false
	_ring_marks.set_instance_transform(r.slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_rings_free.append(r)


## The rings ride the road like the elements (and sway a little); past the end they go back to
## the pool.
func _move_rings(step: float, shift3: Vector3) -> void:
	var i: int = _ring_live.size() - 1
	while i >= 0:
		var r: Ring = _ring_live[i]
		r.s += step
		r.node.position += shift3
		var ph: float = _time + float(r.id) * 0.7
		r.node.rotation = Vector3(PI * 0.5, RING_SWAY * sin(ph * TAU * RING_SWAY_HZ), 0.0)
		r.node.position.y = r.y + RING_BOB * sin(ph * TAU * RING_BOB_HZ)
		if r.s > _table.despawn_distance:
			_end_ring(i)
		i -= 1


## "auto": a ring at least every ring_interval_max, born at the horizon over a free spot.
func _advance_rings() -> void:
	var gap: float = _table.ring_interval_max
	var now: float = float(_rf) * _dt
	if _ring_next_t == INF:
		_ring_next_t = _table.first_spawn_seconds + _ring_rng.randf_range(RING_FIRST_MIN, RING_FIRST_MAX) * gap
	if now + ROUND_EPS < _ring_next_t:
		return
	if _spawn_auto_ring():
		_ring_next_t = now + _ring_rng.randf_range(RING_GAP_MIN, RING_GAP_MAX) * gap


func _spawn_auto_ring() -> bool:
	var start: int = _ring_rng.randi_range(0, _lanes - 1)
	var h: float = _ring_rng.randf_range(_table.ring_height_min, _table.ring_height_max)
	for k: int in _lanes:
		var c: float = get_lane_center((start + k) % _lanes)
		for back: float in RING_SPAWN_BACK:
			var s: float = -_table.spawn_distance + back
			if _ring_spot_free(s, c):
				return _spawn_ring(s, c, h) >= 0
	return false


## The ground under a ring at (s, c) is clear of every element, of the row on its way (they ride
## the road together, so clear now = clear always) and of the other rings.
func _ring_spot_free(s: float, c: float) -> bool:
	var g: Vector2 = _dir2 * s + _cross2 * c
	var clear: float = Player.BODY_RADIUS + RING_CLEAR
	for p: Patch in _live:
		if _rect_dist(g, p.rect) < clear:
			return false
	for r: Ring in _ring_live:
		if Vector2(r.s - s, r.c - c).length() < RING_SPACING:
			return false
	if _row_loaded and _row_planned:
		for k: int in _row_n:
			if _row_done[k] == 0 and _rect_dist(g, _chunk_rect(k, _row_front)) < clear:
				return false
	return true


func _build_rings() -> void:
	_ring_root = Node3D.new()
	_ring_root.name = RINGS_NODE
	add_child(_ring_root)
	var hoop: TorusMesh = TorusMesh.new()
	hoop.inner_radius = _table.ring_radius - RING_TUBE
	hoop.outer_radius = _table.ring_radius + RING_TUBE
	hoop.rings = 32
	hoop.ring_segments = 8
	_ring_mat = _glow(Palette.AGUA_BASE, RING_GLOW_ENERGY)
	var mark: CylinderMesh = CylinderMesh.new()
	mark.top_radius = RING_MARK_RADIUS
	mark.bottom_radius = RING_MARK_RADIUS
	mark.height = 0.004
	mark.radial_segments = 24
	mark.rings = 1
	_ring_mark_mat = _tint(Palette.AGUA_BASE, RING_MARK_ALPHA)
	_extra_mats.append(_ring_mat)
	_extra_mats.append(_ring_mark_mat)
	_ring_marks = MultiMesh.new()
	_ring_marks.transform_format = MultiMesh.TRANSFORM_3D
	_ring_marks.mesh = mark
	_ring_marks.instance_count = RING_POOL
	var marks: MultiMeshInstance3D = MultiMeshInstance3D.new()
	marks.name = RING_MARKS_NODE
	marks.multimesh = _ring_marks
	marks.material_override = _ring_mark_mat
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	## Placed by hand on every drawn frame (_on_drawn_frame), never interpolated.
	marks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ring_root.add_child(marks)
	for i: int in RING_POOL:
		var r: Ring = Ring.new()
		r.slot = i
		r.node = MeshInstance3D.new()
		r.node.name = "Argola%d" % i
		r.node.mesh = hoop
		r.node.material_override = _ring_mat
		r.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.node.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		r.node.visible = false
		_ring_root.add_child(r.node)
		_ring_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		_rings_free.append(r)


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
	_road_mat.set_shader_parameter(LANE_UNIFORM, _lanes)
	_road_mat.set_shader_parameter(&"lane_width", _lane_w)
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
	## Placed by hand on every drawn frame (_on_drawn_frame), never interpolated.
	_road.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_road)
	get_tree().process_frame.connect(_on_drawn_frame)
	## D-090 guard rails: low stone curbs with a cyan rune strip on top (D-104) along both road
	## edges, the whole road long (local x = -c: the rails are symmetric).
	var rails: ArrayMesh = ArrayMesh.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gst: SurfaceTool = SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz: float = length * 0.5
	for side: float in [-1.0, 1.0]:
		var x0: float = side * (_half_road + RAIL_OFFSET)
		var x1: float = side * (_half_road + RAIL_OFFSET + RAIL_WIDTH)
		_box(st, Vector3(minf(x0, x1), 0.0, -hz), Vector3(maxf(x0, x1), RAIL_HEIGHT, hz), 1.0, RAIL_SIDE_SHADE)
		var mid: float = (x0 + x1) * 0.5
		var half_rune: float = RAIL_WIDTH * RAIL_RUNE_WIDTH * 0.5
		_box(gst, Vector3(mid - half_rune, RAIL_HEIGHT, -hz), Vector3(mid + half_rune, RAIL_HEIGHT + RAIL_RUNE_HEIGHT, hz), 1.0, 1.0)
	st.commit(rails)
	var rail_mat: StandardMaterial3D = StandardMaterial3D.new()
	rail_mat.vertex_color_use_as_albedo = true
	rail_mat.albedo_color = RAIL_SHADE
	rail_mat.metallic = 0.0
	rail_mat.roughness = RAIL_ROUGHNESS
	rails.surface_set_material(0, rail_mat)
	gst.commit(rails)
	var rail_glow: StandardMaterial3D = _glow(RAIL_GLOW, RAIL_GLOW_ENERGY)
	rails.surface_set_material(1, rail_glow)
	_shadow = MeshInstance3D.new()
	_shadow.name = SHADOW_NODE
	_shadow.mesh = _disc()
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.visible = false
	## D-097: placed on every drawn frame under the drawn heroine (see _on_drawn_frame).
	_shadow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_shadow)
	_dust = MeshInstance3D.new()
	_dust.name = DUST_NODE
	_dust.mesh = _dust_ring()
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.visible = false
	add_child(_dust)
	var rail_mi: MeshInstance3D = MeshInstance3D.new()
	rail_mi.name = RAIL_NODE
	rail_mi.mesh = rails
	rail_mi.transform = Transform3D(_basis, Vector3.ZERO)
	add_child(rail_mi)
	_rails = rail_mi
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
	var mid: Color = SHADOW_CORE
	mid.a = SHADOW_ALPHA
	var rim: Color = SHADOW_CORE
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
	## Faded with the height (alpha): transparent from the start, no pipeline change later.
	ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.surface_set_material(1, ring)
	_extra_mats.append(mat)
	_extra_mats.append(ring)
	_shadow_mat = mat
	_shadow_ring = ring
	return mesh


## D-091 unit landing dust ring (soft inner and outer edges), faded by its material alpha.
func _dust_ring() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid: Color = Color.WHITE
	var clear: Color = Color.TRANSPARENT
	for i: int in SEGMENTS * 2:
		var a0: float = TAU * float(i) / float(SEGMENTS * 2)
		var a1: float = TAU * float(i + 1) / float(SEGMENTS * 2)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		_tri_c(st, d0 * 0.5, clear, d0 * 0.8, solid, d1 * 0.8, solid, Vector3.UP)
		_tri_c(st, d0 * 0.5, clear, d1 * 0.8, solid, d1 * 0.5, clear, Vector3.UP)
		_tri_c(st, d0 * 0.8, solid, d0, clear, d1, clear, Vector3.UP)
		_tri_c(st, d0 * 0.8, solid, d1, clear, d1 * 0.8, solid, Vector3.UP)
	st.commit(mesh)
	_dust_mat = StandardMaterial3D.new()
	_dust_mat.vertex_color_use_as_albedo = true
	_dust_mat.albedo_color = DUST_COLOR
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.render_priority = -1
	mesh.surface_set_material(0, _dust_mat)
	_extra_mats.append(_dust_mat)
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


## Lowest s (along the road, the horizon side) of rect `r`.
func _span_min(r: Rect2) -> float:
	var lo: float = INF
	for v: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		lo = minf(lo, v.dot(_dir2))
	return lo


static func _rect_dist(p: Vector2, r: Rect2) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz: float = maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dz).length()


static func _inside(r: Rect2, x: float, z: float) -> bool:
	return x >= r.position.x and x <= r.end.x and z >= r.position.y and z <= r.end.y


static func _rect_arr(r: Rect2) -> Array:
	return [r.position.x, r.position.y, r.size.x, r.size.y]


# --- D-109 waves (tests/CONTRATO_levas_reflexo.md) --------------------------------------------
# With the "auto" road the rows arrive in waves of wave_seconds separated by a breather (no
# arrival). Every wave has a step of the curve (res://data/levas_reflexo.tres): road speed,
# interval, lanes blocked at once, types mixed and stretches that need the jump, the hook or the
# dash. A new type debuts alone (its introduction, then nothing new until it is gone) on a calmer
# wave; a hit drops one step on the next wave. Frames count from the terrain's match frame.

const NEED_JUMP: String = "pulo"
const NEED_HOOK: String = "gancho"
const NEED_DASH: String = "investida"
const NEEDS: PackedStringArray = [NEED_JUMP, NEED_HOOK, NEED_DASH]
## Waves kept in the per-wave tables (a 5 min match has ~20; wave_start is for tests).
const MAX_WAVES: int = 96
## The last arrival of a wave is at least this many frames before its breather.
const WAVE_END_FRAMES: int = 1
## Outside a debut wave, a skill stretch comes after this fraction of the wave.
const NEEDS_AT: float = 0.4
## The hook stretch brings a ring this far (m) past the far side of its wall.
const NEED_RING_GAP: float = 2.0
## Rows of the end of the wave reserved for a skill stretch still to come.
const NEEDS_LATE_ROWS: int = 3
## Reaction (s) for an elo missing from BalanceRunner.TYPICAL_REACTION_MS.
const NEED_REACTION_FALLBACK: float = 0.45
const LEVEL_UNKNOWN: int = 0
const LEVEL_PLANNED: int = 1
const LEVEL_ACTUAL: int = 2

## A wave or a breather started (the mode updates the "Leva N" banner in the same frame).
signal wave_changed

var _levas: LevasReflexo = null
var _wave_first: int = 1
## Wave now (the next one in a breather; 0 before the first), breather, hits since the last wave
## started (the breather counts) and the step of the wave now.
var _wave: int = 0
var _breather: bool = false
var _wave_hits: int = 0
var _wave_level: int = 0
## Frames: start of the first wave, threats of one wave, wave + breather.
var _wave_f1: int = 0
var _wave_frames: int = 1
var _cycle_frames: int = 1
## Per wave: step (planned, then actual), debut type ("" = none) and whether it was planned.
var _levels: PackedInt32Array = PackedInt32Array()
var _level_set: PackedByteArray = PackedByteArray()
var _debuts: PackedStringArray = PackedStringArray()
var _planned: PackedByteArray = PackedByteArray()
## The wave the rows are being chosen for, its types, skill stretches left/done, introduction to
## place and the pattern sequence of the last introduction (nothing new while it is on the road).
var _plan_wave: int = 1
var _theme: Dictionary = {}
var _needs_left: int = 0
var _needs_done: int = 0
var _intro_left: bool = false
var _intro_seq: int = -1
var _debut_next: int = 0
## The loaded row: its skill (index in NEEDS, -1 = none) and its wave.
var _row_need: int = -1
var _row_wave: int = 0
## Planned arrival of the last stretch of each skill, the elo's reaction and its obstacle types
## without the ramp.
var _need_last_t: PackedFloat64Array = PackedFloat64Array()
var _reaction: float = 0.3
var _n_types: int = 1
## D-110 hazards of the wave now (tests/CONTRATO_projeteis_d110.md): their own step H (-1 = no
## hazards), the type debuting ("" = none), the types released (only the new one on a debut),
## how many of them may share the wave, the cap in the air and the minimum launch interval (s).
## _haz_start_level/_haz_start_debuted come from the scenario key hazard_start.
var _haz_level: int = -1
var _haz_new: String = ""
var _haz_types: PackedStringArray = PackedStringArray()
var _haz_mix: int = 0
var _haz_in_air: int = 0
var _haz_interval: float = 0.0
var _haz_debuted: int = 0
var _haz_start_level: int = 0
var _haz_start_debuted: int = 0


## D-110 (test key hazard_start): the first wave with hazards is on step `level` with the first
## `debuted` types of hazard_order already debuted (call before enable_waves).
func set_hazard_start(level: int, debuted: int) -> void:
	_haz_start_level = maxi(level, 0)
	_haz_start_debuted = maxi(debuted, 0)


## D-109: the "auto" road comes in waves, the first one numbered `start` (its step is start - 1).
func enable_waves(start: int) -> void:
	if _setting != SETTING_AUTO:
		return
	_levas = LevasReflexo.load_data()
	if _levas == null or _levas.steps.is_empty():
		_levas = null
		return
	_wave_first = clampi(start, 1, MAX_WAVES - 2)
	_wave_f1 = maxi(roundi(_table.first_spawn_seconds / _dt), 0)
	_wave_frames = maxi(roundi(_levas.wave_seconds / _dt), 1)
	_cycle_frames = _wave_frames + maxi(roundi(_levas.breather_seconds / _dt), 1)
	_levels.resize(MAX_WAVES)
	_levels.fill(0)
	_level_set.resize(MAX_WAVES)
	_level_set.fill(LEVEL_UNKNOWN)
	_debuts.resize(MAX_WAVES)
	_debuts.fill("")
	_planned.resize(MAX_WAVES)
	_planned.fill(0)
	_need_last_t.resize(NEEDS.size())
	_need_last_t.fill(-INF)
	_reaction = float(BalanceRunner.TYPICAL_REACTION_MS.get(_params.elo, 0.0)) / BalanceRunner.MS_PER_SECOND
	if _reaction <= 0.0:
		_reaction = NEED_REACTION_FALLBACK
	_n_types = 0
	for t: String in _params.types:
		if t != TYPE_RAMP:
			_n_types += 1
	_n_types = maxi(_n_types, 1)
	_haz_level = -1
	_haz_debuted = mini(_haz_start_debuted, _levas.hazard_order.size())
	_wave_plan_begin(_wave_first)
	_speed = _speed_at(0.0)
	_ring_ok = false


func get_wave() -> int:
	if _track != null:
		return _wave_here().x if _ticked else 0
	return _wave


func is_breather() -> bool:
	if _track != null:
		return _ticked and _wave_here().y == 1
	return _breather


func get_wave_level() -> int:
	if _track != null:
		return clampi(get_wave() - 1, 0, _levas.last_level()) if _ticked else 0
	return _wave_level


func has_waves() -> bool:
	return _levas != null


## Seconds since the wave now started (0 in a breather or before the first).
func wave_elapsed() -> float:
	if _track != null:
		var here: Vector2i = _wave_here()
		if _wave == 0 or here.y == 1 or here.x != _wave:
			return 0.0
		return float(_rf - _wave_rf) * _dt
	if _levas == null or _wave == 0 or _breather:
		return 0.0
	return float(_rf - _wave_frame(_wave)) * _dt


## Text of the banner before wave `n`.
func wave_banner(n: int) -> String:
	return _levas.banner_format % n if _levas != null else ""


## D-109: an automatic hazard that takes `seconds` to resolve may be launched now: from wave
## hazard_first_wave on, never in a breather, and only if it resolves before the wave ends.
func hazards_open(seconds: float) -> bool:
	if _levas == null:
		return true
	if _track != null:
		return _track_hazards_open()
	if _wave < _levas.hazard_first_wave or _breather:
		return false
	return float(_wave_frame(_wave) + _wave_frames - (_rf + 1)) * _dt >= seconds


func _wave_frame(n: int) -> int:
	return _wave_f1 + (n - _wave_first) * _cycle_frames


## Wave whose window (wave + the breather after it) holds frame `j`; the first before it.
func _wave_of_frame(j: int) -> int:
	if j < _wave_f1:
		return _wave_first
	return mini(_wave_first + (j - _wave_f1) / _cycle_frames, MAX_WAVES - 1)


## Frame `j` if a row may arrive then, else the first frame of the next wave.
func _wave_fit_frame(j: int) -> int:
	var k: int = _wave_of_frame(j)
	var f0: int = _wave_frame(k)
	if j < f0:
		return f0
	if j <= f0 + _wave_frames - 1 - WAVE_END_FRAMES:
		return j
	return _wave_frame(k + 1)


## Step of wave `k` (actual or planned; the last known one before it otherwise).
func _level_of(k: int) -> int:
	var i: int = clampi(k, _wave_first, MAX_WAVES - 1)
	while i > _wave_first and _level_set[i] == LEVEL_UNKNOWN:
		i -= 1
	if _level_set[i] == LEVEL_UNKNOWN:
		return clampi(_wave_first - 1, 0, _levas.last_level())
	return _levels[i]


func _level_speed(level: int) -> float:
	return _params.road_speed + _levas.step_value(level, LevasReflexo.KEY_SPEED) * (_params.road_speed_max - _params.road_speed)


func _level_interval(level: int) -> float:
	return maxf(_params.spawn_interval * _levas.step_value(level, LevasReflexo.KEY_INTERVAL), _table.min_spawn_interval)


## D-112: lanes blocked at once on step `level` = min(step, elo cap, lanes - 1).
func _level_blocked(level: int) -> int:
	var cap: int = mini(_params.max_blocked_lanes, _lanes - 1)
	return mini(int(_levas.step_value(level, LevasReflexo.KEY_MAX_BLOCKED)), cap)


func _level_mix(level: int) -> int:
	return mini(int(_levas.step_value(level, LevasReflexo.KEY_MIX)), _n_types)


func _level_skills(level: int) -> int:
	return int(_levas.step_value(level, LevasReflexo.KEY_SKILLS))


## Road speed at music time `t` with the waves: the step of the wave (a breather keeps the wave
## before it), eased in over speed_ease_seconds from the start of each wave.
func _wave_speed_at(t: float) -> float:
	var j: int = roundi(t / _dt)
	var k: int = _wave_of_frame(j)
	var v: float = _level_speed(_level_of(k))
	if k > _wave_first:
		var tau: float = float(j - _wave_frame(k)) * _dt
		var ease: float = _table.speed_ease_seconds
		if tau >= 0.0 and tau < ease - ROUND_EPS:
			v = lerpf(_level_speed(_level_of(k - 1)), v, clampf(tau / maxf(ease, 0.001), 0.0, 1.0))
	return v


## Wave and breather changes of this frame (logged).
func _tick_waves() -> void:
	var j: int = _rf
	if _wave == 0:
		if j >= _wave_frame(_wave_first):
			_begin_wave(_wave_first)
		return
	if not _breather:
		if j >= _wave_frame(_wave) + _wave_frames:
			_breather = true
			_wave += 1
			Log.event("reflexo", "breather", {"next_wave": _wave})
			wave_changed.emit()
	elif j >= _wave_frame(_wave):
		_breather = false
		_begin_wave(_wave)


func _begin_wave(n: int) -> void:
	if _planned[n] == 0:
		_wave_plan_begin(n)
	var debut: String = _debuts[n]
	var level: int = clampi(n - 1, 0, _levas.last_level())
	if n != _wave_first:
		level = _levas.next_level(_wave_level, _wave_hits, debut != "")
	var hits_prev: int = _wave_hits
	_wave_hits = 0
	if _level_set[n] == LEVEL_UNKNOWN or _levels[n] != level:
		_ring_ok = false
	_levels[n] = level
	_level_set[n] = LEVEL_ACTUAL
	if n + 1 < MAX_WAVES and _level_set[n + 1] == LEVEL_PLANNED:
		_levels[n + 1] = _levas.next_level(level, 0, _debuts[n + 1] != "")
	_wave = n
	_wave_level = level
	_hazard_plan(n, hits_prev)
	wave_changed.emit()
	Log.event("reflexo", "wave", {
		"wave": n, "level": level, "speed": _level_speed(level), "interval": _level_interval(level),
		"max_blocked": _level_blocked(level), "mix": _level_mix(level), "skills": _level_skills(level),
		"hazards": n >= _levas.hazard_first_wave, "new_type": debut, "hits_prev": hits_prev,
		"hazard_level": _haz_level, "hazard_new": _haz_new, "hazard_types": Array(_haz_types),
		"hazard_mix": _haz_mix, "max_in_air": _haz_in_air, "min_interval": _haz_interval,
	})


## D-110: hazard plan of wave `n` (once per wave). F = first wave with hazards of the match:
## H(F) = hazard_start level (0); after it a hit drops H, a debut keeps it, else it climbs.
## Wave F + j * hazard_debut_every debuts hazard_order[j] (counting from the types debuted by
## hazard_start, whose next debut is one period after F); a debut wave has only the new type.
func _hazard_plan(n: int, hits_prev: int) -> void:
	var first: int = maxi(_levas.hazard_first_wave, _wave_first)
	_haz_new = ""
	_haz_types.clear()
	if n < first:
		_haz_level = -1
		_haz_mix = 0
		_haz_in_air = 0
		_haz_interval = 0.0
		return
	var order: PackedStringArray = _levas.hazard_order
	var every: int = maxi(_levas.hazard_debut_every, 1)
	var j: int = n - first
	var shift: int = 1 if _haz_start_debuted > 0 else 0
	if j % every == 0 and j / every - shift >= 0 and _haz_debuted < order.size():
		_haz_new = order[_haz_debuted]
	if _haz_level < 0:
		_haz_level = clampi(_haz_start_level, 0, _levas.hazard_last_level())
	else:
		_haz_level = _levas.next_hazard_level(_haz_level, hits_prev, _haz_new != "")
	if _haz_new != "":
		_haz_debuted += 1
		_haz_types.append(_haz_new)
		_haz_mix = 1
	else:
		for i: int in _haz_debuted:
			_haz_types.append(order[i])
		_haz_mix = mini(int(_levas.hazard_value(_haz_level, LevasReflexo.KEY_HAZARD_MIX)), _haz_debuted)
	_haz_in_air = int(_levas.hazard_value(_haz_level, LevasReflexo.KEY_MAX_IN_AIR))
	_haz_interval = _levas.hazard_value(_haz_level, LevasReflexo.KEY_MIN_INTERVAL)


## D-110: hazard plan of the wave now (see _hazard_plan); level -1 = no hazards in it.
func get_hazard_level() -> int:
	return _haz_level if _levas != null and _wave > 0 else -1


func get_hazard_new() -> String:
	return _haz_new


## Types released in the wave now (read only: the array is reused).
func get_hazard_types() -> PackedStringArray:
	return _haz_types


func get_hazard_mix() -> int:
	return _haz_mix


func get_hazard_max_in_air() -> int:
	return _haz_in_air


func get_hazard_min_interval() -> float:
	return _haz_interval


## A hit: the planned step of the next wave drops already (its rows still to come follow it).
func _wave_hit() -> void:
	if _levas == null or _track != null or _plan_wave <= _wave or _wave == 0:
		return
	var k: int = _plan_wave
	if _level_set[k] == LEVEL_PLANNED and k == _wave + 1:
		var level: int = _levas.next_level(_wave_level, _wave_hits, _debuts[k] != "")
		if level != _levels[k]:
			_levels[k] = level
			_ring_ok = false


## The rows to come are now chosen for wave `k`: its debut (never two waves in a row), planned
## step, types and skill stretches.
func _wave_plan_begin(k: int) -> void:
	_plan_wave = k
	_planned[k] = 1
	var debut: String = ""
	if k == _wave_first or _debuts[k - 1] == "":
		debut = _next_debut()
	_debuts[k] = debut
	if _level_set[k] != LEVEL_ACTUAL:
		var level: int = clampi(k - 1, 0, _levas.last_level())
		if k != _wave_first:
			level = _levas.next_level(_level_of(k - 1), _wave_hits if k - 1 == _wave else 0, debut != "")
		_levels[k] = level
		_level_set[k] = LEVEL_PLANNED
	var lvl: int = _levels[k]
	_needs_left = _level_skills(lvl)
	_needs_done = 0
	_intro_left = debut != ""
	_pick_theme(lvl, debut)
	_ring_ok = false


## Next type of the elo (in its order) with an introduction ready; "" when none is left.
func _next_debut() -> String:
	while _debut_next < _params.types.size():
		var t: String = _params.types[_debut_next]
		_debut_next += 1
		if _seen.has(t):
			continue
		if not _intro_of(t).is_empty():
			return t
	return ""


func _intro_of(t: String) -> Dictionary:
	for p: Dictionary in _patterns:
		if str(p["intro"]) != t:
			continue
		var ready: bool = true
		for pt: String in p["types"] as PackedStringArray:
			if pt != t and not _seen.has(pt):
				ready = false
		if ready:
			return p
	return {}


## Types of the wave (the ramp does not count): the debut, the barrier of the skill stretches and
## seen types drawn up to the mix of the step.
func _pick_theme(level: int, debut: String) -> void:
	_theme.clear()
	if debut != "":
		_theme[TYPE_BARRIER if debut == TYPE_RAMP else debut] = true
	if _level_skills(level) > 0:
		_theme[TYPE_BARRIER] = true
	var mix: int = _level_mix(level)
	var cands: Array[String] = []
	for t: String in _params.types:
		if t != TYPE_RAMP and _seen.has(t) and not _theme.has(t):
			cands.append(t)
	while _theme.size() < mix and not cands.is_empty():
		var i: int = _rng.randi_range(0, cands.size() - 1)
		_theme[cands[i]] = true
		cands.remove_at(i)


## Frame the next row could arrive at, at the soonest.
func _est_next_frame() -> int:
	var lvl: int = _levels[_plan_wave]
	var travel: float = (_table.spawn_distance + _table.hero_line) / maxf(_level_speed(lvl), 0.1)
	var e: float = float(_rf) * _dt + travel
	if _last_t > -INF:
		e = maxf(e, _last_t + _level_interval(lvl))
	return maxi(roundi(e / _dt), _wave_frame(_plan_wave))


func _seq_alive(seq: int) -> bool:
	for p: Patch in _live:
		if p.seq == seq:
			return true
	return false


## Next pattern with the waves (see the section head).
func _pick_wave_pattern() -> Dictionary:
	if _intro_seq >= 0:
		if _seq_alive(_intro_seq):
			return {}
		_intro_seq = -1
	var est: int = _est_next_frame()
	while est > _wave_frame(_plan_wave) + _wave_frames - 1 - WAVE_END_FRAMES and _plan_wave < MAX_WAVES - 2:
		_wave_plan_begin(_plan_wave + 1)
		est = _est_next_frame()
	var lvl: int = _levels[_plan_wave]
	if _intro_left:
		## A debut wave brings its skill stretches first, then the introduction alone.
		if _needs_left > 0:
			var first: Dictionary = _pick_need_pattern(est)
			if not first.is_empty():
				return first
		_intro_left = false
		var intro: Dictionary = _intro_of(_debuts[_plan_wave])
		if intro.is_empty():
			_debuts[_plan_wave] = ""
		else:
			for pt: String in intro["types"] as PackedStringArray:
				_seen[pt] = true
			_intro_seq = _pat_seq + 1
			return intro
	var start: int = _wave_frame(_plan_wave)
	var late: int = start + _wave_frames - roundi(float(NEEDS_LATE_ROWS) * _level_interval(lvl) / _dt)
	if _needs_left > 0 and (est >= start + roundi(NEEDS_AT * float(_wave_frames)) or est >= late):
		var np: Dictionary = _pick_need_pattern(est)
		if not np.is_empty():
			return np
	var normals: Array[Dictionary] = []
	var blocked: int = _level_blocked(lvl)
	for p: Dictionary in _patterns:
		if str(p["intro"]) != "" or int(p["need_index"]) >= 0 or int(p["blocked"]) > blocked:
			continue
		var ok: bool = true
		for pt: String in p["types"] as PackedStringArray:
			if not _seen.has(pt) or (pt != TYPE_RAMP and not _theme.has(pt)):
				ok = false
		if ok:
			normals.append(p)
	if normals.is_empty():
		return {}
	return normals[_rng.randi_range(0, normals.size() - 1)]


## A skill stretch whose skill is ready again by `est` (recharge + reaction since the last one).
func _pick_need_pattern(est: int) -> Dictionary:
	var cands: Array[Dictionary] = []
	for p: Dictionary in _patterns:
		var i: int = int(p["need_index"])
		if i < 0:
			continue
		if _need_last_t[i] > -INF and float(est) * _dt < _need_last_t[i] + _need_gap(i):
			continue
		cands.append(p)
	if cands.is_empty():
		return {}
	_needs_left -= 1
	_needs_done += 1
	return cands[_rng.randi_range(0, cands.size() - 1)]


## Recharge of the skill + the elo's reaction (two stretches of it never closer in time).
func _need_gap(i: int) -> float:
	var cd: float = 6.0
	if _player != null and _player.kit != null:
		match NEEDS[i]:
			NEED_JUMP:
				cd = _player.kit.space_jump_cooldown
			NEED_HOOK:
				cd = _player.kit.r_hook_cooldown
			NEED_DASH:
				cd = _player.kit.e_dash_cooldown
	return cd + _reaction


## Earliest arrival of the loaded row for its skill (-INF without one).
func _need_ready_t() -> float:
	if _row_need < 0 or _need_last_t[_row_need] == -INF:
		return -INF
	return _need_last_t[_row_need] + _need_gap(_row_need)


func _row_interval() -> float:
	if _levas == null:
		return _interval(_round)
	return _level_interval(_levels[clampi(_row_wave, 0, MAX_WAVES - 1)])


## The hook stretch: a ring past the far side of its wall, over a lane, at ring height.
func _spawn_need_ring() -> void:
	var s: float = _row_front - _table.barrier_depth - NEED_RING_GAP
	var lane: int = _ring_rng.randi_range(0, _lanes - 1)
	_spawn_ring(s, get_lane_center(lane), _ring_rng.randf_range(_table.ring_height_min, _table.ring_height_max))


static func _popcount(x: int) -> int:
	var n: int = 0
	var v: int = x
	while v != 0:
		n += v & 1
		v >>= 1
	return n


# --- D-113 the built track (tests/CONTRATO_pista_d113.md) --------------------------------------
# With the "auto" road and the waves on (the game of the menu) the whole track is built at the start
# (ReflexoTrack, res://data/pista_reflexo.tres): the road stops (speed 0, offset fixed), the
# elements and rings stay put in the world and only the ones near her are live (pooled slots,
# D-002); she walks the track and the camera follows her. The waves are the sections of the track,
# by her position: the "wave" log when she enters a section, "breather" when she leaves it. A tide
# comes from behind at tide_speed of the section: reaching her is one hit and a push forward to the
# nearest free spot ahead of it.

const TYPE_TIDE: String = "mare"
## The road shader's play-area dimming is off on the built track (the mesh follows her).
const TRACK_ARENA_HALF: float = 100000.0
## No hazard is launched in the last metres of a section (she would leave it before the hit).
const HAZARD_END_MARGIN: float = 1.0
## No hazard is launched with a skill wall less than this far (m) ahead of her or behind her.
const WALL_QUIET_AHEAD: float = 4.0
const WALL_QUIET_BEHIND: float = 3.0
## Free spot search for the tide push and the hazard aim (m).
const TIDE_SEARCH_STEP: float = 0.5
const TIDE_SEARCH_AHEAD: float = 8.0
const AIM_ALONG: PackedFloat32Array = [0.0, 1.0, 2.0, -1.0, 3.0, -1.8, 4.0, 5.0]
const AIM_STEP: float = 0.75
const TRACK_SIGNS: PackedFloat32Array = [1.0, -1.0]
## Tide look: a glowing front line across the road and a fading wash behind it (m, alpha).
const TIDE_NODE: String = "Mare"
const TIDE_WASH_DEPTH: float = 12.0
const TIDE_WASH_ALPHA: float = 0.5
const TIDE_LINE_DEPTH: float = 0.3
const TIDE_LINE_HEIGHT: float = 0.12
const TIDE_LINE_ENERGY: float = 2.2
const TIDE_Y: float = 0.02

var _track: ReflexoTrack = null
var _pista: PistaReflexo
var _seed_value: int = -1
## Along coordinate (s) of progress 0 (progress = _origin - s).
var _origin: float = 0.0
## Live slot of each track element / ring (null = not live).
var _track_patch: Array[Patch] = []
var _track_ring: Array[Ring] = []
var _ticked: bool = false
## Frame the wave now began and the last wave whose breather was logged.
var _wave_rf: int = 0
var _breather_logged: int = 0
## Hazard launch marks passed in the wave now (min_hazards per section, by her position).
var _haz_mark: int = 0
## Tide front (progress) and seconds left before it may hit again.
var _tide: float = 0.0
var _tide_left: float = 0.0
var _tide_root: Node3D
## Where the road mesh and the rails are (snapped to the road tile: the pattern stays put).
var _road_base: Vector3 = Vector3.ZERO
var _rails: MeshInstance3D


## D-113: builds the whole track for a match of `duration` s (the mode calls it after
## enable_waves). False when this road is not "auto" with the waves (nothing changes then).
func build_track(duration: float) -> bool:
	if _setting != SETTING_AUTO or _levas == null or _player == null:
		return false
	_pista = PistaReflexo.load_data()
	if _pista == null:
		return false
	_track = ReflexoTrack.new()
	_track.build(_pista, _levas, _params, _table, _patterns, _dims, _lanes, _lane_w, duration, _seed_value,
		_player.kit)
	var start: float = 0.0
	if _wave_first > 1:
		start = _track.section_range(_wave_first).x - _track.breather_len
	_origin = along(_player.global_position) + start
	_tide = start - _pista.tide_start_gap
	_track_patch.resize(_track.size())
	_track_ring.resize(_track.r_p.size())
	_next_id = _track.size()
	_next_ring_id = _track.r_p.size()
	while _slots < MAX_SLOTS:
		_free.append(_new_slot())
	_speed = 0.0
	_road_mat.set_shader_parameter(&"arena_half", TRACK_ARENA_HALF)
	_build_tide()
	_place_tide()
	_follow_road()
	_cull_track()
	Log.event("reflexo", "track", {"seed": _seed_value, "length": _track.length, "sections": _track.count,
		"elements": _track.size(), "rings": _track.r_p.size()})
	return true


func has_track() -> bool:
	return _track != null


## Every element of the track (live or not): {id, type, rect (world), section, needs, pattern_seq}.
func get_track() -> Array:
	var out: Array = []
	if _track == null:
		return out
	for k: int in _track.size():
		out.append({"id": k, "type": _track.e_type[k], "rect": _track_rect(k), "section": _track.e_section[k],
			"needs": _track.e_needs[k], "pattern_seq": _track.e_seq[k]})
	return out


## The rings of the track: {id, position (center, world)}.
func get_track_rings() -> Array:
	var out: Array = []
	if _track == null:
		return out
	for q: int in _track.r_p.size():
		out.append({"id": q, "position": road_point(_origin - _track.r_p[q], _track.r_c[q]) + Vector3.UP * _track.r_y[q]})
	return out


func get_track_length() -> float:
	return _track.length if _track != null else 0.0


func get_section_count() -> int:
	return _track.count if _track != null else 0


func get_section_range(n: int) -> Vector2:
	return _track.section_range(n) if _track != null else Vector2.ZERO


func get_track_origin() -> float:
	return _origin


func get_progress() -> float:
	return _progress() if _track != null else 0.0


func get_tide_progress() -> float:
	return _tide


## Her progress along the track (m).
func _progress() -> float:
	if _player == null:
		return 0.0
	var p: Vector3 = _player.global_position
	return _origin - Vector2(p.x, p.z).dot(_dir2)


## Wave (x) and breather (y = 1) where she is now.
func _wave_here() -> Vector2i:
	return _track.wave_at(_progress())


## World rectangle of track element `k`.
func _track_rect(k: int) -> Rect2:
	var a: Vector2 = _dir2 * (_origin - _track.e_p1[k]) + _cross2 * _track.e_c0[k]
	var b: Vector2 = _dir2 * (_origin - _track.e_p0[k]) + _cross2 * _track.e_c1[k]
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (a - b).abs())


## One physics frame on the built track (the road does not move).
func _track_frame(delta: float) -> void:
	_last_step = 0.0
	_speed = 0.0
	_ticked = true
	_ripple_mat.albedo_color.a = RIPPLE_ALPHA * (0.75 + 0.25 * sin(_time * TAU * RIPPLE_PULSE_HZ))
	var pulse: float = 1.0 + GLOW_PULSE * sin(_time * TAU * GLOW_PULSE_HZ)
	_barrier_glow.emission_energy_multiplier = BARRIER_GLOW_ENERGY * pulse
	_ramp_glow.emission_energy_multiplier = RAMP_GLOW_ENERGY * pulse
	_cull_track()
	_guard_player()
	_unblock_player()
	_sway_rings()
	_track_sections()
	_move_tide(delta)
	if _player != null:
		_player.sync_hook()
	_update_player()
	if _player != null:
		_prev_p2 = Vector2(_player.global_position.x, _player.global_position.z)
	_follow_road()


## Live elements and rings = the ones in [her - active_behind, her + active_ahead] (the hole she
## sinks into, the ramp she is on and the ring she hangs from stay).
func _cull_track() -> void:
	if _player == null:
		return
	var me: float = _progress()
	var w0: float = me - _pista.active_behind
	var w1: float = me + _pista.active_ahead
	var i: int = _live.size() - 1
	while i >= 0:
		var p: Patch = _live[i]
		if p.tidx >= 0 and p.id != _fall_id and p.id != _ramp_id \
				and (_track.e_p1[p.tidx] < w0 or _track.e_p0[p.tidx] > w1):
			_end(i)
		i -= 1
	var n: int = _track.size()
	var k: int = _track.lower(w0 - _track.max_depth)
	while k < n and _track.e_p0[k] <= w1:
		if _track_patch[k] == null and _track.e_p1[k] >= w0:
			_activate(k)
		k += 1
	var hooked: int = _player.get_hook_ring()
	var j: int = _ring_live.size() - 1
	while j >= 0:
		var r: Ring = _ring_live[j]
		if r.tidx >= 0 and r.id != hooked and (_track.r_p[r.tidx] < w0 or _track.r_p[r.tidx] > w1):
			_end_ring(j)
		j -= 1
	var nr: int = _track.r_p.size()
	var q: int = _track.ring_lower(w0)
	while q < nr and _track.r_p[q] <= w1:
		if _track_ring[q] == null:
			_activate_ring(q)
		q += 1


## Track element `k` goes live in a pooled slot (none free: it waits, the pool is MAX_SLOTS).
func _activate(k: int) -> void:
	if _free.is_empty():
		return
	var p: Patch = _free.pop_back()
	var p0: float = _track.e_p0[k]
	var p1: float = _track.e_p1[k]
	p.id = k
	p.tidx = k
	p.type = _track.e_type[k]
	p.s = _origin - (p0 + p1) * 0.5
	p.c = (_track.e_c0[k] + _track.e_c1[k]) * 0.5
	p.width = _track.e_c1[k] - _track.e_c0[k]
	p.depth = p1 - p0
	p.lanes = _track.e_lanes[k]
	p.arrived_t = -INF
	p.seq = _track.e_seq[k]
	p.rect = _track_rect(k)
	var dims: Vector2 = _dims[p.type]
	var center: Vector2 = p.rect.get_center()
	p.node.mesh = _meshes[p.type]
	p.node.transform = Transform3D(_basis.scaled_local(Vector3(p.width / dims.x, 1.0, p.depth / dims.y)),
		Vector3(center.x, 0.0, center.y))
	p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if p.type == TYPE_BARRIER or p.type == TYPE_RAMP \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.node.visible = true
	p.node.reset_physics_interpolation()
	_live.append(p)
	_track_patch[k] = p
	var data: Dictionary = {"id": k, "type": p.type, "rect": _rect_arr(p.rect), "round": _round,
		"pattern": _track.e_pattern[k], "pattern_seq": p.seq, "row": _track.e_row[k], "lanes": p.lanes,
		"wave": _track.e_section[k]}
	if _track.e_needs[k] != "":
		data["needs"] = _track.e_needs[k]
	Log.event("reflexo", "terrain_spawn", data)


func _activate_ring(q: int) -> void:
	if _rings_free.is_empty():
		return
	var r: Ring = _rings_free.pop_back()
	r.id = q
	r.tidx = q
	r.s = _origin - _track.r_p[q]
	r.c = _track.r_c[q]
	r.y = _track.r_y[q]
	r.node.position = _ring_center(r)
	r.node.visible = true
	r.node.reset_physics_interpolation()
	_ring_live.append(r)
	_track_ring[q] = r
	var at: Vector3 = r.node.position
	Log.event("reflexo", "ring_spawn", {"id": r.id, "pos": [at.x, at.y, at.z]})


## The rings stay put and only sway a little.
func _sway_rings() -> void:
	for r: Ring in _ring_live:
		var ph: float = _time + float(r.id) * 0.7
		r.node.rotation = Vector3(PI * 0.5, RING_SWAY * sin(ph * TAU * RING_SWAY_HZ), 0.0)
		r.node.position.y = r.y + RING_BOB * sin(ph * TAU * RING_BOB_HZ)


## Waves by her position: "breather" when she passes the end of the wave under way, "wave" when she
## enters a later section.
func _track_sections() -> void:
	if _player == null:
		return
	var p: float = _progress()
	if _wave > 0 and _breather_logged < _wave and p >= _track.section_range(_wave).y:
		_breather_logged = _wave
		Log.event("reflexo", "breather", {"next_wave": _wave + 1})
		wave_changed.emit()
	var here: Vector2i = _track.wave_at(p)
	if here.y == 0 and here.x > _wave and here.x >= _wave_first:
		_begin_track_wave(here.x)


func _begin_track_wave(n: int) -> void:
	var level: int = clampi(n - 1, 0, _levas.last_level())
	var hits_prev: int = _wave_hits
	_wave_hits = 0
	_wave = n
	_wave_level = level
	_wave_rf = _rf
	_breather = false
	_haz_mark = 0
	_hazard_plan(n, hits_prev)
	wave_changed.emit()
	var debut: String = _track.debuts[n] if n < _track.debuts.size() else ""
	Log.event("reflexo", "wave", {
		"wave": n, "level": level, "speed": 0.0, "interval": _level_interval(level),
		"max_blocked": _level_blocked(level), "mix": _level_mix(level), "skills": _level_skills(level),
		"hazards": n >= _levas.hazard_first_wave, "new_type": debut, "hits_prev": hits_prev,
		"hazard_level": _haz_level, "hazard_new": _haz_new, "hazard_types": Array(_haz_types),
		"hazard_mix": _haz_mix, "max_in_air": _haz_in_air, "min_interval": _haz_interval,
	})


## Hazards may be launched now: she is inside the wave under way (not in a breather, not about to
## leave it) and it has hazards.
func _track_hazards_open() -> bool:
	if _haz_level < 0 or _wave == 0:
		return false
	var p: float = _progress()
	var here: Vector2i = _track.wave_at(p)
	if here.y == 1 or here.x != _wave:
		return false
	## Never the same place and moment as a skill wall (she is busy with the skill there).
	if _track.near_wall(p, WALL_QUIET_AHEAD, WALL_QUIET_BEHIND):
		return false
	return p <= _track.section_range(_wave).y - HAZARD_END_MARGIN


## D-113 "by her position": the section has min_hazards launch marks spread over it; one is due when
## she reached it (the mode launches then even before the time pacing).
func hazard_due() -> bool:
	if _track == null or _wave == 0 or _haz_level < 0:
		return false
	var m: int = PistaReflexo.at_i(_pista.min_hazards, _wave)
	if m <= 0 or _haz_mark >= m:
		return false
	var r: Vector2 = _track.section_range(_wave)
	return _progress() >= r.x + float(_haz_mark) * (r.y - r.x) / float(m)


## An automatic hazard was launched: the due mark (if any) is spent.
func hazard_launched() -> void:
	if hazard_due():
		_haz_mark += 1


## The tide advances (tide_speed of her section); reaching her (on the ground) is one hit and a push
## forward to the nearest free spot ahead of it, at most once per tide_hit_cooldown.
func _move_tide(delta: float) -> void:
	if _player == null:
		return
	var here: Vector2i = _wave_here()
	_tide += PistaReflexo.at_f(_pista.tide_speed, maxi(here.x, 1)) * delta
	_tide_left = maxf(_tide_left - delta, 0.0)
	_place_tide()
	if _player.is_airborne() or _player.is_falling() or _player.is_e_dashing() or _fall_id >= 0:
		return
	var p: float = _progress()
	if p - Player.BODY_RADIUS > _tide or _tide_left > 0.0:
		return
	_tide_left = _pista.tide_hit_cooldown
	var spot: Vector3 = _tide_spot(maxf(p, _tide) + _pista.tide_push, across(_player.global_position))
	_player.halt()
	_player.global_position = spot
	_player.reset_physics_interpolation()
	_ramp_id = -1
	if _on_hit.is_valid():
		_on_hit.call(-1, TYPE_TIDE, Rect2(), spot)


## Nearest free ground at or ahead of progress `p` (from across `c`): not on a hole, a barrier or a
## ramp, body clear of them and of the rails.
func _tide_spot(p: float, c: float) -> Vector3:
	var pad: float = Player.BODY_RADIUS + RESPAWN_MARGIN
	var lim: float = _half_road - pad
	var c0: float = clampf(c, -lim, lim)
	var dp: float = 0.0
	while dp <= TIDE_SEARCH_AHEAD + ROUND_EPS:
		var dc: float = 0.0
		while dc <= 2.0 * lim + ROUND_EPS:
			for sg: float in TRACK_SIGNS:
				var cc: float = c0 + dc * sg
				if absf(cc) <= lim and _spot_clear(p + dp, cc, pad):
					return road_point(_origin - p - dp, cc)
				if dc == 0.0:
					break
			dc += TIDE_SEARCH_STEP
		dp += TIDE_SEARCH_STEP
	return road_point(_origin - p, c0)


func _spot_clear(p: float, c: float, pad: float) -> bool:
	if _track.blocked_at(p, c, pad, true):
		return false
	var w: Vector3 = road_point(_origin - p, c)
	return not _blocked_at(w.x, w.z, pad)


## D-113 hazard aim: her spot, or the nearest point around her (at most a little behind) at least
## `clear` m from every hole and barrier of the track. INF = none.
func free_aim(me: Vector3, clear: float) -> Vector3:
	if _track == null:
		return me
	var p0: float = _origin - along(me)
	var lim: float = _half_road - Player.BODY_RADIUS
	var c0: float = clampf(across(me), -lim, lim)
	for dp: float in AIM_ALONG:
		var dc: float = 0.0
		while dc <= 2.0 * lim + ROUND_EPS:
			for sg: float in TRACK_SIGNS:
				var c: float = c0 + dc * sg
				if absf(c) <= lim and _spot_clear(p0 + dp, c, clear):
					return road_point(_origin - p0 - dp, c)
				if dc == 0.0:
					break
			dc += AIM_STEP
	return Vector3.INF


## The road mesh and the rails follow her in whole road tiles (the drawn pattern stays put).
func _follow_road() -> void:
	if _player == null:
		return
	var tile: float = maxf(_table.road_tile_length, 0.01)
	var s: float = along(_player.global_position)
	_road_base = ROAD_DIRECTION * (roundf(s / tile) * tile)
	_rails.position = _road_base
	_road.position = _road_base + Vector3(0.0, ROAD_Y, 0.0)


func _place_tide() -> void:
	if _tide_root != null:
		_tide_root.position = road_point(_origin - _tide, 0.0)


## The tide: a glowing line across the road (rails included) and a wash fading behind it.
func _build_tide() -> void:
	_tide_root = Node3D.new()
	_tide_root.name = TIDE_NODE
	_tide_root.transform = Transform3D(_basis, Vector3.ZERO)
	add_child(_tide_root)
	var half: float = _half_road + RAIL_OFFSET + RAIL_WIDTH
	var front: Color = Palette.AGUA_BASE
	front.a = TIDE_WASH_ALPHA
	var back: Color = Palette.AGUA_BASE
	back.a = 0.0
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tri_c(st, Vector3(-half, TIDE_Y, 0.0), front, Vector3(half, TIDE_Y, 0.0), front,
		Vector3(half, TIDE_Y, TIDE_WASH_DEPTH), back, Vector3.UP)
	_tri_c(st, Vector3(-half, TIDE_Y, 0.0), front, Vector3(half, TIDE_Y, TIDE_WASH_DEPTH), back,
		Vector3(-half, TIDE_Y, TIDE_WASH_DEPTH), back, Vector3.UP)
	var wash_mat: StandardMaterial3D = StandardMaterial3D.new()
	wash_mat.vertex_color_use_as_albedo = true
	wash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wash: MeshInstance3D = MeshInstance3D.new()
	wash.name = "Onda"
	wash.mesh = st.commit()
	wash.material_override = wash_mat
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tide_root.add_child(wash)
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(2.0 * half, TIDE_LINE_HEIGHT, TIDE_LINE_DEPTH)
	var line_mat: StandardMaterial3D = _glow(Palette.AGUA_ACENTO, TIDE_LINE_ENERGY)
	var line: MeshInstance3D = MeshInstance3D.new()
	line.name = "Frente"
	line.mesh = box
	line.material_override = line_mat
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.position = Vector3(0.0, TIDE_LINE_HEIGHT * 0.5, TIDE_LINE_DEPTH * 0.5)
	_tide_root.add_child(line)
	_extra_mats.append(wash_mat)
	_extra_mats.append(line_mat)