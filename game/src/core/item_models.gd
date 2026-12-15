class_name ItemModels
extends Resource
## D-120: which CC0 model (Quaternius Medieval Weapons / Fantasy Props MegaKit, Kenney Tower
## Defense Kit; converted by art/blender/itens.py) each weapon shows in the heroine's hand
## and each map augment shows on the floor. Data: res://data/modelos_itens.tres.
## Contract: tests/CONTRATO_modelos_d120.md.
## Entry: {"scene": String (res:// .glb), "scale": float (0, 3], "offset": Vector3,
## "rotation_deg": Vector3} - offset/rotation adjust the grip in the hand bone's space.
## D-126 (weapons): "muzzle": Vector3, the tip the basic attack leaves from (in the model's own
## .glb space, before scale/offset/rotation; HeldWeapon puts a "Boca" node there), and
## "projectile": String, the projectile style id (ProjectileVfx.W_STYLE_IDS).

const PATH: String = "res://data/modelos_itens.tres"
const KEY_SCENE: String = "scene"
const KEY_SCALE: String = "scale"
const KEY_OFFSET: String = "offset"
const KEY_ROTATION: String = "rotation_deg"
const KEY_MUZZLE: String = "muzzle"
const KEY_PROJECTILE: String = "projectile"

## Bone of the heroine's skeleton that holds the weapon.
@export var hand_bone: String = "hand_r"
## Weapon id -> entry.
@export var weapons: Dictionary = {}
## Augment (buff) id -> entry.
@export var items: Dictionary = {}


static func load_default() -> ItemModels:
	return load(PATH) as ItemModels


func get_weapon(id: String) -> Dictionary:
	return weapons.get(id, {}) as Dictionary


func get_item(id: String) -> Dictionary:
	return items.get(id, {}) as Dictionary


## Every distinct model scene of `entries` (weapons or items), loaded (mode prewarm lists).
static func scenes_of(entries: Dictionary) -> Array:
	var out: Array = []
	for id: Variant in entries:
		var path: String = str((entries[id] as Dictionary).get(KEY_SCENE, ""))
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		var ps: PackedScene = load(path) as PackedScene
		if ps != null and not out.has(ps):
			out.append(ps)
	return out


## Instances `entry`'s scene with its scale/offset/rotation applied (null when it has none).
static func instance(entry: Dictionary) -> Node3D:
	var path: String = str(entry.get(KEY_SCENE, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return null
	var n: Node3D = ps.instantiate() as Node3D
	if n == null:
		return null
	n.scale = Vector3.ONE * float(entry.get(KEY_SCALE, 1.0))
	n.position = entry.get(KEY_OFFSET, Vector3.ZERO) as Vector3
	var r: Vector3 = entry.get(KEY_ROTATION, Vector3.ZERO) as Vector3
	n.rotation = Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))
	return n
