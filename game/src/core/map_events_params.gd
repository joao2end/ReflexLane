class_name MapEventsParams
extends Resource
## D-161: the events of a Kiting match (res://data/eventos.tres): the 7 map events in their data
## order, the full moon, how many come per match, where they may stand, the alert, the
## merchant prices and the robot's fixed rule. draw_match(seed) is the pure, deterministic draw
## of a match. Contract: tests/CONTRATO_eventos_d161.md (§2).

const PATH: String = "res://data/eventos.tres"
## Seed of the draw (mixed with the map seed).
const DRAW_SEED: int = 1610

static var _default: MapEventsParams

@export var events: Array[MapEventDef] = []
@export var full_moon: MapEventDef
@export var min_events: int = 4
@export var max_events: int = 6
## Metres from the heroine's start, between events and from the map edge.
@export var min_from_start: float = 40.0
@export var min_spacing: float = 35.0
@export var map_margin: float = 10.0
## Ground distance (m) to activate an interactive event and to show its alert.
@export var activate_radius: float = 2.5
@export var alert_radius: float = 20.0
## Seconds the timed alerts stay (start, merchant, full moon).
@export var alert_seconds: float = 3.0
@export var full_moon_chance: float = 0.35
@export var full_moon_xp_mult: float = 2.0
## Visibility out of the light under the full moon: min + (v - min) x this.
@export var full_moon_hide_mult: float = 0.5
@export var golden_reward_rarity: String = "raro"
@export var challenge_reward_rarity: String = "raro"
## Gold by rarity (merchant).
@export var merchant_prices: Dictionary = {}
## Robot (events_auto): event i at auto_first_s + i x auto_gap_s of the match clock.
@export var auto_first_s: float = 40.0
@export var auto_gap_s: float = 40.0


static func get_default() -> MapEventsParams:
	if _default == null:
		_default = load(PATH) as MapEventsParams
	return _default


## The event `id` (the full moon included), or null.
func get_event(id: String) -> MapEventDef:
	for d: MapEventDef in events:
		if d != null and d.id == id:
			return d
	if full_moon != null and full_moon.id == id:
		return full_moon
	return null


func map_kinds() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for d: MapEventDef in events:
		if d != null:
			out.append(d.id)
	return out


func price_of(rarity: String) -> int:
	return int(merchant_prices.get(rarity, 0))


## The events of a match of `seed`: {kinds, golden, full_moon}. Count uniform in [min_events,
## max_events], kinds by weight without passing max_per_match, golden only on the circles (their
## golden_chance), the full moon with full_moon_chance. Pure and deterministic.
func draw_match(seed: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([DRAW_SEED, seed])
	var n: int = rng.randi_range(min_events, max_events)
	var kinds: Array = []
	var golden: Array = []
	var used: Dictionary = {}
	for i: int in n:
		var total: float = 0.0
		for d: MapEventDef in events:
			if int(used.get(d.id, 0)) < d.max_per_match:
				total += maxf(d.weight, 0.0)
		if total <= 0.0:
			break
		var r: float = rng.randf() * total
		var pick: MapEventDef = null
		for d: MapEventDef in events:
			if int(used.get(d.id, 0)) >= d.max_per_match:
				continue
			pick = d
			r -= maxf(d.weight, 0.0)
			if r < 0.0:
				break
		used[pick.id] = int(used.get(pick.id, 0)) + 1
		kinds.append(pick.id)
		var g: bool = false
		if pick.params.has("golden_chance"):
			g = rng.randf() < pick.param("golden_chance")
		golden.append(g)
	var moon: bool = rng.randf() < full_moon_chance
	return {"kinds": kinds, "golden": golden, "full_moon": moon}
