class_name KitingLoot
extends Node
## D-158 phase 3: gold of the match, passive items with rarity and chests (res://data/
## itens_partida.tres, LootParams). An enemy destroyed by the heroine drops a gold coin where it
## died (gold_by_type; an elite x gold_elite_mult, a boss gold_boss), collected up close with a
## short magnet (like the experience orbs); a regular also drops a passive item with
## item_drop_chance, an elite a free chest with elite_chest_chance and a boss a guaranteed free
## chest of boss_chest_min_rarity or better. chest_count paid chests lie around the map; one opens
## from up close (G or a left click on it) when the gold pays its price, and each paid chest opened
## raises the price of all of them. Items stack up to max_stacks; the sum of every item is capped
## per stat and pushed into the Player (Player.set_item_bonuses). The gold is the match's only
## (never Pearls, never saved). A phase restart keeps everything; a new match starts from zero.
## D-002: the coins (node "GoldCoins", coin_max small nodes since D-163), the floor items and
## the chests are node pools ("ItemDrops", "Chests") built once; the HUD rows too.
## Contract: tests/CONTRATO_progressao_d158_f3.md.

signal item_added(id: String, stacks: int)
signal chest_opened(index: int, item_id: String)

const NODE_NAME: String = "Loot"
const COINS_NODE: String = "GoldCoins"
const DROPS_NODE: String = "ItemDrops"
const CHESTS_NODE: String = "Chests"
const LOG_CAT: String = "loot"
const ACTION_INTERACT: StringName = &"interact"
const ACTION_CLICK: StringName = &"select"
## Seeds (mixed with the map seed): the match draw (drops, elites, rarities) and the map chests.
const LOOT_SEED: int = 1583
const CHEST_SEED: int = 1584
## Where a coin / an item lands: rings (m) searched around the death spot for walkable ground.
const SNAP_STEP: float = 0.25
const SNAP_MAX: float = 1.25
const SNAP_DIRS: int = 8
## A free chest lands within this distance (m) of the death spot.
const CHEST_SNAP_MAX: float = 2.75
## Map chests: margin (m) kept from the map edge, furthest from the start, tries.
const CHEST_EDGE_MARGIN: float = 8.0
const CHEST_MAX_FROM_START: float = 85.0
const CHEST_TRIES: int = 6000
## Coin look: height over the ground, bob, spin.
const COIN_HOVER: float = 0.3
const COIN_BOB: float = 0.06
const COIN_BOB_HZ: float = 1.3
const COIN_SPIN: float = 2.6
const COIN_SIZE: float = 0.55
## D-163: the coin model (0.55 m) is drawn at this scale: a small thing to collect (10-24 px).
const COIN_SCALE: float = 0.62
## The coin leans back this much (rad) so its face reads from the top camera while it spins.
const COIN_TILT: float = 1.15
## Item on the floor (D-163): its model over the stand (gap over the stand's top, bob, longest
## side), the rarity ring around the stand, and the symbol whitened a little from the rarity colour.
const DROP_HOVER: float = 0.1
const DROP_BOB: float = 0.05
const DROP_SIZE: float = 0.55
const DROP_FLOOR_SIDE: float = 0.85
const DROP_RING_RADII: Vector2 = Vector2(0.56, 0.66)
const RING_ENERGY: float = 0.25
const SYMBOL_WHITEN: float = 0.35
## D-163: metas of the drop visuals (KitingPickups' names).
const META_KIND: StringName = &"drop_kind"
const META_ID: StringName = &"drop_id"
const META_MODEL: StringName = &"modelo"
const META_SYMBOL: StringName = &"simbolo"
const KIND_GOLD: String = "ouro"
## Chest: size (m), lid opening (deg, s), label height and size.
const CHEST_SIZE: float = 1.0
const LID_OPEN_DEG: float = -105.0
const LID_OPEN_SECONDS: float = 0.45
const CHEST_LABEL_HEIGHT: float = 1.9
const CHEST_LABEL_FONT: int = 48
const CHEST_LABEL_PIXEL: float = 0.011
const CHEST_LABEL_RANGE: float = 40.0
const CHEST_RING_RADII: Vector2 = Vector2(0.95, 1.08)
## Click on a chest: max screen distance (px of the 1920x1080 base) from its centre.
const CLICK_PX: float = 70.0
const CHEST_CLICK_LIFT: float = 0.4
## Models (D-120 pipeline, art/blender/loot.py); primitives when missing.
const CHEST_MODEL: String = "res://assets/itens/bau.glb"
const COIN_MODEL: String = "res://assets/itens/moeda.glb"
const POUCH_MODEL: String = "res://assets/itens/bolsa.glb"
const LID_NODE: String = "Tampa"
const METAL_MATERIAL: String = "Metal"
## HUD (bottom right corner, over the experience bar strip, right of the ability dock): the item
## list and, under it, the gold counter.
const HUD_LAYER: int = 2
const HUD_RIGHT: float = 24.0
const HUD_BOTTOM: float = 34.0
## Screen px kept free under the column for the experience bar at its thinnest (KitingLeveling).
const HUD_BOTTOM_MIN_PX: float = 4.5
## D-161: least screen height (px) of the gold counter.
const GOLD_MIN_SCREEN_PX: float = 2.5
const HUD_GAP: int = 8
const GOLD_FONT: int = 30
const GOLD_ICON: int = 24
const ROW_FONT: int = 18
const ROW_STACK_FONT: int = 18
const ROW_DOT: Vector2 = Vector2(12.0, 12.0)
const ROW_RADIUS: int = 12
const ROW_PAD: Vector2 = Vector2(12.0, 4.0)
const ROW_MIN_W: float = 232.0
const ROW_GAP: int = 4
## Texts.
const TEXT_PRICE: String = "%d de ouro"
const TEXT_FREE: String = "Grátis"
const TEXT_OPEN: String = "[%s] Abrir · %s"
const TEXT_DENIED: String = "Faltam %d de ouro"
## D-165: the "short of gold" notice floats this far (m) over the price label; the shake wobbles this many times a second.
const DENIED_LIFT: float = 0.55
const DENIED_SHAKE_HZ: float = 18.0
const TEXT_STACKS: String = "×%d"
const TEXT_TIP: String = "%s — %s\n%s"
## Kind of an item for the Seletor (SelectorParams.card_category).
const KIND_ITEM: String = "item"
const SOURCE_TEST: String = "teste"
const SOURCE_FLOOR: String = "chao"
const SOURCE_CHEST: String = "bau"

