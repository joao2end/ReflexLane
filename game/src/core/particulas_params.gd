class_name ParticulasParams
extends Resource
## D-142: data of the 12 GPU particle emitters (res://data/particulas.tres): water splashes,
## droplets and mist on the heroine's abilities, dust on steps and on the projectile impact.
## Contract: tests/CONTRATO_particulas_d142.md.

const PATH: String = "res://data/particulas.tres"

## id -> {tipo, amount, lifetime, color, size, vel_min, vel_max, spread, gravity, radius, up,
## damping}. Tipos: respingo, gotas, nevoa (water) and poeira (ground).
@export var efeitos: Dictionary = {}
## Sum of every emitter's amount must stay within this (<= 200).
@export var orcamento_total: int = 120
## Fraction of the amount kept by the simple variant (graphics at the minimum).
@export var simples_fator: float = 0.5
## The simple variant never emits mist (the costliest in overdraw).
@export var simples_sem_nevoa: bool = true


static func get_default() -> ParticulasParams:
	return load(PATH) as ParticulasParams
