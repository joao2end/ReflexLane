class_name KitingLeveling
extends Node
## D-158 phase 2: experience and level inside the Kiting match (res://data/nivel_partida.tres,
## LevelingParams). An enemy destroyed by the heroine drops one experience orb where it died
## (xp of its type; a boss xp_boss); she collects it within get_pickup_radius() and, inside the
## short magnet (get_magnet_radius()), the orb flies to her. Each threshold crossed is one level
## up: the match stops (clock, heroine, enemies, projectiles, collection) and a panel shows 3
## cards (new weapon, weapon upgrade, attribute tome; a heal fills in when there are fewer valid
## cards). Keys 1/2/3 (and the keypad) or a left click pick one, after a short real-time lock.
## The tomes velocidade/ataque/recarga are the D-157 upgrades: same PickupItem, same stack,
## same cap. A boss destroyed by her adds boss_extra_choices choices (its D-157 drop goes on).
## A phase restart keeps everything; a new match (a new mode) starts at level 1.
## D-002: the orbs are a node pool (node "XpOrbs", orb_max small nodes, D-163) built once; dropping
## and collecting only move and show/hide them, nothing is created or freed per frame.
## Contract: tests/CONTRATO_progressao_d158_f2.md.

signal leveled_up(level: int)
signal card_chosen(key: String)

const NODE_NAME: String = "Leveling"
const ORBS_NODE: String = "XpOrbs"
const LOG_CAT: String = "leveling"
## Seed of the card draw (mixed with the map seed).
const CARD_SEED: int = 158
## Kinds drawn by weight, in a fixed order (determinism).
const DRAW_KINDS: PackedStringArray = [LevelingParams.KIND_WEAPON, LevelingParams.KIND_WEAPON_UPGRADE,
	LevelingParams.KIND_TOME]
## A level threshold reached within this much counts (float sums).
const XP_EPS: float = 1.0e-6
## Orb drop: rings (m) searched around the death spot for walkable ground.
const SNAP_STEP: float = 0.25
const SNAP_MAX: float = 1.25
const SNAP_DIRS: int = 8
## Orb look: height over the ground, bob, spin, size and glow.
const ORB_HOVER: float = 0.45
const ORB_BOB: float = 0.08
const ORB_BOB_HZ: float = 1.1
const ORB_SPIN: float = 2.4
const ORB_RADIUS: float = 0.19
const ORB_EMISSION: float = 0.8
## D-163: metas on the root of each orb visual (drop_kind = drop_id = "xp").
const META_KIND: StringName = &"drop_kind"
const META_ID: StringName = &"drop_id"
const KIND_XP: String = "xp"
## HUD: experience bar (top left) and the card panel (over the HUD, under the pause menu).
const BAR_LAYER: int = 2
const PANEL_LAYER: int = 7
## The bar runs along the bottom edge, in the strip under the ability dock and the weapon panel
## (both 21 px up, D-137): side margin, bottom gap and height (px of the 1920x1080 base).
const BAR_SIDE: float = 21.0
const BAR_BOTTOM: float = 0.0
const BAR_HEIGHT: float = 20.0
const BAR_THICKNESS: float = 10.0
const BAR_FONT: int = 15
const BAR_SMALL_FONT: int = 14
const BAR_GAP: int = 10
## The bar never gets thinner than this on screen (px), however small the viewport.
const BAR_MIN_SCREEN_PX: float = 3.0
const CARD_SIZE: Vector2 = Vector2(330.0, 250.0)
const CARD_GAP: int = 30
const CARD_PAD: Vector2 = Vector2(22.0, 18.0)
const CARD_RADIUS: int = 18
const CARD_BORDER: int = 2
const CARD_NAME_FONT: int = 30
const CARD_KIND_FONT: int = 18
const CARD_DESC_FONT: int = 21
const KEY_FONT: int = 22
const KEY_SIZE: Vector2 = Vector2(38.0, 38.0)
const DOT_SIZE: Vector2 = Vector2(14.0, 14.0)
const TITLE_FONT: int = 44
const SUBTITLE_FONT: int = 21
const PANEL_GAP: int = 26
const DIM_ALPHA: float = 0.45
const LOCKED_ALPHA: float = 0.55
## Keys that pick card 1, 2, 3 (top row and keypad).
const CARD_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]
const CARD_PAD_KEYS: Array[Key] = [KEY_KP_1, KEY_KP_2, KEY_KP_3]
const ACTION_CLICK: StringName = &"select"
## Texts of the panel and the cards.
const TEXT_TITLE: String = "Nível %d!"
const TEXT_TITLE_BOSS: String = "Chefe derrotado!"
const TEXT_SUBTITLE: String = "Escolha 1 carta (teclas 1, 2, 3 ou clique)"
const TEXT_LEVEL: String = "Nv %d"
const TEXT_KIND: Dictionary = {"arma": "Arma nova", "melhoria_arma": "Melhoria de arma", "tomo": "Tomo",
	"cura": "Cura"}
