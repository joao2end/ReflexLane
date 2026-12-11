class_name ReflexoTerrain
extends Node3D
## D-079: dynamic terrain of the Reflexo mode (child "TerrenoDinamico" of the mode).
## At every round turn (D-068) the changes of the previous round end and changes_per_turn
## new ones are born (setting "auto"), each warned warn_seconds before taking effect:
## ramps (the floor rises into a plateau with slopes on all four sides), holes (falling in
## = one hit, back to the nearest floor), wet floor (slippery: the body keeps part of its
## speed) and sticky floor (slower). Automatic changes are never born on the player and
## never close every escape route. Numbers and materials in res://data/terreno_reflexo.tres.
## Visual nodes are pooled (D-002): nothing is allocated per frame.
## Contract: tests/CONTRATO_terreno_reflexo.md.

const NODE_NAME: String = "TerrenoDinamico"
const TYPE_RAMP: String = "rampa"
const TYPE_HOLE: String = "buraco"
const TYPE_WET: String = "molhado"
const TYPE_STICKY: String = "pegajoso"
const TYPES: PackedStringArray = [TYPE_RAMP, TYPE_HOLE, TYPE_WET, TYPE_STICKY]
const FLOOR_NORMAL: String = "normal"
const SETTING_AUTO: String = "auto"
const SETTING_MANUAL: String = "manual"
const SETTING_OFF: String = "off"
const STATE_WARNING: String = "warning"
const STATE_ACTIVE: String = "active"
const STATE_ENDING: String = "ending"
## Half side of the Reflexo play area (36 x 36 m).
const ARENA_HALF: float = 18.0
## The 8 escape directions (0, 45, ..., 315 degrees); at least this many stay free.
const ESCAPE_DIRS: int = 8
const ESCAPE_FREE_MIN: int = 4
## Extra clearance kept between an escape route and a blocker (m).
const ESCAPE_MARGIN: float = 0.05
## Placement: random tries, then a grid scan with this step (m).
const PLACE_TRIES: int = 160
const PLACE_GRID_STEP: float = 0.5
## Respawn this much past the body radius from the hole edge (m).
const RESPAWN_MARGIN: float = 0.03
## Pool slots built up front in "auto": changes of a round + ramps still going down.
const AUTO_SLOTS_PER_CHANGE: int = 2
## Heights of the flat layers: above the neon seams of the floor tiles. They draw in the
## transparent pass before the hazard warnings (negative render_priority, no depth write),
## so every enemy warning stays visible on top of them (D-064).
const WARN_Y: float = 0.031
const PROGRESS_Y: float = 0.033
const FLAT_Y: float = 0.03
const DETAIL_Y: float = 0.032
const RIM_Y: float = 0.035
const BODY_PRIORITY: int = -2
const OVERLAY_PRIORITY: int = -1
## D-078: the warnings draw above the fog (FogOfWar.RENDER_PRIORITY), still under the enemy
## hazard warnings (FogOfWar.WARNING_RENDER_PRIORITY); warn_material (data) sits just below.
const WARNING_PRIORITY: int = FogOfWar.WARNING_RENDER_PRIORITY - 4
## Hole: inner walls fading from a dim rim glow to black (fake depth), as a side fraction.
const PIT_WALL_FRACTION: float = 0.16
const PIT_GLOW: float = 0.4
## Sticky floor: goo bubbles (fraction of the side: x, z, radius) and their slow pulse.
const GOO_BUBBLES: Array[Vector3] = [
	Vector3(-0.28, -0.22, 0.09), Vector3(0.18, -0.3, 0.06), Vector3(0.3, 0.12, 0.1),
	Vector3(-0.12, 0.26, 0.07), Vector3(0.02, 0.0, 0.05), Vector3(-0.33, 0.12, 0.05),
	Vector3(0.12, 0.33, 0.045), Vector3(0.33, -0.12, 0.04),
]
const GOO_SEGMENTS: int = 14
const GOO_LIGHTEN: float = 0.3
const GOO_PULSE_HZ: float = 0.7
const GOO_PULSE: float = 0.06
const RIM_LIFT: float = 0.006
## Frame thickness as a fraction of the side (squares scale uniformly).
const FRAME_FRACTION: float = 0.025
const MIN_SCALE: float = 0.001
## Warning: edge pulse (Hz) and the emission range of the pulse.
const PULSE_HZ: float = 1.6
const WARN_EDGE_ENERGY: float = 1.6
const WARN_EDGE_PULSE: float = 0.7
## Alpha of the fill that grows during the warning (type tint), and the hole darkening.
const PROGRESS_ALPHA: float = 0.6
const HOLE_PROGRESS_ALPHA: float = 0.8
const EDGE_ENERGY: float = 1.3
const RAMP_EDGE_ENERGY: float = 1.8
const SHIMMER_HZ: float = 0.5
const SHIMMER_DEPTH: float = 0.35
const RAMP_TINT_LIGHTEN: float = 0.35
## Ramp slopes shaded per side (vertex color x ramp_material albedo) so the plateau reads 3D.
const RAMP_SIDE_SHADE: PackedFloat32Array = [0.62, 0.86, 0.74, 0.5]
## Edge glows are the floor color pulled this much toward white (reads on its own floor).
const EDGE_LIGHTEN: float = 0.5
## Wet floor: ripple rings (fraction of the side: x, z, radius), ring width, breathing.
const RIPPLES: Array[Vector3] = [
	Vector3(-0.18, -0.12, 0.1), Vector3(-0.18, -0.12, 0.22), Vector3(0.2, 0.18, 0.08),
	Vector3(0.2, 0.18, 0.18), Vector3(0.24, -0.26, 0.07),
]
const RIPPLE_WIDTH: float = 0.012
const RIPPLE_ALPHA: float = 0.55
const RIPPLE_PULSE_HZ: float = 0.45
const RIPPLE_PULSE: float = 0.08


