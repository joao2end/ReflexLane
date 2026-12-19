class_name MapEventDef
extends Resource
## D-161: one event of the match (res://data/eventos.tres, MapEventsParams). The 7 map events
## have a place in the world (a model and a marker); the full moon is drawn apart (no place).
## Contract: tests/CONTRATO_eventos_d161.md (§2).

@export var id: String = ""
@export var name: String = ""
@export_multiline var description: String = ""
## Short text badge.
@export var icon: String = ""
## Draw weight (> 0).
@export var weight: float = 1.0
@export var max_per_match: int = 1
## Needs the interact key (G); the circle starts by standing inside it.
@export var needs_interact: bool = true
## Model in res://assets/ (.glb/.tscn), realistic style, no neon.
@export var model_path: String = ""
## Numbers of the event (contract §2).
@export var params: Dictionary = {}


func param(key: String, fallback: float = 0.0) -> float:
	return float(params.get(key, fallback))
