class_name KitingEvents
extends Node
## D-161: events of the Kiting match (node "MapEvents", child of the mode; res://data/eventos.tres,
## MapEventsParams), Megabonk only as a mechanic reference (D-013). Each match draws 4-6 map events
## by the map seed (draw_match), placed on walkable ground far from the start and from each other,
## reachable on foot; each one has its model (assets realistas, sem neon) and a marker in the world.
## Interactive events start with the interact key (G, D-158 phase 3) within activate_radius; the
## circle by standing inside its ring. The full moon is drawn apart and holds on the first night of
## the match (double experience, enemies more hidden in the shade, D-141).
## The enemies called by events (circle, challenge) are pooled at load (D-002), carry the meta
## "evento" and do not hold the phase; a phase restart takes them off the field.
## Robot (events_auto): event i starts by itself at auto_first_s + i x auto_gap_s of the match
## clock, without walking; the merchant waits for the night (and the queue with it).
## Contract: tests/CONTRATO_eventos_d161.md.

signal event_activated(index: int, kind: String)
signal event_completed(index: int, kind: String, reward: String)
signal event_failed(index: int, kind: String)

const NODE_NAME: String = "MapEvents"
const LOG_CAT: String = "event"
const ENEMY_META: StringName = &"evento"
const ALERT_NODE: String = "EventAlert"
const PANEL_NODE: String = "MerchantPanel"

const K_CIRCLE: String = "circulo_mare"
const K_ALTAR: String = "altar_cobica"
const K_WELL: String = "poco_calmo"
const K_STATUE: String = "estatua_antiga"
const K_SEAL: String = "selo_chefe"
const K_CHALLENGE: String = "desafio_formacao"
const K_MERCHANT: String = "mercador_nevoa"

const S_HIDDEN: String = "oculto"
const S_AVAILABLE: String = "disponivel"
const S_ACTIVE: String = "ativo"
const S_DONE: String = "concluido"
const S_FAILED: String = "falhou"

## Seeds (mixed with the map seed): places, golden circles of a forced list, merchant offers,
## challenge formation.
const PLACE_SEED: int = 1611
const GOLDEN_SEED: int = 1612
const OFFER_SEED: int = 1613
const CHALLENGE_SEED: int = 1614
## Placement: random tries per event, then a relaxed pass; forced positions snap within this.
const PLACE_TRIES: int = 700
const FORCED_SNAP_M: float = 6.0
const SNAP_STEP: float = 0.5
const RING_POINTS: int = 8
## Ground height tolerance of a place and reach slack of the path check (m).
const PATH_SLACK: float = 1.5
const GROUND_EPS: float = 1.0e-4
## Marker: label height over the ground, size, ground ring.
const LABEL_HEIGHT: float = 4.2
const LABEL_FONT: int = 44
const LABEL_PIXEL: float = 0.012
const LABEL_RANGE: float = 48.0
const RING_ALPHA: float = 0.32
const RING_WIDTH: float = 0.12
const RING_DEFAULT_R: float = 2.6
## Event models (not the circle, whose ring is its radius) are shown this much bigger.
const MODEL_SCALE: float = 1.35
## HUD.
const HUD_LAYER: int = 3
## Alert: bottom left, right of the weapon panel (HudArma) and left of the ability dock, just over
## the experience bar (1080p base px).
const ALERT_LEFT: float = 302.0
const ALERT_BOTTOM: float = 70.0
const ALERT_TITLE_FONT: int = 26
const ALERT_HINT_FONT: int = 19
const ALERT_PAD: Vector2 = Vector2(18.0, 10.0)
const PANEL_RIGHT: float = 24.0
## Merchant panel top (1080p base px): under the D-166 minimap of the top-right corner.
const PANEL_TOP: float = 304.0
const PANEL_CARD_W: float = 210.0
const BASE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
## Texts.
const TEXT_START: String = "%d eventos no mapa"
const TEXT_START_ONE: String = "1 evento no mapa"
const TEXT_START_HINT: String = "Procure as marcas no mundo"
const TEXT_ACTIVATE: String = "[%s] Ativar"
const TEXT_TRADE: String = "[%s] Negociar"
const TEXT_GO_INSIDE: String = "Fique dentro do anel"
const TEXT_CHARGING: String = "%.1f / %.0f s"
const TEXT_GOLDEN: String = "%s Dourado"
const TEXT_CHALLENGE: String = "Vença sem levar dano: %d s"
const TEXT_MERCHANT_IN: String = "Apareceu com a noite"
const TEXT_MOON_HINT: String = "XP dobrada; inimigos na sombra"
const TEXT_COME_NEAR: String = "Chegue perto para ativar"
const TEXT_PRICE: String = "%d de ouro"
const TEXT_SOLD: String = "Vendido"
const TEXT_BUY: String = "Clique para comprar"
const ACTION_INTERACT: StringName = &"interact"
const ACTION_CLICK: StringName = &"select"

var _p: MapEventsParams
var _mode: Node
var _player: Player
var _run: KitingRun
var _map: TerrainMap
var _leveling: KitingLeveling
var _loot: KitingLoot
var _clock: DayNightClock
var _submode: String = ""
var _passive: bool = false
var _start: Vector3 = Vector3.ZERO
var _map_seed: int = 0
## One record per map event: {index, kind, def, pos, golden, state, node, marker, progress,
## summoned, enemies (Array[KitingEnemy]), offers}.
var _events: Array[Dictionary] = []
var _full_moon: bool = false
var _moon_logged: bool = false
var _moon_first_night: Vector2 = Vector2(-1.0, -1.0)
var _enemy_bonus: float = 0.0
var _seal_index: int = -1
var _challenge_index: int = -1
var _challenge_left: float = -1.0
var _challenge_formation: KitingFormation
var _challenge_dead: int = 0
## Overrides of the scenario (-1 = the data).
var _circle_seconds: float = -1.0
var _circle_golden: float = -1.0
var _circle_units: int = -1
var _challenge_seconds: float = -1.0
## Robot.
var _auto: bool = false
var _auto_first: float = 40.0
var _auto_gap: float = 40.0
var _auto_next: int = 0
var _auto_merchant: int = -1
var _used: Array = []
var _used_times: Array = []
# HUD
var _alert: PanelContainer
var _alert_title: Label
var _alert_hint: Label
var _timed_left: float = 0.0
var _timed_title: String = ""
var _timed_hint: String = ""
var _hud_root: Control
var _panel: PanelContainer
var _panel_for: int = -1
var _cards: Array[PanelContainer] = []
var _card_names: Array[Label] = []
var _card_rarity: Array[Label] = []
var _card_price: Array[Label] = []
var _key_text: String = "G"
var _fit_size: Vector2 = Vector2.ZERO

