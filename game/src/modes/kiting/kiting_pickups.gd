class_name KitingPickups
extends Node3D
## D-093: collectible weapons and buffs lying on the Kiting map
## (res://data/coletaveis_kiting.tres). D-115 (open world): no fixed points; each item lies
## scattered around the heroine (PickupSet.scatter_distance from her, scatter_spacing apart,
## on walkable ground with room, around her), comes back around where she is when it
## respawns, and an item lying farther than recall_distance is laid down near her again.
## Same map seed and same actions, same places (seeded RNG). Walking over one
## (ground distance <= pickup_radius) applies it to the heroine (weapon: one at a time;
## buff: buff_seconds, renewed when picked again), hides it and starts its respawn timer;
## it comes back after respawn_seconds. Each item is a piece (D-120: the augments show their
## CC0 model from res://data/modelos_itens.tres, node with meta "modelo"; the rest a glowing
## primitive, shape and colour per item) with a glow halo, floating and spinning over a ring
## on the floor, drawn only inside the heroine's
## sight (fog of war, D-075/D-078). Also owns the pickup HUD (weapon name/icon, buff
## timers). Contract: tests/CONTRATO_coletaveis_kiting.md.
## D-002: every node, mesh and material is built once (pool); collecting/respawning only
## toggles visibility, and the per-frame updates allocate nothing.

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
## D-120: meta of the node holding an augment's CC0 model (value: its res:// scene path).
const META_MODEL: StringName = &"modelo"
## A respawn timer at or under this is done (float steps of 1/60 s never land on 0 exactly).
const RESPAWN_EPS: float = 0.0001
## D-115: scatter RNG seed (mixed with the map seed), tries per item, room (m) kept from the
## non-walkable ground (8 directions), the inset (m) inside the scatter band and how often (s)
## the far items are recalled.
const SCATTER_SEED: int = 93
const SCATTER_TRIES: int = 48
const SCATTER_CLEARANCE: float = 0.6
const SCATTER_INSET: float = 0.3
const RECALL_PERIOD: float = 0.25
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
const HUD_SECONDS_SUFFIX: String = " s"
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
var _respawn_seconds: float = 30.0
var _radius: float = 1.2
var _map: TerrainMap
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _recall_left: float = 0.0
var _items: Array[PickupItem] = []
var _points: PackedVector3Array = PackedVector3Array()
var _available: PackedByteArray = PackedByteArray()
var _respawn_left: PackedFloat32Array = PackedFloat32Array()
var _visuals: Array[Node3D] = []
var _pieces: Array[Node3D] = []
var _tilts: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0
# HUD
var _weapon_label: Label
var _weapon_icon: Label
var _weapon_icon_box: StyleBoxFlat
var _shown_weapon: PickupItem = null
var _buff_items: Array[PickupItem] = []
var _buff_labels: Array[Label] = []
var _buff_rows: Array[Control] = []
var _buff_box: Control
var _buff_shown: PackedInt32Array = PackedInt32Array()


## Builds the items of `set` under `mode` (node "Pickups", direct child). `respawn_override`
## > 0 replaces respawn_seconds (tests only). `map` gives the floor height of each point.
static func attach(mode: Node, set: PickupSet, player: Player, fog: FogOfWar, run: KitingRun,
		map: TerrainMap, respawn_override: float = -1.0, map_seed: int = 0) -> KitingPickups:
	var pk: KitingPickups = KitingPickups.new()
	pk.name = NODE_NAME
	pk._set = set
	pk._player = player
	pk._fog = fog
	pk._run = run
	pk._map = map
	pk._rng.seed = hash([SCATTER_SEED, map_seed])
	pk._respawn_seconds = respawn_override if respawn_override > 0.0 else set.respawn_seconds
	pk._radius = set.pickup_radius
	pk._build(map)
	pk._scatter_all()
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


func get_count() -> int:
	return _items.size()


func get_item_id(i: int) -> String:
	return _items[i].id if i >= 0 and i < _items.size() else ""


func get_item(i: int) -> PickupItem:
	return _items[i] if i >= 0 and i < _items.size() else null


## Map point of item `i` (x, z from the data, y = floor height).
func get_point(i: int) -> Vector3:
	return _points[i]


func is_available(i: int) -> bool:
	return _available[i] == 1


## Seconds until item `i` comes back (0 while it lies on the map).
func get_respawn_left(i: int) -> float:
	return 0.0 if _available[i] == 1 else maxf(_respawn_left[i], 0.0)


func get_visual(i: int) -> Node3D:
	return _visuals[i]


