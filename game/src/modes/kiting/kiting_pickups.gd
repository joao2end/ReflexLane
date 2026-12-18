class_name KitingPickups
extends Node3D
## D-093: collectible weapons and buffs of the Kiting (res://data/coletaveis_kiting.tres).
## D-133: nothing lies on the map by itself. An enemy destroyed by the heroine drops one item
## where it died (PickupSet.drop_chance, per enemy type in drop_chance_by_type), snapped to a
## walkable spot with room, inside the map and reachable on foot. At most max_items lie on the
## floor at once (D-127); with the floor full a death drops nothing. Each item vanishes by
## itself after lifetime_seconds, blinking in its last blink_seconds (still collectable).
## Buffs and the weapons already unlocked (D-127/D-116) can drop; locked weapons never do.
## Same map seed and same deaths in the same order, same items at the same spots (own RNG).
## Walking over one (ground distance <= pickup_radius) applies it to the heroine (weapon: one
## at a time, the hand shows its model; D-157 upgrade: one more permanent stack). D-157: a boss
## destroyed by her always drops boss_drop_count upgrades (never a weapon), taking the slot of
## the item closest to vanishing when the floor is full.
## Each slot is a piece (D-120: the CC0 model of the item, node with meta "modelo"; D-127: a
## weapon on the floor uses the very model the hand holds; the rest a glowing primitive)
## with a glow halo, floating and spinning over a ring on the floor, with a small hop when it
## drops, drawn only inside the heroine's sight (fog of war, D-075/D-078). Also owns the
## pickup HUD (weapon name/icon, D-157 upgrade stacks). Contract: tests/CONTRATO_coletaveis_kiting.md.
## D-002: the pool (max_items slots, each with one piece per item that can drop) is built
## once; dropping, collecting and expiring only toggle visibility, and the per-frame updates
## allocate nothing.

const NODE_NAME: String = "Pickups"
const LOG_CAT: String = "pickup"
## Floating piece: height of its centre above the floor, bob and spin.
const HOVER_HEIGHT: float = 1.1
const BOB_AMPLITUDE: float = 0.15
const BOB_HZ: float = 0.7
const SPIN_SPEED: float = 1.8
## Tilt (rad, around x) of the pieces that read better leaning (capsule, torus, box).
const TILT: float = 0.6
## Ring on the floor under each item.
const RING_RADIUS: float = 0.8
const RING_WIDTH: float = 0.1
const RING_HEIGHT: float = 0.04
const EMISSION_ENERGY: float = 3.5
## Size of the piece (x the mesh) and the soft additive halo around it.
const PIECE_SCALE: float = 1.5
const HALO_RADIUS: float = 0.5
const HALO_ALPHA: float = 0.3
const HALO_ENERGY: float = 1.5
## D-120: meta of the node holding an item's CC0 model (value: its res:// scene path). Only the
## piece of the item lying in the slot carries it.
const META_MODEL: StringName = &"modelo"
## D-127: longest side (m) of a weapon model on the floor (the hand's grip/offset do not apply).
const WEAPON_FLOOR_MIN: float = 0.6
const WEAPON_FLOOR_MAX: float = 1.2
## A timer at or under this is done (float steps of 1/60 s never land on 0 exactly).
const TIME_EPS: float = 0.0001
## D-133: drop RNG seed (mixed with the map seed).
const DROP_SEED: int = 133
## D-133: room (m) kept from the non-walkable ground (8 directions), inset (m) from the map
## edge, search rings (m) around the death spot and the most path checks per drop.
const SNAP_CLEARANCE: float = 0.5
const SNAP_EDGE: float = 1.0
const SNAP_STEP: float = 0.25
const SNAP_MAX: float = 4.0
const SNAP_DIRS: int = 16
const SNAP_PATH_CHECKS: int = 8
## A path that ends this close (m) to the spot reaches it.
const REACH_EPS: float = 0.2
## D-133: hop when it drops (m over the hover, seconds) and the blink (period, hidden part, s).
const POP_HEIGHT: float = 0.6
const POP_SECONDS: float = 0.6
const BLINK_PERIOD: float = 0.4
const BLINK_OFF: float = 0.14
## HUD (D-137: a small moss panel "HudArma" at the bottom left; logical px at 1080).
const HUD_PANEL: String = "HudArma"
const HUD_MARGIN: float = 21.0
const HUD_PAD: Vector2 = Vector2(18.0, 9.0)
const HUD_FONT_SIZE: int = 21
const HUD_TAG_FONT_SIZE: int = 18
const HUD_ICON_FONT_SIZE: int = 18
const HUD_TAG: String = "ARMA"
## The item color only goes on a small chip (D-137: never a big surface) and a small buff dot.
const HUD_ICON_SIZE: Vector2 = Vector2(42.0, 30.0)
const HUD_ICON_PAD: Vector2 = Vector2(6.0, 0.0)
const HUD_DOT_SIZE: Vector2 = Vector2(12.0, 12.0)
const HUD_GAP: int = 9
## D-157: upgrade row text (name, stacks, bonus %) and the cap mark.
const HUD_UPGRADE_FORMAT: String = "%s x%d  +%d%%"
const HUD_UPGRADE_MAX: String = "  máx"
const HUD_ICON_CORNER: int = 8

