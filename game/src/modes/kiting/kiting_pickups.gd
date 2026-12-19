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
## drops, drawn only inside the heroine's sight (fog of war, D-075/D-078). D-116: the weapon and
## upgrade HUD is KitingArsenal's. Contract: tests/CONTRATO_coletaveis_kiting.md.
## D-163: the model floats over a low stone stand ("Suporte", the data's pedestal), facing the
## Kiting camera with a small sway (large: weapon 1.25 m, upgrade 0.95 m), the upgrade's symbol
## over it ("Simbolo", billboard, the data's colour); the ring is discreet and the halo lies flat
## on the floor, so neither tints the model. Root metas drop_kind/drop_id.
## Contract: tests/CONTRATO_visual_drops_d163.md.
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
## Ring on the floor under each item (D-163: around the stand, discreet: radius <= 0.75 m, energy <= 1).
const RING_RADIUS: float = 0.7
const RING_WIDTH: float = 0.08
const RING_HEIGHT: float = 0.04
const RING_ENERGY: float = 0.8
## Glow of the primitive fallback pieces (items without a model).
const EMISSION_ENERGY: float = 3.5
## Size of the piece (x the mesh) and the soft additive halo (D-163: a flat glow on the floor, under
## the stand, so it never tints the model).
const PIECE_SCALE: float = 1.5
const HALO_RADIUS: float = 0.75
const HALO_FLAT: float = 0.06
const HALO_HEIGHT: float = 0.02
const HALO_ALPHA: float = 0.3
const HALO_ENERGY: float = 1.5
## D-120: meta of the node holding an item's CC0 model (value: its res:// scene path). Only the
## piece of the item lying in the slot carries it.
const META_MODEL: StringName = &"modelo"
## D-163: metas on the root of each drop visual (kind: arma/melhoria, id) and on the symbol.
const META_KIND: StringName = &"drop_kind"
const META_ID: StringName = &"drop_id"
const META_SYMBOL: StringName = &"simbolo"
const KIND_WEAPON: String = "arma"
const KIND_UPGRADE: String = "melhoria"
const STAND_NODE: String = "Suporte"
const SYMBOL_NODE: String = "Simbolo"
## D-127/D-163: longest side (m) of a weapon model on the floor (the hand's grip/offset do not
## apply): >= 48 px of the 1080p Kiting camera (45 px/m) in its whole sway. Upgrades >= 36 px.
const WEAPON_FLOOR_SIDE: float = 1.25
const UPGRADE_FLOOR_SIDE: float = 0.95
## D-163: the model faces the Kiting camera (its largest face, the one the silhouette reads from)
## and sways a little around the camera's up axis instead of spinning (a spin turns a bow or a
## shield edge-on from above).
const SWAY_AMPLITUDE: float = 0.3
const SWAY_HZ: float = 0.22
## D-163: symbol over the model (sprite side in m, gap over the model's top).
const SYMBOL_SIDE: float = 0.72
const SYMBOL_GAP: float = 0.06
## Height of the symbol centre over (top + gap): half its side over cos(55 deg), the screen share of a
## vertical metre in the Kiting camera, so the billboard clears the model on screen too.
const SYMBOL_LIFT: float = 0.63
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

## Shared resources: one emissive material per item id and one mesh per shape.
static var _materials: Dictionary = {}
static var _halo_materials: Dictionary = {}
static var _halo_mesh: SphereMesh
static var _meshes: Dictionary = {}
static var _ring_mesh: TorusMesh
static var _ring_materials: Dictionary = {}

var _set: PickupSet
## D-116: a weapon picked from the floor goes to her hand as the arsenal's definition.
var _arsenal: Arsenal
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
## D-163: per slot the symbol sprite; per item id its symbol texture (null = none), colour, data
## path and the height of the model's top over the piece centre.
var _symbols: Array[Sprite3D] = []
var _symbol_tex: Dictionary = {}
var _symbol_color: Dictionary = {}
var _symbol_path: Dictionary = {}
var _top_of: Dictionary = {}
## D-163: basis of the Kiting camera (the pieces face it).
var _face: Basis = KitingPickups.camera_basis()
var _path_buf: PackedVector3Array = PackedVector3Array()
var _time: float = 0.0


