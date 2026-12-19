class_name KitingConcealment
extends Node
## D-141: enemies concealed by the light where they stand. Node "OcultacaoLuz", child of the
## Kiting mode. Light level at an enemy = ambient light of the day and night clock (D-125)
## + the lights of the LightRegistry (the heroine's light, following her with her sight
## radius, and the effect lights of D-144 mirrored by DynamicLights.bind_registry).
## Visibility and zone come from LightConcealment; the shown visibility walks to the target
## in fade_seconds. Applied per enemy, presentation only (D-055: the AI and the bots never
## read it):
## - body: instance uniform `luz_visibilidade` on every mesh of its "Model" (the shared rim
##   overlay, unit_rim.gdshader, darkens the silhouette; no material per enemy);
## - health bar, emblem, team ring and boss mark: GeometryInstance3D.transparency =
##   1 - detail_alpha_for(visibility) (their transparent pipeline is prewarmed at load);
## - never `visible`: the fog of war decides what is drawn (D-075).
## Winding up an attack, the visibility never drops below telegraph_min_visibility.
## Sampled per enemy (no per-pixel cost, no new Light3D), no allocation per frame (D-002);
## nothing in a hand-stepped simulation (BalanceRunner: can_process() false).
## Contract: tests/CONTRATO_ocultacao_luz_d141.md.

const NODE_NAME: String = "OcultacaoLuz"
const INSTANCE_PARAM: StringName = &"luz_visibilidade"
const DETAIL_NODES: PackedStringArray = ["HealthBar", "Emblem", "TeamRing", "ChefeMarca"]
## Per-enemy record (Array in the enemy's meta, built once).
const META: StringName = &"_ocultacao_luz"
const R_SHOWN: int = 0
const R_TARGET: int = 1
const R_ZONE: int = 2
const R_APPLIED: int = 3
const R_MESHES: int = 4
const R_DETAILS: int = 5
## Shown visibility changes smaller than this are not re-applied.
const APPLY_EPS: float = 0.002
## Transparency of the prewarm copies of the detail materials.
const PREWARM_TRANSPARENCY: float = 0.5

var _params: LightConcealmentParams
var _registry: LightRegistry
var _enemies: Array[Unit]
var _clock: DayNightClock
var _hero_id: int = -1
## Physics frame of the last refresh() (that frame is already up to date: no second step).
var _refreshed_frame: int = -1
## D-161 (full moon): out of the lit zone the visibility becomes min + (v - min) x this; invalid = 1.
var shade_mult_source: Callable


## Builds the node under `mode`: the registry with the heroine's light (`hero`, `radius`).
static func attach(mode: Node, enemies: Array[Unit], hero: Node3D, radius: float, clock: DayNightClock) -> KitingConcealment:
	var c: KitingConcealment = KitingConcealment.new()
	c.name = NODE_NAME
	c._params = LightConcealmentParams.get_default()
	c._registry = LightRegistry.new(c._params)
	c._enemies = enemies
	c._clock = clock
	c._hero_id = c._registry.add_follow_light(hero, radius, c._params.hero_light_intensity)
	mode.add_child(c)
	return c


## Draws tiny copies of `materials` with transparency under `warm` (the mode prewarm, freed
## after a few frames), so fading a health bar or emblem never compiles a pipeline mid-match.
static func prewarm_transparent(warm: Node3D, materials: Array) -> void:
	if warm == null:
		return
	var mesh: QuadMesh = QuadMesh.new()
	for item: Variant in materials:
		var bm: BaseMaterial3D = item as BaseMaterial3D
		if bm == null:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = bm
		mi.transparency = PREWARM_TRANSPARENCY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		warm.add_child(mi)


func get_registry() -> LightRegistry:
	return _registry


func get_params() -> LightConcealmentParams:
	return _params


func get_hero_light_id() -> int:
	return _hero_id


## Light level at `pos` now (ambient of the clock + registry), in [0, 1].
func get_light_level_at(pos: Vector3) -> float:
	var night: float = _clock.get_night_factor() if _clock != null else 0.0
	return clampf(LightConcealment.ambient_level(_params, night) + _registry.sample(pos), 0.0, 1.0)