const TEXT_WEAPON_DESC: String = "Entra no espaço 2 (tecla 2)"
const TEXT_UPGRADE_DESC: String = "+%d%% %s  ·  nv %d/%d"
const TEXT_TOME_DESC: String = "+%d%% → +%d%% %s"
const TEXT_HEAL_DESC: String = "Recupera %d%% da vida"
const TEXT_UPGRADE_NAME: String = "%s: %s"
const STAT_WORDS: Dictionary = {
	"dano": "de dano", "cadencia": "de cadência", "alcance": "de alcance",
	"move_speed": "de velocidade", "attack_speed": "de vel. de ataque", "cooldown_mult": "de recarga",
	"damage": "de dano", "max_hp": "de vida máxima", "pickup_radius": "de coleta", "xp_gain": "de experiência",
}

var _p: LevelingParams
var _mode: Node
var _player: Player
var _run: KitingRun
var _map: TerrainMap
var _fog: FogOfWar
var _arsenal: Arsenal
var _unlocked: Array = []
## D-158 phase 1: weapon slots of the player (the save's, or the scenario's "weapon_slots"):
## the weapon card only fits while the kit is below it.
var _slots: int = 1
var _auto_collect: bool = false
## D-158 phase 4: keys "category:id" the Seletor took out of the draw (KitingMode.set_selector_off).
var _selector_off: Array[String] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
# level state
var _level: int = 1
var _xp: float = 0.0
var _total: float = 0.0
var _pending: int = 0
var _open: bool = false
var _open_boss: bool = false
var _cards: Array = []
var _picks: Array = []
var _level_times: Array = []
## "weapon_id:stat" -> levels bought.
var _wlevels: Dictionary = {}
var _lock_left: float = 0.0
## Mode children frozen while the panel is up (child -> its process mode before).
var _frozen: Dictionary = {}
var _shown: bool = false
## D-161: multiplier of the experience of each kill (the full moon); invalid = 1.
var xp_mult_source: Callable
## D-161 (Poco Calmo): seconds left of the pull that brings every orb to her (-1 = none).
var _pull_left: float = -1.0
# orbs (pool)
var _orbs: Node3D
var _orb_nodes: Array[Node3D] = []
var _orb_pos: PackedVector3Array = PackedVector3Array()
var _orb_xp: PackedFloat32Array = PackedFloat32Array()
var _orb_seq: PackedInt64Array = PackedInt64Array()
var _orb_on: PackedByteArray = PackedByteArray()
var _orb_drawn: PackedByteArray = PackedByteArray()
var _orb_active: int = 0
var _seq: int = 0
var _time: float = 0.0
# HUD
var _bar_root: Control
var _bar: ProgressBar
var _bar_level: Label
var _bar_numbers: Label
var _shown_ratio: float = -1.0
var _shown_level: int = -1
var _panel: Control
var _title: Label
var _card_nodes: Array[PanelContainer] = []
var _card_boxes: Array[StyleBoxFlat] = []
var _card_names: Array[Label] = []
var _card_kinds: Array[Label] = []
var _card_descs: Array[Label] = []
var _card_dots: Array[StyleBoxFlat] = []
var _card_holder: Control
## Roots of the two HUD layers, laid out on the 1920x1080 base and scaled down to fit a smaller
## viewport (the layers' scale); the viewport size they were fitted to.
var _roots: Array[Control] = []
var _fit_size: Vector2 = Vector2.ZERO

static var _orb_material: StandardMaterial3D
static var _orb_mesh: SphereMesh


## Builds the leveling of the match under `mode` (node "Leveling", the orb pool "XpOrbs" and
## the HUD). `unlocked` = weapon ids the weapon card may offer; `auto_collect` (tests and the
## balance bot) adds the experience of a death at once, with no orb.
static func attach(mode: Node, params: LevelingParams, player: Player, run: KitingRun, map: TerrainMap,
		fog: FogOfWar, unlocked: Array, map_seed: int, auto_collect: bool = false, slots: int = 0) -> KitingLeveling:
	var l: KitingLeveling = KitingLeveling.new()
	l.name = NODE_NAME
	l._p = params
	l._mode = mode
	l._player = player
	l._run = run
	l._map = map
	l._fog = fog
	l._arsenal = Arsenal.get_default()
	l._unlocked = unlocked.duplicate()
	l._slots = mini(maxi(slots, 1), l._arsenal.max_weapons) if slots > 0 else l._arsenal.max_weapons
	l._auto_collect = auto_collect
	l._rng.seed = hash([CARD_SEED, map_seed])
	mode.add_child(l)
	l._build_orbs(mode)
	l._build_bar()
	l._build_panel()
	l._fit_roots()
	if run != null:
		run.ended.connect(l._on_run_ended)
	return l


## Every material the orbs show (for the mode's prewarm list).
static func shared_materials() -> Array:
	return [_material()]


# --- queries -------------------------------------------------------------------------------

func get_level() -> int:
	return _level


func get_xp() -> float:
	return _xp


func get_xp_to_next() -> float:
	return _p.xp_to_next(_level)


func get_total_xp() -> float:
	return _total


func get_pending_choices() -> int:
	return _pending