## Builds the empty pool of `set` under `mode` (node "Pickups", direct child). `unlocked` =
## the weapon ids already unlocked (D-127/D-116: only those can drop). `lifetime_override` > 0
## replaces lifetime_seconds and `chance_override` >= 0 replaces every drop chance (tests only).
static func attach(mode: Node, set: PickupSet, player: Player, fog: FogOfWar, run: KitingRun,
		map: TerrainMap, unlocked: Array, map_seed: int = 0, lifetime_override: float = -1.0,
		chance_override: float = -1.0, auto_collect: bool = false) -> KitingPickups:
	var pk: KitingPickups = KitingPickups.new()
	pk.name = NODE_NAME
	pk._set = set
	pk._arsenal = Arsenal.get_default()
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
	mode.add_child(pk)
	return pk


## Every material the items show (for the mode's prewarm list).
static func shared_materials(set: PickupSet) -> Array:
	var out: Array = []
	for it: PickupItem in set.items:
		out.append(_material(it))
		out.append(_ring_material(it))
		out.append(_halo_material(it))
	return out


## D-163: basis of the Kiting's isometric camera (Arena), which the drop models face.
static func camera_basis() -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(Arena.ISO_PITCH_DEG), deg_to_rad(Arena.ISO_YAW_DEG), 0.0))


## D-163: rotation that turns a model's thinnest axis toward the viewer (+Z), keeping its own up
## (+Y) when the thinnest is X; a flat model (thinnest Y) is stood up facing +Z.
static func face_rotation(box: AABB) -> Basis:
	var s: Vector3 = box.size
	if s.x < s.z and s.x <= s.y:
		return Basis(Vector3.UP, PI * 0.5)
	if s.y < s.z and s.y < s.x:
		return Basis(Vector3.RIGHT, -PI * 0.5)
	return Basis.IDENTITY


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
		var tilt: float = float(_tilt_of.get(it.id, 0.0))
		if tilt != 0.0:
			piece.rotation = Vector3(tilt, _time * SPIN_SPEED + phase, 0.0)
		else:
			piece.basis = _face * Basis(Vector3.UP, sin(_time * TAU * SWAY_HZ + phase) * SWAY_AMPLITUDE)
		piece.position.y = HOVER_HEIGHT + sin(_time * bob_w + phase) * BOB_AMPLITUDE + hop
		var sym: Sprite3D = _symbols[i]
		if sym.visible:
			sym.position.y = piece.position.y + float(_top_of.get(it.id, 0.0)) + SYMBOL_GAP + SYMBOL_LIFT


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
	_rings[i].material_override = _ring_material(it)
	_halos[i].material_override = _halo_material(it)
	var v: Node3D = _visuals[i]
	v.set_meta(META_KIND, KIND_WEAPON if it.is_weapon() else KIND_UPGRADE)
	v.set_meta(META_ID, it.id)
	_show_symbol(i, it)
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


## D-163: the symbol over the drop (upgrades: the texture and colour of the data; weapons: none).
func _show_symbol(i: int, it: PickupItem) -> void:
	var sym: Sprite3D = _symbols[i]
	var tex: Texture2D = _symbol_tex.get(it.id, null) as Texture2D
	sym.visible = tex != null
	if tex == null:
		if sym.has_meta(META_SYMBOL):
			sym.remove_meta(META_SYMBOL)
		return
	sym.texture = tex
	sym.modulate = _symbol_color.get(it.id, Color.WHITE) as Color
	sym.pixel_size = SYMBOL_SIDE / float(maxi(tex.get_width(), 1))
	sym.set_meta(META_SYMBOL, str(_symbol_path.get(it.id, "")))
	sym.position.y = HOVER_HEIGHT + float(_top_of.get(it.id, 0.0)) + SYMBOL_GAP + SYMBOL_LIFT


