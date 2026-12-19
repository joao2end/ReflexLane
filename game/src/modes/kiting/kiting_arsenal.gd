class_name KitingArsenal
extends Node
## D-116 in the Kiting match: the mission counters of this match (any submode), the missions
## completed on the spot (log, toast, unlock saved right away), the counters saved at the end
## (flush: end of match, back to the menu, mode leaving the tree; never per kill, D-002), and the
## weapon HUD of the loadout ("HudArma": weapon in her hand, keys 1/2 and, D-157, the permanent
## upgrade stacks "UpgradeStacks"; D-137 look).
## Contract: tests/CONTRATO_arsenal_d116.md, "Missoes na partida".

const NODE_NAME: String = "Arsenal"
const LOG_CAT: String = "mission"
## HUD (D-137: a small moss panel at the bottom left; logical px at 1080).
const HUD_PANEL: String = "HudArma"
const HUD_MARGIN: float = 21.0
const HUD_PAD: Vector2 = Vector2(18.0, 9.0)
const HUD_FONT_SIZE: int = 21
const HUD_SMALL_FONT_SIZE: int = 18
const HUD_ICON_FONT_SIZE: int = 18
const HUD_ICON_SIZE: Vector2 = Vector2(42.0, 30.0)
const HUD_ICON_PAD: Vector2 = Vector2(6.0, 0.0)
const HUD_KEY_SIZE: Vector2 = Vector2(28.0, 28.0)
const HUD_DOT_SIZE: Vector2 = Vector2(12.0, 12.0)
const HUD_GAP: int = 9
const HUD_SLOT_GAP: int = 18
const HUD_ICON_CORNER: int = 8
## D-157: upgrade row text (name, stacks, bonus %) and the cap mark.
const HUD_UPGRADE_FORMAT: String = "%s x%d  +%d%%"
const HUD_UPGRADE_MAX: String = "  máx"
## Toast (top centre, under the top panel and the boss bar).
const TOAST_NODE: String = "MissaoToast"
const TOAST_TOP_FRACTION: float = 0.2
const TOAST_PAD: Vector2 = Vector2(27.0, 12.0)
const TOAST_TITLE_SIZE: int = 18
const TOAST_NAME_SIZE: int = 24
const TOAST_REWARD_SIZE: int = 20
const TOAST_TITLE: String = "MISSÃO CONCLUÍDA"
const TOAST_REWARD: String = "Liberado: %s"
const TOAST_UPGRADE: String = "Melhoria: +1 ricochete do %s"
## D-158: a weapon/armor mission makes the piece available in the shop; others pay Pearls.
const TOAST_SHOP: String = "Liberado na Loja: %s"
## D-164: an armor mission conquers the armor at once.
const TOAST_ARMOR: String = "Armadura conquistada: %s"
const TOAST_PEARLS: String = "+%d %s"
const TOAST_LAYER: int = 3
## Sfx event of a completed mission (the unlock chime of the weapons, res://data/sons.tres).
const TOAST_SOUND: String = "pickup_weapon"

var _arsenal: Arsenal
var _player: Player
var _submode: String = KitingRun.SUBMODE_MISTO
## Counters of this match, the part of the sum counters already saved, the saved values
## (snapshot of the store at the last read) and the missions already done in the save.
var _match: Dictionary = {}
var _flushed: Dictionary = {}
var _saved: Dictionary = {}
var _done: Array = []
## Missions already reported in this match (a repeat inside one match logs only once).
var _reported: Dictionary = {}
## D-158: missions completed in this match, in the order they were completed.
var _completed: Array = []
## Flawless phase: no hit_taken since the current phase first started.
var _phase_hit: bool = false
# toast
var _toast: PanelContainer
var _toast_name: Label
var _toast_reward: Label
var _toast_queue: Array = []
var _toast_left: float = 0.0
# HUD
var _weapon_label: Label
var _weapon_icon: Label
var _weapon_icon_box: StyleBoxFlat
var _key_label: Label
## D-158: one chip + name per weapon not in the hand (up to 2: the loadout has up to 3).
var _other_keys: Array[Label] = []
var _other_key_panels: Array[Control] = []
var _other_labels: Array[Label] = []
var _shown_weapon: String = "-"
var _shown_slot: int = -1
var _up_items: Array[PickupItem] = []
var _up_labels: Array[Label] = []
var _up_rows: Array[Control] = []
var _up_box: Control
var _up_shown: PackedInt32Array = PackedInt32Array()


