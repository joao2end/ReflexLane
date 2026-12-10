class_name FarmObjectives
extends RefCounted
## D-065: the 4 objectives of the Farm lane, with progress, met (done) and failed.
## A done/failed objective stays locked; finish() decides every open one, so at the
## end each is exactly done or failed. The mode feeds the events (enemy minion died,
## siege spawned) and calls tick() every physics frame. The list of Dictionaries is
## built once and updated in place (no per-frame allocation).
## Contract: tests/CONTRATO_farm_lane.md.

const IDS: Array[String] = ["cs_por_minuto", "last_hit_sob_torre", "canhao", "vida"]
## vida: below this fraction of max HP, by any source, fails at once.
const MIN_HP_RATIO: float = 0.3
## D-036 Ferro has no floor; target below Bronze (proposal, manager's call).
const FERRO_CS_PER_MIN: float = 4.0
const SECONDS_PER_MINUTE: float = 60.0

const I_CS: int = 0
const I_TOWER: int = 1
const I_SIEGE: int = 2
const I_HP: int = 3

var _list: Array[Dictionary] = []
var _cs_target: float = 5.0
var _tower_count: int = 0
var _tower_target: int = 1
var _sieges_spawned: int = 0
var _sieges_by_player: int = 0
var _finished: bool = false


## D-036: CS/min floor of the band of `elo` (Ferro: FERRO_CS_PER_MIN).
static func cs_per_min_target(elo: String) -> float:
	var i: int = Rules.ELOS.find(elo)
	if i <= 0:
		return FERRO_CS_PER_MIN
	return EloScore.CS_THRESHOLDS[mini(i - 1, EloScore.CS_THRESHOLDS.size() - 1)]


static func _number(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


func _init(elo: String, tower_target: int) -> void:
	_cs_target = cs_per_min_target(elo)
	_tower_target = maxi(tower_target, 1)
	_list.append(_entry(IDS[I_CS], "Meta de CS/min: %s" % _number(_cs_target)))
	var tower: Dictionary = _entry(IDS[I_TOWER], "Last hits sob a torre aliada: %d" % _tower_target)
	tower["count"] = 0
	tower["target"] = _tower_target
	_list.append(tower)
	_list.append(_entry(IDS[I_SIEGE], "Não perder o canhão"))
	_list.append(_entry(IDS[I_HP], "Vida acima de 30%"))


static func _entry(id: String, display: String) -> Dictionary:
	return {"id": id, "name": display, "progress": 0.0, "done": false, "failed": false}


func list() -> Array[Dictionary]:
	return _list


func cs_target() -> float:
	return _cs_target


func tower_count() -> int:
	return _tower_count


func tower_target() -> int:
	return _tower_target


func sieges_spawned() -> int:
	return _sieges_spawned


func sieges_by_player() -> int:
	return _sieges_by_player


func is_open(i: int) -> bool:
	return not bool(_list[i]["done"]) and not bool(_list[i]["failed"])


func on_siege_spawned() -> void:
	_sieges_spawned += 1
	_update_siege()


## An enemy minion died; `under_tower` = within the allied tower range when it died.
func on_enemy_died(by_player: bool, siege: bool, under_tower: bool) -> void:
	if _finished:
		return
	if by_player and under_tower:
		_tower_count += 1
		var t: Dictionary = _list[I_TOWER]
		t["count"] = _tower_count
		t["progress"] = minf(float(_tower_count) / float(_tower_target), 1.0)
		if is_open(I_TOWER) and _tower_count >= _tower_target:
			t["done"] = true
	if siege:
		if by_player:
			_sieges_by_player += 1
		elif is_open(I_SIEGE):
			_list[I_SIEGE]["failed"] = true
		_update_siege()


func _update_siege() -> void:
	var p: float = 0.0
	if _sieges_spawned > 0:
		p = clampf(float(_sieges_by_player) / float(_sieges_spawned), 0.0, 1.0)
	_list[I_SIEGE]["progress"] = p


func tick(cs: int, elapsed: float, hp_ratio: float) -> void:
	if _finished:
		return
	_list[I_CS]["progress"] = clampf(cs_per_min(cs, elapsed) / _cs_target, 0.0, 1.0)
	if is_open(I_HP):
		if hp_ratio < MIN_HP_RATIO:
			_list[I_HP]["failed"] = true
		else:
			_list[I_HP]["progress"] = clampf(elapsed / Rules.MAX_MATCH_SECONDS, 0.0, 1.0)


static func cs_per_min(cs: int, elapsed: float) -> float:
	if elapsed <= 0.0:
		return 0.0
	return float(cs) / (elapsed / SECONDS_PER_MINUTE)


## End of the match: every open objective is decided.
func finish(cs: int, elapsed: float, hp_ratio: float) -> void:
	tick(cs, elapsed, hp_ratio)
	_finished = true
	_decide(I_CS, cs_per_min(cs, elapsed) >= _cs_target)
	_decide(I_TOWER, _tower_count >= _tower_target)
	# Manager's call: met unless an enemy cannon died to something else (also met with none).
	_decide(I_SIEGE, true)
	_decide(I_HP, true)


func _decide(i: int, ok: bool) -> void:
	if not is_open(i):
		return
	_list[i]["done"] = ok
	_list[i]["failed"] = not ok
	if ok and i != I_SIEGE:
		_list[i]["progress"] = 1.0


## Deep copy for the match result.
func snapshot() -> Array:
	var out: Array = []
	for d: Dictionary in _list:
		out.append(d.duplicate(true))
	return out
