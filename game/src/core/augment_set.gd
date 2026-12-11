class_name AugmentSet
extends Resource
## D-060/D-067/D-068: the Reflexo augment pool and offer rules (res://data/aprimoramentos.tres).

const PATH: String = "res://data/aprimoramentos.tres"
const MIN_WEIGHT: float = 0.001

## D-068: seconds of match clock in one round.
@export var round_seconds: float = 30.0
## D-068: an offer opens at the end of every this many rounds (2 x 30 s = each minute).
@export var offer_every_rounds: int = 2
## Cards per offer.
@export var offer_count: int = 3
## Draw weight of each rarity inside a category (common cards come up more often).
@export var rarity_weights: Dictionary = {}
@export var augments: Array[Augment] = []


static func load_default() -> AugmentSet:
	return load(PATH) as AugmentSet


## The augment with `augment_id`, or null.
func find(augment_id: String) -> Augment:
	for a: Augment in augments:
		if a.id == augment_id:
			return a
	return null


## Draw weight of `rarity` (1 when not listed; never zero).
func weight_of(rarity: String) -> float:
	return maxf(float(rarity_weights.get(rarity, 1.0)), MIN_WEIGHT)