var _p: LootParams
var _mode: Node
var _player: Player
var _run: KitingRun
var _map: TerrainMap
var _fog: FogOfWar
var _leveling: KitingLeveling
var _unlocked: Array = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _auto_collect: bool = false
var _auto_open: bool = false
var _item_chance: float = 0.0
var _elite_chance: float = 0.0
var _elite_chest_chance: float = 0.0
var _chest_count: int = 0
var _start: Vector3 = Vector3.ZERO
# gold
var _gold: float = 0.0
var _gold_total: float = 0.0
# items
var _order: Array[String] = []
var _stacks: Dictionary = {}
var _bonus: Dictionary = {}
var _history: Array = []
var _history_times: Array = []
var _second_chance_used: bool = false
# coins (node pool, D-163)
var _coins: Node3D
var _coin_nodes: Array[Node3D] = []
var _coin_pos: PackedVector3Array = PackedVector3Array()
var _coin_gold: PackedFloat32Array = PackedFloat32Array()
var _coin_seq: PackedInt64Array = PackedInt64Array()
var _coin_on: PackedByteArray = PackedByteArray()
var _coin_drawn: PackedByteArray = PackedByteArray()
var _coin_active: int = 0
var _seq: int = 0
var _time: float = 0.0
var _coin_tilt: Basis = Basis(Vector3.RIGHT, -COIN_TILT)
# items on the floor (node pool)
var _drops_root: Node3D
var _drop_nodes: Array[Node3D] = []
var _drop_rings: Array[MeshInstance3D] = []
var _drop_on: PackedByteArray = PackedByteArray()
var _drop_pos: PackedVector3Array = PackedVector3Array()
var _drop_id: PackedStringArray = PackedStringArray()
var _drop_seq: PackedInt64Array = PackedInt64Array()
## D-163: per slot the floating piece, the model holder (meta "modelo"), the symbol, the piece
## height (over the stand) and the model's top over the piece.
var _drop_pieces: Array[Node3D] = []
var _drop_models: Array[Node3D] = []
var _drop_symbols: Array[Sprite3D] = []
var _drop_lift: PackedFloat32Array = PackedFloat32Array()
var _drop_top: PackedFloat32Array = PackedFloat32Array()
var _face: Basis = KitingPickups.camera_basis()
# chests (node pool; used slots are always the prefix 0..size-1)
var _chests_root: Node3D
var _chest_nodes: Array[Node3D] = []
var _chest_labels: Array[Label3D] = []
var _chest_lids: Array[Node3D] = []
var _chest_rings: Array[MeshInstance3D] = []
var _chests: Array[Dictionary] = []
## D-165: per chest the model that shakes, the notice label, and the seconds left of the notice / the shake.
var _chest_bodies: Array[Node3D] = []
var _denied_labels: Array[Label3D] = []
var _denied_left: PackedFloat32Array = PackedFloat32Array()
var _shake_left: PackedFloat32Array = PackedFloat32Array()
var _shake_off: PackedVector3Array = PackedVector3Array()
var _opened_paid: int = 0
## What each chest label shows now (price x 8 + near x 4 + pays x 2 + free; -1 = redraw).
var _label_keys: PackedInt32Array = PackedInt32Array()
# HUD
var _hud_root: Control
var _hud_col: VBoxContainer
var _gold_box: Control
var _gold_label: Label
var _shown_gold: int = -1
var _list: VBoxContainer
var _rows: Array[PanelContainer] = []
var _row_dots: Array[ColorRect] = []
var _row_names: Array[Label] = []
var _row_stacks: Array[Label] = []
var _fit_size: Vector2 = Vector2.ZERO
var _key_text: String = "G"

static var _coin_mesh: Mesh
static var _coin_gold_mat: BaseMaterial3D
static var _chest_metal_mat: BaseMaterial3D
static var _coin_fallback_mat: StandardMaterial3D
static var _ring_mesh: TorusMesh
static var _drop_ring_mesh: TorusMesh
static var _ring_mats: Dictionary = {}
static var _chest_scene: PackedScene
static var _pouch_scene: PackedScene
static var _pouch_mesh: Mesh
static var _stand_scene: PackedScene
static var _stand_top: float = 0.0
## D-163: passive item id -> its floor look (see _load_passive_looks).
static var _passive_looks: Dictionary = {}
static var _models_loaded: bool = false


## Builds the loot of the match under `mode` (node "Loot", the pools and the HUD). `cfg` holds the
## scenario overrides: unlocked_items (Array, else the save's), item_drop_chance, elite_chance,
## elite_chest_chance, chest_count (-1 / missing = the data), auto_collect, auto_open.
static func attach(mode: Node, params: LootParams, player: Player, run: KitingRun, map: TerrainMap,
		fog: FogOfWar, leveling: KitingLeveling, map_seed: int, cfg: Dictionary = {}) -> KitingLoot:
	var l: KitingLoot = KitingLoot.new()
	l.name = NODE_NAME
	l._p = params
	l._mode = mode
	l._player = player
	l._run = run
	l._map = map
	l._fog = fog
	l._leveling = leveling
	var unlocked: Variant = cfg.get("unlocked_items", null)
	l._unlocked = (unlocked as Array).duplicate() if unlocked is Array else ProgressStore.new().unlocked_items()
	l._auto_collect = bool(cfg.get("auto_collect", false))
	l._auto_open = bool(cfg.get("auto_open", false))
	l._item_chance = _override(cfg, "item_drop_chance", params.item_drop_chance)
	l._elite_chance = _override(cfg, "elite_chance", params.elite_chance)
	l._elite_chest_chance = _override(cfg, "elite_chest_chance", params.elite_chest_chance)
	var cc: int = int(cfg.get("chest_count", -1))
	l._chest_count = cc if cc >= 0 else params.chest_count
	l._rng.seed = hash([LOOT_SEED, map_seed])
	l._start = player.global_position if player != null and player.is_inside_tree() else Vector3.ZERO
	mode.add_child(l)
	l._load_models()
	l._build_coins(mode)
	l._build_drops(mode)
	l._build_chests(mode, map_seed)
	l._build_hud()
	l._fit_roots()
	if player != null:
		player.hit_guard = l._guard_hit
		player.set_item_bonuses({})
	if leveling != null:
		leveling.leveled_up.connect(l._on_leveled_up)
	return l


static func _override(cfg: Dictionary, key: String, fallback: float) -> float:
	var v: float = float(cfg.get(key, -1.0))
	return v if v >= 0.0 else fallback


## Every material the loot shows (for the mode's prewarm list).
static func shared_materials(params: LootParams) -> Array:
	var out: Array = [_coin_material_fallback()]
	if _coin_gold_mat != null:
		out.append(_coin_gold_mat)
	for r: String in params.rarities:
		out.append(_ring_material(params, r))
	out.append_array(KitingEnemy.elite_materials())
	return out


# --- queries -------------------------------------------------------------------------------

func get_params() -> LootParams:
	return _p


## Gold balance (whole; the balance keeps the fractions).
func get_gold() -> int:
	return floori(_gold + 1.0e-6)


## Gold earned in the match (before spending).
func get_gold_total() -> float:
	return _gold_total


## Adds `amount` x (1 + ouro).
func add_gold(amount: float) -> void:
	if amount <= 0.0:
		return
	var g: float = amount * (1.0 + get_bonus(LootParams.STAT_GOLD))
	_gold += g
	_gold_total += g


## D-161 (merchant): takes `amount` of the balance when it pays; false (nothing taken) otherwise.
func spend_gold(amount: int) -> bool:
	if amount < 0 or get_gold() < amount:
		return false
	_gold -= float(amount)
	return true


## D-161: gives back gold already counted (a refused purchase): no item bonus, not in the total.
func add_gold_raw(amount: float) -> void:
	_gold += maxf(amount, 0.0)


func get_coin_pickup_radius() -> float:
	return _p.coin_pickup_radius


func get_magnet_radius() -> float:
	return _p.coin_magnet_radius * (1.0 + get_bonus(LootParams.STAT_PICKUP))


## Coins on the floor, oldest first: {pos: Vector3 (ground), gold: float}.
func get_coins() -> Array:
	var idx: Array = []
	for i: int in _coin_on.size():
		if _coin_on[i] == 1:
			idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return _coin_seq[a] < _coin_seq[b])
	var out: Array = []
	for i: int in idx:
		out.append({"pos": _coin_pos[i], "gold": float(_coin_gold[i])})
	return out


## Items of the match in the order they came: {id, stacks, rarity, name}.
func get_items() -> Array:
	var out: Array = []
	for id: String in _order:
		var it: PassiveItemDef = _p.get_item(id)
		out.append({"id": id, "stacks": int(_stacks[id]), "rarity": it.rarity, "name": it.name})
	return out


func get_stacks(id: String) -> int:
	return int(_stacks.get(id, 0))


## min(cap, sum of per-stack x stacks over every item); unknown stat = 0.
func get_bonus(stat: String) -> float:
	return float(_bonus.get(stat, 0.0))


## Every stat with a bonus now ({stat: value}).
func get_bonuses() -> Dictionary:
	return _bonus.duplicate()


func get_luck() -> float:
	return get_bonus(LootParams.STAT_LUCK)


## Item ids, one per stack, in the order they came (and the match clock of each).
func get_item_history() -> Array:
	return _history.duplicate()


func get_item_times() -> Array:
	return _history_times.duplicate()


