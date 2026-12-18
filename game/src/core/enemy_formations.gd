class_name EnemyFormations
extends Resource
## D-138: the enemy formations of the Kiting waves (res://data/formacoes.tres): the five
## formations, which one each phase of each submode uses (simple first, combined later), the
## boss escort, the Survivor draw, and the global escape numbers (a formation always leaves a
## gap she can walk through, D-055/D-064). Pure rules: no scene, no nodes.
## Contract: tests/CONTRATO_formacoes_d138.md.

const PATH: String = "res://data/formacoes.tres"

const CERCO: String = "cerco"
const BARREIRA: String = "barreira"
const CUNHA: String = "cunha"
const PINCA: String = "pinca"
const ESCOLTA: String = "escolta"

## Roles (roles()): one per enemy.
const ROLE_RING: String = "anel"
const ROLE_GUARD: String = "guarda"
const ROLE_VOLLEY: String = "salva"
const ROLE_TIP: String = "ponta"
const ROLE_FLANK: String = "flanco"
const ROLE_PINCER_A: String = "pinca_a"
const ROLE_PINCER_B: String = "pinca_b"
const ROLE_ESCORT: String = "escolta"

## Escort guards spread over this arc (deg) around the boss, on the side away from her, when
## the layout has no "arc_deg".
const DEFAULT_ESCORT_ARC_DEG: float = 180.0

static var _cached: EnemyFormations

@export var entries: Array[EnemyFormation] = []
## submode ("misto", "range", "melee") -> 5 ids (phase 1..5).
@export var phase_plan: Dictionary = {}
## The formation of the boss stage (D-134).
@export var boss_formation: String = ESCOLTA
## Survivor: the formations its waves are drawn from (no escolta).
@export var survivor_pool: PackedStringArray = PackedStringArray()
## Survivor: how many spawns in a row make one wave.
@export var survivor_wave_units: int = 3
## submode -> enemy type of the escort guards (KitingRun.ENEMY_*).
@export var escort_types: Dictionary = {}
## Balance by submode and level (data only, D-136 level data untouched):
## level_plans: submode -> level -> 5 ids, the plan of that submode at that level (missing =
## phase_plan); same rules as phase_plan (known, compatible, never escolta).
@export var level_plans: Dictionary = {}
## submode_tuning: submode -> level -> {key: value}. "hold_max_seconds" and "ranged_stagger_s"
## replace the global numbers; "engage_together" (1 = on) makes the melee of a formation charge
## in together; a behavior key ("engage_range") multiplies it in every formation,
## "<formation>.<behavior key>" ("cerco.close_rate", "escolta.hp_mult") only in that one, and
## "<formation>.<layout key>" ("cerco.gap_deg") replaces that layout rule.
@export var submode_tuning: Dictionary = {}
## Smallest empty sector (deg) a formation leaves around her, and the room (m) the escape ray
## through it keeps from every enemy.
@export var min_escape_gap_deg: float = 60.0
@export var escape_clearance_m: float = 2.6
## Largest distance (m) from a holding enemy to its slot.
@export var slot_tolerance_m: float = 1.5
## A formation holds at most this long (s): then everyone still holding engages.
@export var hold_max_seconds: float = 10.0
## The spawn of a slot may move this far (m) from the ideal point to find walkable ground.
@export var spawn_snap_m: float = 2.4
## Holding enemies walk up to this many times the formation pace to catch their slot.
@export var hold_catchup: float = 1.25
## A shooter leaving a one-sided formation (barreira, cunha) first fans out this far (deg)
## around her, for at most this long (s), so the shots do not all come along her escape line.
@export var ranged_spread_deg: float = 70.0
@export var ranged_spread_max_s: float = 2.0
## The shooters of one formation leave it (and open fire) one after the other, this far apart (s).
@export var ranged_stagger_s: float = 1.5


static func get_default() -> EnemyFormations:
	if _cached == null:
		_cached = load(PATH) as EnemyFormations
		if _cached == null:
			_cached = EnemyFormations.new()
	return _cached


static func ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for f: EnemyFormation in get_default().entries:
		out.append(f.id)
	return out


static func get_formation(id: String) -> EnemyFormation:
	for f: EnemyFormation in get_default().entries:
		if f.id == id:
			return f
	return null