## Shared resources: one emissive material per item id and one mesh per shape.
static var _materials: Dictionary = {}
static var _halo_materials: Dictionary = {}
static var _halo_mesh: SphereMesh
static var _meshes: Dictionary = {}
static var _ring_mesh: TorusMesh

var _set: PickupSet
var _player: Player
var _fog: FogOfWar
var _run: KitingRun
var _map: TerrainMap
var _radius: float = 1.2
var _lifetime: float = 20.0
var _blink: float = 3.0
## < 0: the chances of the data.
var _chance_override: float = -1.0
## D-157 (tests and the balance bot only): upgrades are applied the moment they drop.
var _auto_collect: bool = false
## Two streams (chance roll, item roll): interleaving both in one RNG correlates them.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _item_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Items that can drop: every buff, and the unlocked weapons other than the default one.
var _buff_pool: Array[PickupItem] = []
## Shuffle bag over _buff_pool (indices): every upgrade drops once per round, in a seeded
## order, so no upgrade is starved or repeated in long streaks.
var _bag: PackedInt32Array = PackedInt32Array()
var _bag_left: int = 0
var _weapon_pool: Array[PickupItem] = []
## Per slot (pool of max_items): item lying there (null = free), point, timers, nodes.
var _items: Array[PickupItem] = []
var _points: PackedVector3Array = PackedVector3Array()
var _available: PackedByteArray = PackedByteArray()
var _life_left: PackedFloat32Array = PackedFloat32Array()
var _pop_left: PackedFloat32Array = PackedFloat32Array()
var _active: int = 0
var _visuals: Array[Node3D] = []
var _pieces: Array[Node3D] = []
var _rings: Array[MeshInstance3D] = []
var _halos: Array[MeshInstance3D] = []
## Per slot: item id -> its piece variant (built once); the variant shown now.
var _variants: Array[Dictionary] = []
var _shown_variant: Array[Node3D] = []
## Item id -> tilt of its piece and res:// path of its model ("" = primitive).
var _tilt_of: Dictionary = {}
var _model_of: Dictionary = {}
var _path_buf: PackedVector3Array = PackedVector3Array()
var _time: float = 0.0
# HUD
var _weapon_label: Label
var _weapon_icon: Label
var _weapon_icon_box: StyleBoxFlat
var _shown_weapon: PickupItem = null
var _buff_items: Array[PickupItem] = []
var _up_labels: Array[Label] = []
var _up_rows: Array[Control] = []
var _up_box: Control
var _up_shown: PackedInt32Array = PackedInt32Array()


