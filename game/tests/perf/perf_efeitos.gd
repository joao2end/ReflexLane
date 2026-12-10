extends Node
## Cenario de perf do D-063 (sol, ceu, DoF e motion blur TODOS ligados). NAO e teste GUT
## (nao comeca com test_): renderiza de verdade numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn
##   .\scripts\perf.ps1 -Name efeitos_wave -Scene res://tests/perf/perf_efeitos_wave.tscn
## As opcoes graficas vao para um arquivo proprio, apagado antes de abrir (padrao = tudo
## ligado), para nao depender do user://graficos.cfg do jogador.

const SETTINGS: String = "res://src/core/graphics_settings.gd"
const GFX_FILE: String = "user://perf_graficos.cfg"
const PROGRESS_FILE: String = "user://preview_progresso.json"
const KEYS: Array[String] = ["sun_shadows", "sky", "dof", "motion_blur"]

## "kiting" = modo Kiting (ouro); "wave_preview" = res://harness/scenes/wave_preview.tscn.
@export var target: String = "kiting"


func _ready() -> void:
	if FileAccess.file_exists(GFX_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GFX_FILE))
	if ResourceLoader.exists(SETTINGS):
		var s: GDScript = load(SETTINGS) as GDScript
		s.call(&"set_default_path", GFX_FILE)
		var g: Object = s.call(&"shared") as Object
		for k: String in KEYS:
			if not bool(g.call(&"is_enabled", k)):
				push_warning("perf_efeitos: %s desligado" % k)
		print("PERF_EFEITOS ", g.call(&"get_all"))
	else:
		push_warning("perf_efeitos: falta %s (medindo sem as opcoes do D-063)" % SETTINGS)
	ProgressStore.set_default_path(PROGRESS_FILE)  # nunca o save real
	if target == "wave_preview":
		var packed: PackedScene = load("res://harness/scenes/wave_preview.tscn") as PackedScene
		add_child(packed.instantiate())
		return
	var mode: Node = Flow.build_mode("kiting", "ouro")
	mode.set(&"auto_navigate", false)
	add_child(mode)
