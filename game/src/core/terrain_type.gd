class_name TerrainType
extends Resource
## D-107: one terrain type of the semantic map (laje, grama, trilha, agua, rocha, clareira):
## a data module with its ground color (style B palette, D-104) and whether it may show on
## walkable ground. SemanticMapGenerator lays the types out as organic shapes (TerrainField)
## and the blended ground (Chao3D) paints them. Contract: tests/CONTRATO_mapa_semantico.md.

## Unique id (rules and assets refer to it).
@export var id: String = ""
## Ground color of the type (sRGB, style B palette).
@export var color: Color = Color.BLACK
## May appear on a walkable point (false: water and rock stay off the routes).
@export var walkable: bool = true
## Free labels (agua, pedra, chao...).
@export var tags: PackedStringArray = PackedStringArray()
## Roughness of the type on the blended ground (water is glossy, the rest matte).
@export var roughness: float = 0.9
