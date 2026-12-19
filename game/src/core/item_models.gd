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
## D-130 (weapons): "grip": Vector3, where the hand holds the model (its own .glb space, like
## "muzzle"); HeldWeapon puts that point on the hand's palm (`palm`), so "offset" is only a fine
## adjustment in the hand. "attack_pose": "esticar" (stretches the arm toward the target on the
## shot: staff and hand/throwing weapons) or "apontar" (only aims: bows and cannon), see HeroArm.

const PATH: String = "res://data/modelos_itens.tres"
const KEY_SCENE: String = "scene"
const KEY_SCALE: String = "scale"
const KEY_OFFSET: String = "offset"
const KEY_ROTATION: String = "rotation_deg"
const KEY_MUZZLE: String = "muzzle"
const KEY_PROJECTILE: String = "projectile"
const KEY_GRIP: String = "grip"
const KEY_ATTACK_POSE: String = "attack_pose"
const POSE_STRETCH: String = "esticar"
const POSE_AIM: String = "apontar"

## Bone of the heroine's skeleton that holds the weapon.
@export var hand_bone: String = "hand_r"
## D-130: point of the closed fist in the hand bone's own space (Quaternius rig: +Y runs along
## the fingers, +Z toward the thumb, +X out of the back of the hand), where every weapon's
## "grip" lands.
@export var palm: Vector3 = Vector3(-0.03, 0.08, 0.0)
## Weapon id -> entry.
@export var weapons: Dictionary = {}
## Augment (buff) id -> entry. D-163: the scene is the object of the effect (boot, dagger,
## hourglass) and the entry has "symbol" (res://assets/simbolos/*.png, drawn over the drop) and
## "color" (Color of the symbol, palette, no neon).
@export var items: Dictionary = {}
## D-163: attribute tome id (D-158 phase 2) -> {scene (a book), scale?, color (cover), symbol};
## velocidade/ataque/recarga share the symbol of the upgrade (same stack).
@export var tomes: Dictionary = {}
## D-163: passive item id (D-158 phase 3) -> {scene (res://assets/itens_partida/), scale?, symbol}.
@export var passives: Dictionary = {}
## D-163: the low stand every weapon, upgrade and item lies on when it drops.
@export var pedestal: String = ""

const KEY_SYMBOL: String = "symbol"
const KEY_COLOR: String = "color"


static func load_default() -> ItemModels:
	return load(PATH) as ItemModels


func get_weapon(id: String) -> Dictionary:
	return weapons.get(id, {}) as Dictionary


func get_item(id: String) -> Dictionary:
	return items.get(id, {}) as Dictionary


func get_tome(id: String) -> Dictionary:
	return tomes.get(id, {}) as Dictionary


func get_passive(id: String) -> Dictionary:
	return passives.get(id, {}) as Dictionary


## The symbol texture of `entry` (null when it has none).
static func symbol_of(entry: Dictionary) -> Texture2D:
	var path: String = str(entry.get(KEY_SYMBOL, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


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