## Builds the empty pool of `set` under `mode` (node "Pickups", direct child). `unlocked` =
## the weapon ids already unlocked (D-127/D-116: only those can drop). `lifetime_override` > 0
## replaces lifetime_seconds and `chance_override` >= 0 replaces every drop chance (tests only).
static func attach(mode: Node, set: PickupSet, player: Player, fog: FogOfWar, run: KitingRun,
		map: TerrainMap, unlocked: Array, map_seed: int = 0, lifetime_override: float = -1.0,
		chance_override: float = -1.0, auto_collect: bool = false) -> KitingPickups:
	var pk: KitingPickups = KitingPickups.new()
	pk.name = NODE_NAME
	pk._set = set
	pk._player = player
	pk._fog = fog
	pk._run = run
	pk._map = map
	pk._rng.seed = hash([DROP_SEED, map_seed])
	pk._item_rng.seed = hash([DROP_SEED, map_seed, NODE_NAME])
	pk._lifetime = lifetime_override if lifetime_override > 0.0 else set.lifetime_seconds
	pk._blink = minf(set.blink_seconds, pk._lifetime * 0.5)
	pk._chance_override = chance_override
	pk._auto_collect = auto_collect
	pk._radius = set.pickup_radius
	for it: PickupItem in set.items:
		if it == null:
			continue
		if not it.is_weapon():
			pk._buff_pool.append(it)
		elif it.id != PickupSet.DEFAULT_WEAPON_ID and unlocked.has(it.id):
			pk._weapon_pool.append(it)
	pk._bag.resize(pk._buff_pool.size())
	pk._build()
	pk._build_hud()
	mode.add_child(pk)
	return pk


## Every material the items show (for the mode's prewarm list).
static func shared_materials(set: PickupSet) -> Array:
	var out: Array = []
	for it: PickupItem in set.items:
		out.append(_material(it))
		out.append(_halo_material(it))
	return out


## Pool size (max_items).
func get_count() -> int:
	return _items.size()


## Slots with an item on the floor.
func get_active_count() -> int:
	return _active


## Id of the item lying in slot `i` ("" when the slot is free).
func get_item_id(i: int) -> String:
	return _items[i].id if i >= 0 and i < _items.size() and _items[i] != null else ""


func get_item(i: int) -> PickupItem:
	return _items[i] if i >= 0 and i < _items.size() else null


## Floor point of slot `i` (the last item that lay there).
func get_point(i: int) -> Vector3:
	return _points[i]


func is_available(i: int) -> bool:
	return _available[i] == 1


## Seconds until the item of slot `i` vanishes (0 when the slot is free).
func get_lifetime_left(i: int) -> float:
	return maxf(_life_left[i], 0.0) if _available[i] == 1 else 0.0


func get_visual(i: int) -> Node3D:
	return _visuals[i]


# --- per frame -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	var can_collect: bool = _player != null and not _player.is_frozen() and (_run == null or _run.is_running())
	var hero: Vector3 = _player.global_position if _player != null else Vector3.INF
	for i: int in _items.size():
		if _available[i] == 0:
			continue
		_life_left[i] -= delta
		if _life_left[i] <= TIME_EPS:
			_expire(i)
			continue
		if _pop_left[i] > 0.0:
			_pop_left[i] = maxf(_pop_left[i] - delta, 0.0)
		if can_collect:
			var q: Vector3 = _points[i]
			var dx: float = hero.x - q.x
			var dz: float = hero.z - q.z
			if dx * dx + dz * dz <= _radius * _radius:
				_collect(i)
	_update_visuals()
	_update_hud()


## Drawn = lying on the floor, inside the heroine's sight and not in the off part of the blink
## (last blink_seconds). Every item on the floor animates (a handful at most).
func _update_visuals() -> void:
	var bob_w: float = TAU * BOB_HZ
	for i: int in _items.size():
		var v: Node3D = _visuals[i]
		if _available[i] == 0:
			if v.visible:
				v.visible = false
			continue
		var q: Vector3 = _points[i]
		var left: float = _life_left[i]
		var off: bool = left < _blink and fposmod(left, BLINK_PERIOD) < BLINK_OFF
		var show: bool = not off and (_fog == null or _fog.is_point_visible(q.x, q.z))
		if v.visible != show:
			v.visible = show
			if show:
				v.reset_physics_interpolation()
		var phase: float = float(i) * 1.3
		var hop: float = 0.0
		if _pop_left[i] > 0.0:
			hop = sin(PI * (1.0 - _pop_left[i] / POP_SECONDS)) * POP_HEIGHT
		var piece: Node3D = _pieces[i]
		var it: PickupItem = _items[i]
		piece.rotation = Vector3(float(_tilt_of.get(it.id, 0.0)), _time * SPIN_SPEED + phase, 0.0)
		piece.position.y = HOVER_HEIGHT + sin(_time * bob_w + phase) * BOB_AMPLITUDE + hop


