class_name UnitModel
extends RefCounted
## Animated model of a unit (D-014, D-040, D-041, D-042): instances a Quaternius
## .glb (res://assets/models, built by art/blender/assets/*.py), adds the team
## ring on the ground and drives the AnimationPlayer by state:
##   death (dying) > special (e.g. cast_q dash) > jump (airborne, D-091) > landing >
##   walk/run (moving) > attack > hit > run in place (D-097, road running) > idle.
## The model faces +Z (playbook/blender.md); face() turns it toward a ground direction.
## No allocations per frame: tick() only compares positions and StringNames.
## D-072 (tests/CONTRATO_animacoes.md): every clip change blends by blend_seconds(from, to);
## the basic attack has a windup (until the clip's "hit" marker) and a recoil phase; damage
## is a short procedural lean/squash on the "Model" node over the current clip (never a clip
## change while walking or attacking); idle breathes (Y scale of "Model"); death hides the
## ring, holds the last pose and sinks the body before the owner frees it. Purely visual:
## everything is driven by the time given to tick(delta); nothing feeds back into gameplay.

const ANIM_IDLE: StringName = &"idle"
const ANIM_WALK: StringName = &"walk"
const ANIM_ATTACK: StringName = &"attack"
const ANIM_HIT: StringName = &"hit"
const ANIM_DEATH: StringName = &"death"
## D-072: heroine's W (Current) locomotion; units without it keep walking.
const ANIM_RUN: StringName = &"run"
## D-091: jump off a ramp (takeoff, in the air, landing; UAL Jump_Start/Loop/Land). The air
## clip is "jump_air" (a "_loop" suffix is stripped by the Godot importer, D-097).
## D-099: E dash pose. A runtime copy of the run clip (played faster) plus a forward lean.
const ANIM_DASH: StringName = &"dash"
const DASH_CLIP_SPEED: float = 1.8
const DASH_LEAN_DEG: float = 24.0
const ANIM_JUMP_START: StringName = &"jump_start"
const ANIM_JUMP_AIR: StringName = &"jump_air"
const ANIM_JUMP_LAND: StringName = &"jump_land"
const LOOPING: Array[StringName] = [&"idle", &"walk", &"run", &"jump_air", &"dash"]
const ONE_SHOTS: Array[StringName] = [&"attack", &"hit", &"death", &"jump_start", &"jump_land"]
## D-091 jump: the takeoff clip plays this long (then the air loop), the landing clip this
## long; procedural stretch at takeoff and squash at landing (relative Y of "Model", the XZ
## widen by half of it). D-097: no snap: clips at most JUMP_CLIP_SPEED_MAX x, the stretch and
## the squash swell and fade (sine bump) instead of starting at full weight.
const JUMP_START_SECONDS: float = 0.3
const JUMP_LAND_SECONDS: float = 0.45
const JUMP_CLIP_SPEED_MAX: float = 1.0
const TAKEOFF_STRETCH: float = 0.04
const TAKEOFF_STRETCH_SECONDS: float = 0.3
const LAND_SQUASH: float = 0.07
const LAND_SQUASH_SECONDS: float = 0.36
## D-097 run in place on the moving road: run clip speed = road speed / RUN_CLIP_SPEED,
## kept in [RUN_PLAYBACK_MIN, RUN_PLAYBACK_MAX].
const RUN_CLIP_SPEED: float = 4.0
const RUN_PLAYBACK_MIN: float = 0.3
const RUN_PLAYBACK_MAX: float = 1.6
## Clips used while standing still (the first one is the default idle).
const IDLE_VARIANTS: PackedStringArray = ["idle"]
## D-072 blend table (seconds), see blend_seconds().
const BLEND_LOCOMOTION: float = 0.22
const BLEND_ATTACK_IN: float = 0.06
const BLEND_ATTACK_OUT: float = 0.18
const BLEND_DEATH: float = 0.12
const BLEND_OTHER: float = 0.12
## D-097: into and out of the jump clips (takeoff crouch, landing crouch spread over frames).
const BLEND_JUMP: float = 0.3
## Fraction of the attack clip where the swing lands when the manifest has no "hit" marker.
const DEFAULT_HIT_FRACTION: float = 0.5
## Hit reaction: lean back (degrees) and squash (relative Y) at full weight, fading out.
const HIT_REACTION_SECONDS: float = 0.28
const HIT_TILT_DEG: float = 12.0
const HIT_SQUASH: float = 0.08
## Heroine shot release: small lean back over the start of the recoil.
const RECOIL_TILT_DEG: float = 4.0
const RECOIL_TILT_SECONDS: float = 0.16
## Idle breathing: relative Y scale amplitude and period of the "Model" node.
const BREATH_AMPLITUDE: float = 0.012
const BREATH_PERIOD: float = 3.2
## Death: the last pose is held this long before the clip's end, and the body sinks this
## deep into the ground over the last DEATH_SINK_SECONDS before the owner frees it.
const DEATH_END_MARGIN: float = 0.1
const DEATH_SINK_SECONDS: float = 0.5
const DEATH_SINK_DEPTH: float = 0.45
## Ground distance (m) per physics frame above which the unit counts as walking.
const MOVE_EPSILON: float = 0.002
## Fallback when a clip is missing (keeps the state timers meaningful).
const DEFAULT_CLIP_SECONDS: float = 0.5
const RING_WIDTH: float = 0.07
const RING_HEIGHT: float = 0.015
const MODEL_NODE: String = "Model"
const RING_NODE: String = "TeamRing"

