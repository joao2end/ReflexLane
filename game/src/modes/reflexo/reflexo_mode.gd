extends Node3D
## Reflexo mode (D-051): enemy skills (skillshot line, area circle, dash; D-064 slow
## bubble "bolha", fan of bolts "leque", heavy orb "orbe", expanding ring "anel", cone
## sweep "cone", boomerang "bumerangue") are
## launched at the player, who dodges by walking (right click), Q or Flash (D-032).
## Measures dodges, hits (D-025) and the reaction time from the warning to the
## first movement command. Numbers per elo in res://data/reflexo.tres (D-010).
## Ends at 5 minutes (D-008) or after max_hits hits. The player never dies.
## Contract: tests/CONTRATO_modo_reflexo.md.
## scenario_setup keys: elo, spawn ("auto" | "manual"), player_pos [x,y,z],
## spawn_interval, max_hits (overrides), skills [{type, from, to, at}];
## D-060 augments ("auto" | "manual" | "off"), seed (offer draw and arena,
## ReflexoArenas.pick), D-068 round_seconds (overrides the data; tests); D-061 arena
## (id; wins over the seed). The seed also fixes the automatic launch sequence (D-064).
## D-068: the match runs in rounds of round_seconds of match clock (RoundLabel shows the
## round and its countdown); with augments "auto" an offer opens at the end of every
## offer_every_rounds rounds (never at the start, never from dodges, never at the end of
## the last round). D-067: life cards raise the hit limit (get_max_hits) and heal as much.
## D-085 terrain ("auto" | "manual" | "off", default "off"): the floor runs as a road and
## its elements come with it (ReflexoTerrain child; tests/CONTRATO_terreno_reflexo.md);
## road_speed (>= 0) overrides the road speed of the elo. With the road on, the camera
## is a perspective camera behind the heroine looking toward the horizon (D-091,
## ReflexoRoadCamera).

## D-047 navigation (tests/CONTRATO_menu_resultado.md).
signal scene_requested(next: Node)

const DEFAULT_ELO: String = "bronze"
const SPAWN_AUTO: String = "auto"
const SPAWN_MANUAL: String = "manual"
const STATE_RUNNING: String = "running"
const STATE_TIME_UP: String = "time_up"
const STATE_MAX_HITS: String = "max_hits"
const ARENA_SIZE: Vector2 = Vector2(36.0, 36.0)
const CAMERA_ORTHO_SIZE: float = 24.0
const ACTION_MENU_BACK: StringName = &"menu_back"
const MS_PER_SECOND: float = 1000.0
## Automatic launch: skills come from this far around the player...
const SPAWN_DISTANCE: float = 10.0
## ...and lines keep going this far past the player.
const LINE_OVERSHOOT: float = 6.0
## A line may pass off-center by up to this fraction of its width (still covers the player).
const LINE_OFFSET_FRACTION: float = 0.3
## A circle center may be off the player by up to this fraction of its radius.
const CIRCLE_OFFSET_FRACTION: float = 0.6
## D-025: hit kind of each skill type.
const HIT_KINDS: Dictionary = {
	ReflexoSkill.TYPE_SKILLSHOT: KitingRun.HIT_PROJECTILE,
	ReflexoSkill.TYPE_CIRCLE: KitingRun.HIT_ABILITY,
	ReflexoSkill.TYPE_DASH: KitingRun.HIT_ABILITY,
	ReflexoSkill.TYPE_BOLHA: KitingRun.HIT_ABILITY,
	ReflexoSkill.TYPE_LEQUE: KitingRun.HIT_PROJECTILE,
	ReflexoSkill.TYPE_ORBE: KitingRun.HIT_PROJECTILE,
	ReflexoSkill.TYPE_ANEL: KitingRun.HIT_ABILITY,
	ReflexoSkill.TYPE_CONE: KitingRun.HIT_ABILITY,
	ReflexoSkill.TYPE_BUMERANGUE: KitingRun.HIT_PROJECTILE,
}
## D-079/D-085/D-025: hit kind of the road elements (hole, barrier crushing at the edge).
const HIT_TERRAIN: String = "terrain"
## D-064 bumerangue: the hit log says which pass touched ("ida" out, "volta" back).
const PASS_OUT: String = "ida"
const PASS_BACK: String = "volta"
## D-064: the boomerang turning at the tip reuses the Q dash whoosh (Kenney cloth swish).
const SFX_BOOMERANG_TURN: String = "q_dash"
## D-064 cone: on an automatic launch the wedge vertex sits this far from the player, its
## axis pointing at the player (tests/CONTRATO_perigos_reflexo.md, escape rule).
const CONE_ORIGIN_DISTANCE: float = 2.5
## The automatic cone axis may be off the player by up to this fraction of the half opening.
const CONE_AIM_FRACTION: float = 0.5
## D-064: the cone strike reuses the Q dash whoosh (Kenney cloth swish).
const SFX_CONE_STRIKE: String = "q_dash"
## The struck wedge flashes for this long after the strike (pooled, shared meshes).
const CONE_FLASH_SECONDS: float = 0.18
const CONE_FLASH_HEIGHT: float = 0.06
## D-064: an automatic ring is centered off the player by up to this fraction of its final
## radius (the player is always inside it at the warning).
const RING_OFFSET_FRACTION: float = 0.6
## D-064: the ring burst (edge starts growing) reuses the R ability sound (Kenney).
const SFX_RING_BURST: String = "ability_r"
## D-064: sound when a bubble pops on the player (the warning reuses skill_warn).
const SFX_BUBBLE_POP: String = "bubble_pop"
## D-064: the fan warning layers the enemy shot sound on top of skill_warn.
const SFX_FAN_WARN: String = "enemy_shot"
## D-064: the orb hit reuses the Tide Lance push sound (it knocks the player back).
## D-092: name of the E slot in the HUD.
const E_SLOT_TITLE: String = "Investida"
## D-106: name of the R slot with the road on (the hook).
const R_SLOT_TITLE: String = "Gancho"
## D-106: an automatic hazard never lands this close (m, on top of the body radius) to the
## ground under a ring (+ slack for the road speed changing during the warning).
const RING_HAZARD_CLEAR: float = 0.5
const RING_HAZARD_SLACK: float = 0.35
const SFX_ORB_HIT: String = "ability_e"
## D-064: seconds the orb knockback lasts (short push, not a player command).
const ORB_KNOCKBACK_SECONDS: float = 0.12
const HUD_SECONDS_STEP: float = 1.0
## D-088: extra seconds on each side of the "no stacking" window (one frame of slack).
const ROAD_AIM_SLACK: float = 0.02
## D-095: with the road on, an automatic traveller comes from the horizon down the road: its
## path (from -> to) turns at most this much (degrees) from the road direction.
const ROAD_TRAVEL_SPREAD_DEG: float = 30.0
## D-095: with the road on the ground marks are more discreet (alpha x this); terrain off = 1.
const ROAD_MARK_ALPHA: float = 0.45
## D-098 road fog (m): clear up to this past the spawn line, then a gradual rise this long to
## full penumbra (horizon); the shoulders stay clear this far past the road edge and darken
## over FOG_SIDE_RAMP. The fog rectangle reaches this far past the spawn line, this far behind
## the arena and this far past each road edge.
const FOG_CLEAR_PAST_SPAWN: float = 1.0
const FOG_HORIZON_RAMP: float = 18.0
const FOG_SIDE_CLEAR: float = 1.5
const FOG_SIDE_RAMP: float = 6.0
const FOG_PAST_SPAWN: float = 44.0
const FOG_BEHIND: float = 10.0
const FOG_SIDE_PAD: float = 10.0
const SECONDS_PER_MINUTE: int = 60
## D-061/D-062: node holding the terrain of the match arena.
const ARENA_NODE: String = "Arena3D"
## D-068 round label (tests/CONTRATO_aprimoramentos.md).
const ROUND_LABEL_NODE: String = "RoundLabel"
const ROUND_FONT: int = 36
## Below the HUD line (top left), centered.
const ROUND_TOP: float = 52.0
const ROUND_OUTLINE: int = 6
## Round ends compare the clock with this slack (float accumulation of the clock).
const ROUND_EPSILON: float = 0.0001
## D-109 "Leva N" banner: node name, font, outline, top offset (px) and fade at the wave start.
const BANNER_NODE: String = "LevaBanner"
const BANNER_FONT: int = 64
const BANNER_OUTLINE: int = 10
const BANNER_TOP: float = 150.0
const BANNER_FADE_SECONDS: float = 0.4
## D-109: an automatic hazard is launched only if it resolves before the wave ends (+ this slack).
const HAZARD_WAVE_SLACK: float = 0.4
## Area hazards (aimed around the player, not down the road) and the two sides of a search
## (constants: no array built per launch).
const AREA_TYPES: Array[String] = [ReflexoSkill.TYPE_CIRCLE, ReflexoSkill.TYPE_ANEL, ReflexoSkill.TYPE_CONE]
const SIDES: PackedInt32Array = [-1, 1]
## D-113: an automatic hazard aims at least this far (m, past her body radius) from every hole and
## barrier of the built track.
const TRACK_AIM_CLEAR: float = 0.45
## D-113: on the built track the cone vertex sits up the track from her, turned at most this much.
const TRACK_CONE_SPREAD_DEG: float = 50.0
## D-113: on the built track the time pacing of the automatic hazards is this many times the
## elo's (the launches due by her position come on top of it).
const TRACK_TIME_PACE: float = 1.5
const SIGNS: PackedFloat32Array = [1.0, -1.0]