func _update_hud() -> void:
	if _player == null:
		return
	var w: PickupItem = _player.get_weapon()
	if w != _shown_weapon:
		_show_weapon(w)
	for k: int in _buff_items.size():
		var stacks: int = _player.get_upgrade_stacks(_buff_items[k].id)
		if stacks != _up_shown[k]:
			_show_upgrade(k, stacks)


# --- D-133: drop / collect / expire --------------------------------------------------

## Called by the mode when enemy `e` dies. Only a death caused by the heroine may drop, with
## the chance of its type; nothing with the floor full.
func on_enemy_died(e: Node3D, by_player: bool) -> void:
	if not by_player or e == null:
		return
	var chance: float = _chance_override
	if chance < 0.0:
		chance = _set.chance_for(str(e.get(&"enemy_type")))
	if _rng.randf() >= chance or _active >= _items.size():
		return
	var it: PickupItem = _roll_item()
	if it != null:
		var at: Vector3 = e.global_position
		_drop(it, at.x, at.z, false)


## D-157: a boss destroyed by the heroine always drops boss_drop_count upgrades (no chance
## roll, never a weapon) where it died; with the floor full each one takes the slot of the item
## closest to vanishing.
func on_boss_died(e: Node3D, by_player: bool) -> void:
	if not by_player or e == null or _buff_pool.is_empty() or _items.is_empty():
		return
	var at: Vector3 = e.global_position
	for k: int in maxi(_set.boss_drop_count, 0):
		var it: PickupItem = _next_upgrade()
		if _active >= _items.size():
			_expire(_oldest_slot())
		_drop(it, at.x, at.z, true)


## Slot whose item has the least lifetime left.
func _oldest_slot() -> int:
	var best: int = 0
	var left: float = INF
	for i: int in _items.size():
		if _available[i] == 1 and _life_left[i] < left:
			left = _life_left[i]
			best = i
	return best


## Drops item `item_id` at (x, z) (same snapping and log as a real drop, no chance roll).
## Returns the slot, or -1 when the id is unknown, the weapon is locked or the floor is full.
func drop_item(item_id: String, x: float, z: float) -> int:
	var it: PickupItem = _set.get_item(item_id)
	if it == null:
		return -1
	if it.is_weapon() and not _weapon_pool.has(it):
		return -1
	return _drop(it, x, z, false)


## A buff, or (weapon_drop_share of the time, when some unlocked weapon can drop) a weapon.
func _roll_item() -> PickupItem:
	if not _weapon_pool.is_empty() and _item_rng.randf() < _set.weapon_drop_share:
		return _weapon_pool[_item_rng.randi_range(0, _weapon_pool.size() - 1)]
	if _buff_pool.is_empty():
		return null
	return _next_upgrade()


## Next upgrade of the shuffle bag (refilled and reshuffled when empty; no allocation).
func _next_upgrade() -> PickupItem:
	if _bag_left <= 0:
		for k: int in _bag.size():
			_bag[k] = k
		for k: int in range(_bag.size() - 1, 0, -1):
			var j: int = _item_rng.randi_range(0, k)
			var t: int = _bag[k]
			_bag[k] = _bag[j]
			_bag[j] = t
		_bag_left = _bag.size()
	_bag_left -= 1
	return _buff_pool[_bag[_bag_left]]