static func attach(mode: Node, player: Player, submode: String) -> KitingArsenal:
	var a: KitingArsenal = KitingArsenal.new()
	a.name = NODE_NAME
	a._arsenal = Arsenal.get_default()
	a._player = player
	a._submode = submode
	a._read_store(ProgressStore.new())
	a._build_hud()
	a._build_toast()
	mode.add_child(a)
	return a


## Counters of this match (stat -> value).
func get_match_stats() -> Dictionary:
	return _match.duplicate()


func get_toast() -> Control:
	return _toast


## D-158: ids of the missions completed in this match (completion order, no repeats).
func get_completed_missions() -> Array:
	return _completed.duplicate()


# --- counters ------------------------------------------------------------------------

func add(stat: String, amount: float = 1.0) -> void:
	_match[stat] = float(_match.get(stat, 0.0)) + amount
	_check()


func set_max(stat: String, value: float) -> void:
	if value <= float(_match.get(stat, 0.0)):
		return
	_match[stat] = value
	_check()


## A kill by the heroine (D-116 mission counter "kills").
func on_kill() -> void:
	add("kills")


## Phase `phase` was won (its boss fell).
func on_phase_won(phase: int) -> void:
	var p: float = float(phase)
	if p > float(_match.get("phase_won_any", 0.0)):
		_match["phase_won_any"] = p
	var key: String = "phase_won_" + _submode
	if Arsenal.is_stat(key) and p > float(_match.get(key, 0.0)):
		_match[key] = p
	if not _phase_hit:
		_match["flawless_phases"] = float(_match.get("flawless_phases", 0.0)) + 1.0
	_check()


## A new phase began (not a restart): it starts flawless (`counts` false: a phase the scenario
## placed by hand never counts).
func on_phase_started(counts: bool = true) -> void:
	_phase_hit = not counts


func on_player_hit() -> void:
	_phase_hit = true


## Value of `stat` counting the save and this match.
func _total(stat: String) -> float:
	var saved: float = float(_saved.get(stat, 0.0))
	var mine: float = float(_match.get(stat, 0.0))
	if Arsenal.is_max_stat(stat):
		return maxf(saved, mine)
	return saved + mine - float(_flushed.get(stat, 0.0))


## Missions reached now: new ones are saved on the spot (unlock) and shown; one already done
## that this match alone did again is only logged (once per match).
func _check() -> void:
	var fresh: bool = false
	for m: MissionDef in _arsenal.missions:
		if _reported.has(m.id):
			continue
		if not _done.has(m.id) and _total(m.stat) >= m.target:
			fresh = true
		elif _done.has(m.id) and float(_match.get(m.stat, 0.0)) >= m.target:
			_reported[m.id] = true
			Log.event(LOG_CAT, "completed", {"id": m.id, "reward": m.reward, "repeat": true})
	if fresh:
		flush()


## Saves the counters of this match not saved yet; reports the missions it completed.
func flush() -> void:
	var delta: Dictionary = {}
	for k: Variant in _match:
		var stat: String = str(k)
		var v: float = float(_match[k])
		if Arsenal.is_max_stat(stat):
			if v > float(_saved.get(stat, 0.0)):
				delta[stat] = v
		else:
			var left: float = v - float(_flushed.get(stat, 0.0))
			if left > 0.0:
				delta[stat] = left
	if delta.is_empty():
		return
	var store: ProgressStore = ProgressStore.new()
	var fresh: Array = store.add_mission_stats(delta)
	for k: Variant in delta:
		if not Arsenal.is_max_stat(str(k)):
			_flushed[k] = float(_match[k])
	_read_store(store)
	for id: Variant in fresh:
		var m: MissionDef = _arsenal.get_mission(str(id))
		if m == null:
			continue
		_reported[m.id] = true
		if not _completed.has(m.id):
			_completed.append(m.id)
		Log.event(LOG_CAT, "completed", {"id": m.id, "reward": m.reward})
		_toast_queue.append(m)
	if _toast_left <= 0.0:
		_next_toast()