var auto_navigate: bool = true

var _elo: String = DEFAULT_ELO
var _spawn_mode: String = SPAWN_AUTO
var _player_start: Vector3 = Vector3.ZERO
var _override_interval: float = -1.0
var _override_max_hits: int = -1
## Scheduled skills {type, from, to, at} not launched yet.
var _scheduled: Array[Dictionary] = []
var _params: ReflexoParams
var _elo_params: EloParams
var _clock: MatchClock
var _state: String = STATE_RUNNING
var _time: float = 0.0
var _spawn_left: float = 0.0
## D-080: beat grid of the soundtrack; automatic launches wait for its next point.
var _beat: BeatClock = BeatClock.from_params(MusicDirector.get_params())
var _next_id: int = 0
var _fired: int = 0
var _dodged: int = 0
var _hit: int = 0
var _reaction_sum_ms: float = 0.0
var _reaction_count: int = 0
var _hit_damage: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Shuffled bag of types for automatic launch (every ReflexoSkill.TYPES once per bag).
var _type_bag: Array[String] = []
## Skills in progress (children of Skills) and the free ones kept for reuse.
var _active: Array[ReflexoSkill] = []
var _pool: Array[ReflexoSkill] = []
var _swept: PackedVector3Array = PackedVector3Array()
## D-064 cone strike flashes (reused) and the seconds each one still shows.
var _cone_flashes: Array[MeshInstance3D] = []
var _cone_flash_left: PackedFloat32Array = PackedFloat32Array()
var _result: Dictionary = {}
var _result_screen: Node
var _paused: bool = false
var _pause_menu: PauseMenu
var _hud: Label
var _hud_seconds: float = 0.0
var _ability_hud: AbilityHud
var _arena_id: String = ""
## D-060 augment offers (ReflexoAugments child) and their setup keys.
var _augments: ReflexoAugments
var _augment_setting: String = ReflexoAugments.SETTING_AUTO
var _augment_seed: int = -1
var _round_override: float = -1.0
## D-068 rounds: current round (from 1), its end on the match clock, and whether the
## offer of its end is waiting for the choice (the round only turns after it).
var _round: int = 1
var _round_seconds: float = 30.0
var _round_end: float = 30.0
var _rounds_total: int = 10
var _offer_every_rounds: int = 2
var _round_pending: bool = false
var _round_label: Label
var _shown_round: int = -1
var _shown_round_seconds: int = -1
## D-067: life-card hits already turned into max hp.
var _bonus_hits: int = 0
var _blocked: int = 0
## Physics frame the open offer started (its frames do not count as reaction, D-060).
var _offer_frame: int = 0
## D-079 dynamic terrain (TerrenoDinamico child) and its setup key.
var _terrain: ReflexoTerrain
var _terrain_setting: String = ReflexoTerrain.SETTING_OFF
var _road_speed_override: float = -1.0
## D-088: point the automatic launch under way aims at (logged as `aim`; INF = none).
var _aim: Vector3 = Vector3.INF
## D-095: horizon gate and carriers of the hazards (road on only; null with terrain "off").
var _launchers: ReflexoLaunchers
## D-109 waves (scenario keys) and the "Leva N" banner (text changes only with the wave).
var _waves: bool = true
var _wave_start: int = 1
var _banner: Label
var _banner_wave: int = -1
## D-110 (waves on): scenario key hazard_start {level, debuted}; the wave whose hazard types were
## picked, the picked types (at most hazard_mix of the released ones, in launch order), the next
## one to launch and the music time of the last automatic launch.
var _haz_start: Dictionary = {}
var _haz_wave: int = -1
var _haz_pick: PackedStringArray = PackedStringArray()
var _haz_next: int = 0
var _last_auto_t: float = -INF
## D-113: the built track is on (the road stands still and she walks it); her starting `s` (the fog
## and the launcher gate follow her from there).
var _track_on: bool = false
var _follow_s0: float = 0.0

@onready var _player: Player = $Player
@onready var _skills_root: Node3D = $Skills


func scenario_setup(cfg: Dictionary) -> void:
	_elo = str(cfg.get("elo", DEFAULT_ELO))
	_spawn_mode = str(cfg.get("spawn", SPAWN_AUTO))
	_player_start = Arena.to_vec3(cfg.get("player_pos", null), Vector3.ZERO)
	if cfg.has("spawn_interval"):
		_override_interval = float(cfg["spawn_interval"])
	if cfg.has("max_hits"):
		_override_max_hits = int(cfg["max_hits"])
	_arena_id = str(cfg.get("arena", ""))
	var list: Variant = cfg.get("skills", [])
	if list is Array:
		for v: Variant in list:
			if v is Dictionary:
				_scheduled.append(v as Dictionary)
	_augment_setting = str(cfg.get("augments", ReflexoAugments.SETTING_AUTO))
	if cfg.has("seed"):
		_augment_seed = int(cfg["seed"])
	if cfg.has("round_seconds"):
		_round_override = float(cfg["round_seconds"])
	_terrain_setting = str(cfg.get("terrain", ReflexoTerrain.SETTING_OFF))
	if cfg.has("road_speed"):
		_road_speed_override = maxf(float(cfg["road_speed"]), 0.0)
	## D-109: the "auto" road comes in waves unless "waves": false (the continuous D-088 schedule,
	## kept for its tests); "wave_start" (tests) starts on that wave.
	_waves = bool(cfg.get("waves", true))
	_wave_start = maxi(int(cfg.get("wave_start", 1)), 1)
	## D-110 (tests): "hazard_start": {"level": L, "debuted": D} for the first wave with hazards.
	if cfg.get("hazard_start", null) is Dictionary:
		_haz_start = cfg["hazard_start"] as Dictionary


func _ready() -> void:
	_load_params()
	if _augment_seed >= 0:
		_rng.seed = _augment_seed
	else:
		_rng.randomize()
	var cam: Camera3D = Arena.build(self, Vector3.ZERO, ARENA_SIZE, CAMERA_ORTHO_SIZE)
	_build_arena()
	_hud = Arena.build_hud(self)
	var road_on: bool = _terrain_setting in [ReflexoTerrain.SETTING_AUTO, ReflexoTerrain.SETTING_MANUAL]
	_ability_hud = AbilityHud.build(self, _player, "", AbilityHud.ROAD_CONTROLS_HINT if road_on else "")
	_clock = MatchClock.new()
	_clock.finished.connect(_on_time_up)
	_player.position = _player_start
	_player.reset_physics_interpolation()
	_player.configure(_elo_params)
	## D-083: no range/aim indicator of the heroine in the Reflexo.
	_player.show_range_indicators = false
	_build_terrain()
	## D-110/D-002: with the waves at most max_hazards_in_air hazards fly at once: their nodes
	## are pooled now, never built mid-match.
	if _terrain.has_waves():
		var levas: LevasReflexo = LevasReflexo.load_data()
		var n_pool: int = levas.hazard_max_in_air() if levas != null else 0
		for i: int in n_pool:
			var s: ReflexoSkill = ReflexoSkill.new()
			_skills_root.add_child(s)
			s.warm_vfx()
			_skills_root.remove_child(s)
			_pool.append(s)
	if _terrain.get_setting() != ReflexoTerrain.SETTING_OFF:
		_frame_road(cam)
		_build_launchers()
	else:
		CameraCenter.attach(self, cam, _player, Vector3.ZERO)
	ReflexoSkill.set_mark_alpha(ROAD_MARK_ALPHA if _launchers != null else 1.0)
	## D-092: here the E is a dash through obstacles, kept on the road by the terrain.
	_player.e_dash_enabled = true
	_player.e_dash_resolver = Callable(_terrain, &"dash_destination")
	_ability_hud.get_slot("e").set_title(E_SLOT_TITLE)
	if road_on and _terrain.get_setting() != ReflexoTerrain.SETTING_OFF:
		_setup_road_kit()
	_build_prewarm(_player.position)
	_build_fog()
	## D-064 cone: the wedge meshes of this elo are built now, never mid-match.
	ReflexoSkill.cone_meshes(_params.cone_angle_deg, _params.cone_range)
	_player.command_issued.connect(_on_player_command)
	_hit_damage = _player.max_hp / float(maxi(_params.max_hits, 1))
	_spawn_left = _params.spawn_interval
	Log.event("reflexo", "started", {"elo": _elo, "spawn": _spawn_mode})
	_setup_augments()
	_terrain.set_rounds(_round_seconds, _rounds_total)
	_build_round_label()
	_build_banner()
	_update_hud()