## D-158 pressure: sum of stacks x pressure_weight_by_rarity.
func get_power() -> float:
	var p: float = 0.0
	for id: String in _order:
		var it: PassiveItemDef = _p.get_item(id)
		p += float(_stacks[id]) * float(_p.pressure_weight_by_rarity.get(it.rarity, 0.0))
	return p


## Unlocked, below max_stacks and, when unique, neither held nor lying on the floor.
func is_in_pool(id: String) -> bool:
	var it: PassiveItemDef = _p.get_item(id)
	if it == null or not _unlocked.has(id):
		return false
	var n: int = get_stacks(id)
	if n >= it.max_stacks:
		return false
	if it.unique and (n > 0 or _on_floor(id)):
		return false
	# D-158 phase 4: the Seletor may take items out of the draw (KitingLeveling holds what is off).
	if _leveling != null and not _leveling.is_card_allowed({"kind": KIND_ITEM, "id": id}):
		return false
	return true


## A rarity drawn with the match RNG and the luck (>= min_rarity), then one item of it uniformly
## (data order); none there: the ones below down to min_rarity, then above, then below min_rarity.
## "" when nothing is left in the draw.
func draw_item(min_rarity: String = LootParams.RARITY_COMMON) -> String:
	var rar: String = _p.roll_rarity(_rng, get_luck(), min_rarity)
	var rs: PackedStringArray = _p.rarities
	var r: int = rs.find(rar)
	var lo: int = maxi(rs.find(min_rarity), 0)
	var order: Array[int] = []
	for i: int in range(r, lo - 1, -1):
		order.append(i)
	for i: int in range(r + 1, rs.size()):
		order.append(i)
	for i: int in range(lo - 1, -1, -1):
		order.append(i)
	for i: int in order:
		var cands: Array[String] = []
		for it: Variant in _p.items_of(rs[i]):
			var id: String = (it as PassiveItemDef).id
			if is_in_pool(id):
				cands.append(id)
		if not cands.is_empty():
			return cands[_rng.randi_range(0, cands.size() - 1)]
	return ""


## +1 stack of `id` (false: unknown, at max_stacks, unique already held); applies it at once.
func add_item(id: String, source: String = SOURCE_TEST) -> bool:
	var it: PassiveItemDef = _p.get_item(id)
	if it == null:
		return false
	var n: int = get_stacks(id)
	if n >= it.max_stacks or (it.unique and n > 0):
		return false
	if n == 0:
		_order.append(id)
	_stacks[id] = n + 1
	_history.append(id)
	_history_times.append(_run.clock.elapsed if _run != null else 0.0)
	_recompute()
	if it.effects.has(LootParams.STAT_SHIELD_PHASE) and _player != null:
		_player.ensure_shields(roundi(get_bonus(LootParams.STAT_SHIELD_PHASE)))
	Log.event(LOG_CAT, "item_added", {"id": id, "rarity": it.rarity, "stacks": n + 1, "source": source})
	_refresh_rows()
	if source != SOURCE_TEST and can_process():  # sounds only when drawing (not in a hand-stepped sim)
		Sfx.play("pickup_buff", _player.global_position if _player != null else Vector3.ZERO)
	item_added.emit(id, n + 1)
	return true


## Items lying on the floor: {pos, id}.
func get_item_drops() -> Array:
	var idx: Array = []
	for i: int in _drop_on.size():
		if _drop_on[i] == 1:
			idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return _drop_seq[a] < _drop_seq[b])
	var out: Array = []
	for i: int in idx:
		out.append({"pos": _drop_pos[i], "id": _drop_id[i]})
	return out


## Chests of the match: {pos, price (current for the paid ones, 0 for the free), free, open,
## min_rarity}.
func get_chests() -> Array:
	var price: int = get_chest_price()
	var out: Array = []
	for c: Dictionary in _chests:
		out.append({"pos": c["pos"], "price": 0 if bool(c["free"]) else price, "free": c["free"], "open": c["open"],
			"min_rarity": c["min_rarity"]})
	return out


func get_chest_price() -> int:
	return _p.chest_price(_opened_paid)


## Paid chests opened.
func get_chests_opened() -> int:
	return _opened_paid


func get_chest_label(i: int) -> Label3D:
	return _chest_labels[i] if i >= 0 and i < _chests.size() else null


func get_chest_node(i: int) -> Node3D:
	return _chest_nodes[i] if i >= 0 and i < _chests.size() else null


func get_gold_counter() -> Control:
	return _gold_box


func get_item_list() -> Control:
	return _list


# --- gold ----------------------------------------------------------------------------------

## Drops one coin of `amount` at (x, z) (walkable spot nearby, on the ground). With coin_max coins
## on the floor the value adds to the oldest one (nothing is lost).
func drop_gold(x: float, z: float, amount: float) -> bool:
	if amount <= 0.0 or _coin_on.is_empty():
		return false
	var q: Vector3 = _snap(x, z, SNAP_MAX)
	var i: int = -1
	if _coin_active >= _coin_on.size():
		i = _oldest(_coin_on, _coin_seq)
		_coin_gold[i] += amount
	else:
		i = _coin_on.find(0)
		_coin_on[i] = 1
		_coin_pos[i] = q
		_coin_gold[i] = amount
		_seq += 1
		_coin_seq[i] = _seq
		_coin_active += 1
	Log.event(LOG_CAT, "gold_dropped", {"x": q.x, "z": q.z, "gold": amount})
	return true


func _collect_coin(i: int) -> void:
	var amount: float = _coin_gold[i]
	_coin_on[i] = 0
	_coin_gold[i] = 0.0
	_coin_active -= 1
	add_gold(amount)
	Log.event(LOG_CAT, "gold_collected", {"gold": amount, "total": get_gold()})


func _give_gold(at: Vector3, amount: float) -> void:
	if _auto_collect:
		add_gold(amount)
		Log.event(LOG_CAT, "gold_collected", {"gold": amount, "total": get_gold()})
	else:
		drop_gold(at.x, at.z, amount)


# --- items on the floor --------------------------------------------------------------------

## Puts the item `id` on the floor at (x, z) (tests; the drops use it too). False when no slot.
func drop_passive(x: float, z: float, id: String) -> bool:
	if _p.get_item(id) == null or _drop_on.is_empty():
		return false
	var i: int = _drop_on.find(0)
	if i < 0:
		i = _oldest(_drop_on, _drop_seq)  # full: the oldest goes to the bag at once
		_pick_drop(i)
	var q: Vector3 = _snap(x, z, SNAP_MAX)
	_drop_on[i] = 1
	_drop_pos[i] = q
	_drop_id[i] = id
	_seq += 1
	_drop_seq[i] = _seq
	var rar: String = _p.get_item(id).rarity
	_drop_rings[i].material_override = _ring_material(_p, rar)
	var n: Node3D = _drop_nodes[i]
	n.position = q
	n.visible = true
	_show_drop_model(i, id)
	Log.event(LOG_CAT, "item_dropped", {"id": id, "rarity": rar, "x": q.x, "z": q.z})
	return true


## D-163: slot `i` shows the model, symbol and metas of item `id` (shared mesh and texture; no node
## is created).
func _show_drop_model(i: int, id: String) -> void:
	var n: Node3D = _drop_nodes[i]
	n.set_meta(META_KIND, KIND_ITEM)
	n.set_meta(META_ID, id)
	var holder: Node3D = _drop_models[i]
	var mi: MeshInstance3D = holder.get_child(0) as MeshInstance3D
	var look: Dictionary = _passive_looks.get(id, {}) as Dictionary
	var sym: Sprite3D = _drop_symbols[i]
	if look.is_empty():
		mi.mesh = _fallback_pouch_mesh()
		mi.transform = Transform3D.IDENTITY
		if holder.has_meta(META_MODEL):
			holder.remove_meta(META_MODEL)
		sym.visible = false
		_drop_lift[i] = _stand_top + DROP_SIZE * 0.5 + DROP_HOVER
		_drop_top[i] = DROP_SIZE * 0.5
		return
	mi.mesh = look["mesh"] as Mesh
	mi.transform = look["xf"] as Transform3D
	holder.set_meta(META_MODEL, str(look["path"]))
	_drop_lift[i] = _stand_top + float(look["bottom"]) + DROP_HOVER
	_drop_top[i] = float(look["top"])
	var tex: Texture2D = look["symbol"] as Texture2D
	sym.visible = tex != null
	if tex != null:
		sym.texture = tex
		sym.pixel_size = KitingPickups.SYMBOL_SIDE / float(maxi(tex.get_width(), 1))
		sym.modulate = _p.rarity_color(_p.get_item(id).rarity).lerp(Color.WHITE, SYMBOL_WHITEN)
		sym.set_meta(META_SYMBOL, str(look["symbol_path"]))
	_drop_pieces[i].position.y = _drop_lift[i]
	sym.position.y = _drop_lift[i] + _drop_top[i] + KitingPickups.SYMBOL_GAP + KitingPickups.SYMBOL_LIFT


