class_name AugmentSet
extends Resource
## D-060: the Reflexo augment pool and offer rules (res://data/aprimoramentos.tres).

const PATH: String = "res://data/aprimoramentos.tres"

## Seconds of match clock since the last offer before the next one (D-066; the
## first one opens at the start).
@export var offer_interval_seconds: float = 30.0
## Dodges since the last offer that open the next one (D-066).
@export var offer_every_dodges: int = 10
## Cards per offer.
@export var offer_count: int = 3
@export var augments: Array[Augment] = []


static func load_default() -> AugmentSet:
	return load(PATH) as AugmentSet


## The augment with `augment_id`, or null.
func find(augment_id: String) -> Augment:
	for a: Augment in augments:
		if a.id == augment_id:
			return a
	return null