## D-060/D-068: offers node (no offer at the start) and the round timing.
func _setup_augments() -> void:
	_augments = ReflexoAugments.new()
	_augments.name = ReflexoAugments.NODE_NAME
	add_child(_augments)
	_augments.setup(_player, _augment_setting, _augment_seed, get_max_hits)
	_augments.offer_opened.connect(_on_offer_opened)
	_augments.augment_chosen.connect(_on_augment_chosen)
	var data: AugmentSet = _augments.get_data()
	_round_seconds = _round_override if _round_override > 0.0 else data.round_seconds
	_offer_every_rounds = maxi(data.offer_every_rounds, 1)
	_round = 1
	_round_end = _round_seconds
	_rounds_total = ceili(_clock.duration / _round_seconds - ROUND_EPSILON)


func _build_round_label() -> void:
	_round_label = Label.new()
	_round_label.name = ROUND_LABEL_NODE
	_round_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_label.add_theme_font_size_override(&"font_size", ROUND_FONT)
	_round_label.add_theme_color_override(&"font_color", Palette.AGUA_ACENTO)
	_round_label.add_theme_color_override(&"font_outline_color", Palette.NEUTRO_ESCURO)
	_round_label.add_theme_constant_override(&"outline_size", ROUND_OUTLINE)
	_round_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_round_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_round_label.offset_top = ROUND_TOP
	_hud.get_parent().add_child(_round_label)
	_refresh_round_label()


func _load_params() -> void:
	var base: ReflexoParams = ReflexoTable.params(_elo)
	_elo_params = Difficulty.params(_elo)
	if base == null or _elo_params == null:
		push_warning("reflexo: unknown elo '%s', using %s" % [_elo, DEFAULT_ELO])
		_elo = DEFAULT_ELO
		base = ReflexoTable.params(_elo)
		_elo_params = Difficulty.params(_elo)
	_params = base
	if _override_interval > 0.0 or _override_max_hits > 0:
		_params = base.duplicate() as ReflexoParams
		if _override_interval > 0.0:
			_params.spawn_interval = _override_interval
		if _override_max_hits > 0:
			_params.max_hits = _override_max_hits


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Pooled skills are out of the tree: free them with the mode.
		for s: ReflexoSkill in _pool:
			s.free()
		_pool.clear()


# --- API (tests/CONTRATO_modo_reflexo.md) ---------------------------------------

func get_player() -> Player:
	return _player


## Prewarm (tests/CONTRATO_preaquecimento.md): PackedScenes and shared Materials shown
## later in the match, held for the whole match; built in _ready.
var _prewarm_list: Array = []
## D-073: hit flashes (with the heroine's 3, at most 8 impact nodes in the mode).
const IMPACT_POOL: int = 5
var _impacts: ProjectileImpacts


func get_prewarm_list() -> Array:
	return _prewarm_list


func _build_prewarm(at: Vector3) -> void:
	var list: Array = Prewarm.base_list()
	Prewarm.add_all(list, ReflexoSkill.shared_materials())
	Prewarm.add_all(list, TerrainPiece.shared_materials())
	if _launchers != null:
		Prewarm.add_all(list, ReflexoLaunchers.shared_materials())
	if _terrain != null:
		Prewarm.add_all(list, _terrain.shared_materials())
	ProjectileVfx.add_prewarm(list, ReflexoSkill.VFX_STYLES)
	_prewarm_list = list
	var warm: Prewarm = Prewarm.attach(self, list, at)
	ProjectileVfx.add_prewarm_copies(warm, ReflexoSkill.VFX_STYLES)
	## D-073: hit flashes of the projectile hazards (fixed pool in the mode tree).
	_impacts = ProjectileImpacts.new(IMPACT_POOL)
	add_child(_impacts)


## D-061: futuristic arena of the match (forced id > seed > --arena= > random).
func _build_arena() -> void:
	var ground: Node3D = get_node_or_null(^"Ground") as Node3D
	if ground != null:
		ground.visible = false
	if _arena_id != "" and not ReflexoArenas.is_valid(_arena_id):
		push_warning("reflexo: unknown arena '%s'" % _arena_id)
		_arena_id = ""
	if _arena_id == "" and _augment_seed >= 0:
		_arena_id = ReflexoArenas.pick(_augment_seed)
	if _arena_id == "":
		_arena_id = ReflexoArenas.from_args(OS.get_cmdline_user_args())
	if not ReflexoArenas.is_valid(_arena_id):
		_arena_id = ReflexoArenas.pick(_rng.randi())
	var layout: Dictionary = TerrainBuilder.load_layout(ReflexoArenas.layout_path(_arena_id))
	TerrainBuilder.build(self, layout, ReflexoArenas.library()).name = ARENA_NODE
	Log.event("reflexo", "arena", {"id": _arena_id})


func get_arena_id() -> String:
	return _arena_id


## D-078: fog of war over the match arena (same EloParams.vision_radius as the Kiting).
## Nothing is hidden here; the hazard warnings draw above it (FogOfWar.WARNING_RENDER_PRIORITY).
var _fog: FogOfWar


func get_fog() -> FogOfWar:
	return _fog


## Sight map of the arena: its layout over the ARENA_SIZE square (walls and props in it
## block the sight, the floor does not). D-098 with the road on: the fog covers the road from
## behind the camera to past the horizon gate and only rises past the spawn line (horizon).
func _build_fog() -> void:
	var layout: Dictionary = TerrainBuilder.load_layout(ReflexoArenas.layout_path(_arena_id)).duplicate()
	var half: Vector2 = ARENA_SIZE * 0.5
	var bounds: Rect2 = Rect2(-half, ARENA_SIZE)
	var road: bool = _terrain != null and _terrain.get_setting() != ReflexoTerrain.SETTING_OFF
	var spawn: float = TerrenoReflexoTable.load_table().spawn_distance
	if road:
		bounds = _road_fog_bounds(spawn)
	layout[TerrainMap.LAYOUT_BOUNDS] = [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y]
	layout["id"] = "reflexo_fog_" + _arena_id + ("_road" if road else "")
	var map: TerrainMap = TerrainMap.for_layout(layout, ReflexoArenas.library())
	_fog = FogOfWar.attach(self, map, _elo_params.vision_radius, _player, [])
	HeroLight.attach(_player, _fog.vision_radius)  # D-104: warm light following her
	if road:
		_fog.set_road_horizon(ReflexoTerrain.ROAD_DIRECTION, -spawn - FOG_CLEAR_PAST_SPAWN, FOG_HORIZON_RAMP,
			_terrain.half_road(), FOG_SIDE_CLEAR, FOG_SIDE_RAMP)


## D-098: world rectangle of the road fog: across the road and its shoulders, along it from
## behind the camera to FOG_PAST_SPAWN m past the spawn line (the gate and the horizon).
func _road_fog_bounds(spawn: float) -> Rect2:
	var a: Vector3 = _terrain.road_point(-spawn - FOG_PAST_SPAWN, -_terrain.half_road() - FOG_SIDE_PAD)
	var b: Vector3 = _terrain.road_point(ReflexoTerrain.ARENA_HALF + FOG_BEHIND, _terrain.half_road() + FOG_SIDE_PAD)
	var lo: Vector2 = Vector2(minf(a.x, b.x), minf(a.z, b.z))
	var hi: Vector2 = Vector2(maxf(a.x, b.x), maxf(a.z, b.z))
	return Rect2(lo, hi - lo)


func get_params() -> Resource:
	return _params


func get_active_skills() -> Array[ReflexoSkill]:
	return _active


func get_clock() -> MatchClock:
	return _clock


## D-080: the attack grid (musica.tres bpm, attack_subdivision).
func get_beat_clock() -> BeatClock:
	return _beat


## D-080: music time = match time (sum of fixed physics deltas).
func get_music_time() -> float:
	return _clock.elapsed if _clock != null else 0.0


func get_state() -> String:
	return _state


func get_hud() -> AbilityHud:
	return _ability_hud


func get_stats() -> Dictionary:
	return {
		"fired": _fired,
		"dodged": _dodged,
		"hit": _hit,
		"dodge_rate": _dodge_rate(),
		"avg_reaction_ms": _avg_reaction_ms(),
		"blocked": _blocked,
	}


# --- D-085 moving road (tests/CONTRATO_terreno_reflexo.md) --------------------------

func _build_terrain() -> void:
	_terrain = ReflexoTerrain.new()
	add_child(_terrain)
	_terrain.setup(_player, _terrain_setting, _elo, _augment_seed, _road_speed_override, _terrain_running,
		_on_terrain_hit, _beat)
	if _waves:
		_terrain.set_hazard_start(int(_haz_start.get("level", 0)), int(_haz_start.get("debuted", 0)))
		_terrain.enable_waves(_wave_start)
		_terrain.wave_changed.connect(_update_banner)
		## D-113: with the "auto" road the whole track is built now and she walks it.
		_track_on = _terrain.build_track(_clock.duration)
		_follow_s0 = _terrain.along(_player.global_position)
	## The road (with its own shoulders and rails) replaces the arena layout: its walls would
	## cut the road and hide the elements coming from the horizon.
	var arena: Node3D = get_node_or_null(NodePath(ARENA_NODE)) as Node3D
	if arena != null and _terrain.get_setting() != ReflexoTerrain.SETTING_OFF:
		arena.visible = false