# --- per frame -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	var can_collect: bool = _player != null and not _player.is_frozen() and (_run == null or _run.is_running())
	var hero: Vector3 = _player.global_position if _player != null else Vector3.INF
	_recall_left -= delta
	if _recall_left <= 0.0 and _player != null:
		_recall_left = RECALL_PERIOD
		_recall(hero)
	for i: int in _items.size():
		if _available[i] == 0:
			_respawn_left[i] -= delta
			if _respawn_left[i] <= RESPAWN_EPS:
				_respawn(i)
		if _available[i] == 1 and can_collect:
			var q: Vector3 = _points[i]
			var dx: float = hero.x - q.x
			var dz: float = hero.z - q.z
			if dx * dx + dz * dz <= _radius * _radius:
				_collect(i)
	_update_visuals()
	_update_hud()


## Visible = lying on the map and inside the heroine's sight; only visible pieces animate.
func _update_visuals() -> void:
	var bob_w: float = TAU * BOB_HZ
	for i: int in _items.size():
		var q: Vector3 = _points[i]
		var show: bool = _available[i] == 1 and (_fog == null or _fog.is_point_visible(q.x, q.z))
		var v: Node3D = _visuals[i]
		if v.visible != show:
			v.visible = show
			if show:
				v.reset_physics_interpolation()
		if not show:
			continue
		var phase: float = float(i) * 1.3
		var piece: Node3D = _pieces[i]
		piece.rotation = Vector3(_tilts[i], _time * SPIN_SPEED + phase, 0.0)
		piece.position.y = HOVER_HEIGHT + sin(_time * bob_w + phase) * BOB_AMPLITUDE


func _update_hud() -> void:
	if _player == null:
		return
	var w: PickupItem = _player.get_weapon()
	if w != _shown_weapon:
		_show_weapon(w)
	for k: int in _buff_items.size():
		var left: float = _player.get_buff_time_left(_buff_items[k].id)
		var secs: int = ceili(left) if left > 0.0 else 0
		if secs != _buff_shown[k]:
			_show_buff(k, secs)


# --- collect / respawn -------------------------------------------------------------

func _collect(i: int) -> void:
	var it: PickupItem = _items[i]
	_available[i] = 0
	_respawn_left[i] = _respawn_seconds
	_visuals[i].visible = false
	var q: Vector3 = _points[i]
	Log.event(LOG_CAT, "collected", {"id": it.id, "kind": it.kind, "index": i, "x": q.x, "z": q.z})
	if it.is_weapon():
		_player.equip_weapon(it)
	else:
		_player.start_buff(it, _set.buff_seconds)
	Sfx.play(it.sound, q)


## D-115: back where it was while she is still around it (scatter band), else around her.
func _respawn(i: int) -> void:
	if _player != null:
		var hero: Vector3 = _player.global_position
		var q: Vector3 = _points[i]
		if Vector2(q.x - hero.x, q.z - hero.z).length() > _set.scatter_distance.y:
			_place(i, hero)
	_available[i] = 1
	_respawn_left[i] = 0.0
	Log.event(LOG_CAT, "respawned", {"id": _items[i].id, "index": i})


# --- D-115: scatter around the heroine -----------------------------------------------

## Lays every item around where she starts.
func _scatter_all() -> void:
	var hero: Vector3 = _player.position if _player != null else Vector3.ZERO
	for i: int in _items.size():
		_available[i] = 0
	for i: int in _items.size():
		_place(i, hero)
		_available[i] = 1


## Items lying farther than recall_distance from her are laid down near her again.
func _recall(hero: Vector3) -> void:
	var far2: float = _set.recall_distance * _set.recall_distance
	for i: int in _items.size():
		if _available[i] == 0:
			continue
		var q: Vector3 = _points[i]
		if Vector2(q.x - hero.x, q.z - hero.z).length_squared() > far2:
			_available[i] = 0
			_place(i, hero)
			_available[i] = 1
			Log.event(LOG_CAT, "recalled", {"id": _items[i].id, "index": i})


## Moves item `i` to a free spot around `hero` (the item must not count as available).
func _place(i: int, hero: Vector3) -> void:
	var q: Vector3 = _find_spot(hero, i)
	_points[i] = q
	var v: Node3D = _visuals[i]
	v.position = q
	v.reset_physics_interpolation()


## A walkable spot with room, scatter_distance from `hero`, scatter_spacing from the items
## lying on the map; the item's own sector around her first (spread around her).
func _find_spot(hero: Vector3, i: int) -> Vector3:
	var sd: Vector2 = _set.scatter_distance
	var n: int = maxi(_items.size(), 1)
	var sector: float = TAU / float(n)
	var best: Vector3 = Vector3(hero.x, 0.0, hero.z)
	var best_gap: float = -INF
	for t: int in SCATTER_TRIES:
		var wide: bool = t >= SCATTER_TRIES / 3
		var a: float = (sector * (float(i) + _rng.randf()) if not wide else _rng.randf() * TAU)
		var d: float = _rng.randf_range(sd.x + SCATTER_INSET, sd.y - SCATTER_INSET)
		var x: float = hero.x + cos(a) * d
		var z: float = hero.z + sin(a) * d
		if not _roomy(x, z):
			continue
		var gap: float = _gap(x, z)
		if gap >= _set.scatter_spacing:
			return Vector3(x, _ground(x, z), z)
		if gap > best_gap:
			best_gap = gap
			best = Vector3(x, _ground(x, z), z)
	return best


