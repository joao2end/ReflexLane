class_name TerrainField
extends RefCounted
## D-107: the organic terrain-type field of one generated map. The type weights are stored on
## a regular grid of samples (node (i, j) at rect.position + (i + 0.5, j + 0.5) * step) and
## blended bilinearly in between, so the weights always sum to 1, change smoothly and the
## dominant type (type_at) follows curved shapes, not the layout cells. Built by
## SemanticMapGenerator; read by the placement rules, the blended ground (Chao3D, through
## the type masks) and the tests. Queries allocate one Dictionary (weights_at) or nothing.
## Contract: tests/CONTRATO_mapa_semantico.md.

## Masks hold 4 types per RGBA texture (two textures for up to 8 types).
const TYPES_PER_MASK: int = 4
const MAX_TYPES: int = 8
## Mask texels per meter (the GPU blends them again): finer than the 2 m layout cells.
const MASK_TEXELS_PER_M: float = 2.0

## Area covered by the samples (x, z).
var rect: Rect2 = Rect2()
## Sample spacing (m) and grid size.
var step: float = 1.0
var nx: int = 0
var nz: int = 0
## Type ids, in the data order (index = weight channel).
var ids: PackedStringArray = PackedStringArray()
## Weights per sample, interleaved: weights[(j * nx + i) * ids.size() + t].
var weights: PackedFloat32Array = PackedFloat32Array()
## Dominant type index per sample.
var best: PackedByteArray = PackedByteArray()
## Lazily filled type_index_at on the 1 m grid over rect (255 = not computed yet).
var _grid: PackedByteArray = PackedByteArray()
var _gnx: int = 0
var _gnz: int = 0


func _init(area: Rect2, sample_step: float, type_ids: PackedStringArray) -> void:
	rect = area
	step = sample_step
	nx = maxi(1, ceili(area.size.x / sample_step))
	nz = maxi(1, ceili(area.size.y / sample_step))
	ids = type_ids
	weights.resize(nx * nz * ids.size())
	best.resize(nx * nz)
	_gnx = int(area.size.x)
	_gnz = int(area.size.y)
	_grid.resize(_gnx * _gnz)
	_grid.fill(255)


## Area of the field (x, z).
func get_rect() -> Rect2:
	return rect


## Index of type `id` (-1 if unknown).
func type_index(id: String) -> int:
	return ids.find(id)


## World (x, z) of sample (i, j).
func node_pos(i: int, j: int) -> Vector2:
	return Vector2(rect.position.x + (float(i) + 0.5) * step, rect.position.y + (float(j) + 0.5) * step)


## type_index_at of the 1 m grid point (i, j) (rect.position + (i + 0.5, j + 0.5) m), cached;
## -1 off the grid.
func grid_type(i: int, j: int) -> int:
	if i < 0 or j < 0 or i >= _gnx or j >= _gnz:
		return -1
	var k: int = j * _gnx + i
	if _grid[k] == 255:
		_grid[k] = type_index_at(rect.position.x + float(i) + 0.5, rect.position.y + float(j) + 0.5)
	return _grid[k]


## Dominant type index of sample (i, j) (-1 off the grid).
func node_type(i: int, j: int) -> int:
	if i < 0 or j < 0 or i >= nx or j >= nz:
		return -1
	return best[j * nx + i]


## {type id: weight} at (x, z): weights >= 0 summing to 1.
func weights_at(x: float, z: float) -> Dictionary:
	var out: Dictionary = {}
	var nt: int = ids.size()
	var gx: float = clampf((x - rect.position.x) / step - 0.5, 0.0, float(nx - 1))
	var gz: float = clampf((z - rect.position.y) / step - 0.5, 0.0, float(nz - 1))
	var i0: int = mini(floori(gx), nx - 1)
	var j0: int = mini(floori(gz), nz - 1)
	var fx: float = gx - float(i0)
	var fz: float = gz - float(j0)
	var k00: int = (j0 * nx + i0) * nt
	var k10: int = (j0 * nx + mini(i0 + 1, nx - 1)) * nt
	var k01: int = (mini(j0 + 1, nz - 1) * nx + i0) * nt
	var k11: int = (mini(j0 + 1, nz - 1) * nx + mini(i0 + 1, nx - 1)) * nt
	for t: int in nt:
		var a: float = lerpf(weights[k00 + t], weights[k10 + t], fx)
		var b: float = lerpf(weights[k01 + t], weights[k11 + t], fx)
		out[ids[t]] = lerpf(a, b, fz)
	return out


## Id of the dominant type at (x, z) (the largest weight of weights_at).
func type_at(x: float, z: float) -> String:
	var t: int = type_index_at(x, z)
	return ids[t] if t >= 0 else ""


## Index of the dominant type at (x, z) (first of the data order on a tie, like weights_at).
func type_index_at(x: float, z: float) -> int:
	var nt: int = ids.size()
	var gx: float = clampf((x - rect.position.x) / step - 0.5, 0.0, float(nx - 1))
	var gz: float = clampf((z - rect.position.y) / step - 0.5, 0.0, float(nz - 1))
	var i0: int = mini(floori(gx), nx - 1)
	var j0: int = mini(floori(gz), nz - 1)
	var fx: float = gx - float(i0)
	var fz: float = gz - float(j0)
	var k00: int = (j0 * nx + i0) * nt
	var k10: int = (j0 * nx + mini(i0 + 1, nx - 1)) * nt
	var k01: int = (mini(j0 + 1, nz - 1) * nx + i0) * nt
	var k11: int = (mini(j0 + 1, nz - 1) * nx + mini(i0 + 1, nx - 1)) * nt
	var bt: int = -1
	var bw: float = -1.0
	for t: int in nt:
		var a: float = lerpf(weights[k00 + t], weights[k10 + t], fx)
		var b: float = lerpf(weights[k01 + t], weights[k11 + t], fx)
		var w: float = lerpf(a, b, fz)
		if w > bw:
			bw = w
			bt = t
	return bt


## Type masks for the blended ground: RGBA8 images holding the weights of the types
## [4 * m, 4 * m + 3], upscaled to MASK_TEXELS_PER_M (bilinear, like the field itself).
func mask_images() -> Array[Image]:
	var nt: int = ids.size()
	var out: Array[Image] = []
	var up: int = maxi(1, ceili(MASK_TEXELS_PER_M * step))
	var masks: int = ceili(float(mini(nt, MAX_TYPES)) / float(TYPES_PER_MASK))
	for m: int in masks:
		var data: PackedByteArray = PackedByteArray()
		data.resize(nx * nz * 4)
		var k: int = 0
		for n: int in nx * nz:
			for c: int in TYPES_PER_MASK:
				var t: int = m * TYPES_PER_MASK + c
				data[k] = int(roundf(clampf(weights[n * nt + t], 0.0, 1.0) * 255.0)) if t < nt else 0
				k += 1
		var img: Image = Image.create_from_data(nx, nz, false, Image.FORMAT_RGBA8, data)
		img.resize(nx * up, nz * up, Image.INTERPOLATE_BILINEAR)
		out.append(img)
	return out