static var _ring_mats: Dictionary = {}


## Builds the events of the match under `mode`. `cfg`: auto, auto_first_s, auto_gap_s, kinds
## (Array or null), positions (Array or null), full_moon (bool or null), circle_seconds,
## circle_golden_chance, circle_summon_units, challenge_seconds.
static func attach(mode: Node, params: MapEventsParams, player: Player, run: KitingRun, map: TerrainMap,
		leveling: KitingLeveling, loot: KitingLoot, clock: DayNightClock, map_seed: int, submode: String,
		passive: bool, cfg: Dictionary) -> KitingEvents:
	var ev: KitingEvents = KitingEvents.new()
	ev.name = NODE_NAME
	ev._p = params
	ev._mode = mode
	ev._player = player
	ev._run = run
	ev._map = map
	ev._leveling = leveling
	ev._loot = loot
	ev._clock = clock
	ev._map_seed = map_seed
	ev._submode = submode
	ev._passive = passive
	ev._start = player.position
	ev._auto = bool(cfg.get("auto", false))
	ev._auto_first = _num(cfg, "auto_first_s", params.auto_first_s)
	ev._auto_gap = _num(cfg, "auto_gap_s", params.auto_gap_s)
	ev._circle_seconds = float(cfg.get("circle_seconds", -1.0))
	ev._circle_golden = float(cfg.get("circle_golden_chance", -1.0))
	ev._circle_units = int(cfg.get("circle_summon_units", -1))
	ev._challenge_seconds = float(cfg.get("challenge_seconds", -1.0))
	mode.add_child(ev)
	ev._key_text = KitingLoot._interact_key_text()
	ev._setup(cfg)
	return ev