## One ring mesh/material per radius/color, shared by every unit.
static var _ring_meshes: Dictionary = {}
static var _ring_materials: Dictionary = {}
## Attack "hit" marker time (s) per model scene path (read once from its manifest).
static var _hit_fractions: Dictionary = {}

var model: Node3D
var player: AnimationPlayer
var _owner: Node3D
var _meshes: Array[GeometryInstance3D] = []
var _ring_node: MeshInstance3D
var _last_pos: Vector3 = Vector3.ZERO
var _attack_left: float = 0.0
var _hit_left: float = 0.0
var _special_left: float = 0.0
var _special: StringName = &""
var _dash_left: float = 0.0
var _dash_total: float = 0.001
var _dead: bool = false
## D-072 state.
var _state: StringName = &""
var _last_blend: float = 0.0
var _has_run: bool = false
var _running: bool = false
var _hit_fraction: float = DEFAULT_HIT_FRACTION
var _attack_total: float = 0.0
var _attack_strike: float = 0.0
var _attack_release: bool = false
## The attack starts at time 0 in the frame it is called (like the gameplay windup, which
## only counts down from the next frame), so the first tick after it does not age it.
var _attack_fresh: bool = false
var _react_left: float = 0.0
var _breath_time: float = 0.0
var _rest_scale: Vector3 = Vector3.ONE
var _rest_y: float = 0.0
var _applied_scale: Vector3 = Vector3.ONE
var _death_time: float = 0.0
var _death_end: float = 0.0
## Per mesh (same order as _meshes), per surface: the stealth variant material.
var _ghost: Array[Array] = []
var _ghost_materials: Array[Material] = []
## D-091 jump state: in the air, seconds since the takeoff, landing time left.
var _air: bool = false
var _air_time: float = 0.0
var _land_left: float = 0.0
## D-097: speed of the road running under the unit (0 = none).
var _road_speed: float = 0.0
## D-109 (heroine on the road): forward lean of the body (degrees, from the motion) and her speed
## relative to the running ground (m/s; < 0 = off: walk clip at its own pace).
var _move_lean_deg: float = 0.0
var _ground_pace: float = -1.0