## One terrain change (pooled with its nodes).
class Patch:
	extends RefCounted
	var id: int = -1
	var type: String = ""
	var state: String = ""
	var rect: Rect2 = Rect2()
	var outer: Rect2 = Rect2()
	var height: float = 0.0
	## Ramp rise/fall progress 0..1 (height = ramp_height * smoothstep).
	var lift: float = 0.0
	var round_number: int = 0
	var warn_frame: int = 0
	var node: Node3D
	var warn_mi: MeshInstance3D
	var progress_mi: MeshInstance3D
	var body_mi: MeshInstance3D
	var rim_mi: MeshInstance3D


var _table: TerrenoReflexoTable
var _params: TerrenoReflexoParams
var _setting: String = SETTING_OFF
var _player: Player
var _gate: Callable
var _on_hole: Callable
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bag: Array[String] = []
var _live: Array[Patch] = []
var _free: Array[Patch] = []
var _slots: int = 0
var _next_id: int = 0
var _round: int = 1
var _warn_frames: int = 1
var _time: float = 0.0
var _rise_rate: float = 1.0
## Shared meshes and materials (built once in setup).
var _plane: PlaneMesh
var _frame: ArrayMesh
var _ramp_mesh: ArrayMesh
var _warn_edge: StandardMaterial3D
var _progress_mats: Dictionary = {}
var _edge_mats: Dictionary = {}
var _body_mats: Dictionary = {}
var _wet_energy: float = 0.0
var _pit: ArrayMesh
var _pit_mat: StandardMaterial3D
var _goo: ArrayMesh
var _goo_mat: StandardMaterial3D
var _ripple: ArrayMesh
var _ripple_mat: StandardMaterial3D


## `gate` () -> bool: the match is running (false = paused / over, nothing advances).
## `on_hole` (id: int, respawn: Vector3): the player fell in a hole and was put back.
func setup(player: Player, setting: String, elo: String, seed_value: int, gate: Callable, on_hole: Callable) -> void:
	name = NODE_NAME
	_player = player
	_gate = gate
	_on_hole = on_hole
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
	_warn_frames = ceili(_params.warn_seconds * float(Engine.physics_ticks_per_second) - 0.0001)
	_rise_rate = 1.0 / maxf(_table.ramp_rise_seconds, 0.01)
	_build_shared()
	if _setting == SETTING_AUTO:
		for i: int in _params.changes_per_turn * AUTO_SLOTS_PER_CHANGE:
			_free.append(_new_slot())


func get_setting() -> String:
	return _setting


## Materials shown during the match (prewarm list of the mode).
func shared_materials() -> Array:
	var out: Array = []
	if _setting == SETTING_OFF:
		return out
	out.append_array([_table.warn_material, _table.wet_material, _table.sticky_material,
		_table.hole_material, _table.hole_rim_material, _table.ramp_material, _warn_edge,
		_pit_mat, _goo_mat, _ripple_mat])
	out.append_array(_progress_mats.values())
	out.append_array(_edge_mats.values())
	return out


# --- API --------------------------------------------------------------------------