func is_choosing() -> bool:
	return _open


func get_cards() -> Array:
	return _cards.duplicate(true)


func get_picks() -> Array:
	return _picks.duplicate()


## Match clock (s) at each level up.
func get_level_times() -> Array:
	return _level_times.duplicate()


func get_lock_left() -> float:
	return maxf(_lock_left, 0.0) if _open else 0.0


func get_weapon_upgrade_level(weapon_id: String, stat: String) -> int:
	return int(_wlevels.get("%s:%s" % [weapon_id, stat], 0))


func get_pickup_radius() -> float:
	return _p.orb_pickup_radius


func get_magnet_radius() -> float:
	var b: float = _player.get_upgrade_stat_bonus(PickupItem.STAT_PICKUP_RADIUS) if _player != null else 0.0
	var item: float = _player.get_item_bonus(LootParams.STAT_PICKUP) if _player != null else 0.0  # D-158 f3
	return _p.orb_magnet_radius * (1.0 + b) * (1.0 + item)


## Orbs on the floor, oldest first: {pos: Vector3 (on the ground), xp: float}.
func get_orbs() -> Array:
	var idx: Array = []
	for i: int in _orb_on.size():
		if _orb_on[i] == 1:
			idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return _orb_seq[a] < _orb_seq[b])
	var out: Array = []
	for i: int in idx:
		out.append({"pos": _orb_pos[i], "xp": float(_orb_xp[i])})
	return out


func get_orbs_node() -> Node3D:
	return _orbs


## D-163: the visual of the `i`-th orb of get_orbs() (null when there is no such orb).
func get_orb_visual(i: int) -> Node3D:
	var idx: Array = []
	for k: int in _orb_on.size():
		if _orb_on[k] == 1:
			idx.append(k)
	if i < 0 or i >= idx.size():
		return null
	idx.sort_custom(func(a: int, b: int) -> bool: return _orb_seq[a] < _orb_seq[b])
	return _orb_nodes[int(idx[i])]


func get_bar() -> Control:
	return _bar_root


func get_panel() -> Control:
	return _panel


## Key of a card: arma:<id>, melhoria_arma:<arma>:<stat>, tomo:<id>, cura.
static func key_of(card: Dictionary) -> String:
	var kind: String = str(card.get("kind", ""))
	match kind:
		LevelingParams.KIND_WEAPON_UPGRADE:
			return "%s:%s:%s" % [kind, card.get("id", ""), card.get("stat", "")]
		LevelingParams.KIND_HEAL:
			return LevelingParams.KIND_HEAL
	return "%s:%s" % [kind, card.get("id", "")]


# --- experience ----------------------------------------------------------------------------

## Adds `amount` x (1 + experiencia tome); each threshold crossed is one level up (one choice).
func add_xp(amount: float) -> void:
	if amount <= 0.0:
		return
	var gain: float = amount * (1.0 + _player.get_upgrade_stat_bonus(PickupItem.STAT_XP_GAIN)) 		* (1.0 + _player.get_item_bonus(LootParams.STAT_XP))  # D-158 phase 3: the compass
	_total += gain
	_xp += gain
	var ups: int = 0
	while _level < _p.max_level and _xp + XP_EPS >= _p.xp_to_next(_level):
		_xp = maxf(_xp - _p.xp_to_next(_level), 0.0)
		_level += 1
		_pending += 1
		ups += 1
		_level_times.append(_run.clock.elapsed if _run != null else 0.0)
		Log.event(LOG_CAT, "level_up", {"level": _level})
		leveled_up.emit(_level)
	if ups > 0:
		_open_next(false)


## D-161: `n` free choices (a card panel, like the boss's), opened now.
func grant_choices(n: int) -> void:
	if n <= 0:
		return
	_pending += n
	Log.event(LOG_CAT, "choices_granted", {"n": n})
	_open_next(false)


## D-161 (Poco Calmo): every orb on the map flies to her and is collected within `seconds`.
func pull_orbs(seconds: float) -> void:
	_pull_left = maxf(seconds, 0.05)


## Drops one orb of `amount` at (x, z) (walkable spot nearby, on the ground). With orb_max orbs
## on the floor the value adds to the oldest one (nothing is lost).
func drop_xp(x: float, z: float, amount: float) -> bool:
	if amount <= 0.0 or _orb_on.is_empty():
		return false
	var q: Vector3 = _snap(x, z)
	var i: int = -1
	if _orb_active >= _orb_on.size():
		i = _oldest_orb()
		_orb_xp[i] += amount
	else:
		for k: int in _orb_on.size():
			if _orb_on[k] == 0:
				i = k
				break
		_orb_on[i] = 1
		_orb_pos[i] = q
		_orb_xp[i] = amount
		_seq += 1
		_orb_seq[i] = _seq
		_orb_active += 1
	Log.event(LOG_CAT, "xp_dropped", {"x": q.x, "z": q.z, "xp": amount})
	return true


## Called by the mode when a regular enemy dies (only her kills give experience).
func on_enemy_died(e: Node3D, by_player: bool) -> void:
	if not by_player or e == null:
		return
	_give(e, _p.xp_of(str(e.get(&"enemy_type"))))