## Instances `scene` under `owner` (child "Model") with a `team` colored ring of `ring_radius`.
static func attach(owner: Node3D, scene: PackedScene, team: Color, ring_radius: float) -> UnitModel:
	var m: UnitModel = UnitModel.new()
	m._owner = owner
	m.model = scene.instantiate() as Node3D
	m.model.name = MODEL_NODE
	owner.add_child(m.model)
	var found: Array[Node] = m.model.find_children("*", "AnimationPlayer", true, false)
	if not found.is_empty():
		m.player = found[0] as AnimationPlayer
		_add_dash_clip(m.player)
		_set_loops(m.player)
		m._has_run = m.player.has_animation(ANIM_RUN)
	var marker: float = _hit_marker_seconds(scene)
	var attack_len: float = m._clip_length(ANIM_ATTACK)
	if marker >= 0.0 and m.player != null and m.player.has_animation(ANIM_ATTACK) and attack_len > 0.0:
		m._hit_fraction = clampf(marker / attack_len, 0.0, 1.0)
	m._rest_scale = m.model.scale
	m._applied_scale = m.model.scale
	m._rest_y = m.model.position.y
	for n: Node in m.model.find_children("*", "GeometryInstance3D", true, false):
		m._meshes.append(n as GeometryInstance3D)
	m._ring_node = _ring(team, ring_radius)
	owner.add_child(m._ring_node)
	m._last_pos = owner.global_position if owner.is_inside_tree() else owner.position
	m._play(ANIM_IDLE)
	return m


## D-099: the dash pose clip is the run clip duplicated under another name (once, at load).
static func _add_dash_clip(ap: AnimationPlayer) -> void:
	if ap.has_animation(ANIM_DASH) or not ap.has_animation(ANIM_RUN):
		return
	var lib: AnimationLibrary = ap.get_animation_library(&"")
	if lib == null:
		return
	lib.add_animation(ANIM_DASH, ap.get_animation(ANIM_RUN).duplicate() as Animation)


static func _set_loops(ap: AnimationPlayer) -> void:
	for n: StringName in LOOPING:
		if ap.has_animation(n):
			ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for n: StringName in ONE_SHOTS:
		if ap.has_animation(n):
			ap.get_animation(n).loop_mode = Animation.LOOP_NONE


## Seconds into the attack clip of its "hit" marker (manifest next to the .glb:
## events.attack.hit / fps), cached per scene; -1 when unknown.
static func _hit_marker_seconds(scene: PackedScene) -> float:
	var path: String = scene.resource_path
	if _hit_fractions.has(path):
		return float(_hit_fractions[path])
	var seconds: float = -1.0
	var manifest: String = path.get_basename() + ".manifest.json"
	if path != "" and FileAccess.file_exists(manifest):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest))
		if d is Dictionary:
			var events: Variant = (d as Dictionary).get("events", {})
			var attack: Variant = (events as Dictionary).get("attack", {}) if events is Dictionary else null
			var frame: float = float((attack as Dictionary).get("hit", -1)) if attack is Dictionary else -1.0
			var fps: float = float((d as Dictionary).get("fps", 30))
			if frame >= 0.0 and fps > 0.0:
				seconds = frame / fps
	_hit_fractions[path] = seconds
	return seconds


## Shared team ring material of `team` color and `radius` (same object every unit of
## that kind uses; mode prewarm lists).
static func ring_material(team: Color, radius: float) -> StandardMaterial3D:
	return _ring_materials[_ring_key(team, radius)] as StandardMaterial3D


static func _ring_key(team: Color, radius: float) -> String:
	var key: String = "%s_%.3f" % [team.to_html(), radius]
	if not _ring_meshes.has(key):
		var t: TorusMesh = TorusMesh.new()
		t.inner_radius = radius - RING_WIDTH
		t.outer_radius = radius
		_ring_meshes[key] = t
		_ring_materials[key] = Arena.material(team, true)
	return key


