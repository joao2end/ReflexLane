class_name SurvivorParams
extends Resource
## D-096: difficulty curve of the Kiting Survivor submode, independent of the chosen elo.
## Points (times, in seconds) with the spawn interval, enemy speed multiplier, shooter
## share and alive cap; linear in between, flat after the last point (the cap).
## The instance lives in res://data/survivor.tres. Contract: tests/CONTRATO_submodos_kiting.md.

const PATH: String = "res://data/survivor.tres"

static var _cached: SurvivorParams

## Units (heroine and enemies) use Difficulty.params(base_elo), whatever elo was picked.
@export var base_elo: String = "ouro"
## Curve points (s): start at 0, strictly increasing; the last one is the cap.
@export var times: PackedFloat32Array = PackedFloat32Array([0.0, 480.0])
## Seconds between two spawns.
@export var spawn_interval_s: PackedFloat32Array = PackedFloat32Array([3.0, 1.0])
## Enemy move speed = base.enemy_move_speed x this.
@export var enemy_speed_mult: PackedFloat32Array = PackedFloat32Array([1.0, 1.4])
## Share (0..1) of the spawns that are shooters.
@export var shooter_share: PackedFloat32Array = PackedFloat32Array([0.0, 0.45])
## No spawn while this many enemies are alive.
@export var max_alive: PackedInt32Array = PackedInt32Array([3, 14])


## The shared instance (res://data/survivor.tres; defaults if missing).
static func get_default() -> SurvivorParams:
	if _cached == null:
		_cached = load(PATH) as SurvivorParams
		if _cached == null:
			_cached = SurvivorParams.new()
	return _cached


## Level at `t` seconds: spawn_interval_s, enemy_speed_mult, shooter_share (floats,
## interpolated) and max_alive (int, floor of the interpolation). Before 0 = first point,
## after the last point = the cap.
func at(t: float) -> Dictionary:
	var n: int = times.size()
	if n == 0:
		return {"spawn_interval_s": 1.0, "enemy_speed_mult": 1.0, "shooter_share": 0.0, "max_alive": 1}
	var i: int = 0
	var f: float = 0.0
	if t >= times[n - 1]:
		i = n - 1
	elif t > times[0]:
		while i + 1 < n and times[i + 1] <= t:
			i += 1
		f = (t - times[i]) / (times[i + 1] - times[i])
	var j: int = mini(i + 1, n - 1)
	return {
		"spawn_interval_s": lerpf(spawn_interval_s[i], spawn_interval_s[j], f),
		"enemy_speed_mult": lerpf(enemy_speed_mult[i], enemy_speed_mult[j], f),
		"shooter_share": lerpf(shooter_share[i], shooter_share[j], f),
		"max_alive": int(floor(lerpf(float(max_alive[i]), float(max_alive[j]), f) + 0.00001)),
	}