## D-163: the visual of the `i`-th item of get_item_drops() (null when there is none).
func get_item_drop_visual(i: int) -> Node3D:
	var idx: Array = []
	for k: int in _drop_on.size():
		if _drop_on[k] == 1:
			idx.append(k)
	if i < 0 or i >= idx.size():
		return null
	idx.sort_custom(func(a: int, b: int) -> bool: return _drop_seq[a] < _drop_seq[b])
	return _drop_nodes[int(idx[i])]


## D-163: the visual of the `i`-th coin of get_coins() (null when there is none).
func get_coin_visual(i: int) -> Node3D:
	var idx: Array = []
	for k: int in _coin_on.size():
		if _coin_on[k] == 1:
			idx.append(k)
	if i < 0 or i >= idx.size():
		return null
	idx.sort_custom(func(a: int, b: int) -> bool: return _coin_seq[a] < _coin_seq[b])
	return _coin_nodes[int(idx[i])]


func _on_floor(id: String) -> bool:
	for i: int in _drop_on.size():
		if _drop_on[i] == 1 and _drop_id[i] == id:
			return true
	return false


func _pick_drop(i: int) -> void:
	var id: String = _drop_id[i]
	_drop_on[i] = 0
	_drop_id[i] = ""
	_drop_nodes[i].visible = false
	if not add_item(id, SOURCE_FLOOR):
		add_gold(float(_p.fallback_gold))  # filled up meanwhile: its worth in gold


# --- chests --------------------------------------------------------------------------------

## Puts a chest at (x, z) (walkable spot nearby) and returns its index.
func spawn_chest(x: float, z: float, free: bool = false, min_rarity: String = LootParams.RARITY_COMMON) -> int:
	var q: Vector3 = _snap(x, z, CHEST_SNAP_MAX)
	var i: int = _chest_slot()
	var c: Dictionary = {"pos": q, "free": free, "open": false, "min_rarity": min_rarity, "lid": 0.0, "opening": false}
	if i < _chests.size():
		_chests[i] = c
	else:
		_chests.append(c)
	var n: Node3D = _chest_nodes[i]
	n.position = q
	n.rotation = Vector3(0.0, _chest_yaw(q), 0.0)
	n.visible = true
	if i < _chest_lids.size() and _chest_lids[i] != null:
		_chest_lids[i].rotation = Vector3.ZERO
	var ring: MeshInstance3D = _chest_rings[i]
	ring.visible = free
	if free:
		ring.material_override = _ring_material(_p, min_rarity)
	_chest_labels[i].visible = true
	_clear_denied(i)
	_label_keys[i] = -1
	_update_label(i)
	return i


## Opens chest `i` when it is closed, she stands within chest_open_radius and, for a paid one, the
## gold pays the current price (charged). Draws an item of its min_rarity or better; nothing left
## in the draw gives fallback_gold. Short of gold: logs chest_denied, nothing changes.
func open_chest(i: int) -> bool:
	return _open(i, true)


## The closed chest nearest to her within chest_open_radius (the interact key).
func open_nearest() -> bool:
	var i: int = _nearest_closed(_p.chest_open_radius)
	return _open(i, true) if i >= 0 else false


func _open(i: int, need_near: bool) -> bool:
	if i < 0 or i >= _chests.size():
		return false
	var c: Dictionary = _chests[i]
	if bool(c["open"]):
		return false
	if need_near and _player != null and _flat(_player.global_position, c["pos"] as Vector3) > _p.chest_open_radius + 1.0e-4:
		return false
	var free: bool = bool(c["free"])
	var price: int = 0 if free else get_chest_price()
	if not free and get_gold() < price:
		Log.event(LOG_CAT, "chest_denied", {"index": i, "price": price, "gold": get_gold()})
		_show_denied(i, price)
		return false
	if not free:
		_gold -= float(price)
		_opened_paid += 1
	c["open"] = true
	c["opening"] = true
	c["lid"] = 0.0
	_chest_labels[i].visible = false
	_chest_rings[i].visible = false
	_clear_denied(i)
	var id: String = draw_item(str(c["min_rarity"]))
	var rar: String = ""
	if id == "":
		_gold += float(_p.fallback_gold)
		_gold_total += float(_p.fallback_gold)
		Log.event(LOG_CAT, "chest_empty", {"index": i, "gold": _p.fallback_gold})
	else:
		rar = _p.get_item(id).rarity
		add_item(id, SOURCE_CHEST)
	Log.event(LOG_CAT, "chest_opened", {"index": i, "price": price, "free": free, "item": id, "rarity": rar})
	if can_process():
		Sfx.play("pickup_weapon", c["pos"] as Vector3)
	for k: int in _chests.size():
		_label_keys[k] = -1  # the price changed for every chest
	chest_opened.emit(i, id)
	return true


## D-165: the refused chest shows "Faltam N de ouro", shakes and plays the denied sound.
func _show_denied(i: int, price: int) -> void:
	_denied_labels[i].text = TEXT_DENIED % (price - get_gold())
	_denied_labels[i].visible = true
	_chest_labels[i].visible = false  # the notice takes the price label's place (no overlap)
	_denied_left[i] = _p.denied_feedback_s
	_shake_left[i] = _p.denied_shake_s
	if can_process():
		Sfx.play(_p.denied_sound, _chests[i]["pos"] as Vector3)


func _clear_denied(i: int) -> void:
	_denied_left[i] = 0.0
	_shake_left[i] = 0.0
	_shake_off[i] = Vector3.ZERO
	_denied_labels[i].visible = false
	_chest_bodies[i].position = Vector3.ZERO


## The notice of chest `i`: {visible, text, remaining}.
func get_denied_feedback(i: int) -> Dictionary:
	if i < 0 or i >= _chests.size() or _denied_left[i] <= 0.0:
		return {"visible": false, "text": "", "remaining": 0.0}
	return {"visible": true, "text": _denied_labels[i].text, "remaining": _denied_left[i]}


func get_denied_label(i: int) -> Label3D:
	return _denied_labels[i] if i >= 0 and i < _chests.size() else null


func is_chest_shaking(i: int) -> bool:
	return i >= 0 and i < _chests.size() and _shake_left[i] > 0.0


## Local offset of the chest model now (y = 0; ZERO outside the shake).
func get_chest_shake_offset(i: int) -> Vector3:
	return _shake_off[i] if i >= 0 and i < _chests.size() else Vector3.ZERO


func _update_denied(i: int, delta: float) -> void:
	if _denied_left[i] > 0.0:
		_denied_left[i] -= delta
		if _denied_left[i] <= 0.0:
			_denied_left[i] = 0.0
			_denied_labels[i].visible = false
			if not bool(_chests[i]["open"]):
				_chest_labels[i].visible = true
	if _shake_left[i] > 0.0 or _shake_off[i] != Vector3.ZERO:
		var total: float = _p.denied_shake_s
		_shake_left[i] -= delta
		var off: Vector3 = Vector3.ZERO
		if _shake_left[i] > 0.0:
			var e: float = total - _shake_left[i]
			off.x = _p.denied_shake_amp * (_shake_left[i] / total) * sin(e * TAU * DENIED_SHAKE_HZ)
		else:
			_shake_left[i] = 0.0
		_shake_off[i] = off
		_chest_bodies[i].position = off