static func _ring(team: Color, radius: float) -> MeshInstance3D:
	var key: String = _ring_key(team, radius)
	var r: MeshInstance3D = MeshInstance3D.new()
	r.name = RING_NODE
	r.mesh = _ring_meshes[key] as TorusMesh
	r.material_override = _ring_materials[key] as StandardMaterial3D
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.position = Vector3(0.0, RING_HEIGHT, 0.0)
	return r


## Turns the model toward a ground direction (ignored when ~zero).
func face(dir: Vector3) -> void:
	if model == null or Vector2(dir.x, dir.z).length_squared() < MOVE_EPSILON * MOVE_EPSILON:
		return
	model.rotation.y = atan2(dir.x, dir.z)


## Plays attack once, sped up to fit `seconds` when the clip is longer. Windup until the
## clip's "hit" marker, recoil after it. `release_now` (the heroine's shot, which leaves on
## the attack frame, D-031) starts the clip at the marker: the release is this frame and
## the rest of the clip is the recoil.
func play_attack(seconds: float, release_now: bool = false) -> void:
	if _dead:
		return
	var length: float = _clip_length(ANIM_ATTACK)
	var start: float = length * _hit_fraction if release_now else 0.0
	var span: float = maxf(length - start, 0.001)
	var speed: float = 1.0
	if seconds > 0.0 and seconds < span:
		speed = span / seconds
	_attack_total = span / speed
	_attack_strike = 0.0 if release_now else _attack_total * _hit_fraction
	_attack_release = release_now
	_attack_left = _attack_total
	_attack_fresh = true
	if player == null or not player.has_animation(ANIM_ATTACK):
		return
	_switch(ANIM_ATTACK, speed)
	player.seek(start, true)


## Starts the short damage reaction (lean back + squash of "Model") over the current clip.
func play_hit() -> void:
	if _dead:
		return
	_hit_left = _clip_length(ANIM_HIT)
	_react_left = HIT_REACTION_SECONDS


## Plays a one-shot clip (e.g. cast_q) over the other states for `seconds`.
func play_special(anim: StringName, seconds: float) -> void:
	_special = anim
	_special_left = _play_once(anim, seconds)


## D-099: dash pose for `seconds` (fast run clip + forward lean, see _apply_pose).
func play_dash(seconds: float) -> void:
	_dash_total = maxf(seconds, 0.001)
	_dash_left = _dash_total
	_special = ANIM_DASH
	_special_left = _dash_total
	if player != null and player.has_animation(ANIM_DASH):
		_switch(ANIM_DASH, DASH_CLIP_SPEED)
		player.seek(0.0, true)


## Plays death (no reaction, no attack phase, ring hidden) and returns how long the owner
## keeps the body: the clip minus a small margin, so the last pose holds until it goes.
func play_death() -> float:
	_dead = true
	_ring_node.visible = false
	_attack_left = 0.0
	_hit_left = 0.0
	_react_left = 0.0
	_special_left = 0.0
	_dash_left = 0.0
	_death_time = 0.0
	_death_end = maxf(_clip_length(ANIM_DEATH) - DEATH_END_MARGIN, 0.0)
	if player != null:
		player.speed_scale = 1.0
	_play(ANIM_DEATH)
	_apply_pose()
	return _death_end


func is_dead() -> bool:
	return _dead


## Living model back to idle (no pending attack/hit/special clip).
func reset() -> void:
	_attack_left = 0.0
	_hit_left = 0.0
	_react_left = 0.0
	_special_left = 0.0
	_dash_left = 0.0
	_special = &""
	_last_pos = _owner.global_position if _owner.is_inside_tree() else _owner.position
	_play(ANIM_IDLE)
	_apply_pose()


