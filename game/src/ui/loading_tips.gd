class_name LoadingTips
extends Resource
## D-122: short tips shown by the loading screen (one per load). The instance lives in
## res://data/dicas_carregamento.tres. Contract: tests/CONTRATO_menu_d122.md.

const PATH: String = "res://data/dicas_carregamento.tres"
## Used only if the data file is missing (the screen never shows an empty tip).
const FALLBACK: String = "Ataque e se mova logo depois: é assim que se faz kiting."

@export var tips: Array[String] = []


## The tips of the data file (empty if it is missing).
static func load_tips() -> Array[String]:
	var out: Array[String] = []
	if not ResourceLoader.exists(PATH):
		return out
	var r: LoadingTips = load(PATH) as LoadingTips
	if r != null:
		out.assign(r.tips)
	return out


## One tip picked by `rng` (FALLBACK without data).
static func pick(rng: RandomNumberGenerator) -> String:
	var all: Array[String] = load_tips()
	if all.is_empty():
		return FALLBACK
	return all[rng.randi_range(0, all.size() - 1)]
