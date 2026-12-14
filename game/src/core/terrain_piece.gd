class_name TerrainPiece
extends Node3D
## Root of a terrain module wrapper scene (res://assets/terreno/<modulo>.tscn, D-062):
## holds a Kenney CC0 kit piece scaled/offset to fit its cells (centered on the origin,
## floor top at y = 0) and recolors the kit materials with palette roles (D-019), so
## the floors stay dark under the red enemy warnings. TerrainBuilder bakes the same
## recolor into one mesh per module; _ready applies it when the wrapper is used alone.

const ROLE_PAINEL: StringName = &"painel"
const ROLE_LINHA: StringName = &"linha"
const ROLE_FUNDO: StringName = &"fundo"
const ROLE_ESTRUTURA: StringName = &"estrutura"
const ROLE_METAL: StringName = &"metal"
const ROLE_NEON_CIANO: StringName = &"neon_ciano"
const ROLE_NEON_VIOLETA: StringName = &"neon_violeta"
## D-104 (estilo B, ruinas bioluminescentes; StonePiece modules): dark slab floor in subtle
## plates (two plate tones over a darker joint), blue-gray stone, cyan runes/flowers and
## violet crystals. Only the runes, flowers and crystals glow.
const ROLE_LAJE: StringName = &"laje"
const ROLE_LAJE_CLARA: StringName = &"laje_clara"
const ROLE_REJUNTE: StringName = &"rejunte"
const ROLE_PEDRA: StringName = &"pedra"
const ROLE_RUNA: StringName = &"runa"
const ROLE_CRISTAL: StringName = &"cristal"
const ROLE_FLOR_ROSA: StringName = &"flor_rosa"
## D-107: reed stalks (moonlit foliage: dark green pulled to teal, matte).
const ROLE_JUNCO: StringName = &"junco"
const REED_DARKEN: float = 0.62
const REED_TEAL: float = 0.35
const LAJE_LIGHTEN: float = 0.04
const REJUNTE_DARKEN: float = 0.2
const STONE_ROUGHNESS: float = 0.88
const SLAB_ROUGHNESS: float = 0.8
const RUNE_ENERGY: float = 1.4
const CRYSTAL_ENERGY: float = 1.3
const FLOWER_ENERGY: float = 1.2
const NEON_ENERGY: float = 1.4
const STRUCTURE_DARKEN: float = 0.45
const METAL_DARKEN: float = 0.25
const PANEL_ROUGHNESS: float = 0.75
const METALLIC: float = 0.35

## Kit material name -> palette role (StringName). Unlisted materials stay as in the kit.
@export var recolor: Dictionary = {}

static var _materials: Dictionary = {}


func _ready() -> void:
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si: int in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(si)
			var mat: Material = resolve(recolor, src)
			if mat != src:
				mi.set_surface_override_material(si, mat)


## Material shown for `src` under the `map` recolor (kit name -> role).
static func resolve(map: Dictionary, src: Material) -> Material:
	if src == null or map.is_empty():
		return src
	var role: Variant = map.get(src.resource_name, null)
	if role == null:
		return src
	var mat: Material = material_for(StringName(role))
	return mat if mat != null else src


## Shared palette material of `role` (null for an unknown role).
static func material_for(role: StringName) -> StandardMaterial3D:
	if _materials.has(role):
		return _materials[role]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.roughness = PANEL_ROUGHNESS
	m.metallic = METALLIC
	match role:
		ROLE_PAINEL:
			m.albedo_color = Palette.PEDRA_CHAO
		ROLE_LINHA:
			m.albedo_color = Palette.PEDRA_BLOCO
		ROLE_FUNDO:
			m.albedo_color = Palette.NEUTRO_ESCURO
		ROLE_ESTRUTURA:
			m.albedo_color = Palette.NEUTRO_CLARO.darkened(STRUCTURE_DARKEN)
		ROLE_METAL:
			m.albedo_color = Palette.NEUTRO_CLARO.darkened(METAL_DARKEN)
		ROLE_NEON_CIANO:
			_neon(m, Palette.ALCANCE)
		ROLE_NEON_VIOLETA:
			_neon(m, Palette.VAZIO_BASE)
		ROLE_LAJE:
			_stone(m, Palette.PEDRA_CHAO, SLAB_ROUGHNESS)
		ROLE_LAJE_CLARA:
			_stone(m, Palette.PEDRA_CHAO.lightened(LAJE_LIGHTEN), SLAB_ROUGHNESS)
		ROLE_REJUNTE:
			_stone(m, Palette.PEDRA_CHAO.darkened(REJUNTE_DARKEN), SLAB_ROUGHNESS)
		ROLE_PEDRA:
			_stone(m, Palette.PEDRA_BLOCO, STONE_ROUGHNESS)
		ROLE_RUNA:
			_neon(m, Palette.AGUA_BASE)
			m.emission_energy_multiplier = RUNE_ENERGY
		ROLE_CRISTAL:
			_neon(m, Palette.CRISTAL_ACENTO)
			m.emission_energy_multiplier = CRYSTAL_ENERGY
		ROLE_FLOR_ROSA:
			_neon(m, Palette.PLANTA_ACENTO)
			m.emission_energy_multiplier = FLOWER_ENERGY
		ROLE_JUNCO:
			_stone(m, Palette.PLANTA_BASE.darkened(REED_DARKEN).lerp(Palette.AGUA_BASE.darkened(REED_DARKEN), REED_TEAL),
				STONE_ROUGHNESS)
		_:
			return null
	m.resource_name = "terreno_%s" % role
	_materials[role] = m
	return m


## Every role material (prewarm lists).
static func shared_materials() -> Array:
	var out: Array = []
	for role: StringName in [ROLE_PAINEL, ROLE_LINHA, ROLE_FUNDO, ROLE_ESTRUTURA, ROLE_METAL,
			ROLE_NEON_CIANO, ROLE_NEON_VIOLETA, ROLE_LAJE, ROLE_LAJE_CLARA, ROLE_REJUNTE, ROLE_PEDRA,
			ROLE_RUNA, ROLE_CRISTAL, ROLE_FLOR_ROSA, ROLE_JUNCO]:
		out.append(material_for(role))
	return out


static func _stone(m: StandardMaterial3D, color: Color, roughness: float) -> void:
	m.albedo_color = color
	m.metallic = 0.0
	m.roughness = roughness


static func _neon(m: StandardMaterial3D, color: Color) -> void:
	m.albedo_color = color
	m.metallic = 0.0
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = NEON_ENERGY
