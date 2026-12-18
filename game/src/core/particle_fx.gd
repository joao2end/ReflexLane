class_name ParticleFx
extends RefCounted
## D-142: the heroine's GPU particles (12 GPUParticles3D built once, never instanced during
## the match): water splashes/droplets/mist on Q W E R and on the hero projectile impact,
## dust per footstep and per impact. Data: res://data/particulas.tres (ParticulasParams).
## Simple variant (GraphicsSettings.is_minimum): fewer particles, no mist.
## D-002: the trigger functions only move and restart pooled emitters; tick() allocates nothing.
## Contract: tests/CONTRATO_particulas_d142.md.

const GROUP: StringName = &"particulas_d142"
const NODE_PREFIX: String = "Part_"
const QUALITY_FULL: StringName = &"full"
const QUALITY_SIMPLE: StringName = &"simple"
const TIPO_NEVOA: String = "nevoa"
const TIPO_POEIRA: String = "poeira"
## Emitters of each trigger.
const Q_IDS: PackedStringArray = ["q_respingo", "q_gotas"]
const W_IDS: PackedStringArray = ["w_gotas", "w_nevoa"]
const E_IDS: PackedStringArray = ["e_respingo", "e_nevoa"]
const R_IDS: PackedStringArray = ["r_gotas", "r_nevoa"]
const IMPACT_IDS: PackedStringArray = ["impacto_respingo", "impacto_gotas", "impacto_poeira"]
const STEP_IDS: PackedStringArray = ["passo_poeira"]
const CONTINUOUS_IDS: PackedStringArray = ["w_gotas", "w_nevoa", "r_gotas", "r_nevoa"]
## Seconds a one-shot burst reports emitting = true (shorter than any lifetime, so a real GPU
## never sees it re-armed; the headless renderer ends a burst at once).
const HOLD_SECONDS: float = 0.15
const VISIBILITY_HALF: float = 4.0
const DOT_SIZE: int = 32
const MID_ALPHA: float = 0.6
const MIST_GROWTH: float = 1.6

static var _dot: GradientTexture2D

var _params: ParticulasParams
var _emitters: Dictionary = {}
var _bursts: Dictionary = {}
var _full_amount: Dictionary = {}
var _heights: Dictionary = {}
var _mats: Dictionary = {}
var _w_nodes: Array[GPUParticles3D] = []
var _r_nodes: Array[GPUParticles3D] = []
var _shot_nodes: Array[GPUParticles3D] = []
var _hold_left: PackedFloat32Array = PackedFloat32Array()
var _quality: StringName = QUALITY_FULL


func _init(parent: Node3D) -> void:
	_params = ParticulasParams.get_default()
	for id: String in _params.efeitos:
		_build(id, _params.efeitos[id] as Dictionary, parent)
	for id: String in W_IDS:
		_w_nodes.append(_emitters[id] as GPUParticles3D)
	for id: String in R_IDS:
		_r_nodes.append(_emitters[id] as GPUParticles3D)
	_hold_left.resize(_shot_nodes.size())
	_hold_left.fill(0.0)
	var holder: Holder = Holder.new()
	holder.fx = self
	parent.add_child(holder)
	if GraphicsSettings.shared().is_minimum():
		_apply_quality(true)


func bursts(id: String) -> int:
	return int(_bursts.get(id, 0))


func emitter(id: String) -> GPUParticles3D:
	return _emitters.get(id) as GPUParticles3D


func quality() -> StringName:
	return _quality


## Draw materials, one per kind (mode prewarm lists).
func materials() -> Array:
	return _mats.values()


# --- triggers ----------------------------------------------------------------------

## One-shot bursts of the ability `slot` ("q" or "e") around `at`.
func burst_ability(slot: StringName, at: Vector3) -> void:
	if slot == &"q":
		_fire_all(Q_IDS, at)
	elif slot == &"e":
		_fire_all(E_IDS, at)


## The hero projectile arrived: water and dust where it hit.
func burst_impact(at: Vector3) -> void:
	_fire_all(IMPACT_IDS, at)


## One footstep: dust at her feet.
func burst_step(at: Vector3) -> void:
	_fire_all(STEP_IDS, at)


## D-150: emitters running now (metrics context; not per frame).
func emitting_count() -> int:
	var n: int = 0
	for id: String in _emitters:
		if (_emitters[id] as GPUParticles3D).emitting:
			n += 1
	return n


## W / R emit while the ability lasts.
func start_continuous(slot: StringName, on: bool, at: Vector3) -> void:
	var nodes: Array[GPUParticles3D] = _w_nodes if slot == &"w" else _r_nodes
	for n: GPUParticles3D in nodes:
		_set_running(n, on, at)


## Stops everything that loops (phase restart).
func stop_all() -> void:
	for n: GPUParticles3D in _w_nodes:
		n.emitting = false
	for n: GPUParticles3D in _r_nodes:
		n.emitting = false


# --- per frame -----------------------------------------------------------------------

## The looping emitters follow her feet; a changed graphics option applies at once.
func tick(delta: float, at: Vector3) -> void:
	var minimum: bool = GraphicsSettings.shared().is_minimum()
	if minimum != (_quality == QUALITY_SIMPLE):
		_apply_quality(minimum)
	for n: GPUParticles3D in _w_nodes:
		if n.emitting:
			n.global_position = at + Vector3(0.0, float(_heights[n.get_meta("id")]), 0.0)
	for n: GPUParticles3D in _r_nodes:
		if n.emitting:
			n.global_position = at + Vector3(0.0, float(_heights[n.get_meta("id")]), 0.0)