## D-106 (road on only): E always dashes forward, R is the hook on the floating rings, Space
## jumps in place (the jump physics of the road, D-097).
func _setup_road_kit() -> void:
	var table: TerrenoReflexoTable = TerrenoReflexoTable.load_table()
	_player.road_forward = -ReflexoTerrain.ROAD_DIRECTION
	_player.r_hook_enabled = true
	_player.space_jump_enabled = true
	_player.hook_rings = Callable(_terrain, &"get_rings")
	_player.hook_ring_position = Callable(_terrain, &"ring_position")
	_player.road_gravity = table.jump_gravity
	_player.road_air_control = table.air_control
	## D-109: momentum, lean and the physical reactions to the road elements.
	_player.setup_road_motion(table)
	_player.floor_probe = Callable(_terrain, &"sticky_near")
	_ability_hud.get_slot("r").set_title(R_SLOT_TITLE)


## D-106: a floating ring now at `center` (y = height of its center), riding the road; -1 with
## terrain "off" or the match over.
func add_ring(center: Vector3) -> int:
	if _terrain == null or _state != STATE_RUNNING:
		return -1
	return _terrain.add_ring(center)


func get_rings() -> Array:
	return _terrain.get_rings() if _terrain != null else []


## D-091 camera with the road on (replaces the D-085 orthographic framing): a perspective
## camera behind and above the heroine looking down the road (ReflexoRoadCamera), following
## her. The space bar centering of the iso view (CameraCenter) is not needed: it always follows.
func _frame_road(cam: Camera3D) -> void:
	var table: TerrenoReflexoTable = TerrenoReflexoTable.load_table()
	ReflexoRoadCamera.attach(self, cam, _player, _terrain, table.road_camera_fov)
	## The depth of field was set for the iso view: recompute it for this framing.
	for n: Node in get_children():
		if n is SceneEnvironment:
			(n as SceneEnvironment).apply_all()


## D-095: the gate past the spawn line and the pooled carriers (contract: node "Lancadores").
func _build_launchers() -> void:
	_launchers = ReflexoLaunchers.new()
	add_child(_launchers)
	_launchers.setup(_terrain, TerrenoReflexoTable.load_table().spawn_distance)


## D-095: launch point of hazard `id` (INF with terrain "off" or unknown id).
func get_hazard_origin(id: int) -> Vector3:
	if _launchers != null:
		for s: ReflexoSkill in _active:
			if s.id == id:
				return s.launch_origin
	return Vector3(INF, INF, INF)


## D-095: the visible projectile flying from the origin of hazard `id` (null when none).
func get_hazard_carrier(id: int) -> Node3D:
	return _launchers.carrier_of(id) if _launchers != null else null


func get_road_offset() -> float:
	return _terrain.get_road_offset() if _terrain != null else 0.0


func get_road_speed() -> float:
	return _terrain.get_road_speed() if _terrain != null else 0.0


func get_road_direction() -> Vector3:
	return ReflexoTerrain.ROAD_DIRECTION


## D-088 lanes of the road (lane 0 on the negative across side; across = (-dir.z, dir.x)).
func get_lane_count() -> int:
	return _terrain.get_lane_count() if _terrain != null else 0


func get_lane_width() -> float:
	return _terrain.get_lane_width() if _terrain != null else 0.0


func get_lane_center(i: int) -> float:
	return _terrain.get_lane_center(i) if _terrain != null else 0.0


## D-109 waves: wave now (the next one in a breather; 0 before the first or without waves),
## breather, step of the curve.
func get_wave() -> int:
	return _terrain.get_wave() if _terrain != null else 0


func is_breather() -> bool:
	return _terrain != null and _terrain.is_breather()


func get_wave_level() -> int:
	return _terrain.get_wave_level() if _terrain != null else 0


## D-113 built track (tests/CONTRATO_pista_d113.md): every element of it ({id, type, rect, section,
## needs, pattern_seq}), its rings, length, sections, the progress of the sections, the `s` of
## progress 0, her progress and the tide's. Empty / 0 without the track ("off", "manual",
## "waves": false).
func get_track() -> Array:
	return _terrain.get_track() if _terrain != null else []


func get_track_rings() -> Array:
	return _terrain.get_track_rings() if _terrain != null else []


func get_track_length() -> float:
	return _terrain.get_track_length() if _terrain != null else 0.0


func get_section_count() -> int:
	return _terrain.get_section_count() if _terrain != null else 0


func get_section_range(n: int) -> Vector2:
	return _terrain.get_section_range(n) if _terrain != null else Vector2.ZERO


func get_track_origin() -> float:
	return _terrain.get_track_origin() if _terrain != null else 0.0


func get_progress() -> float:
	return _terrain.get_progress() if _terrain != null else 0.0


func get_tide_progress() -> float:
	return _terrain.get_tide_progress() if _terrain != null else 0.0


## D-109: big "Leva N" banner, shown in the breather before wave N (and before the first wave),
## fading out in the first BANNER_FADE_SECONDS of the wave.
func _build_banner() -> void:
	_banner = Label.new()
	_banner.name = BANNER_NODE
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override(&"font_size", BANNER_FONT)
	_banner.add_theme_color_override(&"font_color", Palette.AGUA_ACENTO)
	_banner.add_theme_color_override(&"font_outline_color", Palette.NEUTRO_ESCURO)
	_banner.add_theme_constant_override(&"outline_size", BANNER_OUTLINE)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = BANNER_TOP
	_banner.visible = false
	_hud.get_parent().add_child(_banner)
	_update_banner()


func _update_banner() -> void:
	if _banner == null or _terrain == null or not _terrain.has_waves():
		return
	var w: int = _terrain.get_wave()
	var show_n: int = -1
	var alpha: float = 1.0
	if _state == STATE_RUNNING:
		if w == 0:
			show_n = _wave_start
		elif _terrain.is_breather():
			show_n = w
		elif _terrain.wave_elapsed() < BANNER_FADE_SECONDS:
			show_n = w
			alpha = 1.0 - _terrain.wave_elapsed() / BANNER_FADE_SECONDS
	_banner.visible = show_n > 0
	if show_n <= 0:
		return
	if show_n != _banner_wave:
		_banner_wave = show_n
		_banner.text = _terrain.wave_banner(show_n)
	_banner.modulate.a = alpha


func get_terrain_setting() -> String:
	return _terrain.get_setting() if _terrain != null else ReflexoTerrain.SETTING_OFF


## A road element live now at `center`; -1 with terrain "off", an unknown type or the match over.
func add_terrain(type: String, center: Vector3, size: float = -1.0) -> int:
	if _terrain == null or _state != STATE_RUNNING:
		return -1
	return _terrain.add(type, center, size)


func get_terrain_patches() -> Array:
	return _terrain.patches() if _terrain != null else []


func get_floor_type(x: float, z: float) -> String:
	return _terrain.floor_type(x, z) if _terrain != null else ReflexoTerrain.FLOOR_NORMAL


func get_ground_height(x: float, z: float) -> float:
	return _terrain.ground_height(x, z) if _terrain != null else 0.0


func is_walkable(x: float, z: float) -> bool:
	if _terrain != null:
		return _terrain.is_walkable(x, z)
	return absf(x) < ARENA_SIZE.x * 0.5 and absf(z) < ARENA_SIZE.y * 0.5


func _terrain_running() -> bool:
	return _state == STATE_RUNNING and not is_choosing_augment()


## D-085: the player fell in hole `id` (or barrier `id` crushed her at the edge) and is back
## on the floor at `respawn`: one hit.
func _on_terrain_hit(id: int, type: String, rect: Rect2, respawn: Vector3) -> void:
	if _state != STATE_RUNNING:
		return
	var kind: String = HIT_TERRAIN
	if _player.get_shield_charges() > 0:
		_blocked += 1
		Log.event("reflexo", "blocked", {"id": id, "type": type})
		_player.take_hit(_hit_damage, "reflexo_" + type, kind)
		_update_hud()
		return
	_hit += 1
	Log.event("reflexo", "hit", {
		"id": id, "type": type, "kind": kind, "rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
		"respawn": [respawn.x, respawn.z],
	})
	_terrain.on_hit()
	_player.take_hit(_hit_damage, "reflexo_" + type, kind)
	_update_hud()
	if _hit >= get_max_hits():
		_end(STATE_MAX_HITS)


# --- D-060 augments (tests/CONTRATO_aprimoramentos.md) ----------------------------

func is_choosing_augment() -> bool:
	return _augments != null and _augments.is_choosing()


func get_augment_offer() -> Array:
	return _augments.get_offer() if _augments != null else []


func choose_augment(index: int) -> bool:
	return _augments != null and _augments.choose(index)


