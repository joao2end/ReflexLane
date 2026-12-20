class_name KitingHazards
extends Node3D
## D-105: the Gosmento's goo in the Kiting mode (tests/CONTRATO_monstros_escudo.md): goos in
## flight (KitingGoo), the puddles they leave (KitingPuddle) and the "gooed" state of the
## heroine. Stepped by the mode's _physics_process (tick), so the BalanceRunner and the pause
## (D-102) drive it like the projectiles. Pools: nothing is created after the first uses.
##
## Gooed: touching a puddle (ground distance <= radius + Player.BODY_RADIUS) slows her to
## x (1 - goo_slow) (Player.set_goo_slow, multiplies with W/Heal/buffs) and starts ONE tick
## clock: a tick of goo_tick_damage (Player.take_hit, kind "ability", D-025) every
## goo_tick_interval, the first one interval after the touch. Overlapping puddles do not
## stack. It keeps going goo_linger_seconds after she leaves every puddle, then ends.
## The E shield (D-105) blocks a goo that would land on her (no puddle), never a puddle.

const ROOT_NAME: String = "Hazards"
const FLOAT_EPS: float = 0.000001
## D-167: salt of the size seed (hash([map_seed, 167])).
const SIZE_SEED_SALT: int = 167

var _player: Player
var _params: EloParams
var _ground: Callable
var _throws: Array[KitingGoo] = []
var _throw_pool: Array[KitingGoo] = []
var _puddles: Array[KitingPuddle] = []
var _puddle_pool: Array[KitingPuddle] = []
var _gooed: bool = false
var _tick_left: float = 0.0
var _linger_left: float = 0.0
var _goo_by: String = ""
## Bumped by clear(): a tick that restarted the phase stops the rest of the step.
var _epoch: int = 0
## D-167: size of each goo (x goo_puddle_scale_min..max of the radius), one draw per goo or
## manual puddle, seeded by the map seed (same seed, same sizes).
var _size_rng: RandomNumberGenerator = RandomNumberGenerator.new()


## `ground`: Callable(Vector3) -> Vector3 putting a point on the walkable ground.
static func attach(parent: Node, player: Player, params: EloParams, ground: Callable, map_seed: int) -> KitingHazards:
	var h: KitingHazards = KitingHazards.new()
	h.name = ROOT_NAME
	h._size_rng.seed = hash([map_seed, SIZE_SEED_SALT])
	h._player = player
	h._params = params
	h._ground = ground
	parent.add_child(h)
	return h


## Materials of every hazard visual (mode prewarm list).
static func shared_materials() -> Array[Material]:
	var out: Array[Material] = []
	for m: Material in KitingGoo.shared_materials() + KitingPuddle.shared_materials():
		if not out.has(m):
			out.append(m)
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for g: KitingGoo in _throw_pool:
			g.free()
		_throw_pool.clear()
		for p: KitingPuddle in _puddle_pool:
			p.free()
		_puddle_pool.clear()


func get_throws() -> Array[KitingGoo]:
	return _throws


func get_puddles() -> Array[KitingPuddle]:
	return _puddles


func is_gooed() -> bool:
	return _gooed


## A goo from `from` landing on `to` after goo_flight_seconds.
func throw_goo(from: Vector3, to: Vector3, by: String) -> KitingGoo:
	var g: KitingGoo = _throw_pool.pop_back() if not _throw_pool.is_empty() else KitingGoo.new()
	var land: Vector3 = _ground.call(to)
	var start: Vector3 = _ground.call(from)
	g.launch(start, land, _params.goo_flight_seconds, _draw_radius(), by, land.y)
	add_child(g)
	_throws.append(g)
	Log.event("combat", "goo_thrown", {"by": by, "to": [land.x, land.z], "flight_s": _params.goo_flight_seconds})
	Sfx.play("goo_throw", start)
	return g