func _drop(it: PickupItem, x: float, z: float, boss: bool) -> int:
	var i: int = -1
	for k: int in _items.size():
		if _available[k] == 0:
			i = k
			break
	if i < 0:
		return -1
	var q: Vector3 = _snap(x, z)
	if not q.is_finite():
		return -1
	_items[i] = it
	_points[i] = q
	_available[i] = 1
	_life_left[i] = _lifetime
	_pop_left[i] = POP_SECONDS
	_active += 1
	_show_variant(i, it)
	_rings[i].material_override = _material(it)
	_halos[i].material_override = _halo_material(it)
	var v: Node3D = _visuals[i]
	v.position = q
	v.reset_physics_interpolation()
	Log.event(LOG_CAT, "dropped", {"id": it.id, "kind": it.kind, "index": i, "x": q.x, "z": q.z, "boss": boss})
	if _auto_collect and not it.is_weapon():
		_collect(i)
	return i


## Shows the piece variant of `it` in slot `i` (hides the previous one; only the shown model
## carries the "modelo" meta).
func _show_variant(i: int, it: PickupItem) -> void:
	var prev: Node3D = _shown_variant[i]
	var next: Node3D = _variants[i].get(it.id, null) as Node3D
	if prev != null and prev != next:
		prev.visible = false
		if prev.has_meta(META_MODEL):
			prev.remove_meta(META_MODEL)
	if next != null:
		next.visible = true
		var path: String = str(_model_of.get(it.id, ""))
		if path != "":
			next.set_meta(META_MODEL, path)
	_shown_variant[i] = next


func _collect(i: int) -> void:
	var it: PickupItem = _items[i]
	_free_slot(i)
	var q: Vector3 = _points[i]
	Log.event(LOG_CAT, "collected", {"id": it.id, "kind": it.kind, "index": i, "x": q.x, "z": q.z})
	if it.is_weapon():
		_player.equip_weapon(it)
	else:
		_player.add_upgrade(it)
	Sfx.play(it.sound, q)


func _expire(i: int) -> void:
	var it: PickupItem = _items[i]
	_free_slot(i)
	Log.event(LOG_CAT, "expired", {"id": it.id, "index": i})


func _free_slot(i: int) -> void:
	_available[i] = 0
	_life_left[i] = 0.0
	_pop_left[i] = 0.0
	_active -= 1
	_visuals[i].visible = false
	_items[i] = null


## Nearest spot to (x, z) that is walkable with room, inside the map and reachable on foot
## from the heroine (rings up to SNAP_MAX m); Vector3.INF when there is none.
func _snap(x: float, z: float) -> Vector3:
	if _map == null:
		return Vector3(x, 0.0, z)
	var from: Vector3 = _player.global_position if _player != null else Vector3(x, 0.0, z)
	var checks: int = 0
	var fallback: Vector3 = Vector3.INF
	var r: float = 0.0
	while r <= SNAP_MAX + 0.001:
		var dirs: int = 1 if r == 0.0 else SNAP_DIRS
		for k: int in dirs:
			var a: float = TAU * float(k) / float(dirs)
			var cx: float = x + cos(a) * r
			var cz: float = z + sin(a) * r
			if not _snap_ok(cx, cz):
				continue
			var q: Vector3 = Vector3(cx, _map.get_ground_height(cx, cz), cz)
			if not fallback.is_finite():
				fallback = q
			if checks >= SNAP_PATH_CHECKS:
				return fallback
			checks += 1
			var end: Vector3 = _map.find_path(from, q, _path_buf)
			if Vector2(end.x - cx, end.z - cz).length() <= REACH_EPS:
				return q
		r += SNAP_STEP
	return fallback


## Walkable at (x, z) with SNAP_CLEARANCE around it, SNAP_EDGE inside the map.
func _snap_ok(x: float, z: float) -> bool:
	if not _map.bounds.grow(-SNAP_EDGE).has_point(Vector2(x, z)):
		return false
	if not _map.is_walkable(x, z):
		return false
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		if not _map.is_walkable(x + cos(a) * SNAP_CLEARANCE, z + sin(a) * SNAP_CLEARANCE):
			return false
	return true


# --- build (once) ------------------------------------------------------------------