static func _num(cfg: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = cfg.get(key, null)
	return float(v) if v != null and float(v) >= 0.0 else fallback


## The scenes and materials the events show (for the mode's prewarm list).
static func prewarm_items(params: MapEventsParams) -> Array:
	var out: Array = []
	for d: MapEventDef in params.events:
		if d != null and ResourceLoader.exists(d.model_path):
			out.append(load(d.model_path))
	out.append(_ring_material(false))
	out.append(_ring_material(true))
	return out


# --- queries -------------------------------------------------------------------------------

func get_params() -> MapEventsParams:
	return _p


func get_events() -> Array:
	var out: Array = []
	for e: Dictionary in _events:
		out.append({"index": e["index"], "kind": e["kind"], "pos": e["pos"], "golden": e["golden"],
			"state": e["state"]})
	return out


## D-166: per-event reads without copies (the minimap reads them at its update rate).
func get_event_count() -> int:
	return _events.size()


func get_event_state(i: int) -> String:
	return str(_events[i]["state"]) if i >= 0 and i < _events.size() else ""


func get_event_pos(i: int) -> Vector3:
	return _events[i]["pos"] as Vector3 if i >= 0 and i < _events.size() else Vector3.ZERO


func get_event_node(i: int) -> Node3D:
	return _events[i]["node"] as Node3D if i >= 0 and i < _events.size() else null


func has_kind(kind: String) -> bool:
	for e: Dictionary in _events:
		if str(e["kind"]) == kind:
			return true
	return false


func get_circle_progress(i: int) -> float:
	return float(_events[i]["progress"]) if i >= 0 and i < _events.size() else 0.0


func is_full_moon_drawn() -> bool:
	return _full_moon


## Drawn and the clock inside the first night of the match.
func is_full_moon_active() -> bool:
	if not _full_moon or _clock == null:
		return false
	var s: float = _abs_time(_clock.get_match_time())
	return s >= _moon_first_night.x and s < _moon_first_night.y


func get_xp_mult() -> float:
	return _p.full_moon_xp_mult if is_full_moon_active() else 1.0


## D-141 under the full moon: the shade part of a visibility is multiplied by this.
func get_hide_mult() -> float:
	return _p.full_moon_hide_mult if is_full_moon_active() else 1.0


func get_enemy_bonus() -> float:
	return _enemy_bonus


func is_seal_armed() -> bool:
	return _seal_index >= 0


func get_challenge_left() -> float:
	return _challenge_left if _challenge_index >= 0 else -1.0


func get_offers(i: int) -> Array:
	if i < 0 or i >= _events.size():
		return []
	var out: Array = []
	for o: Dictionary in _events[i]["offers"] as Array:
		out.append(o.duplicate())
	return out


func get_alert() -> Control:
	return _alert


func get_merchant_panel() -> Control:
	return _panel


## Ids of the events used, in order, and the match clock of each use (BalanceRunner).
func get_used() -> Array:
	return _used.duplicate()


func get_used_times() -> Array:
	return _used_times.duplicate()


func get_drawn() -> Array:
	var out: Array = []
	for e: Dictionary in _events:
		out.append(e["kind"])
	return out


# --- activation ----------------------------------------------------------------------------

## The interactive event `i` when it is available and she stands within activate_radius.
func activate(i: int) -> bool:
	return _activate(i, false)


## The nearest available interactive event within activate_radius (the interact key).
func interact() -> bool:
	var i: int = _nearest_interactive()
	return _activate(i, false) if i >= 0 else false


func _nearest_interactive() -> int:
	if _player == null:
		return -1
	var best: int = -1
	var best_d: float = _p.activate_radius + GROUND_EPS
	for e: Dictionary in _events:
		if not (e["def"] as MapEventDef).needs_interact or str(e["state"]) != S_AVAILABLE:
			continue
		var d: float = _flat(_player.global_position, e["pos"] as Vector3)
		if d <= best_d:
			best_d = d
			best = int(e["index"])
	return best


func _activate(i: int, auto: bool) -> bool:
	if i < 0 or i >= _events.size():
		return false
	var e: Dictionary = _events[i]
	var def: MapEventDef = e["def"]
	if not def.needs_interact and not auto:
		return false
	if str(e["state"]) != S_AVAILABLE:
		return false
	if not auto and _flat(_player.global_position, e["pos"] as Vector3) > _p.activate_radius + GROUND_EPS:
		return false
	if _leveling != null and _leveling.is_choosing():
		return false
	var kind: String = str(e["kind"])
	if kind == K_MERCHANT:
		if not bool(e.get("opened", false)):
			e["opened"] = true
			_note_used(i, kind, auto)
		if not auto:
			_open_panel(i)
		return true
	_note_used(i, kind, auto)
	match kind:
		K_CIRCLE:
			_summon(i)
			_complete_circle(i)
		K_ALTAR:
			if _loot != null:
				_loot.add_gold(def.param("gold"))
			_enemy_bonus += def.param("enemy_bonus")
			_complete(i, "ouro")
		K_WELL:
			if _leveling != null:
				_leveling.pull_orbs(def.param("pull_seconds", 1.0))
			_complete(i, "orbes")
		K_STATUE:
			if _leveling != null:
				_leveling.grant_choices(int(def.param("cards", 1.0)))
			if _loot != null:
				for k: int in int(def.param("items", 1.0)):
					var id: String = _loot.draw_item()
					if id != "":
						_loot.add_item(id, "estatua")
			_complete(i, "carta_item")
		K_SEAL:
			_seal_index = i
			_set_state(i, S_ACTIVE)
		K_CHALLENGE:
			_start_challenge(i)
	return true


func _note_used(i: int, kind: String, auto: bool) -> void:
	_events[i]["used"] = true
	_used.append(kind)
	_used_times.append(_run.clock.elapsed if _run != null else 0.0)
	Log.event(LOG_CAT, "activated", {"index": i, "kind": kind, "auto": auto})
	event_activated.emit(i, kind)


func _complete(i: int, reward: String) -> void:
	_set_state(i, S_DONE)
	Log.event(LOG_CAT, "completed", {"index": i, "kind": _events[i]["kind"], "reward": reward})
	event_completed.emit(i, str(_events[i]["kind"]), reward)


func _fail(i: int) -> void:
	_set_state(i, S_FAILED)
	Log.event(LOG_CAT, "failed", {"index": i, "kind": _events[i]["kind"]})
	event_failed.emit(i, str(_events[i]["kind"]))


func _set_state(i: int, s: String) -> void:
	var e: Dictionary = _events[i]
	e["state"] = s
	var node: Node3D = e["node"] as Node3D
	node.visible = s != S_HIDDEN
	(e["marker"] as Node3D).visible = s == S_AVAILABLE or s == S_ACTIVE


# --- circle --------------------------------------------------------------------------------

func _circle_seconds_of(e: Dictionary) -> float:
	return _circle_seconds if _circle_seconds > 0.0 else (e["def"] as MapEventDef).param("seconds", 6.0)


func _complete_circle(i: int) -> void:
	var e: Dictionary = _events[i]
	if bool(e["golden"]):
		var id: String = _loot.draw_item(_p.golden_reward_rarity) if _loot != null else ""
		if id != "":
			_loot.add_item(id, "circulo")
		_complete(i, "item")
	else:
		if _leveling != null:
			_leveling.grant_choices(1)
		_complete(i, "carta")


func _tick_circle(i: int, delta: float) -> void:
	var e: Dictionary = _events[i]
	var st: String = str(e["state"])
	if st != S_AVAILABLE and st != S_ACTIVE:
		return
	var r: float = (e["def"] as MapEventDef).param("radius", 4.0)
	var inside: bool = _flat(_player.global_position, e["pos"] as Vector3) <= r
	if inside:
		if st == S_AVAILABLE:
			if not bool(e["summoned"]):
				_summon(i)
			_set_state(i, S_ACTIVE)
		e["progress"] = float(e["progress"]) + delta
		if float(e["progress"]) + 1.0e-6 >= _circle_seconds_of(e):
			if not bool(e.get("used", false)):
				_note_used(i, K_CIRCLE, false)
			_complete_circle(i)
	elif st == S_ACTIVE:
		e["progress"] = 0.0
		_set_state(i, S_AVAILABLE)
		Log.event(LOG_CAT, "circle_reset", {"index": i})


## The circle's enemies come in once (the first time it starts charging).
func _summon(i: int) -> void:
	var e: Dictionary = _events[i]
	if bool(e["summoned"]):
		return
	e["summoned"] = true
	var list: Array = e["enemies"] as Array
	if list.is_empty():
		return
	var pts: Array = _mode.call(&"event_ring_points", list.size()) as Array
	for k: int in list.size():
		_mode.call(&"place_event_enemy", list[k], pts[k] as Vector3)


# --- challenge -----------------------------------------------------------------------------

func _start_challenge(i: int) -> void:
	var e: Dictionary = _events[i]
	var list: Array = e["enemies"] as Array
	var types: Array[String] = []
	for x: Variant in list:
		types.append((x as KitingEnemy).enemy_type)
	var fid: String = str(e["formation"])
	var spawn: Dictionary = _mode.call(&"event_formation_points", fid, types) as Dictionary
	var pts: Array = spawn["points"] as Array
	for k: int in list.size():
		_mode.call(&"place_event_enemy", list[k], pts[k] as Vector3)
	_challenge_formation = null
	if fid != "":
		_challenge_formation = KitingFormation.new(fid, types, spawn["toward"] as Vector3, float(spawn["radius"]),
				_player.position, str(_mode.call(&"get_level")), _run.phase, _submode, _player,
				float(_mode.call(&"get_enemy_move_speed")))
		for k: int in list.size():
			(list[k] as KitingEnemy).leave_formation()
			_challenge_formation.add_member(list[k] as KitingEnemy, k)
	_challenge_index = i
	_challenge_dead = 0
	var secs: float = _challenge_seconds if _challenge_seconds > 0.0 else (e["def"] as MapEventDef).param("seconds", 40.0)
	_challenge_left = secs
	_set_state(i, S_ACTIVE)
	Log.event(LOG_CAT, "challenge_start", {"index": i, "formation": fid, "units": list.size()})


func _end_challenge() -> void:
	_challenge_index = -1
	_challenge_left = -1.0
	_challenge_formation = null


func _on_event_enemy_died(by_player: bool, _e: Node) -> void:
	if _challenge_index < 0 or not (_events[_challenge_index]["enemies"] as Array).has(_e):
		return
	if not by_player:
		var i: int = _challenge_index
		_end_challenge()
		_fail(i)
		return
	_challenge_dead += 1
	if _challenge_dead >= (_events[_challenge_index]["enemies"] as Array).size():
		var i: int = _challenge_index
		_end_challenge()
		var id: String = _loot.draw_item(_p.challenge_reward_rarity) if _loot != null else ""
		if id != "":
			_loot.add_item(id, "desafio")
		_complete(i, "item")


func _on_player_hit(_amount: float, _kind: String) -> void:
	if _challenge_index >= 0:
		var i: int = _challenge_index
		_end_challenge()
		_fail(i)


# --- seal (the mode calls these) -----------------------------------------------------------

## A boss comes onto the field: the armed seal makes it stronger.
func on_boss_spawn(b: KitingEnemy) -> void:
	if _seal_index < 0 or b == null:
		return
	var d: MapEventDef = _events[_seal_index]["def"]
	b.max_hp *= d.param("boss_hp_mult", 1.0)
	b.attack_damage *= d.param("boss_damage_mult", 1.0)


## Extra guards of the escort of the boss coming in (0 without the seal).
func extra_escort() -> int:
	if _seal_index < 0:
		return 0
	return int((_events[_seal_index]["def"] as MapEventDef).param("extra_escort", 0.0))


func extra_escort_max() -> int:
	var d: MapEventDef = _p.get_event(K_SEAL)
	return int(d.param("extra_escort", 0.0)) if d != null and has_kind(K_SEAL) else 0


## The boss fell: by her with the seal armed, the extra free chests and the seal is done.
func on_boss_died(b: Node3D, by_player: bool) -> void:
	if _seal_index < 0 or not by_player or b == null:
		return
	var i: int = _seal_index
	_seal_index = -1
	var total: int = int((_events[i]["def"] as MapEventDef).param("chests", 2.0))
	if _loot != null:
		var lp: LootParams = _loot.get_params()
		var extra: int = total - (1 if lp.boss_chest else 0)
		for k: int in extra:
			_loot.spawn_chest(b.global_position.x + 0.8 * float(k + 1), b.global_position.z, true,
					lp.boss_chest_min_rarity)
	_complete(i, "baus")


## Phase restart (D-037): the event enemies leave the field; a running challenge is lost.
func on_phase_restarted() -> void:
	for e: Dictionary in _events:
		for x: Variant in e["enemies"] as Array:
			_mode.call(&"remove_event_enemy", x)
	if _challenge_index >= 0:
		var i: int = _challenge_index
		_end_challenge()
		_fail(i)


# --- merchant ------------------------------------------------------------------------------

func buy_offer(i: int, k: int) -> bool:
	return _buy(i, k, true)


func _buy(i: int, k: int, need_near: bool) -> bool:
	if i < 0 or i >= _events.size() or _loot == null:
		return false
	var e: Dictionary = _events[i]
	if str(e["kind"]) != K_MERCHANT or str(e["state"]) != S_AVAILABLE:
		return false
	if need_near and _flat(_player.global_position, e["pos"] as Vector3) > _p.activate_radius + GROUND_EPS:
		return false
	var offers: Array = e["offers"] as Array
	if k < 0 or k >= offers.size():
		return false
	var o: Dictionary = offers[k]
	if bool(o["sold"]):
		return false
	var price: int = int(o["price"])
	if _loot.get_gold() < price or not _loot.spend_gold(price):
		return false
	if not _loot.add_item(str(o["id"]), "mercador"):
		_loot.add_gold_raw(float(price))
		return false
	o["sold"] = true
	Log.event(LOG_CAT, "merchant_bought", {"index": i, "id": o["id"], "price": price})
	_refresh_panel()
	var all: bool = true
	for x: Dictionary in offers:
		if not bool(x["sold"]):
			all = false
	if all:
		_close_panel()
		_complete(i, "itens")
	return true


func _open_panel(i: int) -> void:
	_panel_for = i
	_refresh_panel()
	_panel.visible = true


func _close_panel() -> void:
	_panel_for = -1
	if _panel != null:
		_panel.visible = false


func _refresh_panel() -> void:
	if _panel_for < 0:
		return
	var offers: Array = _events[_panel_for]["offers"] as Array
	var lp: LootParams = _loot.get_params() if _loot != null else LootParams.get_default()
	for k: int in _cards.size():
		if k >= offers.size():
			_cards[k].visible = false
			continue
		var o: Dictionary = offers[k]
		var it: PassiveItemDef = lp.get_item(str(o["id"]))
		_cards[k].visible = true
		_card_names[k].text = it.name if it != null else str(o["id"])
		_card_names[k].add_theme_color_override(&"font_color", lp.rarity_color(str(o["rarity"])))
		_card_rarity[k].text = lp.rarity_name(str(o["rarity"]))
		_card_price[k].text = TEXT_SOLD if bool(o["sold"]) else TEXT_PRICE % int(o["price"])
		_cards[k].modulate.a = 0.5 if bool(o["sold"]) else 1.0


# --- per frame -----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _player == null or _run == null or not _run.is_running():
		return
	if bool(_mode.call(&"is_paused")):
		return
	if _leveling != null and _leveling.is_choosing():
		return
	_tick_night()
	if _timed_left > 0.0:
		_timed_left = maxf(_timed_left - delta, 0.0)
	for i: int in _events.size():
		if str(_events[i]["kind"]) == K_CIRCLE:
			_tick_circle(i, delta)
			if _leveling != null and _leveling.is_choosing():
				break
	if _challenge_index >= 0:
		if _challenge_formation != null and not _passive:
			_challenge_formation.tick(delta)
		_challenge_left -= delta
		if _challenge_left <= 0.0 and _challenge_index >= 0:
			var i: int = _challenge_index
			_end_challenge()
			_fail(i)
	if _auto:
		_tick_auto()
	if _panel_for >= 0:
		var e: Dictionary = _events[_panel_for]
		if str(e["state"]) != S_AVAILABLE or _flat(_player.global_position, e["pos"] as Vector3) > _p.activate_radius + GROUND_EPS:
			_close_panel()
	if can_process():
		_update_alert()


## The merchant follows the night; the full moon starts.
func _tick_night() -> void:
	var night: bool = _clock != null and _clock.get_phase() == DayNight.PHASE_NIGHT
	for i: int in _events.size():
		var e: Dictionary = _events[i]
		if str(e["kind"]) != K_MERCHANT:
			continue
		var st: String = str(e["state"])
		if night and st == S_HIDDEN:
			_set_state(i, S_AVAILABLE)
			_show_timed(str((e["def"] as MapEventDef).name), TEXT_MERCHANT_IN)
			Log.event(LOG_CAT, "merchant_arrived", {"index": i})
		elif not night and st == S_AVAILABLE:
			_set_state(i, S_HIDDEN)
			if _panel_for == i:
				_close_panel()
	if _full_moon and not _moon_logged and is_full_moon_active():
		_moon_logged = true
		Log.event(LOG_CAT, "full_moon_start", {"t": _clock.get_match_time()})
		_show_timed(_p.full_moon.name if _p.full_moon != null else "Noite de Lua Cheia", TEXT_MOON_HINT)


## Robot: the next event of the list at its time (no walking); the merchant waits for the night.
func _tick_auto() -> void:
	var t: float = _run.clock.elapsed
	if _auto_merchant >= 0:
		_auto_buy(_auto_merchant)
	while _auto_next < _events.size():
		var i: int = _auto_next
		if t < _auto_first + float(i) * _auto_gap:
			return
		var e: Dictionary = _events[i]
		var st: String = str(e["state"])
		if str(e["kind"]) == K_MERCHANT and st == S_HIDDEN:
			return  # waits for the night (and the queue with it)
		_auto_next += 1
		if st != S_AVAILABLE:
			continue
		_activate(i, true)
		if str(e["kind"]) == K_MERCHANT:
			_auto_merchant = i
			_auto_buy(i)
		if _leveling != null and _leveling.is_choosing():
			return


func _auto_buy(i: int) -> void:
	if str(_events[i]["state"]) != S_AVAILABLE:
		return
	for k: int in (_events[i]["offers"] as Array).size():
		var o: Dictionary = (_events[i]["offers"] as Array)[k]
		if bool(o["sold"]):
			continue
		if not _buy(i, k, false):
			return


func _process(_delta: float) -> void:
	_fit_hud()


# --- HUD -----------------------------------------------------------------------------------

func _show_timed(title: String, hint: String) -> void:
	_timed_title = title
	_timed_hint = hint
	_timed_left = _p.alert_seconds
	_update_alert()


func _update_alert() -> void:
	if _alert == null:
		return
	var title: String = ""
	var hint: String = ""
	var near: int = -1
	var near_d: float = _p.alert_radius + GROUND_EPS
	var hero: Vector3 = _player.global_position
	for e: Dictionary in _events:
		var st: String = str(e["state"])
		if st != S_AVAILABLE and not (st == S_ACTIVE and str(e["kind"]) == K_CIRCLE):
			continue
		var d: float = _flat(hero, e["pos"] as Vector3)
		if d <= near_d:
			near_d = d
			near = int(e["index"])
	if near >= 0:
		var e: Dictionary = _events[near]
		var def: MapEventDef = e["def"]
		title = TEXT_GOLDEN % def.name if bool(e["golden"]) else def.name
		if str(e["kind"]) == K_CIRCLE:
			hint = TEXT_CHARGING % [float(e["progress"]), _circle_seconds_of(e)] if str(e["state"]) == S_ACTIVE \
				else TEXT_GO_INSIDE
		elif near_d <= _p.activate_radius + GROUND_EPS:
			hint = (TEXT_TRADE if str(e["kind"]) == K_MERCHANT else TEXT_ACTIVATE) % _key_text
		else:
			hint = TEXT_COME_NEAR
	elif _challenge_index >= 0:
		title = (_events[_challenge_index]["def"] as MapEventDef).name
		hint = TEXT_CHALLENGE % ceili(maxf(_challenge_left, 0.0))
	elif _timed_left > 0.0:
		title = _timed_title
		hint = _timed_hint
	if title == "":
		_alert.visible = false
		return
	if _alert_title.text != title:
		_alert_title.text = title
	if _alert_hint.text != hint:
		_alert_hint.text = hint
	_alert_hint.visible = hint != ""
	_alert.visible = true


func _build_hud() -> void:
	var t: HudTheme = HudTheme.get_default()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "EventosHud"
	layer.layer = HUD_LAYER
	add_child(layer)
	_hud_root = Control.new()
	_hud_root.name = "Raiz"
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_hud_root)
	_alert = PanelContainer.new()
	_alert.name = ALERT_NODE
	_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert.add_theme_stylebox_override(&"panel", t.panel_box(14, ALERT_PAD))
	_alert.anchor_left = 0.0
	_alert.anchor_right = 0.0
	_alert.anchor_top = 1.0
	_alert.anchor_bottom = 1.0
	_alert.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_alert.offset_left = ALERT_LEFT
	_alert.offset_top = -ALERT_BOTTOM
	_alert.offset_bottom = -ALERT_BOTTOM
	_alert.visible = false
	_hud_root.add_child(_alert)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", 2)
	_alert.add_child(col)
	_alert_title = t.label("", ALERT_TITLE_FONT)
	_alert_title.name = "Titulo"
	col.add_child(_alert_title)
	_alert_hint = t.label("", ALERT_HINT_FONT, t.texto_suave)
	_alert_hint.name = "Dica"
	col.add_child(_alert_hint)
	_build_panel(t)
	_fit_hud()