## D-091: the owner is in the air (jump off a ramp) or not; call every physics frame before
## tick(). Takeoff starts the jump clips and a stretch; touching down plays the landing and a
## squash.
func set_airborne(on: bool) -> void:
	if on == _air or _dead:
		return
	_air = on
	## The team ring stays a ground mark: hidden in the air (the jump shadow marks the ground).
	_ring_node.visible = not on
	if on:
		_air_time = 0.0
		_land_left = 0.0
		_play_jump_clip(ANIM_JUMP_START, JUMP_START_SECONDS)
	else:
		_land_left = LAND_SQUASH_SECONDS
		_play_jump_clip(ANIM_JUMP_LAND, JUMP_LAND_SECONDS)


func is_airborne() -> bool:
	return _air


## D-091 landing squash weight: D-097 a sine bump (0 at touchdown, 1 halfway, 0 when over).
func landing_weight() -> float:
	if _dead or _land_left <= 0.0:
		return 0.0
	return sin(PI * (1.0 - _land_left / LAND_SQUASH_SECONDS))


## D-097: speed (m/s) of the road running under the unit; on the ground and not moving it
## runs in place at that pace (0 = no road: idle).
func set_road_speed(speed: float) -> void:
	_road_speed = maxf(speed, 0.0)


## D-109: forward lean (degrees, positive = forward like the dash pose) from the motion.
func set_move_lean(deg: float) -> void:
	_move_lean_deg = deg


## D-109: walking on the road she runs at the pace of her speed relative to the running ground
## (`speed` m/s; < 0 = off).
func set_ground_pace(speed: float) -> void:
	_ground_pace = speed


## Playback speed of the run clip in place on a road at `speed` m/s.
static func road_run_playback(speed: float) -> float:
	return clampf(speed / RUN_CLIP_SPEED, RUN_PLAYBACK_MIN, RUN_PLAYBACK_MAX)


## D-072: heroine with W (Current) active runs instead of walking (when the model has run).
func set_running(on: bool) -> void:
	_running = on


# --- D-072 queries -----------------------------------------------------------------

## Blend (s) of a clip change: locomotion/idle variants soft, into attack almost instant
## (the windup is what the player reads to kite), out of attack soft, into death short.
func blend_seconds(from: StringName, to: StringName) -> float:
	if to == ANIM_DEATH:
		return BLEND_DEATH
	if to == ANIM_ATTACK:
		return BLEND_ATTACK_IN
	if from == ANIM_ATTACK:
		return BLEND_ATTACK_OUT
	if _is_locomotion(from) and _is_locomotion(to):
		return BLEND_LOCOMOTION
	if _is_jump(from) or _is_jump(to):
		return BLEND_JUMP
	return BLEND_OTHER


func last_blend_seconds() -> float:
	return _last_blend


func attack_phase() -> StringName:
	if _dead or _attack_left <= 0.0:
		return &""
	return &"windup" if _attack_total - _attack_left < _attack_strike else &"recoil"


func attack_strike_seconds() -> float:
	return _attack_strike


func hit_reaction_weight() -> float:
	if _dead:
		return 0.0
	return _react_left / HIT_REACTION_SECONDS


func idle_variants() -> PackedStringArray:
	return IDLE_VARIANTS


func breathing_amplitude() -> float:
	return BREATH_AMPLITUDE


static func _is_jump(anim: StringName) -> bool:
	return anim == ANIM_JUMP_START or anim == ANIM_JUMP_AIR or anim == ANIM_JUMP_LAND


static func _is_locomotion(anim: StringName) -> bool:
	return anim == ANIM_IDLE or anim == ANIM_WALK or anim == ANIM_RUN


## Builds the see-through variants of every surface material (alpha `alpha`) once,
## so stealth only swaps surface overrides (no GeometryInstance3D.transparency, which
## changes the render pipeline and compiles shaders on first use). Returns them.
func build_ghost_materials(alpha: float) -> Array[Material]:
	_ghost.clear()
	_ghost_materials.clear()
	var by_source: Dictionary = {}
	for g: GeometryInstance3D in _meshes:
		var mi: MeshInstance3D = g as MeshInstance3D
		var row: Array[Material] = []
		if mi != null and mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var src: Material = mi.get_active_material(s)
				if not by_source.has(src):
					var ghost: Material = _ghost_variant(src, alpha)
					by_source[src] = ghost
					_ghost_materials.append(ghost)
				row.append(by_source[src] as Material)
		_ghost.append(row)
	return _ghost_materials


