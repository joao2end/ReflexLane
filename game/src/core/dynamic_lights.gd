class_name DynamicLights
extends Node3D
## D-144: fixed pool of OmniLight3D that light up with abilities, shots and impacts. Every light
## is built up front (attach); nothing is created later and nothing is allocated per frame
## (D-002). A full pool reuses the weakest light (the oldest on a tie). The "logical" light
## (light_at, get_active_count) never depends on the graphics quality: with the graphics at the
## minimum only fewer lights are drawn, dimmer (D-141 gameplay must not change with graphics).
## Optional mirror into a registry (bind_registry, the D-141 bridge): add_follow_light /
## set_light_intensity / remove_light, duck-typed, a no-op when null.
## Contract: tests/CONTRATO_luz_dinamica_d144.md.

const NODE_NAME: String = "LuzesDinamicas"
const WARM_UP_FRAMES: int = 3
const WARM_UP_RANGE: float = 1.0
const TIE_EPS: float = 0.00001
const MINIMAL_KEYS: Array[String] = [GraphicsSettings.SUN_SHADOWS, GraphicsSettings.SKY, GraphicsSettings.DOF,
		GraphicsSettings.MOTION_BLUR, GraphicsSettings.GLOW, GraphicsSettings.VOLUMETRIC_FOG]
const NO_ID: int = -1

var _params: DynamicLightParams
var _lights: Array[OmniLight3D] = []
## Per-slot logical state (parallel arrays, sized once).
var _on: PackedByteArray = PackedByteArray()
var _kind: PackedInt32Array = PackedInt32Array()
var _time: PackedFloat32Array = PackedFloat32Array()
var _hold: PackedFloat32Array = PackedFloat32Array()
var _fade: PackedFloat32Array = PackedFloat32Array()
var _energy: PackedFloat32Array = PackedFloat32Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _follows: PackedByteArray = PackedByteArray()
var _seq: PackedInt32Array = PackedInt32Array()
var _reg_id: PackedInt32Array = PackedInt32Array()
var _targets: Array = []
var _counter: int = 0
var _minimal: bool = false
var _settings: GraphicsSettings
var _registry: Object


## Builds the pool node ("LuzesDinamicas") under `mode`, all lights at once, all off.
static func attach(mode: Node) -> DynamicLights:
	var d: DynamicLights = DynamicLights.new()
	d.name = NODE_NAME
	d._build(DynamicLightParams.get_default())
	mode.add_child(d)
	return d


func _build(p: DynamicLightParams) -> void:
	_params = p
	top_level = true
	var n: int = p.max_lights
	_on.resize(n)
	_kind.resize(n)
	_time.resize(n)
	_hold.resize(n)
	_fade.resize(n)
	_energy.resize(n)
	_reach.resize(n)
	_follows.resize(n)
	_seq.resize(n)
	_reg_id.resize(n)
	_targets.resize(n)
	for i: int in n:
		var l: OmniLight3D = OmniLight3D.new()
		l.name = "Luz%d" % i
		l.visible = false
		l.shadow_enabled = false
		l.light_specular = 0.2
		l.omni_attenuation = 1.0
		add_child(l)
		_lights.append(l)
		_reg_id[i] = NO_ID
		_targets[i] = null


func _enter_tree() -> void:
	_settings = GraphicsSettings.shared()
	if not _settings.changed.is_connected(_on_graphics_changed):
		_settings.changed.connect(_on_graphics_changed)
	_minimal = _is_minimal()
	_apply_render()


func _exit_tree() -> void:
	if _settings != null and _settings.changed.is_connected(_on_graphics_changed):
		_settings.changed.disconnect(_on_graphics_changed)


func _on_graphics_changed(_key: String, _enabled: bool) -> void:
	_minimal = _is_minimal()
	_apply_render()


func _is_minimal() -> bool:
	for k: String in MINIMAL_KEYS:
		if _settings.is_enabled(k):
			return false
	return true


# --- queries ---------------------------------------------------------------------

func get_capacity() -> int:
	return _params.max_lights


func get_render_capacity() -> int:
	return _params.min_graphics_max_lights if _minimal else _params.max_lights