## max_items slots, each with one hidden piece variant per item that can drop.
func _build() -> void:
	var models: ItemModels = ItemModels.load_default()
	var droppable: Array[PickupItem] = []
	droppable.append_array(_buff_pool)
	droppable.append_array(_weapon_pool)
	for it: PickupItem in droppable:
		_tilt_of[it.id] = 0.0
		_model_of[it.id] = ""
	for i: int in maxi(_set.max_items, 0):
		_items.append(null)
		_points.append(Vector3.ZERO)
		_available.append(0)
		_life_left.append(0.0)
		_pop_left.append(0.0)
		var root: Node3D = Node3D.new()
		root.name = "Item%d" % i
		# Ring first: its emissive colour is the item's (the first emissive drawing of the slot).
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.name = "Ring"
		ring.mesh = _ring()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0.0, RING_HEIGHT, 0.0)
		root.add_child(ring)
		var halo: MeshInstance3D = MeshInstance3D.new()
		halo.name = "Halo"
		halo.mesh = _halo()
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.position = Vector3(0.0, HOVER_HEIGHT, 0.0)
		root.add_child(halo)
		var piece: Node3D = Node3D.new()
		piece.name = "Piece"
		piece.position = Vector3(0.0, HOVER_HEIGHT, 0.0)
		root.add_child(piece)
		var variants: Dictionary = {}
		for it: PickupItem in droppable:
			var v: Node3D = _variant(models, it)
			v.name = it.id
			v.visible = false
			piece.add_child(v)
			variants[it.id] = v
		if not droppable.is_empty():
			ring.material_override = _material(droppable[0])
			halo.material_override = _halo_material(droppable[0])
		root.visible = false
		add_child(root)
		_visuals.append(root)
		_pieces.append(piece)
		_rings.append(ring)
		_halos.append(halo)
		_variants.append(variants)
		_shown_variant.append(null)


## The piece of `it`: its CC0 model (weapon: the hand's model, D-127; buff: D-120), or a
## glowing primitive when it has none.
func _variant(models: ItemModels, it: PickupItem) -> Node3D:
	if models != null:
		var entry: Dictionary = models.get_weapon(it.id) if it.is_weapon() else models.get_item(it.id)
		var holder: Node3D = _weapon_model(entry) if it.is_weapon() else _buff_model(entry)
		if holder != null:
			_model_of[it.id] = str(entry.get(ItemModels.KEY_SCENE, ""))
			return holder
	var prim: MeshInstance3D = MeshInstance3D.new()
	prim.mesh = _mesh(it.shape)
	prim.material_override = _material(it)
	prim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prim.scale = Vector3.ONE * PIECE_SCALE
	_tilt_of[it.id] = (TILT if it.shape in [PickupItem.SHAPE_CAPSULE, PickupItem.SHAPE_BOX] else
			(PI * 0.5 if it.shape == PickupItem.SHAPE_TORUS else 0.0))
	return prim


## D-120: an augment's CC0 model (entry scale/offset/rotation applied) in a holder.
static func _buff_model(entry: Dictionary) -> Node3D:
	var model: Node3D = ItemModels.instance(entry)
	if model == null:
		return null
	_no_shadows(model)
	var holder: Node3D = Node3D.new()
	holder.add_child(model)
	return holder