## Called by the mode when a boss dies: its orb (xp_boss) and boss_extra_choices more choices.
func on_boss_died(e: Node3D, by_player: bool) -> void:
	if not by_player or e == null:
		return
	_give(e, _p.xp_boss)
	if _p.boss_reward == LevelingParams.BOSS_REWARD_CHOICE and _p.boss_extra_choices > 0:
		_pending += _p.boss_extra_choices
		_open_next(true)


func _give(e: Node3D, amount: float) -> void:
	if xp_mult_source.is_valid():
		amount *= float(xp_mult_source.call())  # D-161: the full moon
	if _auto_collect:
		add_xp(amount)
		Log.event(LOG_CAT, "xp_collected", {"xp": amount, "total": _total})
	else:
		var at: Vector3 = e.global_position
		drop_xp(at.x, at.z, amount)


func _oldest_orb() -> int:
	var best: int = 0
	var seq: int = 0x7fffffffffffffff
	for i: int in _orb_on.size():
		if _orb_on[i] == 1 and _orb_seq[i] < seq:
			seq = _orb_seq[i]
			best = i
	return best


func _collect(i: int) -> void:
	var amount: float = _orb_xp[i]
	_orb_on[i] = 0
	_orb_xp[i] = 0.0
	_orb_active -= 1
	add_xp(amount)
	Log.event(LOG_CAT, "xp_collected", {"xp": amount, "total": _total})


## Walkable ground near (x, z) (rings up to SNAP_MAX), on the relief.
func _snap(x: float, z: float) -> Vector3:
	if _map == null:
		return Vector3(x, 0.0, z)
	var r: float = 0.0
	while r <= SNAP_MAX + 0.001:
		var dirs: int = 1 if r == 0.0 else SNAP_DIRS
		for k: int in dirs:
			var a: float = TAU * float(k) / float(dirs)
			var cx: float = x + cos(a) * r
			var cz: float = z + sin(a) * r
			if _map.is_walkable(cx, cz):
				return Vector3(cx, _map.get_ground_height(cx, cz), cz)
		r += SNAP_STEP
	return Vector3(x, _map.get_ground_height(x, z), z)


# --- per frame -----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _pull_left >= 0.0 and _player != null:
		_tick_pull(delta)
	if _orb_active == 0 or _open or _player == null or _player.is_frozen():
		return
	if _run != null and not _run.is_running():
		return
	var hero: Vector3 = _player.global_position
	var pick: float = get_pickup_radius()
	var mag: float = get_magnet_radius()
	var step: float = _p.orb_magnet_speed * delta
	for i: int in _orb_on.size():
		if _orb_on[i] == 0:
			continue
		var q: Vector3 = _orb_pos[i]
		var dx: float = hero.x - q.x
		var dz: float = hero.z - q.z
		var d: float = sqrt(dx * dx + dz * dz)
		if d <= pick:
			_collect(i)
			if _open:
				return
			continue
		if d > mag:
			continue
		var move: float = minf(step, d)
		q.x += dx / d * move
		q.z += dz / d * move
		q.y = _map.get_ground_height(q.x, q.z) if _map != null else q.y
		_orb_pos[i] = q
		if d - move <= pick:
			_collect(i)
			if _open:
				return


## D-161: the pulled orbs close the distance to her evenly over what is left of the pull; at the end
## the rest is collected.
func _tick_pull(delta: float) -> void:
	if _run != null and not _run.is_running():
		return
	var hero: Vector3 = _player.global_position
	var f: float = clampf(delta / maxf(_pull_left, 1.0e-4), 0.0, 1.0)
	_pull_left -= delta
	for i: int in _orb_on.size():
		if _orb_on[i] == 0:
			continue
		if _pull_left <= 0.0:
			_collect(i)
			continue
		var q: Vector3 = _orb_pos[i]
		q.x += (hero.x - q.x) * f
		q.z += (hero.z - q.z) * f
		q.y = _map.get_ground_height(q.x, q.z) if _map != null else q.y
		_orb_pos[i] = q
	if _pull_left <= 0.0:
		_pull_left = -1.0


func _process(delta: float) -> void:
	_time += delta
	_fit_roots()
	if _open and _lock_left > 0.0:
		_lock_left = maxf(_lock_left - delta, 0.0)
		if _lock_left <= 0.0:
			_card_holder.modulate.a = 1.0
	_update_orbs()
	_update_bar()


## The orbs on the floor and in sight are shown, bob and spin; the rest are hidden.
func _update_orbs() -> void:
	if _orb_nodes.is_empty():
		return
	var bob_w: float = TAU * ORB_BOB_HZ
	for i: int in _orb_on.size():
		var on: bool = _orb_on[i] == 1
		if on:
			var q: Vector3 = _orb_pos[i]
			on = _fog == null or _fog.is_point_visible(q.x, q.z)
		var n: Node3D = _orb_nodes[i]
		if not on:
			if _orb_drawn[i] == 1:
				_orb_drawn[i] = 0
				n.visible = false
			continue
		if _orb_drawn[i] == 0:
			_orb_drawn[i] = 1
			n.visible = true
		var p: Vector3 = _orb_pos[i]
		var phase: float = float(i) * 0.9
		p.y += ORB_HOVER + sin(_time * bob_w + phase) * ORB_BOB
		n.transform = Transform3D(Basis(Vector3.UP, _time * ORB_SPIN + phase), p)