## A change of `type` warned now, square, centered at `center`, side `size` (<= 0: data).
## -1 with the setting "off" or an unknown type.
func add(type: String, center: Vector3, size: float = -1.0) -> int:
	if _setting == SETTING_OFF or not TYPES.has(type):
		return -1
	var side: float = size if size > 0.0 else _size_of(type)
	var p: Patch = _take_slot()
	p.id = _next_id
	_next_id += 1
	p.type = type
	p.state = STATE_WARNING
	p.rect = Rect2(center.x - side * 0.5, center.z - side * 0.5, side, side)
	var grow: float = _table.ramp_length if type == TYPE_RAMP else 0.0
	p.outer = p.rect.grow(grow)
	p.height = 0.0
	p.lift = 0.0
	p.round_number = _round
	p.warn_frame = Engine.get_physics_frames()
	_live.append(p)
	_show_warning(p)
	var me: Vector3 = _player.global_position if _player != null else Vector3.ZERO
	Log.event("reflexo", "terrain_warn", {
		"id": p.id, "type": type, "rect": _rect_arr(p.rect), "outer": _rect_arr(p.outer),
		"warn_s": _params.warn_seconds, "round": _round, "player": [me.x, me.z],
	})
	return p.id


## Round `r` started (D-068): the changes of the previous round end; "auto" warns new ones.
func on_round(r: int) -> void:
	_round = r
	if _setting == SETTING_OFF:
		return
	var i: int = _live.size() - 1
	while i >= 0:
		var p: Patch = _live[i]
		if p.state != STATE_ENDING:
			Log.event("reflexo", "terrain_end", {"id": p.id, "type": p.type})
			if p.type == TYPE_RAMP and p.state == STATE_ACTIVE:
				p.state = STATE_ENDING
			else:
				_release(i)
		i -= 1
	if _setting == SETTING_AUTO:
		for k: int in _params.changes_per_turn:
			_spawn_auto()


func patches() -> Array:
	var out: Array = []
	for p: Patch in _live:
		out.append({
			"id": p.id, "type": p.type, "state": p.state, "rect": p.rect, "outer": p.outer,
			"height": p.height, "node": p.node,
		})
	return out


func floor_type(x: float, z: float) -> String:
	var found: String = FLOOR_NORMAL
	for p: Patch in _live:
		if p.state == STATE_WARNING:
			continue
		if p.type == TYPE_RAMP:
			if _inside(p.outer, x, z) and found == FLOOR_NORMAL:
				found = TYPE_RAMP
		elif _inside(p.rect, x, z):
			if p.type == TYPE_HOLE:
				return TYPE_HOLE
			found = p.type
	return found


func ground_height(x: float, z: float) -> float:
	var h: float = 0.0
	if _table == null:
		return h
	for p: Patch in _live:
		if p.type != TYPE_RAMP or p.state == STATE_WARNING or p.height <= 0.0:
			continue
		var dx: float = maxf(maxf(p.rect.position.x - x, 0.0), x - p.rect.end.x)
		var dz: float = maxf(maxf(p.rect.position.y - z, 0.0), z - p.rect.end.y)
		var d: float = maxf(dx, dz)
		if d <= 0.0:
			h = maxf(h, p.height)
		elif d < _table.ramp_length:
			h = maxf(h, p.height * (1.0 - d / _table.ramp_length))
	return h


func is_walkable(x: float, z: float) -> bool:
	if absf(x) >= ARENA_HALF or absf(z) >= ARENA_HALF:
		return false
	return not _in_open_hole(x, z, 0.0)


# --- per frame -----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _gate.is_valid() and not bool(_gate.call()):
		for p: Patch in _live:
			p.warn_frame += 1  # paused frames do not count toward the warning
		return
	_time += delta
	var frame: int = Engine.get_physics_frames()
	var i: int = _live.size() - 1
	while i >= 0:
		var p: Patch = _live[i]
		if p.state == STATE_WARNING and frame - p.warn_frame >= _warn_frames:
			_activate(p)
		if p.type == TYPE_RAMP:
			if p.state == STATE_ACTIVE:
				p.lift = minf(p.lift + delta * _rise_rate, 1.0)
			elif p.state == STATE_ENDING:
				p.lift = maxf(p.lift - delta * _rise_rate, 0.0)
			p.height = _table.ramp_height * smoothstep(0.0, 1.0, p.lift)
		if p.state == STATE_ENDING and p.lift <= 0.0:
			_release(i)
		else:
			_update_visual(p)
		i -= 1
	_update_materials()
	_update_player()


