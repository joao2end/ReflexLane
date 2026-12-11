class_name TerrainModule
extends Resource
## One terrain module of the modular terrain system (D-062): a wrapper scene in
## res://assets/terreno/ (Kenney CC0 kit piece, recolored with the palette) that fills
## `footprint` cells of the layout grid. Contract: tests/CONTRATO_arenas_reflexo.md.

## Unique id used by layouts ("m" of a cell).
@export var id: String = ""
## Wrapper scene (root TerrainPiece). Centered on the origin, floor top at y = 0.
@export var scene: PackedScene
## Cells covered along X and Z.
@export var footprint: Vector2i = Vector2i.ONE
## piso, parede, borda, decoracao, luz, natureza...
@export var tags: PackedStringArray = PackedStringArray()
## Units may stand on it (only walkable modules go inside a play area).
@export var walkable: bool = false
## Casts shadows from the sun (off for flat floors: nothing to shade, half the draws).
@export var cast_shadow: bool = false
## Ramps (tag rampa): height gained across the cell, from the cell "y" at its low edge to
## "y" + rise at its high edge. The high edge is local +X (rot 0), turned with the cell rot.
@export var rise: float = 0.0