func _build_panel(t: HudTheme) -> void:
	_panel = PanelContainer.new()
	_panel.name = PANEL_NODE
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override(&"panel", t.panel_box(18, Vector2(18.0, 14.0)))
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_top = PANEL_TOP
	_panel.offset_bottom = PANEL_TOP
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = -PANEL_RIGHT
	_panel.offset_right = -PANEL_RIGHT
	_panel.visible = false
	_hud_root.add_child(_panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", 10)
	_panel.add_child(col)
	var d: MapEventDef = _p.get_event(K_MERCHANT)
	var title: Label = t.label(d.name if d != null else "", ALERT_TITLE_FONT)
	col.add_child(title)
	var hint: Label = t.label(TEXT_BUY, ALERT_HINT_FONT, t.texto_suave)
	col.add_child(hint)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 10)
	col.add_child(row)
	var n: int = int(d.param("offers", 3.0)) if d != null else 3
	for k: int in n:
		var c: PanelContainer = PanelContainer.new()
		c.name = "Oferta%d" % k
		c.set_meta(&"offer_index", k)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.custom_minimum_size = Vector2(PANEL_CARD_W, 0.0)
		c.add_theme_stylebox_override(&"panel", t.box(HudTheme.with_alpha(t.slot, t.slot_alpha), 12,
			HudTheme.with_alpha(t.contorno, 0.5), 1, Vector2(12.0, 8.0)))
		var v: VBoxContainer = VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(v)
		var nm: Label = t.label("", ALERT_HINT_FONT)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nm)
		var rr: Label = t.label("", 16, t.texto_suave)
		v.add_child(rr)
		var pr: Label = t.label("", ALERT_HINT_FONT)
		v.add_child(pr)
		row.add_child(c)
		_cards.append(c)
		_card_names.append(nm)
		_card_rarity.append(rr)
		_card_price.append(pr)