func ghost_materials() -> Array[Material]:
	return _ghost_materials


## Swaps the model to the ghost materials (true) or back to its own (false).
func set_ghost(on: bool) -> void:
	if _ghost.size() != _meshes.size():
		return
	for i: int in _meshes.size():
		var mi: MeshInstance3D = _meshes[i] as MeshInstance3D
		if mi == null:
			continue
		var row: Array[Material] = _ghost[i]
		for s: int in row.size():
			mi.set_surface_override_material(s, row[s] if on else null)


## Applies the ghost materials to another instance of the same scene (prewarm copy).
func apply_ghost_to(root: Node) -> void:
	var i: int = 0
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi != null and i < _ghost.size():
			var row: Array[Material] = _ghost[i]
			for s: int in mini(row.size(), mi.mesh.get_surface_count() if mi.mesh != null else 0):
				mi.set_surface_override_material(s, row[s])
		i += 1


static func _ghost_variant(src: Material, alpha: float) -> Material:
	var base: BaseMaterial3D = src as BaseMaterial3D
	var out: BaseMaterial3D
	if base != null:
		out = base.duplicate() as BaseMaterial3D
	else:
		out = StandardMaterial3D.new()
		out.albedo_color = Palette.TIME_ALIADO
	out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var c: Color = out.albedo_color
	c.a = alpha
	out.albedo_color = c
	return out


func current() -> StringName:
	return player.current_animation if player != null else &""


## Call once per physics frame, after the owner moved (also while dead: holds and sinks).
func tick(delta: float) -> void:
	var pos: Vector3 = _owner.global_position
	var step: Vector3 = pos - _last_pos
	step.y = 0.0
	_last_pos = pos
	if _dead:
		_death_time += delta
		_apply_pose()
		return
	if _attack_fresh:
		_attack_fresh = false
	else:
		_attack_left = maxf(_attack_left - delta, 0.0)
	_hit_left = maxf(_hit_left - delta, 0.0)
	_special_left = maxf(_special_left - delta, 0.0)
	_dash_left = maxf(_dash_left - delta, 0.0)
	_react_left = maxf(_react_left - delta, 0.0)
	_land_left = maxf(_land_left - delta, 0.0)
	if _air:
		_air_time += delta
	_breath_time = fmod(_breath_time + delta, BREATH_PERIOD)
	var moving: bool = step.length() > MOVE_EPSILON
	if moving:
		face(step)
	if _special_left > 0.0:
		_play(_special)
	elif _air:
		if _air_time >= JUMP_START_SECONDS or player == null or not player.has_animation(ANIM_JUMP_START):
			_play(ANIM_JUMP_AIR)
	elif _land_left > 0.0 and player != null and player.has_animation(ANIM_JUMP_LAND):
		_play(ANIM_JUMP_LAND)
	elif moving:
		_attack_left = 0.0
		_play(ANIM_RUN if _has_run and (_running or _ground_pace >= 0.0) else ANIM_WALK)
	elif _attack_left > 0.0:
		_play(ANIM_ATTACK)
	elif _hit_left > 0.0:
		_play(ANIM_HIT)
	elif _road_speed > 0.0 and _has_run:
		_play(ANIM_RUN)
	else:
		_play(ANIM_IDLE)
	_apply_road_pace(moving)
	_apply_pose()


## D-097: running in place on the road, the run clip keeps the pace of the road; any other
## state plays at its own speed.
func _apply_road_pace(moving: bool) -> void:
	if player == null:
		return
	var pace: float = 1.0
	if _road_speed > 0.0 and not moving and not _air and _state == ANIM_RUN and _special_left <= 0.0:
		pace = road_run_playback(_road_speed)
	elif _ground_pace >= 0.0 and moving and not _air and _state == ANIM_RUN and _special_left <= 0.0:
		pace = road_run_playback(_ground_pace)
	if player.speed_scale != pace:
		player.speed_scale = pace