func _nearest_closed(radius: float) -> int:
	if _player == null:
		return -1
	var hero: Vector3 = _player.global_position
	var best: int = -1
	var best_d: float = radius + 1.0e-4
	for i: int in _chests.size():
		if bool(_chests[i]["open"]):
			continue
		var d: float = _flat(hero, _chests[i]["pos"] as Vector3)
		if d <= best_d:
			best_d = d
			best = i
	return best


## A free slot of the pool: a new one while the pool has room, else the oldest opened free chest,
## else any opened chest, else a new node (rare: more closed chests than the pool).
func _chest_slot() -> int:
	if _chests.size() < _chest_nodes.size():
		return _chests.size()
	for want_free: bool in [true, false]:
		for i: int in _chests.size():
			if bool(_chests[i]["open"]) and (bool(_chests[i]["free"]) or not want_free):
				return i
	_add_chest_node()
	return _chests.size()


func _chest_yaw(q: Vector3) -> float:
	return fposmod(q.x * 0.37 + q.z * 0.61, TAU)


# --- match events (called by the mode) -----------------------------------------------------

## True when a regular of the waves is born elite (match RNG, elite_chance).
func roll_elite() -> bool:
	return _chance(_elite_chance)


func make_elite(e: KitingEnemy) -> void:
	if e == null or e.is_boss():
		return
	e.make_elite(_p.elite_hp_mult, _p.elite_scale)
	Log.event(LOG_CAT, "elite_spawned", {"type": e.enemy_type})


func on_enemy_died(e: Node3D, by_player: bool) -> void:
	if not by_player or e == null:
		return
	var at: Vector3 = e.global_position
	var elite: bool = e.has_method(&"is_elite") and bool(e.call(&"is_elite"))
	_give_gold(at, _p.gold_of(str(e.get(&"enemy_type")), elite))
	_heal_on_kill()
	if elite:
		if _chance(_elite_chest_chance):
			spawn_chest(at.x, at.z, true, LootParams.RARITY_COMMON)
		return
	if _chance(_item_chance):
		var id: String = draw_item()
		if id != "":
			if _auto_collect:
				add_item(id, SOURCE_FLOOR)
			else:
				drop_passive(at.x, at.z, id)


func on_boss_died(e: Node3D, by_player: bool) -> void:
	if not by_player or e == null:
		return
	var at: Vector3 = e.global_position
	_give_gold(at, _p.gold_boss)
	_heal_on_kill()
	if _p.boss_chest:
		spawn_chest(at.x, at.z, true, _p.boss_chest_min_rarity)


## A new phase (and a phase restart): the shell gives its charge back.
func on_phase_started() -> void:
	var n: int = roundi(get_bonus(LootParams.STAT_SHIELD_PHASE))
	if n > 0 and _player != null:
		_player.ensure_shields(n)


func _on_leveled_up(_level: int) -> void:
	var n: int = roundi(get_bonus(LootParams.STAT_SHIELD_LEVEL))
	if n > 0 and _player != null:
		_player.add_item_shields(n, _p.item_shield_max)


func _heal_on_kill() -> void:
	var b: float = get_bonus(LootParams.STAT_HEAL_ON_KILL)
	if b <= 0.0 or _player == null:
		return
	_player.hp = minf(_player.hp + b * _player.max_hp, _player.max_hp)


## Player.hit_guard: the second chance cancels the first hit that would restart the phase (or kill
## her in the Survivor), once per match, with second_chance_seconds of invulnerability.
func _guard_hit(amount: float, _kind: String) -> bool:
	if _second_chance_used or get_bonus(LootParams.STAT_SECOND_CHANCE) < 1.0 or _player == null:
		return false
	if _run != null and _run.is_survivor() and _player.hp - amount > 0.0:
		return false
	_second_chance_used = true
	_player.grant_invulnerability(_p.second_chance_seconds)
	Log.event(LOG_CAT, "second_chance", {"seconds": _p.second_chance_seconds})
	return true


func _chance(c: float) -> bool:
	if c <= 0.0:
		return false
	if c >= 1.0:
		return true
	return _rng.randf() < c


func _recompute() -> void:
	var sums: Dictionary = {}
	for id: String in _order:
		var it: PassiveItemDef = _p.get_item(id)
		for k: Variant in it.effects:
			sums[str(k)] = float(sums.get(str(k), 0.0)) + float(it.effects[k]) * float(_stacks[id])
	_bonus.clear()
	for st: Variant in sums:
		_bonus[st] = minf(float(sums[st]), float(_p.stat_caps.get(st, 0.0)))
	if _player != null:
		_player.set_item_bonuses(_bonus)


# --- per frame -----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _player == null or _player.is_frozen():
		return
	if _run != null and not _run.is_running():
		return
	if _leveling != null and _leveling.is_choosing():
		return
	if _coin_active > 0:
		_tick_coins(delta)
	_tick_drops()
	if _auto_open:
		_tick_auto_open()


func _tick_coins(delta: float) -> void:
	var hero: Vector3 = _player.global_position
	var pick: float = get_coin_pickup_radius()
	var mag: float = get_magnet_radius()
	var step: float = _p.coin_magnet_speed * delta
	for i: int in _coin_on.size():
		if _coin_on[i] == 0:
			continue
		var q: Vector3 = _coin_pos[i]
		var dx: float = hero.x - q.x
		var dz: float = hero.z - q.z
		var d: float = sqrt(dx * dx + dz * dz)
		if d <= pick:
			_collect_coin(i)
			continue
		if d > mag:
			continue
		var move: float = minf(step, d)
		q.x += dx / d * move
		q.z += dz / d * move
		q.y = _map.get_ground_height(q.x, q.z) if _map != null else q.y
		_coin_pos[i] = q
		if d - move <= pick:
			_collect_coin(i)


func _tick_drops() -> void:
	var hero: Vector3 = _player.global_position
	var pick: float = _p.item_pickup_radius
	for i: int in _drop_on.size():
		if _drop_on[i] == 1 and _flat(hero, _drop_pos[i]) <= pick:
			_pick_drop(i)


## Robot: free chests open as they appear; paid ones (nearest first) whenever the gold pays.
func _tick_auto_open() -> void:
	for i: int in _chests.size():
		if bool(_chests[i]["free"]) and not bool(_chests[i]["open"]):
			_open(i, false)
	var guard: int = 0
	while guard < _chests.size():
		guard += 1
		var price: int = get_chest_price()
		if get_gold() < price:
			return
		var best: int = -1
		var best_d: float = INF
		var hero: Vector3 = _player.global_position
		for i: int in _chests.size():
			if bool(_chests[i]["free"]) or bool(_chests[i]["open"]):
				continue
			var d: float = _flat(hero, _chests[i]["pos"] as Vector3)
			if d < best_d:
				best_d = d
				best = i
		if best < 0:
			return
		_open(best, false)


func _process(delta: float) -> void:
	_time += delta
	_fit_roots()
	_update_coins()
	_update_drops()
	_update_chests(delta)
	_update_gold()


func _update_coins() -> void:
	if _coin_nodes.is_empty():
		return
	var bob_w: float = TAU * COIN_BOB_HZ
	for i: int in _coin_on.size():
		var on: bool = _coin_on[i] == 1
		if on:
			var q: Vector3 = _coin_pos[i]
			on = _fog == null or _fog.is_point_visible(q.x, q.z)
		var n: Node3D = _coin_nodes[i]
		if not on:
			if _coin_drawn[i] == 1:
				_coin_drawn[i] = 0
				n.visible = false
			continue
		if _coin_drawn[i] == 0:
			_coin_drawn[i] = 1
			n.visible = true
		var p: Vector3 = _coin_pos[i]
		var phase: float = float(i) * 0.7
		p.y += COIN_HOVER + sin(_time * bob_w + phase) * COIN_BOB
		n.transform = Transform3D(Basis(Vector3.UP, _time * COIN_SPIN + phase) * _coin_tilt, p)