func _read_store(store: ProgressStore) -> void:
	_saved.clear()
	for k: String in Arsenal.SUM_STATS + Arsenal.MAX_STATS:
		_saved[k] = store.mission_stat(k)
	_done = store.completed_missions()


# --- per frame ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_update_hud()
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false
			_next_toast()


func _next_toast() -> void:
	if _toast_queue.is_empty():
		return
	var m: MissionDef = _toast_queue.pop_front() as MissionDef
	_toast_name.text = m.name
	var reward: String = _arsenal.item_name(m.reward)
	match m.reward_kind:
		MissionDef.KIND_UPGRADE:
			_toast_reward.text = TOAST_UPGRADE % reward
		MissionDef.KIND_ARMOR:
			_toast_reward.text = TOAST_ARMOR % reward
		MissionDef.KIND_WEAPON:
			_toast_reward.text = TOAST_SHOP % reward
		_:
			_toast_reward.text = TOAST_PEARLS % [m.reward_pearls, Progression.get_default().currency_name]
	_toast.visible = true
	_toast_left = _arsenal.toast_seconds
	Sfx.play(TOAST_SOUND)


# --- toast -------------------------------------------------------------------------------

func _build_toast() -> void:
	var t: HudTheme = HudTheme.get_default()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "MissaoCamada"
	layer.layer = TOAST_LAYER
	add_child(layer)
	var root: Control = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	_toast = PanelContainer.new()
	_toast.name = TOAST_NODE
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_stylebox_override(&"panel", t.panel_box(-1, TOAST_PAD))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.anchor_top = TOAST_TOP_FRACTION
	_toast.anchor_bottom = TOAST_TOP_FRACTION
	_toast.offset_top = 0.0
	_toast.offset_bottom = 0.0
	_toast.visible = false
	root.add_child(_toast)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", 2)
	_toast.add_child(col)
	var title: Label = t.label(TOAST_TITLE, TOAST_TITLE_SIZE, t.texto_suave)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_toast_name = t.label("", TOAST_NAME_SIZE, t.texto)
	_toast_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_toast_name)
	_toast_reward = t.label("", TOAST_REWARD_SIZE, t.texto_suave)
	_toast_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_toast_reward)


# --- weapon HUD ----------------------------------------------------------------------------

## Bottom-left (D-137): the upgrade stacks on top (D-157), then the weapons: the key of the slot in her hand,
## the weapon's colour chip and its name ("WeaponLabel"), and, dimmer, the other key and weapon.
func _build_hud() -> void:
	var t: HudTheme = HudTheme.get_default()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ArmaHud"
	add_child(layer)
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
	_build_upgrades(t, col)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "WeaponSlots"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", HUD_GAP)
	col.add_child(row)
	var key_panel: PanelContainer = _key_chip(t, true)
	_key_label = key_panel.get_child(0) as Label
	row.add_child(key_panel)
	var icon_panel: PanelContainer = PanelContainer.new()
	icon_panel.name = "WeaponIconPanel"
	icon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_panel.custom_minimum_size = HUD_ICON_SIZE
	icon_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weapon_icon_box = t.flat_box(t.slot, HUD_ICON_CORNER)
	_weapon_icon_box.content_margin_left = HUD_ICON_PAD.x
	_weapon_icon_box.content_margin_right = HUD_ICON_PAD.x
	icon_panel.add_theme_stylebox_override(&"panel", _weapon_icon_box)
	row.add_child(icon_panel)
	_weapon_icon = t.label("", HUD_ICON_FONT_SIZE)
	_weapon_icon.name = "WeaponIcon"
	_weapon_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_panel.add_child(_weapon_icon)
	_weapon_label = t.label("", HUD_FONT_SIZE)
	_weapon_label.name = "WeaponLabel"
	_weapon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weapon_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_weapon_label)
	var gap: Control = Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size = Vector2(HUD_SLOT_GAP - HUD_GAP, 0.0)
	row.add_child(gap)
	for i: int in maxi(_arsenal.max_weapons - 1, 1):
		var chip: PanelContainer = _key_chip(t, false)
		row.add_child(chip)
		var other: Label = t.label("", HUD_SMALL_FONT_SIZE, t.texto_suave)
		other.name = "OutraArma" if i == 0 else "OutraArma%d" % (i + 1)
		other.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		other.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(other)
		_other_key_panels.append(chip)
		_other_keys.append(chip.get_child(0) as Label)
		_other_labels.append(other)
	_update_hud()