func _update_bar() -> void:
	if _bar == null:
		return
	var need: float = get_xp_to_next()
	var ratio: float = clampf(_xp / need, 0.0, 1.0) if need > 0.0 else 0.0
	if not is_equal_approx(ratio, _shown_ratio):
		_shown_ratio = ratio
		_bar.value = ratio
		_bar_numbers.text = "%d/%d" % [floori(_xp), roundi(need)]
	if _level != _shown_level:
		_shown_level = _level
		_bar_level.text = TEXT_LEVEL % _level
		_bar_numbers.text = "%d/%d" % [floori(_xp), roundi(need)]


# --- choice --------------------------------------------------------------------------------

## Opens the next pending choice (new cards, new lock) unless one is open.
func _open_next(boss: bool) -> void:
	if _open or _pending <= 0:
		return
	_cards = _draw_cards()
	_open = true
	_open_boss = boss
	_lock_left = _p.choice_lock_seconds
	var keys: Array = []
	for c: Dictionary in _cards:
		keys.append(key_of(c))
	Log.event(LOG_CAT, "choice_open", {"cards": keys, "boss": boss})
	_fill_panel()
	_set_shown(_run == null or _run.is_running())


## Picks card `i` (robot/test API: ignores the lock); applies it, opens the next pending choice
## or resumes the match. False when no panel is open or `i` is out of range.
func choose_card(i: int) -> bool:
	if not _open or i < 0 or i >= _cards.size():
		return false
	var card: Dictionary = _cards[i]
	apply_card(card)
	var key: String = key_of(card)
	_picks.append(key)
	_pending = maxi(_pending - 1, 0)
	_open = false
	_cards = []
	Log.event(LOG_CAT, "card_chosen", {"key": key})
	card_chosen.emit(key)
	if _pending > 0:
		_open_next(false)
	if not _open:
		_set_shown(false)
	return true


## D-158 phase 4: the Seletor's off list of this match (the save's, or the scenario's
## "selector_off"); cards in it are never valid nor drawn.
func set_selector_off(keys: Array) -> void:
	_selector_off.clear()
	for k: Variant in keys:
		if not _selector_off.has(str(k)):
			_selector_off.append(str(k))


func get_selector_off() -> Array:
	return Array(_selector_off)


## False only for a card whose "category:id" is turned off (cura and melhoria_arma: always true).
## Phase 3 hook: the item draw asks this with kind "item".
func is_card_allowed(card: Dictionary) -> bool:
	if _selector_off.is_empty():
		return true
	var sel: SelectorParams = SelectorParams.get_default()
	var cat: String = sel.card_category(str(card.get("kind", ""))) if sel != null else ""
	return cat == "" or not _selector_off.has(sel.key(cat, str(card.get("id", ""))))


func is_card_valid(card: Dictionary) -> bool:
	if not is_card_allowed(card):
		return false
	var kind: String = str(card.get("kind", ""))
	var id: String = str(card.get("id", ""))
	match kind:
		LevelingParams.KIND_WEAPON:
			var kit: Array = _player.get_weapon_ids()
			return (_unlocked.has(id) and not kit.has(id) and kit.size() < _slots
					and _arsenal.get_weapon(id) != null)
		LevelingParams.KIND_WEAPON_UPGRADE:
			var up: Dictionary = _p.weapon_upgrade(str(card.get("stat", "")))
			if up.is_empty() or not _player.get_weapon_ids().has(id):
				return false
			return get_weapon_upgrade_level(id, str(up["stat"])) < int(up.get("max_level", 0))
		LevelingParams.KIND_TOME:
			var t: PickupItem = _p.get_tome(id)
			return t != null and _player.get_upgrade_bonus(id) < t.stack_cap - XP_EPS
		LevelingParams.KIND_HEAL:
			return true
	return false


## Applies a valid card (no choice spent); false and nothing changes when it is invalid.
func apply_card(card: Dictionary) -> bool:
	if not is_card_valid(card):
		return false
	var id: String = str(card.get("id", ""))
	match str(card.get("kind", "")):
		LevelingParams.KIND_WEAPON:
			_player.add_weapon(_arsenal.get_weapon(id), _slots)
		LevelingParams.KIND_WEAPON_UPGRADE:
			var stat: String = str(card.get("stat", ""))
			var up: Dictionary = _p.weapon_upgrade(stat)
			var lv: int = get_weapon_upgrade_level(id, stat) + 1
			_wlevels["%s:%s" % [id, stat]] = lv
			_player.set_weapon_card_mult(id, stat, 1.0 + float(up.get("per_level", 0.0)) * float(lv))
		LevelingParams.KIND_TOME:
			_player.add_upgrade(_p.get_tome(id))
		LevelingParams.KIND_HEAL:
			_player.hp = minf(_player.hp + _p.fallback_heal_frac * _player.max_hp, _player.max_hp)
	return true


