class_name PlaylistOrder
extends RefCounted
## D-124: shuffled play order in blocks ("bag"): each block of `count` picks is a
## permutation, never repeating the previous pick, not even across blocks. Pure and
## deterministic by seed. Contract: tests/CONTRATO_playlist_d124.md (section 2).

var _count: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bag: PackedInt32Array = PackedInt32Array()
var _pos: int = 0
var _last: int = -1
var _avoid: int = -1


func _init(count: int, seed: int = 0) -> void:
	_count = maxi(count, 0)
	_bag.resize(_count)
	reset(seed)


## Starts the sequence again from `seed`.
func reset(seed: int) -> void:
	_rng.seed = seed
	_pos = _count
	_last = -1
	_avoid = -1


## The next pick never is `i`.
func avoid(i: int) -> void:
	_avoid = i


func last() -> int:
	return _last


func next() -> int:
	if _count == 0:
		return -1
	if _count == 1:
		_last = 0
		return 0
	var banned: int = _avoid if _avoid >= 0 else _last
	_avoid = -1
	if _pos >= _count:
		_shuffle(banned)
	elif _bag[_pos] == banned:
		if _pos < _count - 1:
			_swap(_pos, _rng.randi_range(_pos + 1, _count - 1))
		else:
			_shuffle(banned)
	_last = _bag[_pos]
	_pos += 1
	return _last


## A new block (Fisher-Yates in place) that does not start with `banned`.
func _shuffle(banned: int) -> void:
	for i: int in _count:
		_bag[i] = i
	for i: int in range(_count - 1, 0, -1):
		_swap(i, _rng.randi_range(0, i))
	if _bag[0] == banned:
		_swap(0, _rng.randi_range(1, _count - 1))
	_pos = 0


func _swap(a: int, b: int) -> void:
	var x: int = _bag[a]
	_bag[a] = _bag[b]
	_bag[b] = x
