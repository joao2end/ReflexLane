class_name Prewarm
extends Node3D
## Mode prewarm (D-002, tests/CONTRATO_preaquecimento.md): nothing shown mid-match may
## load or compile something for the first time. Each mode builds its prewarm list in
## _ready (PackedScenes it instances later and the shared Materials it shows later,
## always with the result screen), holds it for the whole match and returns it from
## get_prewarm_list(). attach() also draws tiny copies of every item for a few frames
## at load, so their shaders/pipelines compile before play (like Player's prewarm).

const FRAMES: int = 3
const SCALE: float = 0.01
const HEIGHT: float = 1.0
const NODE_NAME: String = "ModePrewarm"

static var _mesh: SphereMesh

var _left: int = FRAMES


## Items every mode needs: the result screen opened at the end of the match.
static func base_list() -> Array:
	return [Flow.result_scene()]


## Appends what a Unit of `scene` shows during the match: its model scene, team ring
## (`team`, `ring_radius`), health bar (`bar` color + background) and stun mark.
static func add_unit(list: Array, scene: PackedScene, team: Color, ring_radius: float, bar: Color) -> void:
	_add(list, scene)
	_add(list, UnitModel.ring_material(team, ring_radius))
	_add(list, UnitRim.overlay(team))
	_add(list, HealthBar.fill_material(bar))
	_add(list, HealthBar.back_material())
	_add(list, Unit.stun_material())


## Appends every item of `items` not already in `list`.
static func add_all(list: Array, items: Array) -> void:
	for item: Variant in items:
		_add(list, item)


static func _add(list: Array, item: Variant) -> void:
	if item != null and not list.has(item):
		list.append(item)


## Draws tiny copies of the 3D items of `items` under `parent` at `at` for FRAMES frames.
static func attach(parent: Node, items: Array, at: Vector3) -> Prewarm:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radial_segments = 8
		_mesh.rings = 4
	var p: Prewarm = Prewarm.new()
	p.name = NODE_NAME
	p.position = Vector3(at.x, HEIGHT, at.z)
	p.scale = Vector3.ONE * SCALE
	for item: Variant in items:
		if item is Material:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = _mesh
			mi.material_override = item as Material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(mi)
		elif item is PackedScene and (item as PackedScene).resource_path != Flow.RESULT_SCENE:
			var inst: Node = (item as PackedScene).instantiate()
			if inst is Node3D:
				for n: Node in inst.find_children("*", "GeometryInstance3D", true, false):
					(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				p.add_child(inst)
			else:
				inst.free()
	parent.add_child(p)
	return p


func _process(_delta: float) -> void:
	_left -= 1
	if _left <= 0:
		set_process(false)
		queue_free()
