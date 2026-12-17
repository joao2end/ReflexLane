extends Node
## Screenshot helper (shot.ps1 -Scene res://harness/scenes/historico_preview.tscn):
## the history screen over a fake save (never the real user://progresso.json).
## D-136: records carry the difficulty level; the first two are in the old format (elo played),
## shown with the equivalent level.

const PREVIEW_PATH: String = "user://preview_historico.json"
const LEVELS: Array[String] = ["facil", "facil", "medio", "medio", "dificil", "medio", "dificil", "expert",
	"dificil", "expert", "expert", "dificil"]
const OLD_RECORDS: Array[Dictionary] = [
	{"elo_played": "prata", "rating": "ouro"},
	{"elo_played": "platina", "rating": "platina"},
]
const SUBMODES: Array[String] = ["misto", "misto", "range", "melee"]
const PHASES_PER_RECORD: int = 5


func _ready() -> void:
	var history: Array = []
	for i: int in OLD_RECORDS.size() + LEVELS.size():
		var stats: Dictionary = {"state": "won" if i % 3 == 2 else "time_up", "phases_cleared": i % PHASES_PER_RECORD + 1,
			"submode": SUBMODES[i % SUBMODES.size()], "duration_s": 300.0}
		var rec: Dictionary = {
			"date": "2026-12-%02dT%02d:%02d:00" % [1 + i / 2, 18 + i % 4, (i * 7) % 60],
			"mode": "kiting",
			"stats": stats,
		}
		if i < OLD_RECORDS.size():
			rec.merge(OLD_RECORDS[i])
		else:
			rec["level_played"] = LEVELS[i - OLD_RECORDS.size()]
		history.append(rec)
	var f: FileAccess = FileAccess.open(PREVIEW_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "kiting_level": "medio", "history": history}))
	f.close()
	ProgressStore.set_default_path(PREVIEW_PATH)
	var screen: Node = (load(Flow.HISTORY_SCENE) as PackedScene).instantiate()
	screen.set(&"auto_navigate", false)
	add_child(screen)
