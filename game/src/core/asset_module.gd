class_name AssetModule
extends Resource
## D-107: one asset module of the semantic map: a model id (a nature model of the Ultimate
## Nature pipeline, res://assets/natureza/manifest.json, or a module of the terrain library,
## DecorationBuilder.model_mesh) and its labels (arvore, arbusto, pedra, grama, flor, junco,
## cristal, ruina, poste_runa...). Placement rules pick assets by id.
## Contract: tests/CONTRATO_mapa_semantico.md.

## Model id (nature model name or library module id).
@export var id: String = ""
## Labels of the asset.
@export var tags: PackedStringArray = PackedStringArray()
## The asset casts shadows (DecorationBuilder "shadows"; few models, half the draws, D-002).
@export var cast_shadow: bool = false