func _fit_hud() -> void:
	if _hud_root == null or not is_inside_tree():
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp == _fit_size or vp.y <= 0.0 or vp.x <= 0.0:
		return
	_fit_size = vp
	var s: float = minf(1.0, minf(vp.x / BASE_SIZE.x, vp.y / BASE_SIZE.y))
	(_hud_root.get_parent() as CanvasLayer).scale = Vector2(s, s)
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_hud_root.position = Vector2.ZERO
	_hud_root.size = vp / s


func _input(event: InputEvent) -> void:
	if _player == null or _run == null or not _run.is_running():
		return
	if _leveling != null and _leveling.is_choosing():
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		if _panel_for >= 0 and mb.pressed and event.is_action_pressed(ACTION_CLICK):
			for k: int in _cards.size():
				var c: Control = _cards[k]
				if not c.is_visible_in_tree():
					continue
				var xf: Transform2D = c.get_global_transform_with_canvas()
				var r: Rect2 = Rect2(xf * Vector2.ZERO, c.size * xf.get_scale())
				if r.has_point(mb.position):
					get_viewport().set_input_as_handled()
					buy_offer(_panel_for, k)
					return
		return
	if event.is_action_pressed(ACTION_INTERACT) and not event.is_echo():
		if interact():
			get_viewport().set_input_as_handled()