## Floor effects on the player after it moved this frame (it is processed before us).
func _update_player() -> void:
	if _player == null:
		return
	var pos: Vector3 = _player.global_position
	var kind: String = floor_type(pos.x, pos.z)
	if kind == TYPE_HOLE:
		_fall(pos)
		pos = _player.global_position
		kind = floor_type(pos.x, pos.z)
	_player.floor_speed_factor = _table.sticky_factor if kind == TYPE_STICKY else 1.0
	_player.floor_inertia = _table.wet_inertia if kind == TYPE_WET else 0.0
	_player.global_position.y = ground_height(pos.x, pos.z)


func _update_visual(p: Patch) -> void:
	if p.state == STATE_WARNING:
		var t: float = clampf(float(Engine.get_physics_frames() - p.warn_frame) / float(maxi(_warn_frames, 1)), 0.0, 1.0)
		var s: float = maxf(t, MIN_SCALE)
		p.progress_mi.scale = Vector3(p.outer.size.x * s, 1.0, p.outer.size.y * s)
		return
	if p.type == TYPE_RAMP:
		p.body_mi.scale = Vector3(p.outer.size.x / _ramp_base(), maxf(p.height, MIN_SCALE), p.outer.size.y / _ramp_base())
		p.rim_mi.position.y = p.height + RIM_LIFT
	elif p.type == TYPE_STICKY:
		var g: float = 1.0 + GOO_PULSE * sin(_time * TAU * GOO_PULSE_HZ + float(p.id))
		p.progress_mi.scale = Vector3(p.rect.size.x * g, 1.0, p.rect.size.y * g)
	elif p.type == TYPE_WET:
		var w: float = 1.0 + RIPPLE_PULSE * sin(_time * TAU * RIPPLE_PULSE_HZ + float(p.id))
		p.progress_mi.scale = Vector3(p.rect.size.x * w, 1.0, p.rect.size.y * w)


func _update_materials() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * TAU * PULSE_HZ)
	_warn_edge.emission_energy_multiplier = WARN_EDGE_ENERGY * (1.0 - WARN_EDGE_PULSE + WARN_EDGE_PULSE * pulse)
	var shimmer: float = 0.5 + 0.5 * sin(_time * TAU * SHIMMER_HZ)
	_table.wet_material.emission_energy_multiplier = _wet_energy * (1.0 - SHIMMER_DEPTH + SHIMMER_DEPTH * shimmer)


# --- states --------------------------------------------------------------------------

func _activate(p: Patch) -> void:
	p.state = STATE_ACTIVE
	Log.event("reflexo", "terrain_active", {"id": p.id, "type": p.type})
	p.warn_mi.visible = false
	p.progress_mi.visible = false
	_show_detail(p)
	var c: Vector2 = p.rect.get_center()
	p.body_mi.material_override = _body_mats[p.type]
	p.rim_mi.material_override = _edge_mats[p.type]
	p.rim_mi.visible = true
	p.body_mi.visible = true
	p.body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if p.type == TYPE_RAMP 		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if p.type == TYPE_RAMP:
		p.body_mi.mesh = _ramp_mesh
		p.body_mi.position = Vector3(c.x - p.node.position.x, 0.0, c.y - p.node.position.z)
		p.body_mi.scale = Vector3(p.outer.size.x / _ramp_base(), MIN_SCALE, p.outer.size.y / _ramp_base())
		p.rim_mi.scale = Vector3(p.rect.size.x, 1.0, p.rect.size.y)
		p.rim_mi.position = Vector3(0.0, RIM_LIFT, 0.0)
	else:
		p.body_mi.mesh = _plane
		p.body_mi.position = Vector3(0.0, FLAT_Y, 0.0)
		p.body_mi.scale = Vector3(p.rect.size.x, 1.0, p.rect.size.y)
		p.rim_mi.scale = Vector3(p.rect.size.x, 1.0, p.rect.size.y)
		p.rim_mi.position = Vector3(0.0, RIM_Y, 0.0)


## Extra layer of the active floor (reusing the warning nodes): ramp base outline, hole
## walls, goo bubbles.
func _show_detail(p: Patch) -> void:
	match p.type:
		TYPE_RAMP:
			p.warn_mi.mesh = _frame
			p.warn_mi.material_override = _edge_mats[TYPE_RAMP]
			p.warn_mi.scale = Vector3(p.outer.size.x, 1.0, p.outer.size.y)
			p.warn_mi.visible = true
		TYPE_HOLE:
			p.progress_mi.mesh = _pit
			p.progress_mi.material_override = _pit_mat
			p.progress_mi.position.y = DETAIL_Y
			p.progress_mi.scale = Vector3(p.rect.size.x, 1.0, p.rect.size.y)
			p.progress_mi.visible = true
		TYPE_WET:
			p.progress_mi.mesh = _ripple
			p.progress_mi.material_override = _ripple_mat
			p.progress_mi.position.y = DETAIL_Y
			p.progress_mi.scale = Vector3(p.rect.size.x, 1.0, p.rect.size.y)
			p.progress_mi.visible = true
		TYPE_STICKY:
			p.progress_mi.mesh = _goo
			p.progress_mi.material_override = _goo_mat
			p.progress_mi.position.y = DETAIL_Y
			p.progress_mi.scale = Vector3(p.rect.size.x, 1.0, p.rect.size.y)
			p.progress_mi.visible = true