## D-163: the item floats just over its stand, facing the camera with a small sway; its symbol
## stays over it.
func _update_drops() -> void:
	for i: int in _drop_on.size():
		if _drop_on[i] == 0:
			continue
		var n: Node3D = _drop_nodes[i]
		var q: Vector3 = _drop_pos[i]
		n.visible = _fog == null or _fog.is_point_visible(q.x, q.z)
		var body: Node3D = _drop_pieces[i]
		body.position.y = _drop_lift[i] + sin(_time * 2.0 + float(i)) * DROP_BOB
		body.basis = _face * Basis(Vector3.UP, sin(_time * TAU * KitingPickups.SWAY_HZ + float(i)) * KitingPickups.SWAY_AMPLITUDE)
		_drop_symbols[i].position.y = body.position.y + _drop_top[i] + KitingPickups.SYMBOL_GAP + KitingPickups.SYMBOL_LIFT


func _update_chests(delta: float) -> void:
	for i: int in _chests.size():
		var c: Dictionary = _chests[i]
		_update_denied(i, delta)
		if bool(c["opening"]):
			var t: float = minf(float(c["lid"]) + delta / LID_OPEN_SECONDS, 1.0)
			c["lid"] = t
			if i < _chest_lids.size() and _chest_lids[i] != null:
				var e: float = 1.0 - pow(1.0 - t, 3.0)
				_chest_lids[i].rotation = Vector3(deg_to_rad(LID_OPEN_DEG) * e, 0.0, 0.0)
			if t >= 1.0:
				c["opening"] = false
		if not bool(c["open"]):
			_update_label(i)


## Price (or "Grátis"), the interact key when she is close, the colour by what the gold pays.
func _update_label(i: int) -> void:
	var c: Dictionary = _chests[i]
	var free: bool = bool(c["free"])
	var price: int = get_chest_price()
	var near: bool = _player != null and _flat(_player.global_position, c["pos"] as Vector3) <= _p.chest_open_radius
	var pays: bool = free or get_gold() >= price
	var key: int = price * 8 + (4 if near else 0) + (2 if pays else 0) + (1 if free else 0)
	if key == _label_keys[i]:
		return
	_label_keys[i] = key
	var what: String = TEXT_FREE if free else TEXT_PRICE % price
	var l: Label3D = _chest_labels[i]
	l.text = TEXT_OPEN % [_key_text, what] if near else what
	var t: HudTheme = HudTheme.get_default()
	if free:
		l.modulate = t.texto
	else:
		l.modulate = t.destaque if pays else t.contorno


func _update_gold() -> void:
	var g: int = get_gold()
	if g != _shown_gold and _gold_label != null:
		_shown_gold = g
		_gold_label.text = str(g)


# --- input ---------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _player == null or (_run != null and not _run.is_running()):
		return
	if _leveling != null and _leveling.is_choosing():
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		if mb.pressed and event.is_action_pressed(ACTION_CLICK):
			var i: int = _chest_at(mb.position)
			if i >= 0:
				get_viewport().set_input_as_handled()
				open_chest(i)
		return
	if event.is_action_pressed(ACTION_INTERACT) and not event.is_echo():
		if open_nearest() or _nearest_closed(_p.chest_open_radius) >= 0:
			get_viewport().set_input_as_handled()


## The closed chest within chest_open_radius of her whose screen point is nearest to `at` (and
## within CLICK_PX); -1 = none.
func _chest_at(at: Vector2) -> int:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return -1
	var hero: Vector3 = _player.global_position
	var scale: float = maxf(_fit_scale(), 0.25)
	var best: int = -1
	var best_d: float = CLICK_PX * scale
	for i: int in _chests.size():
		var c: Dictionary = _chests[i]
		if bool(c["open"]):
			continue
		var pos: Vector3 = c["pos"] as Vector3
		if _flat(hero, pos) > _p.chest_open_radius:
			continue
		var w: Vector3 = pos + Vector3(0.0, CHEST_CLICK_LIFT, 0.0)
		if cam.is_position_behind(w):
			continue
		var d: float = cam.unproject_position(w).distance_to(at)
		if d <= best_d:
			best_d = d
			best = i
	return best


func _fit_scale() -> float:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var base: Vector2 = _base_size()
	return minf(vp.x / base.x, vp.y / base.y)


static func _base_size() -> Vector2:
	return Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1920)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 1080)))


# --- helpers -------------------------------------------------------------------------------

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _oldest(on: PackedByteArray, seq: PackedInt64Array) -> int:
	var best: int = 0
	var s: int = 0x7fffffffffffffff
	for i: int in on.size():
		if on[i] == 1 and seq[i] < s:
			s = seq[i]
			best = i
	return best


## Walkable ground near (x, z) (rings up to `reach`), on the relief.
func _snap(x: float, z: float, reach: float) -> Vector3:
	if _map == null:
		return Vector3(x, 0.0, z)
	var r: float = 0.0
	while r <= reach + 0.001:
		var dirs: int = 1 if r == 0.0 else SNAP_DIRS
		for k: int in dirs:
			var a: float = TAU * float(k) / float(dirs)
			var cx: float = x + cos(a) * r
			var cz: float = z + sin(a) * r
			if _map.is_walkable(cx, cz):
				return Vector3(cx, _map.get_ground_height(cx, cz), cz)
		r += SNAP_STEP
	return Vector3(x, _map.get_ground_height(x, z), z)


# --- build ---------------------------------------------------------------------------------

func _load_models() -> void:
	if _models_loaded:
		return
	_models_loaded = true
	if ResourceLoader.exists(CHEST_MODEL):
		_chest_scene = load(CHEST_MODEL) as PackedScene
	if ResourceLoader.exists(POUCH_MODEL):
		_pouch_scene = load(POUCH_MODEL) as PackedScene
	if ResourceLoader.exists(COIN_MODEL):
		var s: PackedScene = load(COIN_MODEL) as PackedScene
		if s != null:
			var inst: Node = s.instantiate()
			var mi: MeshInstance3D = inst as MeshInstance3D
			if mi == null:
				var found: Array[Node] = inst.find_children("*", "MeshInstance3D", true, false)
				mi = found[0] as MeshInstance3D if not found.is_empty() else null
			if mi != null:
				_coin_mesh = mi.mesh
				# The pack's trim texture is a neutral grey metal: the coin keeps its normal map (the
				# relief) but takes the plain gold of the data as its colour (matte: no reflections in
				# the clearing), so it reads as gold from the top camera.
				var src: BaseMaterial3D = mi.mesh.surface_get_material(0) as BaseMaterial3D
				if src != null:
					_coin_gold_mat = src.duplicate() as BaseMaterial3D
					_coin_gold_mat.albedo_texture = null
					_coin_gold_mat.albedo_color = _p.gold_color
			inst.free()
	_load_passive_looks(KitingPickups.camera_basis())


func _build_coins(mode: Node) -> void:
	var n: int = maxi(_p.coin_max, 1)
	_coin_pos.resize(n)
	_coin_gold.resize(n)
	_coin_seq.resize(n)
	_coin_on.resize(n)
	_coin_drawn.resize(n)
	_coins = Node3D.new()
	_coins.name = COINS_NODE
	var mesh: Mesh = _coin_mesh if _coin_mesh != null else _fallback_coin_mesh()
	var mat: Material = _coin_material_fallback() if _coin_mesh == null else _coin_gold_mat
	for i: int in n:
		# D-163: one small node per coin slot, so each coin is its own visual (meta drop_kind).
		var root: Node3D = Node3D.new()
		root.name = "Moeda%d" % i
		root.visible = false
		root.set_meta(META_KIND, KIND_GOLD)
		root.set_meta(META_ID, KIND_GOLD)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Disco"
		mi.mesh = mesh
		mi.material_override = mat
		mi.scale = Vector3.ONE * COIN_SCALE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		_coins.add_child(root)
		_coin_nodes.append(root)
	mode.add_child(_coins)


