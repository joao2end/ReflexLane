class_name ArmorDef
extends Resource
## D-116: one armor of the arsenal (res://data/arsenal.tres): what it does to Q, W, E, R and the
## passive (HeroArmor reads `params`); D Flash and F Heal always come from the kit.
## Contract: tests/CONTRATO_arsenal_d116.md.

@export var id: String = ""
@export var name: String = ""
## D-168: short effect text for the player (shop details and tooltip), with the numbers of this resource.
@export_multiline var description: String = ""
## Own colour (detail on the heroine, montagem screen).
@export var color: Color = Color.WHITE
## Display names: {"q", "w", "e", "r", "passive"}.
@export var slot_names: Dictionary = {}
## D-121: icon id of each slot in res://data/icones_habilidades.tres ({"q", "w", "e", "r"}).
@export var slot_icons: Dictionary = {}
## Numbers of the armor (keys per armor in the contract); empty for the Traje (kit numbers).
@export var params: Dictionary = {}
## Kit numbers (Traje da Mare: res://data/kit_jogavel.tres; null = that kit).
@export var kit: KitParams


func param(key: String, default: float = 0.0) -> float:
	return float(params.get(key, default))


func slot_name(slot: String) -> String:
	return str(slot_names.get(slot, ""))