func _show_warning(p: Patch) -> void:
	var c: Vector2 = p.outer.get_center()
	p.node.position = Vector3(c.x, 0.0, c.y)
	p.node.visible = true
	p.warn_mi.visible = true
	p.warn_mi.mesh = _plane
	p.warn_mi.material_override = _table.warn_material
	p.warn_mi.scale = Vector3(p.outer.size.x, 1.0, p.outer.size.y)
	p.progress_mi.visible = true
	p.progress_mi.mesh = _plane
	p.progress_mi.position.y = PROGRESS_Y
	p.progress_mi.material_override = _progress_mats[p.type]
	p.progress_mi.scale = Vector3(p.outer.size.x * MIN_SCALE, 1.0, p.outer.size.y * MIN_SCALE)
	p.body_mi.visible = false
	p.rim_mi.visible = true
	p.rim_mi.material_override = _warn_edge
	p.rim_mi.position = Vector3(0.0, RIM_Y, 0.0)
	p.rim_mi.scale = Vector3(p.outer.size.x, 1.0, p.outer.size.y)


## The player fell in an open hole: back to the nearest walkable floor, stopped, one hit.
func _fall(pos: Vector3) -> void:
	var hole: Patch = null
	for p: Patch in _live:
		if p.type == TYPE_HOLE and p.state == STATE_ACTIVE and _inside(p.rect, pos.x, pos.z):
			hole = p
			break
	if hole == null:
		return
	var spot: Vector3 = _respawn_point(hole.rect, pos)
	_player.halt()
	_player.global_position = Vector3(spot.x, pos.y, spot.z)
	if _on_hole.is_valid():
		_on_hole.call(hole.id, spot)


## Nearest point at >= body radius outside `r` that is walkable (arena, no other hole).
func _respawn_point(r: Rect2, pos: Vector3) -> Vector3:
	var off: float = Player.BODY_RADIUS + RESPAWN_MARGIN
	var lim: float = ARENA_HALF - off
	var best: Vector3 = pos
	var best_d: float = INF
	## Edges (left, right, near, far), then the four corners.
	for k: int in 8:
		var x: float = pos.x
		var z: float = pos.z
		match k:
			0: x = r.position.x - off
			1: x = r.end.x + off
			2: z = r.position.y - off
			3: z = r.end.y + off
			4:
				x = r.position.x - off
				z = r.position.y - off
			5:
				x = r.end.x + off
				z = r.position.y - off
			6:
				x = r.position.x - off
				z = r.end.y + off
			7:
				x = r.end.x + off
				z = r.end.y + off
		if absf(x) > lim or absf(z) > lim or _in_open_hole(x, z, Player.BODY_RADIUS):
			continue
		var d: float = Vector2(x - pos.x, z - pos.z).length()
		if d < best_d:
			best_d = d
			best = Vector3(x, 0.0, z)
	if best_d == INF:
		best = Vector3(clampf(pos.x, -lim, lim), 0.0, clampf(pos.z, -lim, lim))
	return best


func _in_open_hole(x: float, z: float, pad: float) -> bool:
	for p: Patch in _live:
		if p.type == TYPE_HOLE and p.state == STATE_ACTIVE and _inside(p.rect.grow(pad), x, z):
			return true
	return false


# --- automatic placement ----------------------------------------------------------