## cards_per_level distinct valid cards: kind by card_weights, uniform inside the kind (own
## seeded RNG); a heal fills in when valid cards run out.
func _draw_cards() -> Array:
	var pools: Dictionary = {}
	for kind: String in DRAW_KINDS:
		pools[kind] = []
	for id: Variant in _unlocked:
		_offer(pools, {"kind": LevelingParams.KIND_WEAPON, "id": str(id)})
	for id: Variant in _player.get_weapon_ids():
		for up: Dictionary in _p.weapon_upgrades:
			_offer(pools, {"kind": LevelingParams.KIND_WEAPON_UPGRADE, "id": str(id), "stat": str(up.get("stat", ""))})
	for id: String in _p.tome_ids():
		_offer(pools, {"kind": LevelingParams.KIND_TOME, "id": id})
	var out: Array = []
	while out.size() < _p.cards_per_level:
		var total: float = 0.0
		for kind: String in DRAW_KINDS:
			if not (pools[kind] as Array).is_empty():
				total += maxf(float(_p.card_weights.get(kind, 0.0)), 0.0)
		if total <= 0.0:
			break
		var r: float = _rng.randf() * total
		var pick_kind: String = ""
		for kind: String in DRAW_KINDS:
			if (pools[kind] as Array).is_empty():
				continue
			var w: float = maxf(float(_p.card_weights.get(kind, 0.0)), 0.0)
			pick_kind = kind
			if r < w:
				break
			r -= w
		var list: Array = pools[pick_kind] as Array
		var j: int = _rng.randi_range(0, list.size() - 1)
		out.append(list[j])
		list.remove_at(j)
	if out.size() < _p.cards_per_level:
		out.append(_describe({"kind": LevelingParams.KIND_HEAL, "id": LevelingParams.KIND_HEAL}))
	return out


func _offer(pools: Dictionary, card: Dictionary) -> void:
	if is_card_valid(card):
		(pools[str(card["kind"])] as Array).append(_describe(card))


## Fills name, level and the short description of a card.
func _describe(card: Dictionary) -> Dictionary:
	var id: String = str(card.get("id", ""))
	match str(card["kind"]):
		LevelingParams.KIND_WEAPON:
			card["name"] = _arsenal.item_name(id)
			card["desc"] = TEXT_WEAPON_DESC
		LevelingParams.KIND_WEAPON_UPGRADE:
			var stat: String = str(card["stat"])
			var up: Dictionary = _p.weapon_upgrade(stat)
			var lv: int = get_weapon_upgrade_level(id, stat) + 1
			card["level"] = lv
			card["name"] = TEXT_UPGRADE_NAME % [_arsenal.item_name(id), str(up.get("name", stat))]
			card["desc"] = TEXT_UPGRADE_DESC % [roundi(float(up.get("per_level", 0.0)) * 100.0),
				str(STAT_WORDS.get(stat, "")), lv, int(up.get("max_level", 0))]
		LevelingParams.KIND_TOME:
			var t: PickupItem = _p.get_tome(id)
			var n: int = _player.get_upgrade_stacks(id)
			card["level"] = n + 1
			card["name"] = t.name
			card["desc"] = TEXT_TOME_DESC % [roundi(t.bonus_for(n) * 100.0), roundi(t.bonus_for(n + 1) * 100.0),
				str(STAT_WORDS.get(t.buff_stat, ""))]
		LevelingParams.KIND_HEAL:
			card["name"] = _p.heal_name
			card["desc"] = TEXT_HEAL_DESC % roundi(_p.fallback_heal_frac * 100.0)
	return card


## Panel up: the match children stop (like the D-102 pause; HUD layers keep drawing); down: back.
func _set_shown(on: bool) -> void:
	if on == _shown:
		return
	_shown = on
	if _panel != null:
		_panel.visible = on
	if on:
		if _mode == null or not _mode.can_process():
			return  # a hand-stepped simulation: nothing to freeze or draw
		for c: Node in _mode.get_children():
			if c == self or c is CanvasLayer:
				continue
			_frozen[c] = c.process_mode
			c.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		for c: Variant in _frozen:
			if is_instance_valid(c):
				(c as Node).process_mode = _frozen[c] as Node.ProcessMode
		_frozen.clear()


## The match is over: the panel goes away (a pending choice can still be taken by the API).
func _on_run_ended(_state: String) -> void:
	_set_shown(false)


# --- input ---------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _open or not _shown:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		if mb.pressed and event.is_action_pressed(ACTION_CLICK):
			var c: int = _card_at(mb.position)
			if c >= 0:
				get_viewport().set_input_as_handled()
				if _lock_left <= 0.0 and c < _cards.size():
					choose_card(c)
		return
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var i: int = _card_key(k)
	if i < 0:
		return
	get_viewport().set_input_as_handled()
	if _lock_left <= 0.0 and i < _cards.size():
		choose_card(i)