## A small rounded chip with a key ("1"/"2"): the hand's one outlined in cream, the other dim.
func _key_chip(t: HudTheme, active: bool) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = HUD_KEY_SIZE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var border: Color = t.texto if active else HudTheme.with_alpha(t.contorno, 0.7)
	p.add_theme_stylebox_override(&"panel", t.box(HudTheme.with_alpha(t.slot, t.slot_alpha), HUD_ICON_CORNER,
		border, 2 if active else 1))
	var l: Label = t.label("", HUD_SMALL_FONT_SIZE, t.texto if active else t.texto_suave)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## D-157: one row per upgrade (a dot of its colour + name, stacks and bonus, in cream), shown
## only with stacks; the rows change only when a stack is added or reset.
func _build_upgrades(t: HudTheme, col: Container) -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "UpgradeStacks"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 2)
	box.visible = false
	col.add_child(box)
	_up_box = box
	var list: Array[PickupItem] = []
	var set: PickupSet = PickupSet.get_default()
	if set != null:
		for it: PickupItem in set.items:
			if not it.is_weapon():
				list.append(it)
	# D-158: the own tomes of the level cards stack here too (hidden until picked).
	var lv: LevelingParams = LevelingParams.get_default()
	if lv != null:
		list.append_array(lv.tomes)
	for it: PickupItem in list:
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
		var l: Label = t.label("", HUD_FONT_SIZE)
		l.name = "UpgradeText_" + it.id
		row.add_child(l)
		box.add_child(row)
		_up_items.append(it)
		_up_labels.append(l)
		_up_rows.append(row)
		_up_shown.append(0)


func _update_hud() -> void:
	if _player == null:
		return
	var id: String = _player.get_weapon_id()
	var slot: int = _player.get_weapon_slot()
	if id != _shown_weapon or slot != _shown_slot:
		_show_weapons(id, slot)
	for k: int in _up_items.size():
		var stacks: int = _player.get_upgrade_stacks(_up_items[k].id)
		if stacks != _up_shown[k]:
			_show_upgrade(k, stacks)


func _show_weapons(id: String, slot: int) -> void:
	_shown_weapon = id
	_shown_slot = slot
	var w: PickupItem = _player.get_weapon()
	if w == null:
		w = _arsenal.get_weapon(id)
	_weapon_label.text = w.name if w != null else id
	_weapon_icon.text = w.icon if w != null else ""
	_weapon_icon_box.bg_color = w.color if w != null else Palette.AGUA_BASE
	_key_label.text = str(slot + 1)
	var ids: Array = _player.get_weapon_ids()
	var others: Array[int] = []
	for i: int in ids.size():
		if i != slot:
			others.append(i)
	for k: int in _other_labels.size():
		var shown: bool = k < others.size()
		_other_key_panels[k].visible = shown
		_other_labels[k].visible = shown
		if shown:
			_other_keys[k].text = str(others[k] + 1)
			_other_labels[k].text = _arsenal.item_name(str(ids[others[k]]))


## D-157: "Velocidade x2  +9%" (and "máx" at the cap); hidden without stacks.
func _show_upgrade(k: int, stacks: int) -> void:
	_up_shown[k] = stacks
	var it: PickupItem = _up_items[k]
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