func _spawn_auto() -> void:
	if _bag.is_empty():
		for t: String in _params.types:
			_bag.append(t)
		for i: int in range(_bag.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var tmp: String = _bag[i]
			_bag[i] = _bag[j]
			_bag[j] = tmp
	if _bag.is_empty():
		return
	var type: String = _bag.pop_back()
	var side: float = _size_of(type)
	var half: float = side * 0.5 + (_table.ramp_length if type == TYPE_RAMP else 0.0)
	var me: Vector3 = _player.global_position if _player != null else Vector3.ZERO
	var p2: Vector2 = Vector2(me.x, me.z)
	var span: float = ARENA_HALF - half
	var center: Vector2 = Vector2.INF
	for i: int in PLACE_TRIES:
		var c: Vector2 = Vector2(_rng.randf_range(-span, span), _rng.randf_range(-span, span))
		if _place_ok(type, c, half, p2, true):
			center = c
			break
	if center == Vector2.INF:
		center = _grid_place(type, half, p2, true)
	if center == Vector2.INF:
		center = _grid_place(type, half, p2, false)
	if center == Vector2.INF:
		center = Vector2(span if p2.x < 0.0 else -span, span if p2.y < 0.0 else -span)
	add(type, Vector3(center.x, 0.0, center.y))


func _grid_place(type: String, half: float, p2: Vector2, strict: bool) -> Vector2:
	var span: float = ARENA_HALF - half
	var n: int = floori(2.0 * span / PLACE_GRID_STEP)
	var best: Vector2 = Vector2.INF
	var best_d: float = INF
	for i: int in n + 1:
		for j: int in n + 1:
			var c: Vector2 = Vector2(-span + PLACE_GRID_STEP * i, -span + PLACE_GRID_STEP * j)
			if not _place_ok(type, c, half, p2, strict):
				continue
			## Prefer the spot nearest to the safe distance (keeps changes in play).
			var d: float = c.distance_to(p2)
			if d < best_d:
				best_d = d
				best = c
	return best


## `strict`: also no overlap with the changes still alive from the previous round.
func _place_ok(type: String, c: Vector2, half: float, p2: Vector2, strict: bool) -> bool:
	var o: Rect2 = Rect2(c.x - half, c.y - half, half * 2.0, half * 2.0)
	if _rect_dist(p2, o) < _table.safe_radius:
		return false
	for p: Patch in _live:
		if (strict or p.round_number == _round) and o.intersects(p.outer, true):
			return false
	if type != TYPE_HOLE and type != TYPE_STICKY:
		return true
	return _routes_ok(p2, o)


## Free escape routes from `p2` with the live holes / sticky floors plus `extra`.
func _routes_ok(p2: Vector2, extra: Rect2) -> bool:
	var length: float = _table.escape_path_min
	var lim: float = ARENA_HALF - Player.BODY_RADIUS
	var reach: float = Player.BODY_RADIUS + ESCAPE_MARGIN
	var free: int = 0
	var inside: int = 0
	for k: int in ESCAPE_DIRS:
		var a: float = TAU * float(k) / float(ESCAPE_DIRS)
		var tip: Vector2 = p2 + Vector2(cos(a), sin(a)) * length
		if absf(tip.x) > lim or absf(tip.y) > lim:
			continue
		inside += 1
		var ok: bool = _seg_rect_dist(p2, tip, extra) > reach
		if ok:
			for p: Patch in _live:
				if (p.type == TYPE_HOLE or p.type == TYPE_STICKY) and _seg_rect_dist(p2, tip, p.outer) <= reach:
					ok = false
					break
		if ok:
			free += 1
	return free >= mini(ESCAPE_FREE_MIN, inside)


static func _rect_dist(p: Vector2, r: Rect2) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz: float = maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dz).length()


## Distance between the segment a-b and the rectangle `r` (0 if they touch).
static func _seg_rect_dist(a: Vector2, b: Vector2, r: Rect2) -> float:
	if r.has_point(a) or r.has_point(b):
		return 0.0
	var c0: Vector2 = r.position
	var c1: Vector2 = Vector2(r.end.x, r.position.y)
	var c2: Vector2 = r.end
	var c3: Vector2 = Vector2(r.position.x, r.end.y)
	if Geometry2D.segment_intersects_segment(a, b, c0, c1) != null \
			or Geometry2D.segment_intersects_segment(a, b, c1, c2) != null \
			or Geometry2D.segment_intersects_segment(a, b, c2, c3) != null \
			or Geometry2D.segment_intersects_segment(a, b, c3, c0) != null:
		return 0.0
	var d: float = minf(_rect_dist(a, r), _rect_dist(b, r))
	for c: Vector2 in [c0, c1, c2, c3]:
		d = minf(d, c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)))
	return d


# --- pool and meshes ---------------------------------------------------------------

func _take_slot() -> Patch:
	if _free.is_empty():
		return _new_slot()
	return _free.pop_back()


func _release(index: int) -> void:
	var p: Patch = _live[index]
	_live.remove_at(index)
	p.node.visible = false
	p.state = ""
	p.height = 0.0
	p.lift = 0.0
	_free.append(p)