## D-127: the very scene the hand holds (same .glb, so the same meshes), without the hand's
## grip/offset/rotation: centred on the holder and scaled to a readable floor size.
static func _weapon_model(entry: Dictionary) -> Node3D:
	var path: String = str(entry.get(ItemModels.KEY_SCENE, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	var model: Node3D = ps.instantiate() as Node3D if ps != null else null
	if model == null:
		return null
	_no_shadows(model)
	var box: AABB = _local_aabb(model, model.transform)
	var side: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	var holder: Node3D = Node3D.new()
	if side > 0.0:
		holder.scale = Vector3.ONE * (clampf(side, WEAPON_FLOOR_MIN, WEAPON_FLOOR_MAX) / side)
	model.position -= box.get_center()
	holder.add_child(model)
	return holder


static func _no_shadows(model: Node3D) -> void:
	for g: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Bounds of every mesh under `n` (not in the tree yet), in the space `xf` maps `n` into.
static func _local_aabb(n: Node, xf: Transform3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var mi: MeshInstance3D = n as MeshInstance3D
	if mi != null and mi.mesh != null:
		box = xf * mi.mesh.get_aabb()
		first = false
	for c: Node in n.get_children():
		var c3: Node3D = c as Node3D
		if c3 == null:
			continue
		var b: AABB = _local_aabb(c3, xf * c3.transform)
		if b.size == Vector3.ZERO and b.position == Vector3.ZERO:
			continue
		box = b if first else box.merge(b)
		first = false
	return box


static func _material(it: PickupItem) -> StandardMaterial3D:
	var m: StandardMaterial3D = _materials.get(it.id, null) as StandardMaterial3D
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = it.color
		m.emission_enabled = true
		m.emission = it.color
		m.emission_energy_multiplier = EMISSION_ENERGY
		m.roughness = 0.4
		_materials[it.id] = m
	return m


## Soft additive glow around the piece (same colour, see-through).
static func _halo_material(it: PickupItem) -> StandardMaterial3D:
	var m: StandardMaterial3D = _halo_materials.get(it.id, null) as StandardMaterial3D
	if m == null:
		var c: Color = it.color
		c.a = HALO_ALPHA
		m = StandardMaterial3D.new()
		m.albedo_color = c
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.emission_enabled = true
		m.emission = it.color
		m.emission_energy_multiplier = HALO_ENERGY
		_halo_materials[it.id] = m
	return m


static func _halo() -> SphereMesh:
	if _halo_mesh == null:
		_halo_mesh = SphereMesh.new()
		_halo_mesh.radius = HALO_RADIUS
		_halo_mesh.height = HALO_RADIUS * 2.0
		_halo_mesh.radial_segments = 16
		_halo_mesh.rings = 8
	return _halo_mesh


static func _mesh(shape: String) -> Mesh:
	var m: Mesh = _meshes.get(shape, null) as Mesh
	if m != null:
		return m
	match shape:
		PickupItem.SHAPE_CAPSULE:
			var c: CapsuleMesh = CapsuleMesh.new()
			c.radius = 0.11
			c.height = 0.8
			c.radial_segments = 12
			c.rings = 4
			m = c
		PickupItem.SHAPE_PRISM:
			var p: PrismMesh = PrismMesh.new()
			p.size = Vector3(0.55, 0.5, 0.2)
			m = p
		PickupItem.SHAPE_CONE:
			var k: CylinderMesh = CylinderMesh.new()
			k.top_radius = 0.0
			k.bottom_radius = 0.26
			k.height = 0.55
			k.radial_segments = 12
			k.rings = 1
			m = k
		PickupItem.SHAPE_TORUS:
			var t: TorusMesh = TorusMesh.new()
			t.inner_radius = 0.15
			t.outer_radius = 0.3
			t.rings = 16
			t.ring_segments = 8
			m = t
		PickupItem.SHAPE_BOX:
			var b: BoxMesh = BoxMesh.new()
			b.size = Vector3.ONE * 0.36
			m = b
		_:
			var s: SphereMesh = SphereMesh.new()
			s.radius = 0.27
			s.height = 0.54
			s.radial_segments = 16
			s.rings = 8
			m = s
	_meshes[shape] = m
	return m


static func _ring() -> TorusMesh:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = RING_RADIUS - RING_WIDTH
		_ring_mesh.outer_radius = RING_RADIUS
		_ring_mesh.rings = 24
		_ring_mesh.ring_segments = 6
	return _ring_mesh


# --- HUD -----------------------------------------------------------------------------

## Bottom-left (D-137): one small moss panel with the weapon (color chip + "ARMA" + name) and,
## above it (D-157, "UpgradeStacks"), one row per upgrade with stacks: a dot of the item color
## + name, stacks and current bonus in cream ("máx" at the cap). Rows change only when a stack
## is added or reset.
func _build_hud() -> void:
	var t: HudTheme = HudTheme.get_default()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "PickupHud"
	var root: Control = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = HUD_PANEL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", t.panel_box(-1, HUD_PAD))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = HUD_MARGIN
	panel.offset_right = HUD_MARGIN
	panel.offset_bottom = -HUD_MARGIN
	panel.offset_top = -HUD_MARGIN
	root.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.name = "PickupPanel"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", HUD_GAP)
	col.alignment = BoxContainer.ALIGNMENT_END
	panel.add_child(col)
	var stacks: VBoxContainer = VBoxContainer.new()
	stacks.name = "UpgradeStacks"
	stacks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stacks.add_theme_constant_override(&"separation", 2)
	stacks.visible = false
	col.add_child(stacks)
	_up_box = stacks
	for it: PickupItem in _set.items:
		if it.is_weapon():
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.name = "Upgrade_" + it.id
		row.set_meta(&"upgrade_id", it.id)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", HUD_GAP)
		row.visible = false
		var dot: Panel = Panel.new()
		dot.name = "Cor"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.custom_minimum_size = HUD_DOT_SIZE
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override(&"panel", t.flat_box(it.color, roundi(HUD_DOT_SIZE.y * 0.5)))
		row.add_child(dot)
		var l: Label = _hud_label("UpgradeText_" + it.id, HUD_FONT_SIZE)
		row.add_child(l)
		stacks.add_child(row)
		_buff_items.append(it)
		_up_labels.append(l)
		_up_rows.append(row)
		_up_shown.append(0)
	var wrow: HBoxContainer = HBoxContainer.new()
	wrow.name = "Weapon"
	wrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrow.add_theme_constant_override(&"separation", HUD_GAP)
	col.add_child(wrow)
	var icon_panel: PanelContainer = PanelContainer.new()
	icon_panel.name = "WeaponIconPanel"
	icon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_panel.custom_minimum_size = HUD_ICON_SIZE
	icon_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weapon_icon_box = t.flat_box(t.slot, HUD_ICON_CORNER)
	_weapon_icon_box.content_margin_left = HUD_ICON_PAD.x
	_weapon_icon_box.content_margin_right = HUD_ICON_PAD.x
	icon_panel.add_theme_stylebox_override(&"panel", _weapon_icon_box)
	wrow.add_child(icon_panel)
	_weapon_icon = _hud_label("WeaponIcon", HUD_ICON_FONT_SIZE)
	_weapon_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_panel.add_child(_weapon_icon)
	var tag: Label = _hud_label("WeaponTag", HUD_TAG_FONT_SIZE)
	tag.text = HUD_TAG
	tag.add_theme_color_override(&"font_color", t.texto_suave)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrow.add_child(tag)
	_weapon_label = _hud_label("WeaponLabel", HUD_FONT_SIZE)
	_weapon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weapon_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrow.add_child(_weapon_label)
	add_child(layer)
	_show_weapon(_player.get_weapon() if _player != null else null)


func _hud_label(node_name: String, font_size: int) -> Label:
	var l: Label = HudTheme.get_default().label("", font_size)
	l.name = node_name
	return l


func _show_weapon(w: PickupItem) -> void:
	_shown_weapon = w
	if w == null:
		_weapon_label.text = _set.default_weapon_name
		_weapon_icon.text = _set.default_weapon_icon
		_weapon_icon_box.bg_color = Palette.AGUA_BASE
	else:
		_weapon_label.text = w.name
		_weapon_icon.text = w.icon
		_weapon_icon_box.bg_color = w.color


## D-157: "Velocidade x2  +9%" (and "máx" at the cap); hidden without stacks.
func _show_upgrade(k: int, stacks: int) -> void:
	_up_shown[k] = stacks
	var it: PickupItem = _buff_items[k]
	_up_rows[k].visible = stacks > 0
	if stacks > 0:
		var bonus: float = it.bonus_for(stacks)
		var txt: String = HUD_UPGRADE_FORMAT % [it.name, stacks, roundi(bonus * 100.0)]
		if bonus >= it.stack_cap - 0.0001:
			txt += HUD_UPGRADE_MAX
		_up_labels[k].text = txt
	var any: bool = false
	for row: Control in _up_rows:
		any = any or row.visible
	_up_box.visible = any