## Procedural layer on the "Model" node: breathing (Y scale), damage reaction (lean back
## + squash), shot recoil lean, death sink. Keeps the scale someone else set as the rest.
func _apply_pose() -> void:
	if model == null:
		return
	if not model.scale.is_equal_approx(_applied_scale):
		_rest_scale = model.scale
	var w: float = hit_reaction_weight()
	var lean: float = HIT_TILT_DEG * w
	if _attack_release and _attack_left > 0.0:
		var since: float = _attack_total - _attack_left
		if since < RECOIL_TILT_SECONDS:
			lean = maxf(lean, RECOIL_TILT_DEG * (1.0 - since / RECOIL_TILT_SECONDS))
	lean -= _move_lean_deg
	if _dash_left > 0.0:
		lean = maxf(lean, 0.0) - DASH_LEAN_DEG * clampf(_dash_left * 3.0 / _dash_total, 0.0, 1.0)
	var sy: float = 1.0 + BREATH_AMPLITUDE * sin(_breath_time * TAU / BREATH_PERIOD) - HIT_SQUASH * w
	var sxz: float = 1.0 + HIT_SQUASH * 0.5 * w
	## D-091: stretch right after the takeoff, squash at the landing.
	var jump_k: float = 0.0
	if _air and _air_time < TAKEOFF_STRETCH_SECONDS:
		jump_k = TAKEOFF_STRETCH * sin(PI * _air_time / TAKEOFF_STRETCH_SECONDS)
	jump_k -= LAND_SQUASH * landing_weight()
	sy += jump_k
	sxz -= jump_k * 0.5
	if _dead:
		lean = 0.0
		sy = 1.0
		sxz = 1.0
		var k: float = clampf((_death_time - (_death_end - DEATH_SINK_SECONDS)) / DEATH_SINK_SECONDS, 0.0, 1.0)
		model.position.y = _rest_y - DEATH_SINK_DEPTH * k * k
	model.rotation.x = -deg_to_rad(lean)
	model.rotation.z = 0.0
	_applied_scale = Vector3(_rest_scale.x * sxz, _rest_scale.y * sy, _rest_scale.z * sxz)
	model.scale = _applied_scale


func _play(anim: StringName) -> void:
	if player == null or not player.has_animation(anim):
		return
	if _state == anim and (player.is_playing() or ONE_SHOTS.has(anim) or anim == _special):
		return
	_switch(anim, 1.0)


## Changes clip with the D-072 blend of (previous state -> anim).
func _switch(anim: StringName, speed: float) -> void:
	_last_blend = blend_seconds(_state, anim)
	_state = anim
	player.play(anim, _last_blend, speed)


func _play_once(anim: StringName, seconds: float) -> float:
	var length: float = _clip_length(anim)
	if player == null or not player.has_animation(anim):
		return length
	var speed: float = 1.0
	if seconds > 0.0 and seconds < length:
		speed = length / seconds
	_switch(anim, speed)
	player.seek(0.0, true)
	return length / speed


## D-097: a jump clip fit into `seconds` but never faster than JUMP_CLIP_SPEED_MAX x (a short
## clip at its own speed); the state lasts `seconds` either way.
func _play_jump_clip(anim: StringName, seconds: float) -> void:
	if player == null or not player.has_animation(anim):
		return
	var speed: float = clampf(_clip_length(anim) / maxf(seconds, 0.001), 1.0, JUMP_CLIP_SPEED_MAX)
	_switch(anim, speed)
	player.seek(0.0, true)


func _clip_length(anim: StringName) -> float:
	if player == null or not player.has_animation(anim):
		return DEFAULT_CLIP_SECONDS
	return player.get_animation(anim).length