## Walkable at (x, z) and SCATTER_CLEARANCE around it.
func _roomy(x: float, z: float) -> bool:
	if _map == null:
		return true
	if not _map.is_walkable(x, z):
		return false
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		if not _map.is_walkable(x + cos(a) * SCATTER_CLEARANCE, z + sin(a) * SCATTER_CLEARANCE):
			return false
	return true


## Ground distance from (x, z) to the nearest item lying on the map (INF when none).
func _gap(x: float, z: float) -> float:
	var best: float = INF
	for j: int in _items.size():
		if _available[j] == 0:
			continue
		var q: Vector3 = _points[j]
		best = minf(best, Vector2(q.x - x, q.z - z).length())
	return best


func _ground(x: float, z: float) -> float:
	return _map.get_ground_height(x, z) if _map != null else 0.0


# --- build (once) ------------------------------------------------------------------

func _build(map: TerrainMap) -> void:
	var models: ItemModels = ItemModels.load_default()
	for v: Variant in _set.spawns:
		var s: Dictionary = v as Dictionary
		var it: PickupItem = _set.get_item(str(s.get("item", "")))
		if it == null:
			push_warning("pickups: unknown item '%s'" % s.get("item", ""))
			continue
		var x: float = 0.0
		var z: float = 0.0
		var y: float = map.get_ground_height(x, z) if map != null else 0.0
		var i: int = _items.size()
		_items.append(it)
		_points.append(Vector3(x, y, z))
		_available.append(1)
		_respawn_left.append(0.0)
		var root: Node3D = Node3D.new()
		root.name = "Item%d" % i
		root.position = Vector3(x, y, z)
		var piece: Node3D = _model_piece(models, it)
		if piece == null:
			var prim: MeshInstance3D = MeshInstance3D.new()
			prim.mesh = _mesh(it.shape)
			prim.material_override = _material(it)
			prim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			prim.scale = Vector3.ONE * PIECE_SCALE
			piece = prim
		piece.name = "Piece"
		piece.position = Vector3(0.0, HOVER_HEIGHT, 0.0)
		root.add_child(piece)
		var halo: MeshInstance3D = MeshInstance3D.new()
		halo.name = "Halo"
		halo.mesh = _halo()
		halo.material_override = _halo_material(it)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.position = Vector3(0.0, HOVER_HEIGHT, 0.0)
		root.add_child(halo)
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.name = "Ring"
		ring.mesh = _ring()
		ring.material_override = _material(it)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0.0, RING_HEIGHT, 0.0)
		root.add_child(ring)
		root.visible = false
		add_child(root)
		_visuals.append(root)
		_pieces.append(piece)
		if piece.has_meta(META_MODEL):
			_tilts.append(0.0)
		else:
			_tilts.append(TILT if it.shape in [PickupItem.SHAPE_CAPSULE, PickupItem.SHAPE_BOX] else
					(PI * 0.5 if it.shape == PickupItem.SHAPE_TORUS else 0.0))


## D-120: the CC0 model of `it` (res://data/modelos_itens.tres) inside a node with meta
## "modelo" = its scene path, or null when the item has no model (it keeps its primitive).
static func _model_piece(models: ItemModels, it: PickupItem) -> Node3D:
	if models == null:
		return null
	var entry: Dictionary = models.get_item(it.id)
	var model: Node3D = ItemModels.instance(entry)
	if model == null:
		return null
	for g: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder: Node3D = Node3D.new()
	holder.set_meta(META_MODEL, str(entry.get(ItemModels.KEY_SCENE, "")))
	holder.add_child(model)
	return holder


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
## above it, one timer per active buff (a dot of the item color + name and seconds, in cream).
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
	var timers: VBoxContainer = VBoxContainer.new()
	timers.name = "BuffTimers"
	timers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timers.add_theme_constant_override(&"separation", 2)
	timers.visible = false
	col.add_child(timers)
	_buff_box = timers
	for it: PickupItem in _set.items:
		if it.is_weapon():
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.name = "BuffRow_" + it.id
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
		var l: Label = _hud_label("Buff_" + it.id, HUD_FONT_SIZE)
		row.add_child(l)
		timers.add_child(row)
		_buff_items.append(it)
		_buff_labels.append(l)
		_buff_rows.append(row)
		_buff_shown.append(0)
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


func _show_buff(k: int, secs: int) -> void:
	_buff_shown[k] = secs
	var l: Label = _buff_labels[k]
	_buff_rows[k].visible = secs > 0
	if secs > 0:
		l.text = _buff_items[k].name + "  " + str(secs) + HUD_SECONDS_SUFFIX
	var any: bool = false
	for row: Control in _buff_rows:
		any = any or row.visible
	_buff_box.visible = any