# --- build ---------------------------------------------------------------------------------

func _setup(cfg: Dictionary) -> void:
	var draw: Dictionary = _p.draw_match(_map_seed)
	var kinds: Array = draw["kinds"] as Array
	var golden: Array = draw["golden"] as Array
	var forced: Variant = cfg.get("kinds", null)
	if forced is Array:
		kinds = []
		for k: Variant in forced as Array:
			if _p.get_event(str(k)) != null and str(k) != _p.full_moon.id:
				kinds.append(str(k))
	if forced is Array or _circle_golden >= 0.0:
		var grng: RandomNumberGenerator = RandomNumberGenerator.new()
		grng.seed = hash([GOLDEN_SEED, _map_seed])
		golden = []
		for k: Variant in kinds:
			var d: MapEventDef = _p.get_event(str(k))
			var c: float = _circle_golden if _circle_golden >= 0.0 else d.param("golden_chance", 0.0)
			golden.append(d.params.has("golden_chance") and grng.randf() < c)
	var moon: Variant = cfg.get("full_moon", null)
	_full_moon = bool(moon) if moon != null else bool(draw["full_moon"])
	_find_first_night(float(cfg.get("day_night_start", 0.0)))
	var positions: Array = _place(kinds, cfg.get("positions", null))
	for i: int in kinds.size():
		var def: MapEventDef = _p.get_event(str(kinds[i]))
		var e: Dictionary = {"index": i, "kind": def.id, "def": def, "pos": positions[i], "golden": bool(golden[i]),
			"state": S_AVAILABLE, "progress": 0.0, "summoned": false, "enemies": [], "offers": [],
			"formation": ""}
		_events.append(e)
		_build_node(e)
		Log.event(LOG_CAT, "placed", {"index": i, "kind": def.id, "x": (positions[i] as Vector3).x,
			"z": (positions[i] as Vector3).z, "golden": e["golden"]})
	for e: Dictionary in _events:
		_build_enemies(e)
		if str(e["kind"]) == K_MERCHANT:
			e["offers"] = _draw_offers(int(e["index"]), (e["def"] as MapEventDef))
			_set_state(int(e["index"]), S_HIDDEN)
	_player.hit_taken.connect(_on_player_hit)
	_build_hud()
	_tick_night()
	if not _events.is_empty():
		_show_timed(TEXT_START % _events.size() if _events.size() != 1 else TEXT_START_ONE, TEXT_START_HINT)


