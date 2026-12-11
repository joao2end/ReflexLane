class_name UnitModel
extends RefCounted
## Animated model of a unit (D-014, D-040, D-041, D-042): instances a Quaternius
## .glb (res://assets/models, built by art/blender/assets/*.py), adds the team
## ring on the ground and drives the AnimationPlayer by state:
##   death (dying) > special (e.g. cast_q dash) > walk (moving) > attack > hit > idle.
## The model faces +Z (playbook/blender.md); face() turns it toward a ground direction.
## No allocations per frame: tick() only compares positions and StringNames.

const ANIM_IDLE: StringName = &"idle"
const ANIM_WALK: StringName = &"walk"
const ANIM_ATTACK: StringName = &"attack"
const ANIM_HIT: StringName = &"hit"
const ANIM_DEATH: StringName = &"death"
const LOOPING: Array[StringName] = [&"idle", &"walk"]
const BLEND_SECONDS: float = 0.1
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
var _dead: bool = false
## Per mesh (same order as _meshes), per surface: the stealth variant material.
var _ghost: Array[Array] = []
var _ghost_materials: Array[Material] = []


## Instances `scene` under `owner` (child "Model") with a `team` colored ring of `ring_radius`.
static func attach(owner: Node3D, scene: PackedScene, team: Color, ring_radius: float) -> UnitModel:
	var m: UnitModel = UnitModel.new()
	m._owner = owner
	m.model = scene.instantiate() as Node3D
	m.model.name = MODEL_NODE
	owner.add_child(m.model)
	UnitRim.apply(m.model)  # D-076: rim light by the material (shared, once per material)
	var found: Array[Node] = m.model.find_children("*", "AnimationPlayer", true, false)
	if not found.is_empty():
		m.player = found[0] as AnimationPlayer
		_set_loops(m.player)
	for n: Node in m.model.find_children("*", "GeometryInstance3D", true, false):
		m._meshes.append(n as GeometryInstance3D)
	m._ring_node = _ring(team, ring_radius)
	owner.add_child(m._ring_node)
	m._last_pos = owner.global_position if owner.is_inside_tree() else owner.position
	m._play(ANIM_IDLE)
	return m


static func _set_loops(ap: AnimationPlayer) -> void:
	for n: StringName in LOOPING:
		if ap.has_animation(n):
			ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR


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


## Plays attack once, sped up to fit `seconds` when the clip is longer.
func play_attack(seconds: float) -> void:
	_attack_left = _play_once(ANIM_ATTACK, seconds)


func play_hit() -> void:
	if _dead:
		return
	_hit_left = _clip_length(ANIM_HIT)


## Plays a one-shot clip (e.g. cast_q) over the other states for `seconds`.
func play_special(anim: StringName, seconds: float) -> void:
	_special = anim
	_special_left = _play_once(anim, seconds)


## Plays death and returns its length in seconds (the owner frees itself after it).
func play_death() -> float:
	_dead = true
	_ring_node.visible = false
	_play(ANIM_DEATH)
	return _clip_length(ANIM_DEATH)


func is_dead() -> bool:
	return _dead


## Living model back to idle (no pending attack/hit/special clip).
func reset() -> void:
	_attack_left = 0.0
	_hit_left = 0.0
	_special_left = 0.0
	_special = &""
	_last_pos = _owner.global_position if _owner.is_inside_tree() else _owner.position
	_play(ANIM_IDLE)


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


## Call once per physics frame, after the owner moved.
func tick(delta: float) -> void:
	var pos: Vector3 = _owner.global_position
	var step: Vector3 = pos - _last_pos
	step.y = 0.0
	_last_pos = pos
	if _dead:
		return
	_attack_left = maxf(_attack_left - delta, 0.0)
	_hit_left = maxf(_hit_left - delta, 0.0)
	_special_left = maxf(_special_left - delta, 0.0)
	var moving: bool = step.length() > MOVE_EPSILON
	if moving:
		face(step)
	if _special_left > 0.0:
		_play(_special)
	elif moving:
		_attack_left = 0.0
		_play(ANIM_WALK)
	elif _attack_left > 0.0:
		_play(ANIM_ATTACK)
	elif _hit_left > 0.0:
		_play(ANIM_HIT)
	else:
		_play(ANIM_IDLE)


func _play(anim: StringName) -> void:
	if player == null or not player.has_animation(anim):
		return
	if player.current_animation == anim and player.is_playing():
		return
	player.play(anim, BLEND_SECONDS)


func _play_once(anim: StringName, seconds: float) -> float:
	var length: float = _clip_length(anim)
	if player == null or not player.has_animation(anim):
		return length
	var speed: float = 1.0
	if seconds > 0.0 and seconds < length:
		speed = length / seconds
	player.play(anim, BLEND_SECONDS, speed)
	player.seek(0.0, true)
	return length / speed


func _clip_length(anim: StringName) -> float:
	if player == null or not player.has_animation(anim):
		return DEFAULT_CLIP_SECONDS
	return player.get_animation(anim).length