static func _card_key(k: InputEventKey) -> int:
	for i: int in CARD_KEYS.size():
		if k.keycode == CARD_KEYS[i] or k.physical_keycode == CARD_KEYS[i]:
			return i
		if k.keycode == CARD_PAD_KEYS[i] or k.physical_keycode == CARD_PAD_KEYS[i]:
			return i
	return -1


## Index of the visible card under the screen point `at` (-1 = none).
func _card_at(at: Vector2) -> int:
	for i: int in _card_nodes.size():
		var c: Control = _card_nodes[i]
		if not c.is_visible_in_tree():
			continue
		var xf: Transform2D = c.get_global_transform_with_canvas()
		if Rect2(xf * Vector2.ZERO, c.size * xf.get_scale()).has_point(at):
			return i
	return -1


func _on_card_hover(i: int, on: bool) -> void:
	var t: HudTheme = HudTheme.get_default()
	_card_boxes[i].border_color = t.texto if on else HudTheme.with_alpha(t.contorno, 0.9)


# --- build ---------------------------------------------------------------------------------

func _build_orbs(mode: Node) -> void:
	var n: int = maxi(_p.orb_max, 1)
	_orb_pos.resize(n)
	_orb_xp.resize(n)
	_orb_seq.resize(n)
	_orb_on.resize(n)
	_orb_drawn.resize(n)
	_orbs = Node3D.new()
	_orbs.name = ORBS_NODE
	for i: int in n:
		# D-163: one small node per slot, so each orb on the floor is its own visual (meta drop_kind).
		var root: Node3D = Node3D.new()
		root.name = "Orb%d" % i
		root.visible = false
		root.set_meta(META_KIND, KIND_XP)
		root.set_meta(META_ID, KIND_XP)
		var gem: MeshInstance3D = MeshInstance3D.new()
		gem.name = "Gema"
		gem.mesh = _mesh()
		gem.material_override = _material()
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gem)
		_orbs.add_child(root)
		_orb_nodes.append(root)
	mode.add_child(_orbs)


static func _material() -> StandardMaterial3D:
	if _orb_material == null:
		var c: Color = LevelingParams.get_default().orb_color  # D-163 (was the HUD accent)
		_orb_material = StandardMaterial3D.new()
		_orb_material.albedo_color = c
		_orb_material.emission_enabled = true
		_orb_material.emission = c
		_orb_material.emission_energy_multiplier = ORB_EMISSION
		_orb_material.roughness = 0.35
	return _orb_material


## Low-poly gem (an octahedron-like sphere).
static func _mesh() -> SphereMesh:
	if _orb_mesh == null:
		_orb_mesh = SphereMesh.new()
		_orb_mesh.radius = ORB_RADIUS
		_orb_mesh.height = ORB_RADIUS * 2.6
		_orb_mesh.radial_segments = 6
		_orb_mesh.rings = 2
	return _orb_mesh


## A layer whose root is laid out on the base resolution (project viewport size) and scaled
## down when the viewport is smaller (never up).
func _make_root(layer_name: String, layer_index: int) -> Control:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = layer_name
	layer.layer = layer_index
	add_child(layer)
	var root: Control = Control.new()
	root.name = "Raiz"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_roots.append(root)
	_fit_size = Vector2.ZERO
	return root


func _fit_roots() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
	if vp == _fit_size or vp.x <= 0.0 or vp.y <= 0.0:
		return
	_fit_size = vp
	var base: Vector2 = Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1920)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 1080)))
	var s: float = minf(1.0, minf(vp.x / base.x, vp.y / base.y))
	for root: Control in _roots:
		(root.get_parent() as CanvasLayer).scale = Vector2(s, s)
		root.position = Vector2.ZERO
		root.size = vp / s
	if _bar_root != null:
		_bar_root.offset_top = -BAR_BOTTOM - maxf(BAR_HEIGHT, BAR_MIN_SCREEN_PX / s)


## Bottom edge (under the dock): "Nv n", the bar (leaf green on the shadow track), xp / next.
func _build_bar() -> void:
	var t: HudTheme = HudTheme.get_default()
	var root: Control = _make_root("NivelHud", BAR_LAYER)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "XpBar"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", BAR_GAP)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_left = BAR_SIDE
	row.offset_right = -BAR_SIDE
	row.offset_bottom = -BAR_BOTTOM
	row.offset_top = -BAR_BOTTOM - BAR_HEIGHT
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(row)
	var panel: Control = row
	_bar_level = t.label(TEXT_LEVEL % 1, BAR_FONT)
	_bar_level.name = "Nivel"
	_bar_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_bar_level)
	_bar = ProgressBar.new()
	_bar.name = "Experiencia"
	_bar.show_percentage = false
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.value = 0.0
	_bar.custom_minimum_size = Vector2(0.0, BAR_THICKNESS)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var radius: int = roundi(BAR_THICKNESS * 0.5)
	_bar.add_theme_stylebox_override(&"background", t.flat_box(HudTheme.with_alpha(t.sombra, t.sombra_alpha), radius))
	_bar.add_theme_stylebox_override(&"fill", t.flat_box(t.destaque, radius))
	row.add_child(_bar)
	_bar_numbers = t.label("", BAR_SMALL_FONT, t.texto_suave)
	_bar_numbers.name = "Numeros"
	_bar_numbers.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_bar_numbers)
	_bar_root = panel
	_update_bar()