func get_lights() -> Array:
	return _lights


func get_active_count() -> int:
	var n: int = 0
	for i: int in _lights.size():
		if _on[i] != 0:
			n += 1
	return n


func get_visible_count() -> int:
	var n: int = 0
	for l: OmniLight3D in _lights:
		if l.visible:
			n += 1
	return n


func count_kind(kind: StringName) -> int:
	var idx: int = _kind_index(kind)
	var n: int = 0
	for i: int in _lights.size():
		if _on[i] != 0 and _kind[i] == idx:
			n += 1
	return n


func light_for(kind: StringName) -> OmniLight3D:
	var idx: int = _kind_index(kind)
	for i: int in _lights.size():
		if _on[i] != 0 and _kind[i] == idx:
			return _lights[i]
	return null


## Sum of the effect lights at `pos` (ground distance; the height of `pos` is ignored).
func light_at(pos: Vector3) -> float:
	var total: float = 0.0
	for i: int in _lights.size():
		if _on[i] != 0:
			total += _contribution(i, pos)
	return total


func _contribution(i: int, pos: Vector3) -> float:
	var p: Vector3 = _lights[i].position
	var dx: float = pos.x - p.x
	var dz: float = pos.z - p.z
	var r: float = _reach[i]
	var d2: float = dx * dx + dz * dz
	if d2 >= r * r:
		return 0.0
	var t: float = 1.0 - sqrt(d2) / r
	return _energy_now(i) * t * t


# --- lighting ----------------------------------------------------------------------

## A light of `kind` at the ground point `at` (held, then fading). `color` with alpha > 0 replaces
## the kind color. Unknown kind: null.
func flash(kind: StringName, at: Vector3, color: Color = Color.TRANSPARENT) -> OmniLight3D:
	var idx: int = _kind_index(kind)
	if idx < 0:
		return null
	var i: int = _take(idx, color)
	_lights[i].position = Vector3(at.x, _params.light_height, at.z)
	_targets[i] = null
	_hold[i] = _params.kinds[idx].hold_seconds
	_follows[i] = 0
	_after_take(i)
	return _lights[i]


## A light of `kind` that follows `target` until it is released, freed or hidden.
func follow(kind: StringName, target: Node3D) -> OmniLight3D:
	var idx: int = _kind_index(kind)
	if idx < 0 or target == null:
		return null
	var i: int = _take(idx, Color.TRANSPARENT)
	_targets[i] = target
	_hold[i] = INF
	_follows[i] = 1
	var p: Vector3 = target.global_position
	_lights[i].position = Vector3(p.x, _params.light_height, p.z)
	_after_take(i)
	return _lights[i]


## Starts the fade of a light now.
func release(light: OmniLight3D) -> void:
	for i: int in _lights.size():
		if _lights[i] == light and _on[i] != 0:
			_release_slot(i)
			return


## Releases the light(s) following `target` (a shot returned to its pool).
func release_for(target: Node3D) -> void:
	for i: int in _lights.size():
		if _on[i] != 0 and _follows[i] != 0 and _targets[i] == target:
			_release_slot(i)


## Mirrors every light into `registry` (D-141); null stops. Lights already on are added now.
func bind_registry(registry: Object) -> void:
	_registry = registry
	for i: int in _lights.size():
		_reg_id[i] = NO_ID
		if _on[i] != 0:
			_mirror_add(i)


## Advances the lights by `delta` (called from the mode's _physics_process).
func tick(delta: float) -> void:
	for i: int in _lights.size():
		if _on[i] == 0:
			continue
		_time[i] += delta
		_follow_step(i)
		if _time[i] >= _hold[i] + _fade[i]:
			_turn_off(i)
	_apply_render()


func _follow_step(i: int) -> void:
	if _follows[i] == 0 or _hold[i] != INF:
		return
	var t: Variant = _targets[i]
	if not is_instance_valid(t) or not (t as Node3D).is_visible_in_tree():
		_release_slot(i)
		return
	var p: Vector3 = (t as Node3D).global_position
	_lights[i].position = Vector3(p.x, _params.light_height, p.z)