func open_augment_offer() -> bool:
	return _open_offer(ReflexoAugments.REASON_MANUAL, _round)


## D-068: `reason` (round, manual) and `round_number` go to augment/offered.
func _open_offer(reason: String, round_number: int) -> bool:
	if _augments == null or _state != STATE_RUNNING:
		return false
	var opened: bool = _augments.open(_clock.elapsed, reason, round_number)
	if opened:
		_refresh_round_label()
		_update_hud()
	return opened


# --- D-068 rounds / D-067 life ----------------------------------------------------

func get_round() -> int:
	return _round


func get_round_time_left() -> float:
	if _round_pending or _clock == null:
		return 0.0
	return maxf(_round_end - _clock.elapsed, 0.0)


## D-067: hit limit of the match = max_hits of the elo (or override) + life cards.
func get_max_hits() -> int:
	var bonus: int = roundi(_player.get_stat("max_hits_bonus")) if _player != null else 0
	return _params.max_hits + bonus


## Turns every round whose end the clock reached; at the end of every
## offer_every_rounds rounds ("auto") the offer opens and the round waits for the choice.
func _check_rounds() -> void:
	while not _round_pending and _state == STATE_RUNNING and _clock.elapsed + ROUND_EPSILON >= _round_end:
		if _round_end >= _clock.duration - ROUND_EPSILON:
			break  # the end of the last round is the end of the match
		if _augment_setting == ReflexoAugments.SETTING_AUTO and _round % _offer_every_rounds == 0:
			if _open_offer(ReflexoAugments.REASON_ROUND, _round):
				_round_pending = true
				break
		_next_round()
	_refresh_round_label()


func _next_round() -> void:
	_round += 1
	_round_end += _round_seconds
	Log.event("reflexo", "round", {"round": _round, "at_s": _clock.elapsed})
	if _terrain != null:
		_terrain.on_round(_round)


## Text only changes when the round or the whole second changes (no per-frame strings).
func _refresh_round_label() -> void:
	if _round_label == null:
		return
	var secs: int = ceili(get_round_time_left() - ROUND_EPSILON)
	if secs == _shown_round_seconds and _round == _shown_round:
		return
	_shown_round_seconds = secs
	_shown_round = _round
	var offer_round: bool = _augment_setting == ReflexoAugments.SETTING_AUTO \
		and _round % _offer_every_rounds == 0 and _round < _rounds_total
	_round_label.text = "Turno %d/%d  ·  %d s%s" % [_round, _rounds_total, secs,
		"  ·  carta no fim" if offer_round else ""]


## D-067: life cards turn their hits into max hp and heal the same amount.
func _apply_life_bonus() -> void:
	var bonus: int = roundi(_player.get_stat("max_hits_bonus"))
	var extra: int = bonus - _bonus_hits
	_bonus_hits = bonus
	if extra <= 0:
		return
	var gain: float = float(extra) * _hit_damage
	_player.max_hp += gain
	_player.hp = _player.hp + gain


func get_chosen_augments() -> Array:
	return _augments.get_chosen() if _augments != null else []


func get_augment_stacks(id: String) -> int:
	return _augments.get_stacks(id) if _augments != null else 0


func get_augment_overlay() -> Control:
	return _augments.get_overlay() if _augments != null else null


func _on_offer_opened() -> void:
	_offer_frame = Engine.get_physics_frames()


## The frames spent choosing do not count as reaction time of pending warnings.
func _on_augment_chosen(_id: String, _index: int) -> void:
	var paused: int = Engine.get_physics_frames() - _offer_frame
	for s: ReflexoSkill in _active:
		if s.reaction_frame < 0:
			s.warn_frame += paused
	_apply_life_bonus()
	if _round_pending:
		_round_pending = false
		_next_round()
	_refresh_round_label()
	_update_hud()


## Launches a skill now; returns its id, or -1 (unknown type / match over).
func fire_skill(type: String, from: Vector3, to: Vector3) -> int:
	if _state != STATE_RUNNING or not HIT_KINDS.has(type):
		return -1
	var warn: float = _warn_of(type) + _player.get_stat("warn_bonus_seconds")
	var skill_speed: float = 0.0
	var skill_size: float = _params.circle_radius
	match type:
		ReflexoSkill.TYPE_SKILLSHOT:
			skill_speed = _params.skillshot_speed
			skill_size = _params.skillshot_width
		ReflexoSkill.TYPE_DASH:
			skill_speed = _params.dash_speed
			skill_size = _params.dash_width
		ReflexoSkill.TYPE_BOLHA:
			skill_speed = _params.bolha_speed
			skill_size = _params.bolha_radius
		ReflexoSkill.TYPE_LEQUE:
			skill_speed = _params.leque_speed
			skill_size = _params.leque_width
		ReflexoSkill.TYPE_ORBE:
			skill_speed = _params.orbe_speed
			skill_size = _params.orbe_radius
		ReflexoSkill.TYPE_ANEL:
			skill_speed = _params.anel_max_radius / _params.anel_expand_seconds
			skill_size = _params.anel_max_radius
		ReflexoSkill.TYPE_CONE:
			skill_size = _params.cone_range
		ReflexoSkill.TYPE_BUMERANGUE:
			skill_speed = _params.bumerangue_speed
			skill_size = _params.bumerangue_width
	var s: ReflexoSkill
	if _pool.is_empty():
		s = ReflexoSkill.new()
	else:
		s = _pool.pop_back() as ReflexoSkill
	var id: int = _next_id
	_next_id += 1
	s.launch(id, type, from, to, warn, skill_speed, skill_size, Engine.get_physics_frames(),
		_params.leque_count, _params.leque_spread_deg, _params.anel_width, _params.cone_angle_deg,
		_params.bumerangue_range)
	_skills_root.add_child(s)
	_active.append(s)
	_fired += 1
	var warn_data: Dictionary = {
		"id": id, "type": type, "from": [from.x, from.z], "to": [to.x, to.z], "warn_s": warn, "t": _time,
	}
	if _launchers != null:
		s.launch_origin = _launchers.launch(s)
		warn_data["origin"] = [s.launch_origin.x, s.launch_origin.y, s.launch_origin.z]
	if _aim.is_finite():
		warn_data["aim"] = [_aim.x, _aim.z]
		_aim = Vector3.INF
	if type == ReflexoSkill.TYPE_LEQUE:
		warn_data["count"] = s.bolt_count
	elif type == ReflexoSkill.TYPE_ANEL:
		warn_data["radius"] = skill_size
	elif type == ReflexoSkill.TYPE_CONE:
		warn_data["angle_deg"] = _params.cone_angle_deg
		warn_data["range"] = skill_size
	elif type == ReflexoSkill.TYPE_BUMERANGUE:
		warn_data["range"] = _params.bumerangue_range
		warn_data["tip"] = [s.tip.x, s.tip.z]
	Log.event("reflexo", "warn", warn_data)
	Sfx.play("skill_warn", from)
	if type == ReflexoSkill.TYPE_LEQUE:
		Sfx.play(SFX_FAN_WARN, from)
	return id


## D-109: seconds from the launch of an automatic hazard of `type` to its hit/dodge (warning +
## the whole path of a traveller, the boomerang both ways, the ring growing) + slack.
func _hazard_seconds(type: String) -> float:
	var travel: float = 0.0
	var path: float = SPAWN_DISTANCE + LINE_OVERSHOOT
	match type:
		ReflexoSkill.TYPE_SKILLSHOT:
			travel = path / maxf(_params.skillshot_speed, 0.1)
		ReflexoSkill.TYPE_DASH:
			travel = path / maxf(_params.dash_speed, 0.1)
		ReflexoSkill.TYPE_BOLHA:
			travel = path / maxf(_params.bolha_speed, 0.1)
		ReflexoSkill.TYPE_LEQUE:
			travel = path / maxf(_params.leque_speed, 0.1)
		ReflexoSkill.TYPE_ORBE:
			travel = path / maxf(_params.orbe_speed, 0.1)
		ReflexoSkill.TYPE_BUMERANGUE:
			travel = 2.0 * _params.bumerangue_range / maxf(_params.bumerangue_speed, 0.1)
		ReflexoSkill.TYPE_ANEL:
			travel = _params.anel_expand_seconds
	return _warn_of(type) + _player.get_stat("warn_bonus_seconds") + travel + HAZARD_WAVE_SLACK


func _warn_of(type: String) -> float:
	match type:
		ReflexoSkill.TYPE_SKILLSHOT:
			return _params.skillshot_warn
		ReflexoSkill.TYPE_DASH:
			return _params.dash_warn
		ReflexoSkill.TYPE_BOLHA:
			return _params.bolha_warn
		ReflexoSkill.TYPE_LEQUE:
			return _params.leque_warn
		ReflexoSkill.TYPE_ORBE:
			return _params.orbe_warn
		ReflexoSkill.TYPE_ANEL:
			return _params.anel_warn
		ReflexoSkill.TYPE_CONE:
			return _params.cone_warn
		ReflexoSkill.TYPE_BUMERANGUE:
			return _params.bumerangue_warn
	return _params.circle_warn


