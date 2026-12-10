class_name WaveObjectives
extends RefCounted
## D-012/D-050: the condition of each Wave Control objective, as a pure function
## of a lane snapshot (tests/CONTRATO_modo_wave.md). Distances on the XZ plane.
## snap: allied_tower, enemy_tower (Vector3), allied_tower_range,
## enemy_tower_range (float), player (Vector3), allied, enemy (Array of Vector3,
## living minions), laner (Vector3 or null).

const OBJECTIVES: Array = ["freeze", "fight", "protect", "deny", "recall"]
const DISPLAY_NAMES: Dictionary = {
	"freeze": "Congelar",
	"fight": "Lutar",
	"protect": "Proteger",
	"deny": "Negar farm",
	"recall": "Voltar à base",
}
## One line telling the player what to do (HUD).
const HINTS: Dictionary = {
	"freeze": "Segure a wave inimiga parada logo fora do alcance da sua torre",
	"fight": "Leve vantagem de minions para o meio da lane",
	"protect": "Fique atrás da sua wave, perto dela, sem inimigos na sua torre",
	"deny": "Mantenha seus minions longe do laner inimigo",
	"recall": "Empurre uma wave grande até a torre inimiga",
}
const DEFAULT_OBJECTIVE: String = "freeze"
## Slack for "side by side" comparisons along the lane (m).
const ADVANCE_EPSILON: float = 0.0001


static func is_objective(objective: String) -> bool:
	return OBJECTIVES.has(objective)


static func display_name(objective: String) -> String:
	return str(DISPLAY_NAMES.get(objective, objective))


static func hint(objective: String) -> String:
	return str(HINTS.get(objective, ""))


static func condition(objective: String, snap: Dictionary, params: WaveParams) -> bool:
	match objective:
		"freeze":
			return _freeze(snap, params)
		"fight":
			return _fight(snap, params)
		"protect":
			return _protect(snap, params)
		"deny":
			return _deny(snap, params)
		"recall":
			return _recall(snap, params)
	return false


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _freeze(snap: Dictionary, params: WaveParams) -> bool:
	var enemies: Array = snap.get("enemy", []) as Array
	if enemies.is_empty():
		return false
	var a: Vector3 = snap.get("allied_tower", Vector3.ZERO)
	var ra: float = float(snap.get("allied_tower_range", 0.0))
	var nearest: float = INF
	for p: Vector3 in enemies:
		var d: float = flat_distance(p, a)
		if d <= ra:
			return false
		nearest = minf(nearest, d)
	return nearest <= ra + params.freeze_zone_depth


static func _fight(snap: Dictionary, params: WaveParams) -> bool:
	var a: Vector3 = snap.get("allied_tower", Vector3.ZERO)
	var e: Vector3 = snap.get("enemy_tower", Vector3.ZERO)
	var mid: Vector3 = (a + e) * 0.5
	var hw: float = params.fight_zone_half_width
	var allies: int = _count_within(snap.get("allied", []) as Array, mid, hw)
	var enemies: int = _count_within(snap.get("enemy", []) as Array, mid, hw)
	return allies >= enemies + maxi(params.fight_min_advantage, 1)


static func _protect(snap: Dictionary, params: WaveParams) -> bool:
	var allies: Array = snap.get("allied", []) as Array
	if allies.is_empty():
		return false
	var a: Vector3 = snap.get("allied_tower", Vector3.ZERO)
	var e: Vector3 = snap.get("enemy_tower", Vector3.ZERO)
	var ra: float = float(snap.get("allied_tower_range", 0.0))
	var player: Vector3 = snap.get("player", Vector3.ZERO)
	var dir: Vector3 = _lane_dir(a, e)
	var nearest: float = INF
	var front: float = -INF
	for p: Vector3 in allies:
		nearest = minf(nearest, flat_distance(p, player))
		front = maxf(front, _advance(p, a, dir))
	if nearest > params.protect_radius:
		return false
	if _advance(player, a, dir) > front + ADVANCE_EPSILON:
		return false
	return _count_within(snap.get("enemy", []) as Array, a, ra) == 0


static func _deny(snap: Dictionary, params: WaveParams) -> bool:
	var laner: Variant = snap.get("laner", null)
	if not (laner is Vector3):
		return false
	var allies: Array = snap.get("allied", []) as Array
	if allies.is_empty():
		return false
	return _count_within(allies, laner as Vector3, params.deny_radius) == 0


static func _recall(snap: Dictionary, params: WaveParams) -> bool:
	var e: Vector3 = snap.get("enemy_tower", Vector3.ZERO)
	var re: float = float(snap.get("enemy_tower_range", 0.0))
	return _count_within(snap.get("allied", []) as Array, e, re) >= params.recall_min_minions


static func _count_within(points: Array, center: Vector3, radius: float) -> int:
	var n: int = 0
	for p: Vector3 in points:
		if flat_distance(p, center) <= radius:
			n += 1
	return n


static func _lane_dir(a: Vector3, e: Vector3) -> Vector3:
	var d: Vector3 = Vector3(e.x - a.x, 0.0, e.z - a.z)
	return d.normalized() if d.length_squared() > 0.0 else Vector3.RIGHT


static func _advance(p: Vector3, a: Vector3, dir: Vector3) -> float:
	return Vector3(p.x - a.x, 0.0, p.z - a.z).dot(dir)
