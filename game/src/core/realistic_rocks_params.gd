class_name RealisticRocksParams
extends Resource
## D-154: how the scanned Poly Haven rocks (res://assets/rochas_realistas, art/blender/rochas_realistas.py)
## are drawn by the rock shader of the D-151 (rocha_textura.gdshader). Color = mix(D-151 triplanar
## albedo of the instance group, graded scanned albedo, scan_albedo_mix) x occlusion; the graded scan
## is desaturated (scan_saturation) and brought to scan_luma mean luma (gain = scan_luma / mean luma
## of the scan map). The rocks with moss use moss_albedo_mix / moss_saturation so the moss stays
## green. Normal: the baked normal of the model (UV, scan_normal_strength) on top of the D-151
## triplanar detail (x scan_triplanar_normal). Roughness: mean of the scan map and the D-151 one,
## never under the D-151 floor. The instance lives in res://data/rochas_realistas.tres; the CPU
## mirror is RockTexture.scanned_albedo. Contract: tests/CONTRATO_rochas_d154.md.

const PATH: String = "res://data/rochas_realistas.tres"
const MANIFEST: String = "res://assets/rochas_realistas/manifest.json"

static var _cached: RealisticRocksParams

## Weight of the scanned albedo over the D-151 color.
@export_range(0.0, 1.0) var scan_albedo_mix: float = 0.35
## Same, on the rocks with moss (the scanned moss shows).
@export_range(0.0, 1.0) var moss_albedo_mix: float = 0.7
## Occlusion (R of the ARM map) darkening the cracks: 0 = none, 1 = full.
@export_range(0.0, 1.0) var scan_ao_strength: float = 0.6
## Strength of the baked normal map (NORMAL_MAP_DEPTH).
@export_range(0.0, 4.0) var scan_normal_strength: float = 1.0
## Scale of the D-151 triplanar normal detail on the scanned rocks (the baked normal leads).
@export_range(0.0, 2.0) var scan_triplanar_normal: float = 0.4
## Mean luma (sRGB) the graded scan is brought to.
@export_range(0.0, 1.0) var scan_luma: float = 0.28
## Saturation kept of the scan (0 = gray) on the plain rocks and on the rocks with moss.
@export_range(0.0, 1.5) var scan_saturation: float = 0.6
@export_range(0.0, 1.5) var moss_saturation: float = 0.6
## sRGB multiplier of the graded scan on the rocks with moss: the olive moss of the scans reads green.
@export var moss_tint: Color = Color.WHITE
## Mip level of the scan maps read to measure their mean luma (CPU, once per map).
@export var stats_mip: int = 4


## The shared instance (null if missing).
static func get_default() -> RealisticRocksParams:
	if _cached == null and ResourceLoader.exists(PATH):
		_cached = load(PATH) as RealisticRocksParams
	return _cached