# --- loop ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _paused or _state != STATE_RUNNING or is_choosing_augment():
		return
	_time += delta
	_launch_scheduled()
	if _spawn_mode == SPAWN_AUTO and _terrain != null and _terrain.has_waves():
		_tick_wave_launch(delta)
	elif _spawn_mode == SPAWN_AUTO:
		_spawn_left -= delta
		# D-080: the launch due waits for the next point of the beat grid.
		if _spawn_left <= 0.0 and _beat.crossed_grid(_time, delta):
			_spawn_left += _params.spawn_interval
			var fired: int = _fired
			_fire_auto()
			if _fired == fired:
				_spawn_left -= _params.spawn_interval  # D-088: postponed to the next grid point
			else:
				var g: float = float(_beat.grid_index_at(_time)) * _beat.grid_seconds()
				MusicDirector.enemy_hit(MusicDirector.enemy_voice(1), g)
	_tick_skills(delta)
	if _track_on:
		## D-113: the road fog and the launcher gate stay ahead of her as she walks the track.
		var ds: float = _terrain.along(_player.global_position) - _follow_s0
		_fog.set_road_shift(ds)
		if _launchers != null:
			_launchers.set_follow(ds)
	if _launchers != null:
		_launchers.tick(delta)
	_tick_cone_flashes(delta)
	_update_banner()
	if _state != STATE_RUNNING:
		return
	_clock.tick(delta)
	MusicDirector.follow_match_time(_clock.elapsed)
	MusicDirector.set_intensity(MusicDirector.intensity_for(_active.size()))
	if _state == STATE_RUNNING:
		_check_rounds()
	_hud_seconds += delta
	if _hud_seconds >= HUD_SECONDS_STEP:
		_hud_seconds = 0.0
		_update_hud()


func _launch_scheduled() -> void:
	var i: int = _scheduled.size() - 1
	while i >= 0:
		var d: Dictionary = _scheduled[i]
		if _time + ReflexoSkill.TIME_EPSILON >= float(d.get("at", 0.0)):
			_scheduled.remove_at(i)
			fire_skill(str(d.get("type", "")), Arena.to_vec3(d.get("from", null)), Arena.to_vec3(d.get("to", null)))
		i -= 1