func _collect(i: int) -> void:
	var it: PickupItem = _items[i]
	_free_slot(i)
	var q: Vector3 = _points[i]
	Log.event(LOG_CAT, "collected", {"id": it.id, "kind": it.kind, "index": i, "x": q.x, "z": q.z})
	if it.is_weapon():
		var def: PickupItem = _arsenal.get_weapon(it.id) if _arsenal != null else null
		_player.equip_weapon(def if def != null else it)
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
		_top_of[it.id] = 0.0
		if models != null and not it.is_weapon():
			var entry: Dictionary = models.get_item(it.id)
			var tex: Texture2D = ItemModels.symbol_of(entry)
			if tex != null:
				_symbol_tex[it.id] = tex
				_symbol_path[it.id] = str(entry.get(ItemModels.KEY_SYMBOL, ""))
				_symbol_color[it.id] = entry.get(ItemModels.KEY_COLOR, it.color)
	var stand_scene: PackedScene = null
	if models != null and models.pedestal != "" and ResourceLoader.exists(models.pedestal):
		stand_scene = load(models.pedestal) as PackedScene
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
		halo.position = Vector3(0.0, HALO_HEIGHT, 0.0)
		halo.scale = Vector3(1.0, HALO_FLAT, 1.0)
		root.add_child(halo)
		if stand_scene != null:
			var stand: Node3D = stand_scene.instantiate() as Node3D
			stand.name = STAND_NODE
			_no_shadows(stand)
			root.add_child(stand)
		var sym: Sprite3D = Sprite3D.new()
		sym.name = SYMBOL_NODE
		sym.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sym.shaded = false
		sym.double_sided = true
		sym.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sym.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sym.visible = false
		root.add_child(sym)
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
			ring.material_override = _ring_material(droppable[0])
			halo.material_override = _halo_material(droppable[0])
		root.visible = false
		add_child(root)
		_visuals.append(root)
		_pieces.append(piece)
		_rings.append(ring)
		_halos.append(halo)
		_symbols.append(sym)
		_variants.append(variants)
		_shown_variant.append(null)


## The piece of `it`: its CC0 model (weapon: the hand's model, D-127; buff: D-120), or a
## glowing primitive when it has none.
func _variant(models: ItemModels, it: PickupItem) -> Node3D:
	if models != null:
		var entry: Dictionary = models.get_weapon(it.id) if it.is_weapon() else models.get_item(it.id)
		var side: float = WEAPON_FLOOR_SIDE if it.is_weapon() else UPGRADE_FLOOR_SIDE * float(entry.get(ItemModels.KEY_SCALE, 1.0))
		var holder: Node3D = floor_model(entry, side)
		if holder != null:
			_model_of[it.id] = str(entry.get(ItemModels.KEY_SCENE, ""))
			_top_of[it.id] = model_top(holder, _face)
			return holder
	var prim: MeshInstance3D = MeshInstance3D.new()
	prim.mesh = _mesh(it.shape)
	prim.material_override = _material(it)
	prim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prim.scale = Vector3.ONE * PIECE_SCALE
	_tilt_of[it.id] = (TILT if it.shape in [PickupItem.SHAPE_CAPSULE, PickupItem.SHAPE_BOX] else
			(PI * 0.5 if it.shape == PickupItem.SHAPE_TORUS else 0.0))
	return prim


## D-120/D-127/D-163: the entry's scene on the floor (a weapon: the very scene the hand holds, the
## same .glb and meshes, without the hand's grip/offset/rotation). Returned as a holder (the node
## that gets the "modelo" meta) with a "Pose" child: the model centred on its box, turned so its
## thinnest axis faces the viewer (face_rotation) and scaled so its longest side is `side` m.
static func floor_model(entry: Dictionary, side: float) -> Node3D:
	var path: String = str(entry.get(ItemModels.KEY_SCENE, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	var model: Node3D = ps.instantiate() as Node3D if ps != null else null
	if model == null:
		return null
	_no_shadows(model)
	var box: AABB = _local_aabb(model, model.transform)
	var longest: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	var pose: Node3D = Node3D.new()
	pose.name = "Pose"
	var k: float = side / longest if longest > 0.0 else 1.0
	pose.basis = face_rotation(box).scaled(Vector3.ONE * k)
	model.position -= box.get_center()
	pose.add_child(model)
	var holder: Node3D = Node3D.new()
	holder.add_child(pose)
	return holder


## Height (m) of the top of `holder`'s meshes over its origin when it is turned by `face` (the
## sway only moves it a little).
static func model_top(holder: Node3D, face: Basis) -> float:
	var box: AABB = _local_aabb(holder, Transform3D(face, Vector3.ZERO))
	return box.end.y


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


## D-163: the ring on the floor, the item's colour with a discreet glow (energy <= 1).
static func _ring_material(it: PickupItem) -> StandardMaterial3D:
	var m: StandardMaterial3D = _ring_materials.get(it.id, null) as StandardMaterial3D
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = it.color
		m.emission_enabled = true
		m.emission = it.color
		m.emission_energy_multiplier = RING_ENERGY
		m.roughness = 0.6
		_ring_materials[it.id] = m
	return m


## Soft additive glow on the floor around the stand (same colour, see-through).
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