## Absolute cycle span [start, end) (s since the cycle origin) of the first night of the match.
func _find_first_night(_start_t: float) -> void:
	if _clock == null:
		return
	var dp: DayNightParams = _clock.get_params()
	var c: float = maxf(dp.cycle_seconds, 0.001)
	var n0: float = dp.day_seconds + dp.dusk_seconds
	var n1: float = n0 + dp.night_seconds
	var s0: float = _abs_time(_clock.get_match_time())
	var k: float = floorf((s0 - n1) / c) + 1.0
	_moon_first_night = Vector2(k * c + n0, k * c + n1)


func _abs_time(t: float) -> float:
	var dp: DayNightParams = _clock.get_params()
	return dp.start_time_of_day * dp.cycle_seconds + t


func _build_node(e: Dictionary) -> void:
	var def: MapEventDef = e["def"]
	var node: Node3D = Node3D.new()
	node.name = "Evento%d" % int(e["index"])
	add_child(node)
	node.global_position = e["pos"] as Vector3
	node.rotation.y = fposmod((e["pos"] as Vector3).x * 0.31 + (e["pos"] as Vector3).z * 0.17, TAU)
	# A hand-stepped simulation (BalanceRunner: can_process() false) draws nothing: no model.
	if ResourceLoader.exists(def.model_path) and can_process():
		var model: Node = (load(def.model_path) as PackedScene).instantiate()
		model.name = "Model"
		if model is Node3D and str(e["kind"]) != K_CIRCLE:
			(model as Node3D).scale = Vector3.ONE * MODEL_SCALE  # readable from the match camera
		node.add_child(model)
		_dress(model)
	if bool(e["golden"]):
		node.set_meta(&"dourado", true)
	var mk: Node3D = Node3D.new()
	mk.name = "Marcador"
	mk.top_level = false
	node.add_child(mk)
	mk.rotation.y = -node.rotation.y
	var t: HudTheme = HudTheme.get_default()
	var lb: Label3D = Label3D.new()
	lb.name = "Nome"
	lb.text = TEXT_GOLDEN % def.name if bool(e["golden"]) else def.name
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.font_size = LABEL_FONT
	lb.pixel_size = LABEL_PIXEL
	lb.modulate = t.texto
	lb.outline_modulate = t.sombra
	lb.outline_size = 10
	lb.position = Vector3(0.0, LABEL_HEIGHT, 0.0)
	lb.visibility_range_end = LABEL_RANGE
	lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mk.add_child(lb)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "Marca"
	var r: float = def.param("radius", RING_DEFAULT_R) if str(e["kind"]) == K_CIRCLE else RING_DEFAULT_R
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = r - RING_WIDTH
	tm.outer_radius = r
	tm.rings = 48
	tm.ring_segments = 4
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.2, 1.0)
	ring.position = Vector3(0.0, 0.06, 0.0)
	ring.material_override = _ring_material(bool(e["golden"]))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mk.add_child(ring)
	e["node"] = node
	e["marker"] = mk


## The ruins of the event scenes take the material named in their meta (see art/blender/eventos.py).
func _dress(model: Node) -> void:
	var nodes: Array[Node] = model.find_children("*", "Node3D", true, false)
	nodes.append(model)
	for n: Node in nodes:
		if not n.has_meta(&"material_override"):
			continue
		var mat: Material = n.get_meta(&"material_override") as Material
		for g: Node in n.find_children("*", "MeshInstance3D", true, false):
			(g as MeshInstance3D).material_override = mat


static func _ring_material(golden: bool) -> StandardMaterial3D:
	if _ring_mats.has(golden):
		return _ring_mats[golden]
	var t: HudTheme = HudTheme.get_default()
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var c: Color = LootParams.get_default().gold_color if golden else t.texto
	m.albedo_color = HudTheme.with_alpha(c, RING_ALPHA)
	_ring_mats[golden] = m
	return m


## Pooled enemies of the circle (summon_units of the phase types) and of the challenge (units elites).
func _build_enemies(e: Dictionary) -> void:
	var def: MapEventDef = e["def"]
	var types: Array[String] = []
	var kind: String = str(e["kind"])
	if kind == K_CIRCLE:
		var n: int = _circle_units if _circle_units >= 0 else int(def.param("summon_units", 0.0))
		var base: Array[String] = KitingRun.enemy_types_for_phase(maxi(_run.phase, 2), _submode)
		for k: int in n:
			types.append(base[k % base.size()] if not base.is_empty() else KitingRun.ENEMY_MELEE)
	elif kind == K_CHALLENGE:
		var n: int = int(def.param("units", 5.0))
		for k: int in n:
			var t: String = KitingRun.ENEMY_MELEE
			if _submode == KitingRun.SUBMODE_RANGE or (_submode != KitingRun.SUBMODE_MELEE and k % 2 == 1):
				t = KitingRun.ENEMY_RANGED
			types.append(t)
		e["formation"] = _pick_formation(types)
	else:
		return
	var list: Array = []
	for t: String in types:
		var x: KitingEnemy = _mode.call(&"new_event_enemy", t, kind) as KitingEnemy
		if kind == K_CHALLENGE and _loot != null:
			_loot.make_elite(x)
		x.died.connect(_on_event_enemy_died.bind(x))
		list.append(x)
	e["enemies"] = list


func _pick_formation(types: Array[String]) -> String:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([CHALLENGE_SEED, _map_seed])
	var cands: Array[String] = []
	for id: String in EnemyFormations.allowed_for(_submode if _submode != KitingRun.SUBMODE_SURVIVOR else KitingRun.SUBMODE_MISTO):
		if id != EnemyFormations.ESCOLTA and EnemyFormations.can_form(id, types):
			cands.append(id)
	return cands[rng.randi_range(0, cands.size() - 1)] if not cands.is_empty() else ""


