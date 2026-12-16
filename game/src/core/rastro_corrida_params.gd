class_name RastroCorridaParams
extends Resource
## D-132: the running trail of the heroine (res://data/rastro_corrida.tres): a few thin
## ground-colored flecks that fade and shrink away. One particle system (HeroFx), emitting
## only while she moves faster than speed_threshold. Contract: tests/CONTRATO_rastro_corrida_d132.md.

const PATH: String = "res://data/rastro_corrida.tres"

## Particles alive at once (<= 24).
@export var amount: int = 14
## Seconds a fleck lives (0.1..0.6): opacity and size fade over it.
@export var lifetime: float = 0.5
## Ground speed (m/s) above which she leaves a trail (below her walking speed).
@export var speed_threshold: float = 1.0
## Ground tone (dark, desaturated); alpha is faded by the gradient.
@export var color: Color = Color.DARK_GRAY
## Edge of the square fleck (m) at birth.
@export var size: float = 0.14
## Launch speed range (m/s) of a fleck.
@export var speed_min: float = 0.25
@export var speed_max: float = 0.6
## Opacity at birth.
@export var start_alpha: float = 0.75
## Scale at death relative to birth (<= 0.25).
@export var end_scale: float = 0.1


static func get_default() -> RastroCorridaParams:
	return load(PATH) as RastroCorridaParams
