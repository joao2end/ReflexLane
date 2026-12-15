extends "res://tests/perf/perf_kiting_mapa.gd"
## D-125/D-002: the kiting_mapa perf run, but with the day and night clock inside the dusk
## (sky colors changing the whole time, sky redrawn in steps). Hidden, through perf.ps1:
##   .\scripts\perf.ps1 -Name kiting_entardecer -Scene res://harness/scenes/perf_kiting_entardecer.tscn -Seconds 15

## Match time (s) the run starts at: just past the start of the dusk.
const START_AT: float = 122.0


func _ready() -> void:
	super._ready()
	var dn: Node = _mode.call(&"get_day_night") as Node
	if dn != null:
		dn.call(&"set_match_time", START_AT)
