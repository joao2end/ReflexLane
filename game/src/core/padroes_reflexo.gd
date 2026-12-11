class_name PadroesReflexo
extends Resource
## D-088 item 3: hand-authored library of road patterns of the Reflexo
## (res://data/padroes_reflexo.tres). Each pattern is a Dictionary:
##   id: String (unique), lane_count: int (3..5, only elos with that many lanes use it),
##   intro: String ("" or the type the pattern introduces: it has only that type; the ramp
##   intro may bring its blocker), chunks: Array of {lanes: int (contiguous lane mask, bit i =
##   lane i, lane 0 on the negative across side), type: String, row: int (>= 0)}.
## Row k arrives at least k intervals after row 0, on the beat. Every row with a blocker has a
## way out (a free lane or a ramp lane); a ramp sits in front of a blocker of the same row
## covering its lanes. Contract: tests/CONTRATO_terreno_reflexo.md (section D-088).

const DATA_PATH: String = "res://data/padroes_reflexo.tres"

@export var patterns: Array = []


static func load_library() -> PadroesReflexo:
	return load(DATA_PATH) as PadroesReflexo
