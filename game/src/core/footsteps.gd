class_name Footsteps
extends RefCounted
## D-118: the heroine's footsteps. tick() accumulates the distance walked and, every
## FootstepParams.stride_length meters, returns the step event to play (ground group by terrain
## id, variation never equal to the previous one). No allocation per frame (D-002): the lookups
## read the params' dictionaries and the only state is scalars and strings.
## Contract: tests/CONTRATO_som.md, section D-118.

var _params: FootstepParams
var _walked: float = 0.0
var _last_event: String = ""
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(params: FootstepParams) -> void:
	_params = params
	_rng.randomize()


## Forgets the distance walked and the last variation.
func reset() -> void:
	_walked = 0.0
	_last_event = ""


## Event of the step to play now ("" if none). `speed` in m/s (<= 0: nothing).
func tick(delta: float, speed: float, terrain_id: String) -> String:
	if speed <= 0.0:
		return ""
	_walked += speed * delta
	if _walked < _params.stride_length:
		return ""
	_walked = fmod(_walked, _params.stride_length)
	return _pick(String(_params.ground_groups.get(terrain_id, _params.fallback_group)))


## A variation of `group` other than the previous event.
func _pick(group: String) -> String:
	var evs: PackedStringArray = _params.variants.get(group, _params.variants.get(_params.fallback_group))
	var n: int = evs.size()
	if n == 0:
		return ""
	var skip: int = -1
	for i: int in n:
		if evs[i] == _last_event:
			skip = i
	var idx: int = _rng.randi_range(0, n - 1 if skip < 0 else n - 2)
	if skip >= 0 and idx >= skip:
		idx += 1
	_last_event = evs[idx]
	return _last_event
