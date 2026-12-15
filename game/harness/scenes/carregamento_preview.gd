extends Node
## Screenshot helper (shot.ps1 -Scene res://harness/scenes/carregamento_preview.tscn): the
## loading screen (D-122) holding a Kiting match, frozen once the bar passes STOP_AT so the
## shot shows it mid-way.

const STOP_AT: float = 0.7

var _screen: Node


func _ready() -> void:
	var mode: Node = Flow.build_mode("kiting", "bronze", {"map_seed": 4242})
	_screen = (load(Flow.LOADING_SCENE) as PackedScene).instantiate()
	_screen.set(&"auto_navigate", false)
	_screen.call(&"setup", mode)
	add_child(_screen)


func _process(_delta: float) -> void:
	if _screen != null and _screen.is_processing() and float(_screen.call(&"get_progress")) >= STOP_AT:
		_screen.set_process(false)