static func _fallback_coin_mesh() -> Mesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = COIN_SIZE * 0.5
	c.bottom_radius = COIN_SIZE * 0.5
	c.height = COIN_SIZE * 0.15
	c.radial_segments = 12
	return c


static func _coin_material_fallback() -> StandardMaterial3D:
	if _coin_fallback_mat == null:
		_coin_fallback_mat = StandardMaterial3D.new()
		_coin_fallback_mat.albedo_color = LootParams.get_default().gold_color
		_coin_fallback_mat.metallic = 0.6
		_coin_fallback_mat.roughness = 0.4
	return _coin_fallback_mat


static func _ring_material(params: LootParams, rarity: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = _ring_mats.get(rarity, null) as StandardMaterial3D
	if m == null:
		var c: Color = params.rarity_color(rarity)
		m = Arena.material(c, true)
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = RING_ENERGY
		_ring_mats[rarity] = m
	return m


static func _ring(radii: Vector2) -> TorusMesh:
	var t: TorusMesh = TorusMesh.new()
	t.inner_radius = radii.x
	t.outer_radius = radii.y
	t.rings = 24
	t.ring_segments = 6
	return t


func _build_drops(mode: Node) -> void:
	_drops_root = Node3D.new()
	_drops_root.name = DROPS_NODE
	mode.add_child(_drops_root)
	if _drop_ring_mesh == null:
		_drop_ring_mesh = _ring(DROP_RING_RADII)
	var n: int = maxi(_p.item_drop_max, 1)
	_drop_on.resize(n)
	_drop_pos.resize(n)
	_drop_id.resize(n)
	_drop_seq.resize(n)
	_drop_lift.resize(n)
	_drop_top.resize(n)
	for i: int in n:
		# D-163: stand, rarity ring, the floating piece (its model mesh is swapped on each drop)
		# and the item's symbol over it.
		var root: Node3D = Node3D.new()
		root.name = "Item%d" % i
		root.visible = false
		if _stand_scene != null:
			var stand: Node3D = _stand_scene.instantiate() as Node3D
			stand.name = KitingPickups.STAND_NODE
			KitingPickups._no_shadows(stand)
			root.add_child(stand)
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.name = "Ring"
		ring.mesh = _drop_ring_mesh
		ring.position = Vector3(0.0, 0.04, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		var piece: Node3D = Node3D.new()
		piece.name = "Peca"
		root.add_child(piece)
		var holder: Node3D = Node3D.new()
		holder.name = "Modelo"
		piece.add_child(holder)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Malha"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		var sym: Sprite3D = Sprite3D.new()
		sym.name = KitingPickups.SYMBOL_NODE
		sym.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sym.shaded = false
		sym.double_sided = true
		sym.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sym.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sym.visible = false
		root.add_child(sym)
		_drops_root.add_child(root)
		_drop_nodes.append(root)
		_drop_rings.append(ring)
		_drop_pieces.append(piece)
		_drop_models.append(holder)
		_drop_symbols.append(sym)


## The pack's iron bands are a neutral metal trim; matte (no reflections) they read white from the
## top camera: tinted with the data's chest_metal_tint (shared material, built once).
func _tint_metal(model: Node) -> void:
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		for k: int in mi.mesh.get_surface_count():
			var m: BaseMaterial3D = mi.mesh.surface_get_material(k) as BaseMaterial3D
			if m == null or not m.resource_name.contains(METAL_MATERIAL):
				continue
			if _chest_metal_mat == null:
				_chest_metal_mat = m.duplicate() as BaseMaterial3D
				_chest_metal_mat.albedo_color = _p.chest_metal_tint
			mi.set_surface_override_material(k, _chest_metal_mat)


## An item without a model (none in the data): the pouch's mesh, or a plain ball.
static func _fallback_pouch_mesh() -> Mesh:
	if _pouch_mesh != null:
		return _pouch_mesh
	if _pouch_scene != null:
		var inst: Node = _pouch_scene.instantiate()
		var found: Array[Node] = inst.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			_pouch_mesh = (found[0] as MeshInstance3D).mesh
		inst.free()
	if _pouch_mesh == null:
		var s: SphereMesh = SphereMesh.new()
		s.radius = DROP_SIZE * 0.4
		s.height = DROP_SIZE * 0.7
		s.material = Arena.material(HudTheme.get_default().contorno)
		_pouch_mesh = s
	return _pouch_mesh


## D-163: per passive item its floor look, built once from res://data/modelos_itens.tres: the mesh
## of its model, the transform that centres it, turns its largest face to the camera and scales it
## to DROP_FLOOR_SIDE, the height of its top and bottom (turned by the camera basis) and its symbol.
static func _load_passive_looks(face: Basis) -> void:
	var models: ItemModels = ItemModels.load_default()
	if models == null:
		return
	if models.pedestal != "" and ResourceLoader.exists(models.pedestal):
		_stand_scene = load(models.pedestal) as PackedScene
		var st: Node3D = _stand_scene.instantiate() as Node3D
		_stand_top = KitingPickups._local_aabb(st, Transform3D.IDENTITY).end.y
		st.free()
	for id: Variant in models.passives:
		var entry: Dictionary = models.passives[id] as Dictionary
		var holder: Node3D = KitingPickups.floor_model(entry, DROP_FLOOR_SIDE * float(entry.get(ItemModels.KEY_SCALE, 1.0)))
		if holder == null:
			continue
		var found: Array[Node] = holder.find_children("*", "MeshInstance3D", true, false)
		if found.is_empty():
			holder.free()
			continue
		var mi: MeshInstance3D = found[0] as MeshInstance3D
		var xf: Transform3D = Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != holder:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var box: AABB = KitingPickups._local_aabb(holder, Transform3D(face, Vector3.ZERO))
		_passive_looks[str(id)] = {"mesh": mi.mesh, "xf": xf, "top": box.end.y, "bottom": -box.position.y,
			"path": str(entry.get(ItemModels.KEY_SCENE, "")), "symbol": ItemModels.symbol_of(entry),
			"symbol_path": str(entry.get(ItemModels.KEY_SYMBOL, ""))}
		holder.free()


func _build_chests(mode: Node, map_seed: int) -> void:
	_chests_root = Node3D.new()
	_chests_root.name = CHESTS_NODE
	mode.add_child(_chests_root)
	if _ring_mesh == null:
		_ring_mesh = _ring(CHEST_RING_RADII)
	for k: int in _chest_count + maxi(_p.free_chest_max, 0):
		_add_chest_node()
	_key_text = _interact_key_text()
	var pts: Array[Vector3] = _chest_points(map_seed)
	for q: Vector3 in pts:
		spawn_chest(q.x, q.z, false, LootParams.RARITY_COMMON)


func _add_chest_node() -> void:
	var i: int = _chest_nodes.size()
	var root: Node3D = Node3D.new()
	root.name = "Bau%d" % i
	root.visible = false
	var lid: Node3D = null
	var body: Node3D
	if _chest_scene != null:
		var model: Node3D = _chest_scene.instantiate() as Node3D
		model.name = "Modelo"
		root.add_child(model)
		body = model
		lid = model.find_child(LID_NODE, true, false) as Node3D
		_tint_metal(model)
	else:
		var base: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(CHEST_SIZE, CHEST_SIZE * 0.55, CHEST_SIZE * 0.65)
		base.mesh = box
		base.position = Vector3(0.0, CHEST_SIZE * 0.275, 0.0)
		base.material_override = Arena.material(HudTheme.get_default().contorno)
		body = Node3D.new()
		body.name = "Modelo"
		body.add_child(base)
		root.add_child(body)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "Raridade"
	ring.mesh = _ring_mesh
	ring.position = Vector3(0.0, 0.04, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	root.add_child(ring)
	var t: HudTheme = HudTheme.get_default()
	var l: Label3D = Label3D.new()
	l.name = "Preco"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = CHEST_LABEL_PIXEL
	l.font_size = CHEST_LABEL_FONT
	l.outline_size = 14
	l.outline_modulate = HudTheme.with_alpha(t.sombra, 0.9)
	l.modulate = t.contorno
	l.position = Vector3(0.0, CHEST_LABEL_HEIGHT, 0.0)
	l.visibility_range_end = CHEST_LABEL_RANGE
	l.render_priority = 2
	l.outline_render_priority = 1
	root.add_child(l)
	var dl: Label3D = Label3D.new()
	dl.name = "Recusa"
	dl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dl.no_depth_test = true
	dl.fixed_size = false
	dl.pixel_size = CHEST_LABEL_PIXEL
	dl.font_size = CHEST_LABEL_FONT
	dl.outline_size = 14
	dl.outline_modulate = HudTheme.with_alpha(t.sombra, 0.9)
	dl.modulate = t.destaque
	dl.position = Vector3(0.0, CHEST_LABEL_HEIGHT + DENIED_LIFT, 0.0)
	dl.visibility_range_end = CHEST_LABEL_RANGE
	dl.render_priority = 3
	dl.outline_render_priority = 2
	dl.visible = false
	root.add_child(dl)
	_chests_root.add_child(root)
	_chest_bodies.append(body)
	_denied_labels.append(dl)
	_denied_left.append(0.0)
	_shake_left.append(0.0)
	_shake_off.append(Vector3.ZERO)
	_chest_nodes.append(root)
	_chest_labels.append(l)
	_chest_lids.append(lid)
	_chest_rings.append(ring)
	_label_keys.append(-1)


## chest_count walkable points inside the map, chest_min_from_start from the start and
## chest_min_spacing apart, by the map seed (same seed, same places).
func _chest_points(map_seed: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _chest_count <= 0 or _map == null:
		return out
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([CHEST_SEED, map_seed])
	var b: Rect2 = _map.bounds.grow(-CHEST_EDGE_MARGIN)
	var reach: float = maxf(CHEST_MAX_FROM_START, _p.chest_min_from_start + 10.0)
	var tries: int = 0
	while out.size() < _chest_count and tries < CHEST_TRIES:
		tries += 1
		var a: float = rng.randf() * TAU
		var r: float = lerpf(_p.chest_min_from_start, reach, sqrt(rng.randf()))
		var x: float = _start.x + cos(a) * r
		var z: float = _start.z + sin(a) * r
		if not b.has_point(Vector2(x, z)) or not _map.is_walkable(x, z):
			continue
		var q: Vector3 = Vector3(x, _map.get_ground_height(x, z), z)
		var ok: bool = true
		for o: Vector3 in out:
			if _flat(o, q) < _p.chest_min_spacing:
				ok = false
				break
		if ok:
			out.append(q)
	return out


static func _interact_key_text() -> String:
	if not InputMap.has_action(ACTION_INTERACT):
		return "G"
	for ev: InputEvent in InputMap.action_get_events(ACTION_INTERACT):
		var k: InputEventKey = ev as InputEventKey
		if k == null:
			continue
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		var s: String = OS.get_keycode_string(code)
		if s != "":
			return s
	return "G"


## Bottom right corner: one row per item and, under them, the gold counter.
func _build_hud() -> void:
	var t: HudTheme = HudTheme.get_default()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ItensHud"
	layer.layer = HUD_LAYER
	add_child(layer)
	_hud_root = Control.new()
	_hud_root.name = "Raiz"
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud_root)
	var col: VBoxContainer = VBoxContainer.new()
	col.name = "Coluna"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", HUD_GAP)
	col.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.offset_right = -HUD_RIGHT
	col.offset_left = -HUD_RIGHT
	col.offset_top = -HUD_BOTTOM
	col.offset_bottom = -HUD_BOTTOM
	col.alignment = BoxContainer.ALIGNMENT_END
	_hud_root.add_child(col)
	_hud_col = col
	_list = VBoxContainer.new()
	_list.name = "LootItems"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_SHRINK_END
	_list.add_theme_constant_override(&"separation", ROW_GAP)
	_list.visible = false
	col.add_child(_list)
	for i: int in _p.items.size():
		_list.add_child(_build_row(t, i))
	var gold: PanelContainer = PanelContainer.new()
	gold.name = "GoldCounter"
	gold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold.size_flags_horizontal = Control.SIZE_SHRINK_END
	gold.add_theme_stylebox_override(&"panel", t.box(HudTheme.with_alpha(t.painel, t.painel_alpha), ROW_RADIUS,
		HudTheme.with_alpha(t.contorno, 0.5), 1, Vector2(14.0, 4.0)))
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 10)
	gold.add_child(row)
	var coin: TextureRect = TextureRect.new()
	coin.name = "Moeda"
	coin.texture = HudTheme.disc(GOLD_ICON)
	coin.modulate = _p.gold_color
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(coin)
	_gold_label = t.label("0", GOLD_FONT)
	_gold_label.name = "Ouro"
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_gold_label)
	col.add_child(gold)
	_gold_box = gold
	_shown_gold = 0


func _build_row(t: HudTheme, i: int) -> PanelContainer:
	var r: PanelContainer = PanelContainer.new()
	r.name = "Item%d" % i
	r.visible = false
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.custom_minimum_size = Vector2(ROW_MIN_W, 0.0)
	r.add_theme_stylebox_override(&"panel", t.box(HudTheme.with_alpha(t.painel, t.painel_alpha), ROW_RADIUS,
		HudTheme.with_alpha(t.contorno, 0.35), 1, ROW_PAD))
	var h: HBoxContainer = HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override(&"separation", 10)
	r.add_child(h)
	var dot: ColorRect = ColorRect.new()
	dot.name = "Raridade"
	dot.custom_minimum_size = ROW_DOT
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(dot)
	var nm: Label = t.label("", ROW_FONT)
	nm.name = "Nome"
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(nm)
	var st: Label = t.label("", ROW_STACK_FONT, t.texto_suave)
	st.name = "Pilhas"
	st.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(st)
	_rows.append(r)
	_row_dots.append(dot)
	_row_names.append(nm)
	_row_stacks.append(st)
	return r


## The rows follow the inventory (order they came; colour, name, stacks).
func _refresh_rows() -> void:
	_list.visible = not _order.is_empty()  # D-161: an empty list takes no room on the HUD
	for i: int in _rows.size():
		var r: PanelContainer = _rows[i]
		if i >= _order.size():
			r.visible = false
			if r.has_meta(&"item_id"):
				r.remove_meta(&"item_id")
				r.remove_meta(&"rarity")
			continue
		var id: String = _order[i]
		var it: PassiveItemDef = _p.get_item(id)
		var n: int = int(_stacks[id])
		r.visible = true
		r.set_meta(&"item_id", id)
		r.set_meta(&"rarity", it.rarity)
		r.tooltip_text = TEXT_TIP % [it.name, _p.rarity_name(it.rarity), it.description]
		_row_dots[i].color = _p.rarity_color(it.rarity)
		_row_names[i].text = it.name
		_row_names[i].add_theme_color_override(&"font_color", _p.rarity_color(it.rarity))
		_row_stacks[i].text = TEXT_STACKS % n if n > 1 else ""


func _fit_roots() -> void:
	if _hud_root == null or not is_inside_tree():
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp == _fit_size or vp.x <= 0.0 or vp.y <= 0.0:
		return
	_fit_size = vp
	var s: float = minf(1.0, _fit_scale())
	(_hud_root.get_parent() as CanvasLayer).scale = Vector2(s, s)
	_hud_root.position = Vector2.ZERO
	_hud_root.size = vp / s
	var bottom: float = maxf(HUD_BOTTOM, HUD_BOTTOM_MIN_PX / s)
	_hud_col.offset_top = -bottom
	# D-161: never thinner than GOLD_MIN_SCREEN_PX on a tiny screen (its rect stays a real one).
	_gold_box.custom_minimum_size.y = GOLD_MIN_SCREEN_PX / s
	_hud_col.offset_bottom = -bottom