## Lights every light for a few frames (compiles the shader variants), then turns all off.
## Headless there is nothing to compile: it returns at once, everything off.
func warm_up() -> void:
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		for l: OmniLight3D in _lights:
			l.light_energy = 0.01
			l.omni_range = WARM_UP_RANGE
			l.visible = true
		for f: int in WARM_UP_FRAMES:
			await get_tree().process_frame
	for i: int in _lights.size():
		_lights[i].omni_range = maxf(_reach[i], WARM_UP_RANGE)
	_apply_render()


# --- internals -----------------------------------------------------------------------

func _kind_index(kind: StringName) -> int:
	var ks: Array[DynamicLightKind] = _params.kinds
	for i: int in ks.size():
		if ks[i] != null and ks[i].id == kind:
			return i
	return -1


func _energy_now(i: int) -> float:
	return _energy[i] * _envelope(i)


func _envelope(i: int) -> float:
	var over: float = _time[i] - _hold[i]
	if over <= 0.0:
		return 1.0
	return clampf(1.0 - over / _fade[i], 0.0, 1.0)


## The slot for a new light: a free one, else the weakest now (the oldest on a tie).
func _take(idx: int, color: Color) -> int:
	var best: int = -1
	var best_e: float = 0.0
	for i: int in _lights.size():
		if _on[i] == 0:
			best = i
			break
		var e: float = _energy_now(i)
		if best < 0 or e < best_e - TIE_EPS or (absf(e - best_e) <= TIE_EPS and _seq[i] < _seq[best]):
			best = i
			best_e = e
	if _on[best] != 0:
		_mirror_remove(best)
	var k: DynamicLightKind = _params.kinds[idx]
	_on[best] = 1
	_kind[best] = idx
	_time[best] = 0.0
	_fade[best] = k.fade_seconds
	_energy[best] = k.energy
	_reach[best] = k.light_range
	_counter += 1
	_seq[best] = _counter
	var l: OmniLight3D = _lights[best]
	l.light_color = color if color.a > 0.0 else k.color
	l.omni_range = k.light_range
	return best


func _after_take(i: int) -> void:
	_mirror_add(i)
	_apply_render()


func _release_slot(i: int) -> void:
	_targets[i] = null
	_follows[i] = 0
	_hold[i] = _time[i]


func _turn_off(i: int) -> void:
	_on[i] = 0
	_targets[i] = null
	_lights[i].visible = false
	_mirror_remove(i)


## Draws the logical lights: the strongest `render capacity` ones, dimmer at the minimum.
func _apply_render() -> void:
	var cap: int = get_render_capacity()
	var scale_e: float = _params.min_graphics_energy_scale if _minimal else 1.0
	for i: int in _lights.size():
		var l: OmniLight3D = _lights[i]
		if _on[i] == 0:
			l.visible = false
			continue
		var e: float = _energy_now(i)
		var rank: int = 0
		for j: int in _lights.size():
			if j != i and _on[j] != 0:
				var ej: float = _energy_now(j)
				if ej > e + TIE_EPS or (absf(ej - e) <= TIE_EPS and _seq[j] > _seq[i]):
					rank += 1
		l.visible = rank < cap and e > 0.0
		l.light_energy = e * scale_e
		_mirror_set(i)


func _mirror_add(i: int) -> void:
	if _registry == null or not is_instance_valid(_registry):
		return
	_reg_id[i] = int(_registry.call(&"add_follow_light", _lights[i], _reach[i], _intensity(i)))


func _mirror_set(i: int) -> void:
	if _registry != null and _reg_id[i] >= 0 and is_instance_valid(_registry):
		_registry.call(&"set_light_intensity", _reg_id[i], _intensity(i))


func _mirror_remove(i: int) -> void:
	if _registry != null and _reg_id[i] >= 0 and is_instance_valid(_registry):
		_registry.call(&"remove_light", _reg_id[i])
	_reg_id[i] = NO_ID


func _intensity(i: int) -> float:
	return clampf(_energy_now(i) / _params.registry_full_energy, 0.0, 1.0)
