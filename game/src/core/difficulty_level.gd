class_name DifficultyLevel
extends Resource
## D-136: one difficulty level the player picks (Facil, Medio, Dificil, Expert).
## Its numbers are those of one calibration row of res://data/elos.tres (`source_elo`).

## Stable id (saves, code, data): facil, medio, dificil, expert.
@export var id: String = ""
## Name on screen (pt-BR, with accents).
@export var display_name: String = ""
## Calibration row (EloParams.elo in res://data/elos.tres) whose numbers this level uses.
@export var source_elo: String = ""
## Old elo ids (saves before D-136) shown as this level in the history.
@export var covers_elos: PackedStringArray = []