func _new_slot() -> Patch:
	var p: Patch = Patch.new()
	p.node = Node3D.new()
	p.node.name = "Patch%d" % _slots
	_slots += 1
	p.node.visible = false
	add_child(p.node)
	p.warn_mi = _mesh_child(p.node, "Warn", _plane, _table.warn_material, WARN_Y)
	p.progress_mi = _mesh_child(p.node, "Progress", _plane, null, PROGRESS_Y)
	p.body_mi = _mesh_child(p.node, "Body", _plane, null, FLAT_Y)
	p.rim_mi = _mesh_child(p.node, "Rim", _frame, null, RIM_Y)
	return p


static func _mesh_child(parent: Node3D, label: String, mesh: Mesh, mat: Material, y: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = Vector3(0.0, y, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_shared() -> void:
	_plane = PlaneMesh.new()
	_plane.size = Vector2.ONE
	_frame = _build_frame(FRAME_FRACTION)
	_ramp_mesh = _build_ramp(_table.ramp_size, _table.ramp_length)
	_warn_edge = _glow(_table.warn_material.albedo_color, WARN_EDGE_ENERGY)
	_warn_edge.render_priority = WARNING_PRIORITY
	_wet_energy = _table.wet_material.emission_energy_multiplier
	_body_mats = {
		TYPE_RAMP: _table.ramp_material, TYPE_HOLE: _table.hole_material,
		TYPE_WET: _table.wet_material, TYPE_STICKY: _table.sticky_material,
	}
	var ramp_tint: Color = _table.ramp_material.albedo_color.lerp(Palette.ALCANCE, RAMP_TINT_LIGHTEN)
	_progress_mats = {
		TYPE_RAMP: _tint(ramp_tint, PROGRESS_ALPHA),
		TYPE_HOLE: _tint(_table.hole_material.albedo_color, HOLE_PROGRESS_ALPHA),
		TYPE_WET: _tint(_table.wet_material.albedo_color, PROGRESS_ALPHA),
		TYPE_STICKY: _tint(_table.sticky_material.albedo_color, PROGRESS_ALPHA),
	}
	for m: StandardMaterial3D in _progress_mats.values():
		m.render_priority = WARNING_PRIORITY
	_pit = _build_pit(PIT_WALL_FRACTION, _table.hole_rim_material.emission * PIT_GLOW, _table.hole_material.albedo_color)
	_pit_mat = StandardMaterial3D.new()
	_pit_mat.vertex_color_use_as_albedo = true
	_pit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pit_mat.render_priority = OVERLAY_PRIORITY
	_ripple = _build_ripples()
	_ripple_mat = _tint(_table.wet_material.emission.lerp(Color.WHITE, EDGE_LIGHTEN), RIPPLE_ALPHA)
	_goo = _build_goo()
	_goo_mat = _table.sticky_material.duplicate() as StandardMaterial3D
	_goo_mat.albedo_color = _table.sticky_material.albedo_color.lightened(GOO_LIGHTEN)
	_goo_mat.roughness = _table.wet_material.roughness * 2.0
	_goo_mat.render_priority = OVERLAY_PRIORITY
	_edge_mats = {
		TYPE_RAMP: _glow(Palette.ALCANCE, RAMP_EDGE_ENERGY),
		TYPE_HOLE: _table.hole_rim_material,
		TYPE_WET: _glow(_table.wet_material.emission.lerp(Color.WHITE, EDGE_LIGHTEN), EDGE_ENERGY),
		TYPE_STICKY: _glow(_table.sticky_material.emission.lerp(Color.WHITE, EDGE_LIGHTEN), EDGE_ENERGY),
	}


func _size_of(type: String) -> float:
	match type:
		TYPE_RAMP:
			return _table.ramp_size
		TYPE_HOLE:
			return _table.hole_size
		TYPE_WET:
			return _table.wet_size
	return _table.sticky_size


func _ramp_base() -> float:
	return _table.ramp_size + 2.0 * _table.ramp_length


static func _tint(c: Color, alpha: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var col: Color = c
	col.a = alpha
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = OVERLAY_PRIORITY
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
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = OVERLAY_PRIORITY
	return m


## Unit square frame (outer side 1) of thickness `w`, flat on y = 0, facing up.
static func _build_frame(w: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var o: float = 0.5
	var i: float = 0.5 - w
	var outer: Array[Vector2] = [Vector2(-o, -o), Vector2(o, -o), Vector2(o, o), Vector2(-o, o)]
	var inner: Array[Vector2] = [Vector2(-i, -i), Vector2(i, -i), Vector2(i, i), Vector2(-i, i)]
	for k: int in 4:
		var n: int = (k + 1) % 4
		_quad(st, Vector3(outer[k].x, 0.0, outer[k].y), Vector3(outer[n].x, 0.0, outer[n].y),
			Vector3(inner[n].x, 0.0, inner[n].y), Vector3(inner[k].x, 0.0, inner[k].y))
	return st.commit()


## Unit hole walls: a frame of width `w` from the edge (color `edge`) to the inner square
## (color `deep`), drawn over the dark bottom so the hole reads as a pit.
static func _build_pit(w: float, edge: Color, deep: Color) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var o: float = 0.5
	var i: float = 0.5 - w
	var outer: Array[Vector3] = [Vector3(-o, 0, -o), Vector3(o, 0, -o), Vector3(o, 0, o), Vector3(-o, 0, o)]
	var inner: Array[Vector3] = [Vector3(-i, 0, -i), Vector3(i, 0, -i), Vector3(i, 0, i), Vector3(-i, 0, i)]
	var dark: Color = deep
	dark.a = 0.0
	var lit: Color = edge
	lit.a = 1.0
	for k: int in 4:
		var n: int = (k + 1) % 4
		for v: Array in [[outer[k], lit], [outer[n], lit], [inner[n], dark], [outer[k], lit], [inner[n], dark], [inner[k], dark]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	return st.commit()


## Unit ripple rings (RIPPLES) on y = 0.
static func _build_ripples() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for r: Vector3 in RIPPLES:
		var c: Vector3 = Vector3(r.x, 0.0, r.y)
		for k: int in GOO_SEGMENTS * 2:
			var a0: float = TAU * float(k) / float(GOO_SEGMENTS * 2)
			var a1: float = TAU * float(k + 1) / float(GOO_SEGMENTS * 2)
			var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
			var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
			_quad(st, c + d0 * (r.z + RIPPLE_WIDTH), c + d1 * (r.z + RIPPLE_WIDTH), c + d1 * r.z, c + d0 * r.z)
	return st.commit()


## Unit goo bubbles: flat discs (GOO_BUBBLES) on y = 0.
static func _build_goo() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for b: Vector3 in GOO_BUBBLES:
		var c: Vector3 = Vector3(b.x, 0.0, b.y)
		for k: int in GOO_SEGMENTS:
			var a0: float = TAU * float(k) / float(GOO_SEGMENTS)
			var a1: float = TAU * float(k + 1) / float(GOO_SEGMENTS)
			st.add_vertex(c)
			st.add_vertex(c + Vector3(cos(a0), 0.0, sin(a0)) * b.z)
			st.add_vertex(c + Vector3(cos(a1), 0.0, sin(a1)) * b.z)
	return st.commit()


## Ramp of height 1: plateau of side `top` and a slope of width `slope` on all four sides
## (base side top + 2 slope), centered on the origin. Scaled in y by the current height.
static func _build_ramp(top: float, slope: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b: float = top * 0.5 + slope
	var t: float = top * 0.5
	var base: Array[Vector3] = [Vector3(-b, 0, -b), Vector3(b, 0, -b), Vector3(b, 0, b), Vector3(-b, 0, b)]
	var up: Array[Vector3] = [Vector3(-t, 1, -t), Vector3(t, 1, -t), Vector3(t, 1, t), Vector3(-t, 1, t)]
	st.set_color(Color.WHITE)
	_quad(st, up[0], up[1], up[2], up[3])
	for k: int in 4:
		var n: int = (k + 1) % 4
		var shade: Color = Color.WHITE * RAMP_SIDE_SHADE[k]
		shade.a = 1.0
		st.set_color(shade)
		_quad(st, base[k], base[n], up[n], up[k])
	st.generate_normals()
	return st.commit()


## Quad a-b-c-d (two triangles, wound so that the face looks up/outward from above).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0, 0))
	st.add_vertex(a)
	st.set_uv(Vector2(1, 0))
	st.add_vertex(b)
	st.set_uv(Vector2(1, 1))
	st.add_vertex(c)
	st.set_uv(Vector2(0, 0))
	st.add_vertex(a)
	st.set_uv(Vector2(1, 1))
	st.add_vertex(c)
	st.set_uv(Vector2(0, 1))
	st.add_vertex(d)


static func _inside(r: Rect2, x: float, z: float) -> bool:
	return x >= r.position.x and x <= r.end.x and z >= r.position.y and z <= r.end.y


static func _rect_arr(r: Rect2) -> Array:
	return [r.position.x, r.position.y, r.size.x, r.size.y]