func get_target_visibility(enemy: Node) -> float:
	var rec: Array = _record_of(enemy)
	return float(rec[R_TARGET]) if not rec.is_empty() else 1.0


func get_visibility(enemy: Node) -> float:
	var rec: Array = _record_of(enemy)
	return float(rec[R_SHOWN]) if not rec.is_empty() else 1.0


func get_zone(enemy: Node) -> StringName:
	var rec: Array = _record_of(enemy)
	return rec[R_ZONE] as StringName if not rec.is_empty() else LightConcealment.ZONE_LIT


## Recomputes and applies now, the shown visibility jumping to the target (test hook, like
## FogOfWar.refresh).
func refresh() -> void:
	_refreshed_frame = Engine.get_physics_frames()
	_update(0.0, true)


func _physics_process(delta: float) -> void:
	if not can_process() or Engine.get_physics_frames() == _refreshed_frame:
		return
	_update(delta, false)


func _update(delta: float, snap: bool) -> void:
	var night: float = _clock.get_night_factor() if _clock != null else 0.0
	var ambient: float = LightConcealment.ambient_level(_params, night)
	for e: Unit in _enemies:
		if not is_instance_valid(e) or not e.is_inside_tree():
			continue
		var rec: Array = _record(e)
		var level: float = clampf(ambient + _registry.sample(e.global_position), 0.0, 1.0)
		var target: float = LightConcealment.visibility_for_light(_params, level)
		var zone: StringName = LightConcealment.zone_for_light(_params, level)
		if shade_mult_source.is_valid() and zone != LightConcealment.ZONE_LIT:
			var vmin: float = _params.min_visibility
			target = vmin + (target - vmin) * float(shade_mult_source.call())
		var ke: KitingEnemy = e as KitingEnemy
		if ke != null and ke.is_winding_up():
			target = maxf(target, _params.telegraph_min_visibility)
		rec[R_TARGET] = target
		rec[R_ZONE] = zone
		var shown: float = float(rec[R_SHOWN])
		# Out of sight (the fog hides it) it is already where it should be when it shows; a
		# telegraph shows at once (never waits for the fade).
		var winding: bool = ke != null and ke.is_winding_up() and target > shown
		if snap or winding or not e.visible:
			shown = target
		else:
			shown = LightConcealment.step_visibility(_params, shown, target, delta)
		rec[R_SHOWN] = shown
		var applied: float = float(rec[R_APPLIED])
		if absf(shown - applied) > APPLY_EPS or (shown == target and shown != applied):
			_apply(rec, shown)


func _apply(rec: Array, v: float) -> void:
	rec[R_APPLIED] = v
	for g: GeometryInstance3D in rec[R_MESHES]:
		if is_instance_valid(g):
			g.set_instance_shader_parameter(INSTANCE_PARAM, v)
	var t: float = 1.0 - LightConcealment.detail_alpha_for(_params, v)
	for g: GeometryInstance3D in rec[R_DETAILS]:
		if is_instance_valid(g):
			g.transparency = t


func _record_of(enemy: Node) -> Array:
	if enemy == null or not enemy.has_meta(META):
		return []
	return enemy.get_meta(META) as Array


## The enemy's record, built the first time (its model meshes and detail geometries).
func _record(e: Unit) -> Array:
	if e.has_meta(META):
		return e.get_meta(META) as Array
	var meshes: Array[GeometryInstance3D] = []
	var model: Node = e.get_node_or_null(UnitModel.MODEL_NODE)
	if model != null:
		for n: Node in model.find_children("*", "GeometryInstance3D", true, false):
			meshes.append(n as GeometryInstance3D)
	var details: Array[GeometryInstance3D] = []
	for nm: String in DETAIL_NODES:
		var d: Node = e.get_node_or_null(nm)
		if d == null:
			continue
		if d is GeometryInstance3D:
			details.append(d as GeometryInstance3D)
		for n: Node in d.find_children("*", "GeometryInstance3D", true, false):
			details.append(n as GeometryInstance3D)
	var rec: Array = [1.0, 1.0, LightConcealment.ZONE_LIT, 1.0, meshes, details]
	e.set_meta(META, rec)
	return rec