## Automatic launch: aimed at the player from a random direction around it. D-088 with the
## road on: aimed at a lane where no obstacle arrives around the same moment (the player's
## lane when free, else the nearest free one; none free = wait for the next grid point), and
## (D-090) a line hazard runs along the road when the escape across it would not fit.
func _fire_auto() -> void:
	if _type_bag.is_empty():
		for t: String in ReflexoSkill.TYPES:
			_type_bag.append(t)
		for i: int in range(_type_bag.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var tmp: String = _type_bag[i]
			_type_bag[i] = _type_bag[j]
			_type_bag[j] = tmp
	if _aim_auto(_type_bag[_type_bag.size() - 1]):
		_type_bag.pop_back()


## D-110 (waves on): one automatic launch at most per beat grid point, only inside a wave with
## hazards, below its cap in the air and at least its minimum interval after the last launch
## (any type), with the elo's spawn_interval as the slowest pace. A refused launch waits for the
## next grid point without piling up (no burst when a wave opens).
func _tick_wave_launch(delta: float) -> void:
	_spawn_left = maxf(_spawn_left - delta, 0.0)
	## D-113: on the built track a launch is also due when she reaches the next mark of the
	## section (by her position), before the time pacing.
	var due: bool = _track_on and _terrain.hazard_due()
	if (_spawn_left > 0.0 and not due) or not _beat.crossed_grid(_time, delta):
		return
	if _terrain.get_hazard_level() < 0 or _terrain.is_breather():
		return
	if _active.size() >= _terrain.get_hazard_max_in_air():
		return
	var gap: float = _terrain.get_hazard_min_interval()
	if _time - _last_auto_t < gap - ReflexoSkill.TIME_EPSILON:
		return
	if _haz_wave != _terrain.get_wave():
		_plan_hazard_wave()
	if _haz_pick.is_empty():
		return
	var fired: int = _fired
	_aim_auto(_haz_pick[_haz_next % _haz_pick.size()])
	if _fired == fired:
		return
	_haz_next += 1
	_last_auto_t = _time
	_spawn_left = maxf(_params.spawn_interval, gap)
	if _track_on:
		## D-113: the hazards are drawn as she walks (the marks of the section); standing still they
		## keep coming by time, at a slower pace.
		_spawn_left *= TRACK_TIME_PACE
		_terrain.hazard_launched()
	var g: float = float(_beat.grid_index_at(_time)) * _beat.grid_seconds()
	MusicDirector.enemy_hit(MusicDirector.enemy_voice(1), g)


## D-110: the hazard types of the wave now: at most hazard_mix of the released ones (only the
## new one on a debut), picked and ordered with the match seed. Once per wave.
func _plan_hazard_wave() -> void:
	_haz_wave = _terrain.get_wave()
	_haz_next = 0
	var pool: PackedStringArray = _terrain.get_hazard_types()
	_haz_pick = pool.duplicate()
	for i: int in range(_haz_pick.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: String = _haz_pick[i]
		_haz_pick[i] = _haz_pick[j]
		_haz_pick[j] = tmp
	_haz_pick.resize(mini(_haz_pick.size(), maxi(_terrain.get_hazard_mix(), 0)))


## Aims and launches an automatic hazard of `type`. False when it waits for the next grid point
## before its type is used (no wave room, no free lane); true once aimed (the launch itself may
## still wait, D-106).
func _aim_auto(type: String) -> bool:
	## D-109: with the waves, only inside a wave (from hazard_first_wave) and resolving in it.
	if _terrain != null and not _terrain.hazards_open(_hazard_seconds(type)):
		return false
	var me: Vector3 = Vector3(_player.global_position.x, 0.0, _player.global_position.z)
	var road: bool = _terrain != null and _terrain.get_setting() != ReflexoTerrain.SETTING_OFF
	if road:
		## D-113: on the built track the obstacles stand still: the aim keeps clear of them (never
		## the same place and moment as an obstacle).
		var aim: Vector3 = _terrain.free_aim(me, _player.get_stat("body_radius") + TRACK_AIM_CLEAR) if _track_on \
			else _road_aim(type, me)
		if not aim.is_finite():
			return false
		me = aim
		_aim = aim
	_launch_auto(type, me, road)
	return true


func _launch_auto(type: String, me: Vector3, road: bool) -> void:
	var a: float = _rng.randf() * TAU
	var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
	if road and not (type in AREA_TYPES):
		## D-095: from the horizon gate, down the road (the same draw turned into the spread).
		var turn: float = (a / TAU * 2.0 - 1.0) * deg_to_rad(ROAD_TRAVEL_SPREAD_DEG)
		dir = (-ReflexoTerrain.ROAD_DIRECTION).rotated(Vector3.UP, turn)
		dir = _line_dir_in_road(type, dir)
	var from: Vector3 = me + dir * SPAWN_DISTANCE
	if type == ReflexoSkill.TYPE_CIRCLE:
		var b: float = _rng.randf() * TAU
		var off: float = _rng.randf() * _params.circle_radius * CIRCLE_OFFSET_FRACTION
		_fire_auto_clear(type, from, me + Vector3(cos(b), 0.0, sin(b)) * off, road)
		return
	if type == ReflexoSkill.TYPE_ANEL:
		var c: float = _rng.randf() * TAU
		var ring_off: float = _rng.randf() * _params.anel_max_radius * RING_OFFSET_FRACTION
		_fire_auto_clear(type, from, me + Vector3(cos(c), 0.0, sin(c)) * ring_off, road)
		return
	if type == ReflexoSkill.TYPE_CONE:
		if _track_on:
			## D-113: she walks the track forward: the vertex is up the track from her (the wedge
			## opens back over her), so walking on past the vertex is a way out as well as sideways.
			var tilt: float = (a / TAU * 2.0 - 1.0) * deg_to_rad(TRACK_CONE_SPREAD_DEG)
			dir = (-ReflexoTerrain.ROAD_DIRECTION).rotated(Vector3.UP, tilt)
		## Vertex CONE_ORIGIN_DISTANCE away, axis toward the player turned a bit (still inside).
		var apex: Vector3 = me + dir * CONE_ORIGIN_DISTANCE
		var turn: float = _rng.randf_range(-1.0, 1.0) * deg_to_rad(_params.cone_angle_deg) * 0.5 * CONE_AIM_FRACTION
		_fire_auto_clear(type, apex, apex + (-dir).rotated(Vector3.UP, turn) * _params.cone_range, road)
		return
	var width: float = _params.dash_width
	match type:
		ReflexoSkill.TYPE_SKILLSHOT:
			width = _params.skillshot_width
		ReflexoSkill.TYPE_BOLHA:
			width = _params.bolha_radius * 2.0
		ReflexoSkill.TYPE_LEQUE:
			width = _params.leque_width
		ReflexoSkill.TYPE_ORBE:
			width = _params.orbe_radius * 2.0
		ReflexoSkill.TYPE_BUMERANGUE:
			width = _params.bumerangue_width
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * _rng.randf_range(-1.0, 1.0) * width * LINE_OFFSET_FRACTION
	_fire_auto_clear(type, from + side, me + side - dir * LINE_OVERSHOOT, road)


## D-106: with the road on, an automatic hazard whose target would land under a ring waits for
## the next grid point (the ring is an escape route; like D-088 (5), no stacking on it).
func _fire_auto_clear(type: String, from: Vector3, to: Vector3, road: bool) -> void:
	if road:
		var warn: float = _warn_of(type) + _player.get_stat("warn_bonus_seconds")
		var clear: float = _player.get_stat("body_radius") + RING_HAZARD_CLEAR + RING_HAZARD_SLACK
		if not _terrain.ring_clear(to, warn, clear):
			return
	fire_skill(type, from, to)


## D-088 item 5: the point an automatic hazard aims at with the road on: the player (or, if an
## obstacle arrives on her lane around the hazard, the center of the nearest lane with none,
## at her height along the road). INF = every lane is busy now.
func _road_aim(type: String, me: Vector3) -> Vector3:
	var warn: float = _warn_of(type) + _player.get_stat("warn_bonus_seconds")
	var slack: float = _terrain.no_stack_seconds() + ROAD_AIM_SLACK
	var busy: int = _terrain.busy_lanes(_time - slack, _time + warn + slack)
	var lanes: int = _terrain.get_lane_count()
	var mine: int = _terrain.lane_at(_terrain.across(me))
	if busy & (1 << mine) == 0:
		return me
	var best: int = -1
	for d: int in range(1, lanes):
		for side: int in SIDES:
			var i: int = mine + d * side
			if best < 0 and i >= 0 and i < lanes and busy & (1 << i) == 0:
				best = i
		if best >= 0:
			break
	if best < 0:
		return Vector3(INF, INF, INF)
	return _terrain.road_point(_terrain.along(me), _terrain.get_lane_center(best))


## D-090: a line hazard whose sideways escape (half width + body, either side) from the player
## would leave the road runs along the road instead.
func _line_dir_in_road(type: String, dir: Vector3) -> Vector3:
	var size: float = _params.dash_width * 0.5
	match type:
		ReflexoSkill.TYPE_SKILLSHOT:
			size = _params.skillshot_width * 0.5
		ReflexoSkill.TYPE_BOLHA:
			size = _params.bolha_radius
		ReflexoSkill.TYPE_LEQUE:
			size = _params.leque_width * 0.5
		ReflexoSkill.TYPE_ORBE:
			size = _params.orbe_radius
		ReflexoSkill.TYPE_BUMERANGUE:
			size = _params.bumerangue_width * 0.5
	var need: float = size + _player.get_stat("body_radius")
	var p: Vector3 = _player.global_position
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
	for k: float in SIGNS:
		if _inside_road(p + side * k * need):
			return dir
	return -ReflexoTerrain.ROAD_DIRECTION


func _inside_road(p: Vector3) -> bool:
	var body: float = _player.get_stat("body_radius")
	if _track_on:
		return absf(_terrain.across(p)) <= _terrain.half_road() - body
	return absf(_terrain.across(p)) <= _terrain.half_road() - body 		and absf(_terrain.along(p)) <= ReflexoTerrain.ARENA_HALF - body


## Advances every skill; resolves each exactly once (hit or dodge).
func _tick_skills(delta: float) -> void:
	var me: Vector3 = _player.global_position
	var body: float = _player.get_stat("body_radius")
	var i: int = _active.size() - 1
	while i >= 0:
		var s: ReflexoSkill = _active[i]
		s.advance(delta, _swept)
		if s.is_line():
			if s.turned_now:
				s.turned_now = false
				Sfx.play(SFX_BOOMERANG_TURN, s.tip)
			var pair: int = _touched_pair(me, s.contact_radius() + body)
			if pair >= 0:
				var pass_name: String = ""
				if s.is_boomerang():
					pass_name = PASS_BACK if pair >= s.return_pair else PASS_OUT
				_resolve_hit(i, pass_name)
			elif s.finished_travel():
				_resolve_dodge(i)
		elif s.is_ring():
			if not s.is_warning():
				if s.burst_now:
					Sfx.play(SFX_RING_BURST, s.target)
				if _ring_touches(s, _ground_dist(me, s.target), body):
					_resolve_hit(i)
				elif s.finished_expanding():
					_resolve_dodge(i)
		elif s.is_cone():
			if not s.is_warning():
				_flash_cone(s)
				if _cone_distance(me, s.origin, s.axis_dir(), s.cone_angle * 0.5, s.size) <= body:
					_resolve_hit(i)
				else:
					_resolve_dodge(i)
		elif not s.is_warning():
			if _ground_dist(me, s.target) <= s.size + body:
				_resolve_hit(i)
			else:
				_resolve_dodge(i)
		if _state != STATE_RUNNING:
			return
		i = mini(i - 1, _active.size() - 1)


## D-064 cone strike: sound and a short flash of the whole wedge (pooled nodes, shared meshes).
func _flash_cone(s: ReflexoSkill) -> void:
	Sfx.play(SFX_CONE_STRIKE, s.origin)
	var k: int = 0
	while k < _cone_flashes.size() and _cone_flash_left[k] > 0.0:
		k += 1
	if k == _cone_flashes.size():
		var fresh: MeshInstance3D = MeshInstance3D.new()
		fresh.name = "ConeFlash%d" % k
		fresh.material_override = ReflexoSkill.strike_material()
		fresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_skills_root.add_child(fresh)
		_cone_flashes.append(fresh)
		_cone_flash_left.append(0.0)
	var mi: MeshInstance3D = _cone_flashes[k]
	mi.mesh = ReflexoSkill.cone_meshes(rad_to_deg(s.cone_angle), s.size)[0]
	mi.position = Vector3(s.origin.x, CONE_FLASH_HEIGHT, s.origin.z)
	mi.rotation = Vector3(0.0, atan2(s.axis_dir().x, s.axis_dir().z), 0.0)
	mi.scale = Vector3(s.size, 1.0, s.size)
	mi.visible = true
	_cone_flash_left[k] = CONE_FLASH_SECONDS


func _tick_cone_flashes(delta: float) -> void:
	for k: int in _cone_flashes.size():
		if _cone_flash_left[k] <= 0.0:
			continue
		_cone_flash_left[k] -= delta
		if _cone_flash_left[k] <= 0.0:
			_cone_flashes[k].visible = false


## D-064 cone: ground distance from `p` to the wedge (vertex `apex`, unit `axis`, half opening
## `half` rad, reach `reach`); 0 = inside. The body touches it when the distance <= body radius.
static func _cone_distance(p: Vector3, apex: Vector3, axis: Vector3, half: float, reach: float) -> float:
	var v: Vector2 = Vector2(p.x - apex.x, p.z - apex.z)
	var dist: float = v.length()
	if dist <= 0.000001:
		return 0.0
	var u: Vector2 = Vector2(axis.x, axis.z).normalized()
	var ang: float = absf(u.angle_to(v))
	if ang <= half:
		return maxf(dist - reach, 0.0)
	var side: float = 1.0 if u.cross(v) >= 0.0 else -1.0
	var edge: Vector2 = u.rotated(half * side) * reach
	var t: float = clampf(v.dot(edge) / edge.length_squared(), 0.0, 1.0)
	return v.distance_to(edge * t)


## Index of the first segment the hazard swept this step (pairs in _swept: one per line, one
## per leque bolt, one per boomerang pass) that passes within `reach` of `me`; -1 = none.
func _touched_pair(me: Vector3, reach: float) -> int:
	var k: int = 0
	while k + 1 < _swept.size():
		if _ground_dist_to_segment(me, _swept[k], _swept[k + 1]) <= reach:
			return k >> 1
		k += 2
	return -1


## D-064 anel: the band [R - width, R] touches a body of radius `body` at `d` m from the center
## for some front R swept this step (front_before .. front).
static func _ring_touches(s: ReflexoSkill, d: float, body: float) -> bool:
	return s.front >= d - body and s.front_before <= d + body + s.band_width


## `pass_name`: boomerang pass that touched ("" for the other types; not logged then).
func _resolve_hit(index: int, pass_name: String = "") -> void:
	var s: ReflexoSkill = _active[index]
	if bool(ReflexoSkill.GROUNDED.get(s.type, false)) and _player.is_airborne():
		_resolve_dodge(index, true)  # D-085: in the air over a ground hazard
		return
	var kind: String = str(HIT_KINDS[s.type])
	if _player.get_shield_charges() > 0:
		_resolve_block(index, kind)
		return
	_hit += 1
	var hit_data: Dictionary = {"id": s.id, "type": s.type, "kind": kind}
	if pass_name != "":
		hit_data["pass"] = pass_name
	Log.event("reflexo", "hit", hit_data)
	if _terrain != null:
		_terrain.on_hit()
	_show_impact(s)
	_recycle(index)
	_player.take_hit(_hit_damage, "reflexo_" + s.type, kind)
	if s.type == ReflexoSkill.TYPE_BOLHA:
		_player.apply_slow(_params.bolha_slow_factor, _params.bolha_slow_seconds)
		Sfx.play(SFX_BUBBLE_POP, _player.global_position)
	elif s.type == ReflexoSkill.TYPE_ORBE:
		_knock_back_player(s.travel_dir(), _params.orbe_knockback)
		Sfx.play(SFX_ORB_HIT, _player.global_position)
	_update_hud()
	if _hit >= get_max_hits():
		_end(STATE_MAX_HITS)


## D-064: the orb pushes the player `distance` m along `dir` (kept inside the arena).
func _knock_back_player(dir: Vector3, distance: float) -> void:
	if distance <= 0.0:
		return
	var body: float = _player.get_stat("body_radius")
	var half_x: float = ARENA_SIZE.x * 0.5 - body
	var half_z: float = ARENA_SIZE.y * 0.5 - body
	var start: Vector3 = _player.global_position
	var dest: Vector3 = start + Vector3(dir.x, 0.0, dir.z) * distance
	if _track_on:
		## D-113: on the built track only the rails hold her (the terrain keeps her on the road).
		var c: float = _terrain.across(dest)
		var lim: float = _terrain.half_road() - body
		dest = _terrain.road_point(_terrain.along(dest), clampf(c, -lim, lim))
	else:
		dest.x = clampf(dest.x, -half_x, half_x)
		dest.z = clampf(dest.z, -half_z, half_z)
	var offset: Vector3 = Vector3(dest.x - start.x, 0.0, dest.z - start.z)
	if offset.dot(dir) <= 0.0:
		return
	_player.push(offset, ORB_KNOCKBACK_SECONDS)


## D-060: a shield charge absorbs the hit (not a hit, not a dodge, no max_hits).
func _resolve_block(index: int, kind: String) -> void:
	var s: ReflexoSkill = _active[index]
	_blocked += 1
	Log.event("reflexo", "blocked", {"id": s.id, "type": s.type})
	_show_impact(s)
	_recycle(index)
	_player.take_hit(_hit_damage, "reflexo_" + s.type, kind)
	_update_hud()


## D-073: the hit flash of a projectile hazard where the player was struck.
func _show_impact(s: ReflexoSkill) -> void:
	var style: int = s.impact_style()
	if style >= 0 and _impacts != null:
		_impacts.spawn(_player.global_position, style, s.impact_size())


func _resolve_dodge(index: int, airborne: bool = false) -> void:
	var s: ReflexoSkill = _active[index]
	var reaction: float = -1.0
	if s.reaction_frame >= 0:
		reaction = float(s.reaction_frame - s.warn_frame) * MS_PER_SECOND / float(Engine.physics_ticks_per_second)
		_reaction_sum_ms += reaction
		_reaction_count += 1
	_dodged += 1
	var dodge_data: Dictionary = {"id": s.id, "type": s.type, "reaction_ms": reaction}
	if airborne:
		dodge_data["airborne"] = true
	Log.event("reflexo", "dodge", dodge_data)
	if not airborne:
		_graze_refund(s)
	_recycle(index)
	_update_hud()


## D-099: a hazard dodged by a hair (area edge within body + e_dash_graze_distance of her
## center) takes e_dash_graze_refund seconds off the E dash cooldown.
func _graze_refund(s: ReflexoSkill) -> void:
	var kit: KitParams = _player.kit
	if not _player.e_dash_enabled or kit == null or _player.cooldown_remaining("e") <= 0.0:
		return
	var body: float = _player.get_stat("body_radius")
	if _edge_distance(s, _player.global_position) > body + kit.e_dash_graze_distance:
		return
	var taken: float = _player.refund_cooldown("e", kit.e_dash_graze_refund)
	if taken > 0.0:
		Log.event("combat", "e_refund", {"seconds": taken, "id": s.id})


## Ground distance from `p` to the edge of the hazard's area (0 inside).
func _edge_distance(s: ReflexoSkill, p: Vector3) -> float:
	if s.is_cone():
		return _cone_distance(p, s.origin, s.axis_dir(), s.cone_angle * 0.5, s.size)
	if s.is_ring():
		return maxf(absf(_ground_dist(p, s.target) - s.size) - s.band_width * 0.5, 0.0)
	if s.is_line():
		return maxf(_ground_dist_to_segment(p, s.origin, s.target) - s.contact_radius(), 0.0)
	return maxf(_ground_dist(p, s.target) - s.contact_radius(), 0.0)


func _recycle(index: int) -> void:
	var s: ReflexoSkill = _active[index]
	_active.remove_at(index)
	_skills_root.remove_child(s)
	_pool.append(s)


## First movement command (move, Flash, Q) after each warning = its reaction.
func _on_player_command() -> void:
	var frame: int = Engine.get_physics_frames()
	for s: ReflexoSkill in _active:
		if s.reaction_frame < 0:
			s.reaction_frame = frame


func _on_time_up() -> void:
	if _state == STATE_RUNNING:
		_end(STATE_TIME_UP)


func _end(state: String) -> void:
	_state = state
	while not _active.is_empty():
		_recycle(_active.size() - 1)
	if _launchers != null:
		_launchers.clear()
	for mi: MeshInstance3D in _cone_flashes:
		mi.visible = false
	_player.set_active(false)
	Sfx.play("match_end")
	Log.event("reflexo", "ended", {
		"state": state, "dodged": _dodged, "hit": _hit, "avg_reaction_ms": _avg_reaction_ms(),
		"seconds": _clock.elapsed, "elo": _elo,
	})
	_update_hud()
	if _round_label != null:
		var last: int = clampi(ceili(_clock.elapsed / _round_seconds - ROUND_EPSILON), 1, _rounds_total)
		_round_label.text = "Turno %d/%d  ·  fim" % [last, _rounds_total]
	_result = MatchResult.reflexo(_elo, state, _dodged, _hit, _avg_reaction_ms(), _clock.elapsed)
	ProgressStore.record_match(_result)
	_result["augments"] = get_chosen_augments()
	_result_screen = Flow.show_result(self, _result, auto_navigate)


func _dodge_rate() -> float:
	var total: int = _dodged + _hit
	return float(_dodged) / float(total) if total > 0 else 0.0


func _avg_reaction_ms() -> float:
	return _reaction_sum_ms / float(_reaction_count) if _reaction_count > 0 else -1.0


static func _ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Ground distance from `p` to the segment a-b.
static func _ground_dist_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2: Vector2 = Vector2(p.x, p.z)
	var a2: Vector2 = Vector2(a.x, a.z)
	var ab: Vector2 = Vector2(b.x, b.z) - a2
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0:
		return p2.distance_to(a2)
	var t: float = clampf((p2 - a2).dot(ab) / len_sq, 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


func _update_hud() -> void:
	if _hud == null or _clock == null:
		return
	var left: int = ceili(_clock.remaining())
	var avg: float = _avg_reaction_ms()
	var reaction: String = "%d ms" % roundi(avg) if avg >= 0.0 else "-"
	var status: String = ""
	match _state:
		STATE_TIME_UP:
			status = "  -  TEMPO ESGOTADO"
		STATE_MAX_HITS:
			status = "  -  LIMITE DE ACERTOS"
	_hud.text = "Reflexo  %s  |  %d:%02d  |  Desvios %d  |  Acertos %d/%d  |  Reação média %s%s" % [
		Flow.elo_name(_elo), left / SECONDS_PER_MINUTE, left % SECONDS_PER_MINUTE,
		_dodged, _hit, get_max_hits(), reaction, status]


# --- D-047: menu / result navigation -------------------------------------------

func get_elo() -> String:
	return _elo


func get_result() -> Dictionary:
	return _result


func get_result_screen() -> Node:
	return _result_screen


func back_to_menu() -> void:
	if _pause_menu != null:
		_pause_menu.restore_music()
	var next: Node = Flow.build_menu()
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


## D-102: ESC pauses the match (mode level, never get_tree().paused); see PauseMenu.
func is_paused() -> bool:
	return _paused


func get_pause_menu() -> Node:
	return _pause_menu


func pause() -> void:
	if _paused or not _can_pause():
		return
	if _pause_menu == null:
		_pause_menu = PauseMenu.attach(self)
		_pause_menu.continue_requested.connect(resume)
		_pause_menu.quit_confirmed.connect(back_to_menu)
	_paused = true
	_pause_menu.engage(self)


func resume() -> void:
	if not _paused:
		return
	_paused = false
	_pause_menu.release()


func _can_pause() -> bool:
	return _state == STATE_RUNNING and not is_choosing_augment()


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(ACTION_MENU_BACK):
		return
	get_viewport().set_input_as_handled()
	if _paused:
		_pause_menu.handle_back()
	elif _can_pause():
		pause()
	elif _state != STATE_RUNNING:
		back_to_menu()  # the result screen is open: ESC leaves it (D-047)
