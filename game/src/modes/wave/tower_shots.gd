class_name TowerShots
extends RefCounted
## Pooled homing shots of a lane (D-048, D-065): tower shots and the Farm
## opponent's poke. The owner mode calls tick() every physics frame; on arrival a
## shot hits the Player (take_hit) or a Unit (take_damage, never by the player).
## Nodes are recycled (no allocation per shot after the first ones). Call
## free_pool() when the owner is deleted (pooled nodes are out of the tree).

## Living shots (the mode exposes this array).
var projectiles: Array[WaveProjectile] = []

## D-073: ProjectileVfx styles of these shots (the modes prewarm them) and hit flashes kept.
const VFX_STYLES: PackedInt32Array = [ProjectileVfx.STYLE_FLAME, ProjectileVfx.STYLE_ALLY,
	ProjectileVfx.STYLE_POKE]
const IMPACT_POOL: int = 5
const IMPACT_SIZE: float = 1.2

var _pool: Array[WaveProjectile] = []
var _root: Node3D
var _player: Player
## Hit flashes (fixed pool under the projectiles root, in the mode tree).
var _impacts: ProjectileImpacts


func _init(root: Node3D, player: Player) -> void:
	_root = root
	_player = player
	_impacts = ProjectileImpacts.new(IMPACT_POOL)
	_root.add_child(_impacts)


## Fires a shot of tower `t` at `target` (a Unit or the Player).
func fire_tower(t: WaveTower, target: Node3D, dmg: float, speed: float) -> void:
	var hit_player: bool = target == _player
	fire(t.muzzle(), target, dmg, speed, t.team, "tower_%s" % t.team)
	Log.event("tower", "shot", {"team": t.team, "target": "player" if hit_player else "minion"})
	Sfx.play("tower_shot", t.muzzle())


## Fires a shot from `from` at `target`; `source` names the hit on the player.
## `color` (alpha > 0) overrides the team color of the sphere.
func fire(from: Vector3, target: Node3D, dmg: float, speed: float, team: String, source: String,
		color: Color = Color.TRANSPARENT) -> void:
	var pr: WaveProjectile
	if _pool.is_empty():
		pr = WaveProjectile.new()
	else:
		pr = _pool.pop_back() as WaveProjectile
	pr.launch(from, target, target == _player, dmg, speed, team, color)
	pr.source = source
	_root.add_child(pr)
	projectiles.append(pr)


func tick(delta: float) -> void:
	var i: int = projectiles.size() - 1
	while i >= 0:
		var pr: WaveProjectile = projectiles[i]
		if not is_instance_valid(pr.target) or (pr.target is Unit and (pr.target as Unit).is_dead()):
			_recycle(i)
		elif pr.advance(delta):
			var target: Node3D = pr.target
			var dmg: float = pr.damage
			var hit_player: bool = pr.to_player
			var source: String = pr.source
			_impacts.spawn(target.global_position, pr.vfx_style, IMPACT_SIZE)
			_recycle(i)
			if hit_player:
				_player.take_hit(dmg, source)
			else:
				(target as Unit).take_damage(dmg, false)
		i = mini(i - 1, projectiles.size() - 1)


func clear() -> void:
	while not projectiles.is_empty():
		_recycle(projectiles.size() - 1)


func free_pool() -> void:
	for pr: WaveProjectile in _pool:
		pr.free()
	_pool.clear()


func _recycle(index: int) -> void:
	var pr: WaveProjectile = projectiles[index]
	projectiles.remove_at(index)
	pr.target = null
	_root.remove_child(pr)
	_pool.append(pr)
