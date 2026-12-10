class_name WaveTower
extends Node3D
## Lane tower (D-043, D-048). Every tower_attack_interval it picks a target in
## range: the nearest minion of the other team; the enemy tower also shoots the
## player when no minion is in range (no aggro switch in v1). It never shoots its
## own team. Indestructible in this mode. The mode calls pick_shot() each physics
## frame and owns the projectiles.
## Model: art/blender/assets/torre.py (placeholder until the Steampunk Turret Pack).

const TEAM_ALLY: String = "ally"
const TEAM_ENEMY: String = "enemy"
const MODEL: PackedScene = preload("res://assets/models/torre.glb")
## Where the projectile leaves (top crystal of torre.glb), m above the ground.
const MUZZLE_HEIGHT: float = 2.6
const RING_RADIUS: float = 1.2
const RANGE_RING_WIDTH: float = 0.06
const RANGE_RING_HEIGHT: float = 0.025
const RANGE_ALPHA: float = 0.45

var team: String = TEAM_ALLY
var attack_range: float = 6.0
var attack_interval: float = 1.0
var active: bool = true
## Minions it shoots (the other team's living list, owned by the mode).
var foes: Array[Unit] = []
## Player it may shoot (enemy tower only), or null.
var player: Player = null

var _cooldown: float = 0.0


func configure(p: WaveParams, side: String, enemies: Array[Unit], target_player: Player) -> void:
	team = side
	attack_range = p.tower_range
	attack_interval = p.tower_attack_interval
	foes = enemies
	player = target_player if side == TEAM_ENEMY else null


func _ready() -> void:
	var color: Color = Palette.TIME_ALIADO if team == TEAM_ALLY else Palette.TIME_INIMIGO
	var model: Node3D = MODEL.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	add_child(_ring(RING_RADIUS - RANGE_RING_WIDTH * 2.0, RING_RADIUS, Arena.material(color, true)))
	var faded: Color = color
	faded.a = RANGE_ALPHA
	var range_mat: StandardMaterial3D = Arena.material(faded, true)
	range_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(_ring(attack_range - RANGE_RING_WIDTH, attack_range, range_mat))


func muzzle() -> Vector3:
	return global_position + Vector3(0.0, MUZZLE_HEIGHT, 0.0)


## Target to shoot this frame (a Unit or the Player), or null.
func pick_shot(delta: float) -> Node3D:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if not active or _cooldown > 0.0:
		return null
	var target: Node3D = _nearest_foe()
	if target == null and player != null and player.hp > 0.0 and _in_range(player.global_position):
		target = player
	if target != null:
		_cooldown = attack_interval
	return target


func _nearest_foe() -> Unit:
	var best: Unit = null
	var best_d: float = attack_range
	for u: Unit in foes:
		if u.is_dead():
			continue
		var d: float = WaveObjectives.flat_distance(u.global_position, global_position)
		if d <= best_d:
			best_d = d
			best = u
	return best


func _in_range(p: Vector3) -> bool:
	return WaveObjectives.flat_distance(p, global_position) <= attack_range


func _ring(inner: float, outer: float, mat: StandardMaterial3D) -> MeshInstance3D:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = torus
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, RANGE_RING_HEIGHT, 0.0)
	mi.scale = Vector3(1.0, 0.05, 1.0)
	return mi