static func allowed_for(submode: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for f: EnemyFormation in get_default().entries:
		if f.submodes.has(submode):
			out.append(f.id)
	return out


## The formation of phase `phase` of `submode` ("" when the plan has none).
static func formation_for_phase(phase: int, submode: String) -> String:
	var plan: Dictionary = get_default().phase_plan
	if not plan.has(submode):
		return ""
	var list: Array = plan[submode] as Array
	var i: int = clampi(phase, 1, list.size()) - 1
	return str(list[i]) if i >= 0 and i < list.size() else ""


## The formation of phase `phase` of `submode` at difficulty `level` (level_plans, else the
## phase_plan of the submode).
static func plan_formation(phase: int, submode: String, level: String) -> String:
	var lp: Dictionary = get_default().level_plans
	if lp.has(submode) and (lp[submode] as Dictionary).has(level):
		var list: Array = (lp[submode] as Dictionary)[level] as Array
		var i: int = clampi(phase, 1, list.size()) - 1
		if i >= 0 and i < list.size():
			return str(list[i])
	return formation_for_phase(phase, submode)


## The balance tuning of `submode` at `level` ({} when none).
static func tuning(submode: String, level: String) -> Dictionary:
	var st: Dictionary = get_default().submode_tuning
	if st.has(submode) and (st[submode] as Dictionary).has(level):
		return (st[submode] as Dictionary)[level] as Dictionary
	return {}


## The enemy types `types` can stand in formation `id`.
static func can_form(id: String, types: Array) -> bool:
	var f: EnemyFormation = get_formation(id)
	if f == null:
		return false
	if id == ESCOLTA:
		return true
	if types.size() < maxi(f.min_units, 1):
		return false
	var melee: int = 0
	for t: Variant in types:
		if str(t) == KitingRun.ENEMY_MELEE:
			melee += 1
	match id:
		BARREIRA:
			return melee >= 1 and types.size() - melee >= 1
		CUNHA:
			return melee >= 1
		PINCA:
			return types.size() >= 2
	return true


## One role per enemy of `types`, in order.
static func roles(id: String, types: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var tip_given: bool = false
	var k: int = 0
	for t: Variant in types:
		var melee: bool = str(t) == KitingRun.ENEMY_MELEE
		match id:
			CERCO:
				out.append(ROLE_RING)
			BARREIRA:
				out.append(ROLE_GUARD if melee else ROLE_VOLLEY)
			CUNHA:
				if melee and not tip_given:
					tip_given = true
					out.append(ROLE_TIP)
				else:
					out.append(ROLE_FLANK)
			PINCA:
				out.append(ROLE_PINCER_A if k % 2 == 0 else ROLE_PINCER_B)
			ESCOLTA:
				out.append(ROLE_ESCORT)
			_:
				out.append("")
		k += 1
	return out


## One slot (world point) per enemy, deterministic (see the contract). `toward`: ground
## direction from her to the side the wave comes from; `radius`: distance of the anchor.
static func layout_slots(id: String, types: Array, hero: Vector3, toward: Vector3, radius: float,
		closing: float = 0.0) -> Array:
	var f: EnemyFormation = get_formation(id)
	var out: Array = []
	if f == null:
		return out
	var r: PackedStringArray = roles(id, types)
	var pts: PackedVector3Array = PackedVector3Array()
	pts.resize(r.size())
	write_slots(f, r, hero, toward, radius, closing, pts)
	for p: Vector3 in pts:
		out.append(p)
	return out


## The slots of formation `f` for the roles `r` into `out` (same size as `r`): no allocation,
## used every frame by the formations in play.
static func write_slots(f: EnemyFormation, r: PackedStringArray, hero: Vector3, toward: Vector3, radius: float,
		closing: float, out: PackedVector3Array) -> void:
	var n: int = r.size()
	if n == 0:
		return
	var dir: Vector3 = Vector3(toward.x, 0.0, toward.z)
	dir = dir.normalized() if dir.length_squared() > 0.000001 else Vector3(1.0, 0.0, 0.0)
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
	var base: Vector3 = Vector3(hero.x, hero.y, hero.z)
	var c: float = clampf(closing, 0.0, 1.0)
	match f.id:
		CERCO:
			var rr: float = lerpf(radius, f.lay("min_radius"), c)
			var gap: float = deg_to_rad(f.lay("gap_deg"))
			var a_dir: float = atan2(dir.z, dir.x)
			if n == 1:
				out[0] = base + dir * rr
				return
			var start: float = a_dir + PI + gap * 0.5
			var span: float = TAU - gap
			for i: int in n:
				var a: float = start + span * float(i) / float(n - 1)
				out[i] = base + Vector3(cos(a), 0.0, sin(a)) * rr
		BARREIRA:
			var spacing: float = f.lay("spacing")
			var guards: int = 0
			for i: int in n:
				if r[i] == ROLE_GUARD:
					guards += 1
			var back: int = n - guards
			var gi: int = 0
			var bi: int = 0
			var front: Vector3 = base + dir * radius
			for i: int in n:
				if r[i] == ROLE_GUARD:
					out[i] = front + side * ((float(gi) - float(guards - 1) * 0.5) * spacing)
					gi += 1
				else:
					out[i] = front + dir * f.lay("rank_gap") + side * ((float(bi) - float(back - 1) * 0.5) * spacing)
					bi += 1
		CUNHA:
			var spacing: float = f.lay("spacing")
			var half: float = deg_to_rad(f.lay("wedge_angle_deg")) * 0.5
			var tip: Vector3 = base + dir * radius
			var k: int = 0
			for i: int in n:
				if r[i] == ROLE_TIP:
					out[i] = tip
					continue
				k += 1
				var rank: float = float((k + 1) / 2)
				var sgn: float = -1.0 if k % 2 == 1 else 1.0
				out[i] = tip + dir * (spacing * rank * cos(half)) + side * (sgn * spacing * rank * sin(half))
		PINCA:
			var spacing: float = f.lay("spacing")
			var half0: float = deg_to_rad(f.lay("flank_angle_deg")) * 0.5
			var half1: float = deg_to_rad(f.lay("meet_angle_deg")) * 0.5
			var half: float = lerpf(half0, half1, c)
			var a_dir: float = atan2(dir.z, dir.x)
			var na: int = 0
			for i: int in n:
				if r[i] == ROLE_PINCER_A:
					na += 1
			var nb: int = n - na
			var ia: int = 0
			var ib: int = 0
			for i: int in n:
				var a_side: bool = r[i] == ROLE_PINCER_A
				var a: float = a_dir + (half if a_side else -half)
				var center: Vector3 = base + Vector3(cos(a), 0.0, sin(a)) * radius
				var tang: Vector3 = Vector3(-sin(a), 0.0, cos(a))
				var m: int = na if a_side else nb
				var j: int = ia if a_side else ib
				# Each group's own members spread along the tangent, outer side first.
				var off: float = (float(j) - float(m - 1) * 0.5) * spacing
				out[i] = center + tang * (off if a_side else -off)
				if a_side:
					ia += 1
				else:
					ib += 1
		ESCOLTA:
			var boss: Vector3 = base + dir * radius
			var er: float = f.lay("radius")
			var arc: float = deg_to_rad(f.lay("arc_deg") if f.layout.has("arc_deg") else DEFAULT_ESCORT_ARC_DEG)
			for i: int in n:
				var a: float = 0.0
				if n > 1:
					a = -arc * 0.5 + arc * float(i) / float(n - 1)
				out[i] = boss + (dir * cos(a) + side * sin(a)) * er
		_:
			for i: int in n:
				out[i] = base + dir * radius


## Behavior numbers of `id` at `level` (base x level_mult[level]); {} for an unknown level.
static func behavior(id: String, level: String) -> Dictionary:
	var f: EnemyFormation = get_formation(id)
	if f == null or not f.level_mult.has(level):
		return {}
	var mult: Dictionary = f.level_mult[level] as Dictionary
	var out: Dictionary = {}
	for k: Variant in f.behavior:
		out[k] = float(f.behavior[k]) * float(mult.get(k, 1.0))
	return out


## Survivor: the formation of wave `wave_index` with `seed` (deterministic, from survivor_pool).
static func survivor_formation(wave_index: int, seed: int) -> String:
	var pool: PackedStringArray = get_default().survivor_pool
	if pool.is_empty():
		return CERCO
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, wave_index, 138])
	return pool[rng.randi_range(0, pool.size() - 1)]
