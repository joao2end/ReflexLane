extends Node
## Screenshot helper (shot.ps1 -Scene res://harness/scenes/historico_preview.tscn):
## the history screen over a fake save (never the real user://progresso.json).

const PREVIEW_PATH: String = "user://preview_historico.json"
const RATINGS: Array[String] = [
	"bronze", "prata", "bronze", "ouro", "ouro", "platina", "prata", "esmeralda",
	"platina", "diamante", "esmeralda", "mestre", "diamante", "grao_mestre",
]
const ELO_PLAYED: Array[String] = ["bronze", "prata", "ouro", "platina", "esmeralda"]
const PHASES_PER_RECORD: int = 5


func _ready() -> void:
	var history: Array = []
	for i: int in RATINGS.size():
		history.append({
			"date": "2026-12-%02dT%02d:%02d:00" % [1 + i / 2, 18 + i % 4, (i * 7) % 60],
			"mode": "kiting",
			"elo_played": ELO_PLAYED[mini(i / 3, ELO_PLAYED.size() - 1)],
			"rating": RATINGS[i],
			"stats": {"state": "won" if i % 3 == 2 else "time_up", "phases_cleared": i % PHASES_PER_RECORD + 1},
		})
	var f: FileAccess = FileAccess.open(PREVIEW_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "highest_elo": "esmeralda", "history": history}))
	f.close()
	ProgressStore.set_default_path(PREVIEW_PATH)
	var screen: Node = (load(Flow.HISTORY_SCENE) as PackedScene).instantiate()
	screen.set(&"auto_navigate", false)
	add_child(screen)