## Keeps a fresh burst reporting emitting = true. Runs after the particles' own internal
## process (see Holder), where the headless renderer would already have ended the burst.
func tick_hold(delta: float) -> void:
	for i: int in _shot_nodes.size():
		if _hold_left[i] > 0.0:
			_hold_left[i] -= delta
			if not _shot_nodes[i].emitting:
				_shot_nodes[i].emitting = true


## Calls tick_hold after every default-priority node has processed.
class Holder extends Node:
	const LAST_PRIORITY: int = 1000
	var fx: ParticleFx

	func _init() -> void:
		name = "ParticleHold"
		process_priority = LAST_PRIORITY

	func _process(delta: float) -> void:
		fx.tick_hold(delta)


# --- internals -----------------------------------------------------------------------

func _fire_all(ids: PackedStringArray, at: Vector3) -> void:
	Metricas.add_count(MetricsRecorder.C_EFFECTS_STARTED)  # D-150
	for id: String in ids:
		var n: GPUParticles3D = _emitters[id] as GPUParticles3D
		if _quality == QUALITY_SIMPLE and str(n.get_meta("tipo")) == TIPO_NEVOA:
			continue
		_bursts[id] = int(_bursts[id]) + 1
		n.global_position = at + Vector3(0.0, float(_heights[id]), 0.0)
		n.restart()
		n.emitting = true
		_hold_left[int(n.get_meta("hold"))] = HOLD_SECONDS


func _set_running(n: GPUParticles3D, on: bool, at: Vector3) -> void:
	if not on:
		n.emitting = false
		return
	var id: String = str(n.get_meta("id"))
	if _quality == QUALITY_SIMPLE and str(n.get_meta("tipo")) == TIPO_NEVOA:
		return
	_bursts[id] = int(_bursts[id]) + 1
	n.global_position = at + Vector3(0.0, float(_heights[id]), 0.0)
	n.restart()
	n.emitting = true


func _apply_quality(minimum: bool) -> void:
	_quality = QUALITY_SIMPLE if minimum else QUALITY_FULL
	for id: String in _emitters:
		var n: GPUParticles3D = _emitters[id] as GPUParticles3D
		var full: int = int(_full_amount[id])
		if minimum:
			n.amount = maxi(1, ceili(float(full) * _params.simples_fator))
		else:
			n.amount = full
		if str(n.get_meta("tipo")) == TIPO_NEVOA and _params.simples_sem_nevoa:
			n.visible = not minimum
			if minimum:
				n.emitting = false


func _build(id: String, d: Dictionary, parent: Node3D) -> void:
	var tipo: String = str(d["tipo"])
	var color: Color = d["color"] as Color
	var amount: int = int(d["amount"])
	var continuous: bool = CONTINUOUS_IDS.has(id)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * float(d["size"])
	quad.material = _material_of(tipo)
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = float(d["radius"])
	pm.direction = Vector3.UP
	pm.spread = float(d["spread"])
	pm.initial_velocity_min = float(d["vel_min"])
	pm.initial_velocity_max = float(d["vel_max"])
	pm.gravity = Vector3(0.0, float(d["gravity"]), 0.0)
	pm.damping_min = float(d["damping"])
	pm.damping_max = float(d["damping"]) * 1.5
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	if tipo == TIPO_NEVOA:
		pm.scale_curve = _curve_tex(1.0, MIST_GROWTH)
	else:
		pm.scale_curve = _curve_tex(1.0, 0.4)
	pm.color_ramp = _ramp_tex(color)
	var n: GPUParticles3D = GPUParticles3D.new()
	n.name = NODE_PREFIX + id
	n.set_meta("id", id)
	n.set_meta("tipo", tipo)
	n.add_to_group(GROUP)
	n.top_level = true
	n.amount = amount
	n.lifetime = float(d["lifetime"])
	n.one_shot = not continuous
	n.explosiveness = 0.0 if continuous else 1.0
	n.randomness = 0.5
	n.local_coords = false
	n.fixed_fps = 0
	n.emitting = false
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_aabb = AABB(Vector3.ONE * -VISIBILITY_HALF, Vector3.ONE * VISIBILITY_HALF * 2.0)
	n.process_material = pm
	n.draw_pass_1 = quad
	parent.add_child(n)
	if not continuous:
		n.set_meta("hold", _shot_nodes.size())
		_shot_nodes.append(n)
	_emitters[id] = n
	_bursts[id] = 0
	_full_amount[id] = amount
	_heights[id] = float(d["up"])


func _material_of(tipo: String) -> StandardMaterial3D:
	if _mats.has(tipo):
		return _mats[tipo] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.albedo_texture = _dot_texture()
	_mats[tipo] = m
	return m


## Soft round dot; the alpha shapes the droplet / mist puff.
static func _dot_texture() -> GradientTexture2D:
	if _dot != null:
		return _dot
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE.lerp(Color.TRANSPARENT, 0.4), Color.TRANSPARENT])
	_dot = GradientTexture2D.new()
	_dot.gradient = g
	_dot.fill = GradientTexture2D.FILL_RADIAL
	_dot.fill_from = Vector2(0.5, 0.5)
	_dot.fill_to = Vector2(1.0, 0.5)
	_dot.width = DOT_SIZE
	_dot.height = DOT_SIZE
	return _dot


static func _ramp_tex(color: Color) -> GradientTexture1D:
	var mid: Color = color
	mid.a = color.a * MID_ALPHA
	var end: Color = color
	end.a = 0.0
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([color, mid, end])
	var t: GradientTexture1D = GradientTexture1D.new()
	t.gradient = g
	return t


static func _curve_tex(from: float, to: float) -> CurveTexture:
	var c: Curve = Curve.new()
	c.add_point(Vector2(0.0, from))
	c.add_point(Vector2(1.0, to))
	var t: CurveTexture = CurveTexture.new()
	t.curve = c
	return t