## Full screen: a moss dim, the title and the 3 cards in a row (meta card_index).
func _build_panel() -> void:
	var t: HudTheme = HudTheme.get_default()
	var root: Control = _make_root("NivelEscolha", PANEL_LAYER)
	_panel = Control.new()
	_panel.name = "LevelUpPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	root.add_child(_panel)
	var dim: ColorRect = ColorRect.new()
	dim.name = "Fundo"
	dim.color = HudTheme.with_alpha(t.painel, DIM_ALPHA)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", PANEL_GAP)
	center.add_child(col)
	var head: VBoxContainer = VBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_title = t.label("", TITLE_FONT)
	_title.name = "Titulo"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_title)
	var sub: Label = t.label(TEXT_SUBTITLE, SUBTITLE_FONT, t.texto_suave)
	sub.name = "Dica"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(sub)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Cartas"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", CARD_GAP)
	col.add_child(row)
	_card_holder = row
	for i: int in maxi(_p.cards_per_level, 1):
		row.add_child(_build_card(t, i))


func _build_card(t: HudTheme, i: int) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.name = "Carta%d" % (i + 1)
	card.set_meta(&"card_index", i)
	card.custom_minimum_size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var box: StyleBoxFlat = t.box(HudTheme.with_alpha(t.slot, t.slot_alpha), CARD_RADIUS,
		HudTheme.with_alpha(t.contorno, 0.9), CARD_BORDER, CARD_PAD)
	card.add_theme_stylebox_override(&"panel", box)
	card.mouse_entered.connect(_on_card_hover.bind(i, true))
	card.mouse_exited.connect(_on_card_hover.bind(i, false))
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", 10)
	card.add_child(col)
	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override(&"separation", 10)
	col.add_child(top)
	var key: PanelContainer = PanelContainer.new()
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.custom_minimum_size = KEY_SIZE
	key.add_theme_stylebox_override(&"panel", t.box(HudTheme.with_alpha(t.painel, t.painel_alpha), 10, t.texto, 2,
		Vector2(6.0, 2.0)))
	var kl: Label = t.label(str(i + 1), KEY_FONT)
	kl.name = "Tecla"
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.add_child(kl)
	top.add_child(key)
	var dot: Panel = Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.custom_minimum_size = DOT_SIZE
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dot_box: StyleBoxFlat = t.flat_box(t.destaque, roundi(DOT_SIZE.y * 0.5))
	dot.add_theme_stylebox_override(&"panel", dot_box)
	top.add_child(dot)
	var kind: Label = t.label("", CARD_KIND_FONT, t.texto_suave)
	kind.name = "Tipo"
	kind.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(kind)
	var nm: Label = t.label("", CARD_NAME_FONT)
	nm.name = "Nome"
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(CARD_SIZE.x - CARD_PAD.x * 2.0, 0.0)
	col.add_child(nm)
	var desc: Label = t.label("", CARD_DESC_FONT, t.texto_suave)
	desc.name = "Descricao"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(CARD_SIZE.x - CARD_PAD.x * 2.0, 0.0)
	col.add_child(desc)
	_card_nodes.append(card)
	_card_boxes.append(box)
	_card_names.append(nm)
	_card_kinds.append(kind)
	_card_descs.append(desc)
	_card_dots.append(dot_box)
	return card


func _fill_panel() -> void:
	if _panel == null:
		return
	var t: HudTheme = HudTheme.get_default()
	_title.text = TEXT_TITLE_BOSS if _open_boss else TEXT_TITLE % _level
	_card_holder.modulate.a = LOCKED_ALPHA if _lock_left > 0.0 else 1.0
	for i: int in _card_nodes.size():
		var has: bool = i < _cards.size()
		_card_nodes[i].visible = has
		if not has:
			continue
		var c: Dictionary = _cards[i]
		var kind: String = str(c.get("kind", ""))
		_card_names[i].text = str(c.get("name", ""))
		_card_kinds[i].text = str(TEXT_KIND.get(kind, ""))
		_card_descs[i].text = str(c.get("desc", ""))
		_card_dots[i].bg_color = _card_color(t, c)
		_card_boxes[i].border_color = HudTheme.with_alpha(t.contorno, 0.9)


## Small dot of the card: the tome's colour (the same dot as its UpgradeStacks row), the earth
## tone for weapon cards, leaf green for the heal.
func _card_color(t: HudTheme, c: Dictionary) -> Color:
	match str(c.get("kind", "")):
		LevelingParams.KIND_TOME:
			var tome: PickupItem = _p.get_tome(str(c.get("id", "")))
			return tome.color if tome != null else t.destaque
		LevelingParams.KIND_WEAPON, LevelingParams.KIND_WEAPON_UPGRADE:
			return t.contorno
	return t.destaque