## A puddle at `at` for `seconds` (< 0 = goo_puddle_seconds).
func spawn_puddle(at: Vector3, seconds: float, by: String) -> KitingPuddle:
	var p: KitingPuddle = _puddle_pool.pop_back() if not _puddle_pool.is_empty() else KitingPuddle.new()
	var secs: float = _params.goo_puddle_seconds if seconds < 0.0 else seconds
	p.launch(_ground.call(at), _draw_radius(), secs, by)
	add_child(p)
	_puddles.append(p)
	return p


## D-167: the size of the next goo or puddle (one draw).
func _draw_radius() -> float:
	return _params.goo_puddle_radius * _size_rng.randf_range(_params.goo_puddle_scale_min, _params.goo_puddle_scale_max)


## Everything off (phase restart, D-037): no goo, no puddle, not gooed.
func clear() -> void:
	_epoch += 1
	while not _throws.is_empty():
		_recycle_throw(_throws.size() - 1)
	while not _puddles.is_empty():
		_recycle_puddle(_puddles.size() - 1)
	_end_goo()


func tick(delta: float) -> void:
	var epoch: int = _epoch
	var i: int = _throws.size() - 1
	while i >= 0:
		var g: KitingGoo = _throws[i]
		if not g.advance(delta):
			_land(i)
		i -= 1
	i = _puddles.size() - 1
	while i >= 0:
		if not _puddles[i].advance(delta):
			_recycle_puddle(i)
			Log.event("combat", "puddle_end", {})
		i -= 1
	if epoch == _epoch:
		_tick_goo(delta)


func _land(index: int) -> void:
	var g: KitingGoo = _throws[index]
	var at: Vector3 = g.get_landing_point()
	var by: String = g.source
	var r: float = g.radius
	_recycle_throw(index)
	if _player.is_e_shield_up() and _ground_dist(_player.global_position, at) <= r + Player.BODY_RADIUS:
		Log.event("combat", "goo_blocked", {"by": by, "x": at.x, "z": at.z})
		Sfx.play("e_shield_block", _player.global_position)
		return
	var p: KitingPuddle = _puddle_pool.pop_back() if not _puddle_pool.is_empty() else KitingPuddle.new()
	p.launch(at, r, _params.goo_puddle_seconds, by)
	add_child(p)
	_puddles.append(p)
	Log.event("combat", "goo_landed", {"by": by, "x": at.x, "z": at.z})
	Sfx.play("goo_splat", at)


## The gooed state: touch, ticks, linger after leaving.
func _tick_goo(delta: float) -> void:
	var inside: KitingPuddle = null
	var me: Vector3 = _player.global_position
	for p: KitingPuddle in _puddles:
		if p.ground_distance(me) <= p.radius + Player.BODY_RADIUS:
			inside = p
			break
	if inside != null:
		_linger_left = _params.goo_linger_seconds
		_goo_by = inside.source
		if not _gooed:
			_gooed = true
			_tick_left = _params.goo_tick_interval
			_player.set_goo_slow(1.0 - _params.goo_slow)
			return
	elif _gooed:
		_linger_left -= delta
		if _linger_left <= FLOAT_EPS:
			_end_goo()
			return
	if not _gooed:
		return
	_tick_left -= delta
	if _tick_left <= FLOAT_EPS:
		_tick_left += _params.goo_tick_interval
		Log.event("combat", "goo_tick", {"by": _goo_by, "dmg": _params.goo_tick_damage})
		# May restart the phase (Misto/Range/Melee, D-023), which clears all this.
		_player.take_hit(_params.goo_tick_damage, _goo_by, KitingRun.HIT_ABILITY)


func _end_goo() -> void:
	_gooed = false
	_tick_left = 0.0
	_linger_left = 0.0
	if _player != null:
		_player.set_goo_slow(1.0)


func _recycle_throw(index: int) -> void:
	var g: KitingGoo = _throws[index]
	_throws.remove_at(index)
	g.stop()
	remove_child(g)
	_throw_pool.append(g)


func _recycle_puddle(index: int) -> void:
	var p: KitingPuddle = _puddles[index]
	_puddles.remove_at(index)
	remove_child(p)
	_puddle_pool.append(p)


static func _ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
