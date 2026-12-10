extends Node
## Screenshot/perf helper (shot.ps1 -Scene res://harness/scenes/wave_preview.tscn):
## Wave Control on "recall" with a big allied wave already pushing into the enemy
## tower (tower shots visible) while the regular waves of both teams walk in.

const PREVIEW_PATH: String = "user://preview_progresso.json"
const EXTRA_ALLIES: int = 8
const BEHIND_TOWER_RANGE: float = 9.0
const ROW_SPACING: float = 0.8
const SIDE_OFFSET: float = 0.6


func _ready() -> void:
	ProgressStore.set_default_path(PREVIEW_PATH)  # never touch the real save
	var mode: Node = Flow.build_mode("wave", "ouro", {"objective": "recall", "first_wave_delay": 0.5})
	mode.set(&"auto_navigate", false)
	add_child(mode)
	var towers: Array = mode.call(&"get_towers") as Array
	var enemy_tower: Vector3 = (towers[1] as Node3D).global_position
	for i: int in EXTRA_ALLIES:
		var side: float = SIDE_OFFSET if i % 2 == 0 else -SIDE_OFFSET
		var offset: Vector3 = Vector3(-BEHIND_TOWER_RANGE - ROW_SPACING * float(i / 2), 0.0, side)
		mode.call(&"spawn_minion", "ally", enemy_tower + offset)