func _draw_offers(i: int, def: MapEventDef) -> Array:
	var lp: LootParams = _loot.get_params() if _loot != null else LootParams.get_default()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([OFFER_SEED, _map_seed, i])
	var out: Array = []
	var taken: Dictionary = {}
	for k: int in int(def.param("offers", 3.0)):
		var rar: String = lp.roll_rarity(rng, 0.0)
		var cands: Array[String] = _offer_cands(lp, rar, taken)
		if cands.is_empty():
			for r: String in lp.rarities:
				cands.append_array(_offer_cands(lp, r, taken))
		if cands.is_empty():
			break
		var id: String = cands[rng.randi_range(0, cands.size() - 1)]
		taken[id] = true
		var r2: String = lp.get_item(id).rarity
		out.append({"id": id, "rarity": r2, "price": _p.price_of(r2), "sold": false})
	return out


func _offer_cands(lp: LootParams, rarity: String, taken: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for it: Variant in lp.items_of(rarity):
		var id: String = (it as PassiveItemDef).id
		if not taken.has(id) and (_loot == null or _loot.is_in_pool(id)):
			out.append(id)
	return out


# --- placement -----------------------------------------------------------------------------

func _place(kinds: Array, forced: Variant) -> Array:
	var out: Array = []
	if forced is Array:
		var fl: Array = forced as Array
		for i: int in kinds.size():
			var want: Vector3 = Arena.to_vec3(fl[i] if i < fl.size() else null, _start)
			out.append(_snap_forced(want, str(kinds[i])))
		return out
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([PLACE_SEED, _map_seed])
	var bounds: Rect2 = _map.bounds.grow(-_p.map_margin)
	for i: int in kinds.size():
		var kind: String = str(kinds[i])
		var got: Variant = null
		for t: int in PLACE_TRIES:
			var x: float = rng.randf_range(bounds.position.x, bounds.end.x)
			var z: float = rng.randf_range(bounds.position.y, bounds.end.y)
			var q: Vector3 = Vector3(x, 0.0, z)
			if not _spot_ok(q, kind, out, _p.min_spacing):
				continue
			if not _reachable(q):
				continue
			got = Vector3(x, _map.get_ground_height(x, z), z)
			break
		if got == null:
			got = _fallback_spot(out, kind)
		out.append(got)
	return out


func _spot_ok(q: Vector3, kind: String, taken: Array, spacing: float) -> bool:
	if not _map.bounds.grow(-_p.map_margin).has_point(Vector2(q.x, q.z)):
		return false
	if _flat(q, _start) < _p.min_from_start:
		return false
	for p: Variant in taken:
		if _flat(q, p as Vector3) < spacing:
			return false
	return _ground_ok(q, kind)


func _ground_ok(q: Vector3, kind: String) -> bool:
	if not _map.is_walkable(q.x, q.z):
		return false
	var r: float = RING_DEFAULT_R
	if kind == K_CIRCLE:
		r = _p.get_event(K_CIRCLE).param("radius", 4.0)
	for k: int in RING_POINTS:
		var a: float = TAU * float(k) / float(RING_POINTS)
		if not _map.is_walkable(q.x + cos(a) * r, q.z + sin(a) * r):
			return false
		if kind == K_CIRCLE and not _map.is_walkable(q.x + cos(a) * r * 0.5, q.z + sin(a) * r * 0.5):
			return false
	return true


## Reachable on foot from the start: the path's last waypoint sees the goal.
func _reachable(q: Vector3) -> bool:
	var from: Vector3 = Vector3(_start.x, _map.get_ground_height(_start.x, _start.z), _start.z)
	var to: Vector3 = Vector3(q.x, _map.get_ground_height(q.x, q.z), q.z)
	var pts: PackedVector3Array = PackedVector3Array()
	var end: Vector3 = _map.find_path(from, to, pts)
	if _flat(end, to) > PATH_SLACK:
		return false
	if pts.is_empty():
		return true
	return _map.is_clear(pts[pts.size() - 1], to)


func _fallback_spot(taken: Array, kind: String) -> Vector3:
	var bounds: Rect2 = _map.bounds.grow(-_p.map_margin)
	var best: Vector3 = Vector3(bounds.get_center().x, 0.0, bounds.get_center().y)
	var step: float = 4.0
	var x: float = bounds.position.x
	while x <= bounds.end.x:
		var z: float = bounds.position.y
		while z <= bounds.end.y:
			var q: Vector3 = Vector3(x, 0.0, z)
			if _spot_ok(q, kind, taken, _p.min_spacing) and _reachable(q):
				return Vector3(x, _map.get_ground_height(x, z), z)
			z += step
		x += step
	return Vector3(best.x, _map.get_ground_height(best.x, best.z), best.z)


## A forced position: the nearest walkable ground (with room for the event) within FORCED_SNAP_M.
func _snap_forced(want: Vector3, kind: String) -> Vector3:
	var r: float = 0.0
	while r <= FORCED_SNAP_M + 0.001:
		var dirs: int = 1 if r == 0.0 else maxi(8, int(TAU * r / SNAP_STEP))
		for k: int in dirs:
			var a: float = TAU * float(k) / float(dirs)
			var q: Vector3 = Vector3(want.x + cos(a) * r, 0.0, want.z + sin(a) * r)
			if _ground_ok(q, kind):
				return Vector3(q.x, _map.get_ground_height(q.x, q.z), q.z)
		r += SNAP_STEP
	r = 0.0
	while r <= FORCED_SNAP_M + 0.001:
		var dirs: int = 1 if r == 0.0 else maxi(8, int(TAU * r / SNAP_STEP))
		for k: int in dirs:
			var a: float = TAU * float(k) / float(dirs)
			var q: Vector3 = Vector3(want.x + cos(a) * r, 0.0, want.z + sin(a) * r)
			if _map.is_walkable(q.x, q.z):
				return Vector3(q.x, _map.get_ground_height(q.x, q.z), q.z)
		r += SNAP_STEP
	return Vector3(want.x, _map.get_ground_height(want.x, want.z), want.z)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for e: Dictionary in _events:
			for x: Variant in e["enemies"] as Array:
				if is_instance_valid(x) and (x as Node).get_parent() == null:
					(x as Node).free()
