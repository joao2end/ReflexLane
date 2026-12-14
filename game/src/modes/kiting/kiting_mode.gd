extends Node3D
## Kiting mode (D-006, D-024): survive enemies that chase you, phase n has n enemies
## (melee chasers and, from phase 3, shooters: KitingRun.enemy_types_for_phase, D-030; D-105
## adds the Gosmento, whose goo leaves slowing puddles (KitingHazards), and the Atordoador,
## whose slow bolt stuns; the composition comes from res://data/kiting_submodos.tres).
## D-023/D-037: a hit restarts the current phase: enemies (position, hp) and the
## player (position, hp, target, pending commands) go back to the phase start
## state (plus a short grace period) and projectiles in flight vanish; the run
## only ends on win or time up.
## scenario_setup keys: elo, phase, player_pos [x,y,z], enemies: each [x,y,z]
## (melee) or {"pos": [x,y,z], "type": "melee" | "ranged" | "goo" | "stunner"} (the starting phase
## spawns exactly these, whatever the phase count), and enemies_passive (bool:
## enemies neither move nor attack, for ability drills), duration_s (D-094) and submode
## (D-096: "misto" default, "range" only shooters, "melee" only melee, "survivor").
## D-096 Survivor: no phases, elo or duration; enemies spawn without end outside the
## heroine's sight (curve in res://data/survivor.tres, units of its base_elo), hits only
## take hp, and the match ends when she dies (time survived + kills, record saved).
## D-093: pickups (bool, default true: collectible weapons/buffs on the map, KitingPickups;
## false = none, e.g. BalanceRunner) and pickup_respawn_seconds (float, tests only).
## The pickups exist in every submode (D-096), the Survivor included.
## D-107: map_seed (int, fixes the seed of the semantic map; else the data's map_seed, and
## with -1 a new seed every match).

## D-047 navigation (tests/CONTRATO_menu_resultado.md).
signal scene_requested(next: Node)

const DEFAULT_ELO: String = "bronze"
const ENEMY_SPAWN_RADIUS: float = 8.0
## Bug 1: a new phase's enemies spawn at least the player's attack range (+ margin)
## away from her. Tried in order: ring radii around the arena center, each at
## SPAWN_ROTATIONS rotations of the ring; the first radius whose best rotation keeps
## that distance wins (else the best of all).
const SPAWN_RADII: PackedFloat32Array = [8.0, 11.0, 5.0, 12.5]
const SPAWN_ROTATIONS: int = 24
const SPAWN_MARGIN: float = 1.0
## Pause between clearing a phase and spawning the next one.
const PHASE_BREAK_SECONDS: float = 1.0
## Grace after a phase restart so the player is not hit again instantly.
const RESTART_GRACE_SECONDS: float = 1.0
const ARENA_SIZE: Vector2 = Vector2(30.0, 30.0)
const CAMERA_ORTHO_SIZE: float = 24.0
const ACTION_MENU_BACK: StringName = &"menu_back"
## D-070/D-074: the futuristic explorable map, built once from data (terrain library +
## layout, TerrainBuilder/MultiMesh) under ARENA_NODE; TerrainMap gives the walkable
## ground, heights, paths and wall collisions (layer Player.WALL_LAYER, for the E).
const LAYOUT_PATH: String = "res://data/terreno/layouts/kiting_futurista.json"
const LIBRARY_PATH: String = "res://data/terreno/modulos.tres"
const ARENA_NODE: String = "Arena3D"
## D-101/D-107: scenery decoration (nature + ruin props around the map) of the semantic map:
## SemanticMapGenerator applies the rules of SEMANTIC_PATH with the match seed and
## DecorationBuilder draws the items once into their own node, outside Arena3D; the blended
## ground (Chao3D, BlendedGround) paints the terrain types (tests/CONTRATO_mapa_semantico.md).
const SEMANTIC_PATH: String = SemanticMapRules.KITING_PATH
const DECORATION_NODE: String = "Decoracao3D"
## New seeds stay positive 31-bit ints.
const SEED_MASK: int = 0x7fffffff
## The camera focus stays this far (m) inside the map edges (D-074).
const CAMERA_EDGE_MARGIN: float = 8.0
## D-096 Survivor spawns: a walkable point between vision + MARGIN and vision + MARGIN + BAND
## (m, on the ground) from the heroine, so it is never inside her sight but comes soon.
const SURVIVOR_SPAWN_MARGIN: float = 2.0
const SURVIVOR_SPAWN_BAND: float = 10.0
## Random tries for a spawn point (near band first, then anywhere on the map).
const SURVIVOR_SPAWN_TRIES: int = 48
## Fixed seed of the spawn points (same map, same run, same places).
const SURVIVOR_SPAWN_SEED: int = 96
## How often (s) the Survivor HUD clock is redrawn.
const SURVIVOR_HUD_PERIOD: float = 0.25
## D-105: flight look of the goo (D-073).
const GOO_VFX_STYLES: PackedInt32Array = [ProjectileVfx.STYLE_GOO]
## Shield block flash (the water of the heroine).
const BLOCK_IMPACT_SIZE: float = 1.2

var auto_navigate: bool = true
var _result: Dictionary = {}
var _result_screen: Node
var _paused: bool = false
var _pause_menu: PauseMenu

var _elo: String = DEFAULT_ELO
## D-094: training length (scenario_setup "duration_s").
var _duration_s: float = Rules.MAX_MATCH_SECONDS
var _start_phase: int = 1
## D-096: the Kiting submode (KitingRun.SUBMODES).
var _submode: String = KitingRun.SUBMODE_MISTO
## D-096 Survivor: the curve, kills by the heroine, time since the last spawn, the
## shooter accumulator (deterministic mix) and the spawn point RNG.
var _survivor: SurvivorParams
var _kills: int = 0
var _since_spawn: float = 0.0
var _shooter_acc: float = 0.0
## D-105: the Gosmento / Atordoador accumulators of the Survivor mix.
var _goo_acc: float = 0.0
var _stunner_acc: float = 0.0
var _spawn_rng: RandomNumberGenerator
var _spawned: int = 0
var _hud_left: float = 0.0
var _player_start: Vector3 = Vector3.ZERO
var _custom_enemy_positions: Array[Vector3] = []
var _custom_enemy_types: Array[String] = []
var _enemies_passive: bool = false
## Where the current phase's enemies started (reused by a restart, D-023).
var _phase_enemy_positions: Array[Vector3] = []
var _phase_enemy_types: Array[String] = []
## Where the player stood when the current phase began (restored by a restart, D-037).
var _phase_player_position: Vector3 = Vector3.ZERO
var _params: EloParams
var _run: KitingRun
## Shared with Player.targets: mutate in place, never reassign.
var _enemies: Array[Unit] = []
var _break_left: float = -1.0
var _hud: Label
## Projectiles in flight (children of Projectiles) and the free ones kept for reuse.
var _projectiles: Array[KitingProjectile] = []
var _projectile_pool: Array[KitingProjectile] = []
## D-073: hit flashes of the shooter projectiles (fixed pool in the mode tree).
var _impacts: ProjectileImpacts
## D-044: ability bar + controls hint.
var _ability_hud: AbilityHud
## Dead enemies playing their death animation (out of Enemies and of the target list).
var _dying_root: Node3D
## Living enemies taken off the field by a phase restart, placed again by the restart
## instead of building new models (D-002: no instancing hitch on every hit).
var _spare: Array[KitingEnemy] = []
var _map: TerrainMap
## D-075: fog of war (built once, survives phase restarts).
var _fog: FogOfWar
## D-080: beat grid of the soundtrack (enemy attacks start on it, match time).
var _beat: BeatClock = BeatClock.from_params(MusicDirector.get_params())
## D-086: the camera controller.
var _camera: CameraFollow
## D-093: collectibles on the map (null when scenario_setup "pickups" is false).
var _pickups_enabled: bool = true
var _pickup_respawn_override: float = -1.0
var _pickups: KitingPickups
## D-107: seed asked by scenario_setup ("map_seed", -1 = none), seed in use and the terrain
## field of this match.
var _seed_override: int = -1
var _map_seed: int = 0
var _terrain_field: TerrainField
## D-105: goos in flight, puddles and the gooed state of the heroine.
var _hazards: KitingHazards

@onready var _player: Player = $Player
@onready var _enemies_root: Node3D = $Enemies
@onready var _projectiles_root: Node3D = $Projectiles


func scenario_setup(cfg: Dictionary) -> void:
	_elo = str(cfg.get("elo", DEFAULT_ELO))
	_start_phase = int(cfg.get("phase", 1))
	_duration_s = maxf(float(cfg.get("duration_s", Rules.MAX_MATCH_SECONDS)), 1.0)
	var sub: String = str(cfg.get("submode", KitingRun.SUBMODE_MISTO))
	_submode = sub if KitingRun.SUBMODES.has(sub) else KitingRun.SUBMODE_MISTO
	_player_start = Arena.to_vec3(cfg.get("player_pos", null), Vector3.ZERO)
	_enemies_passive = bool(cfg.get("enemies_passive", false))
	_pickups_enabled = bool(cfg.get("pickups", true))
	_pickup_respawn_override = float(cfg.get("pickup_respawn_seconds", -1.0))
	if cfg.has("map_seed"):
		_seed_override = maxi(int(cfg["map_seed"]), 0)
	var list: Variant = cfg.get("enemies", [])
	if list is Array:
		for v: Variant in list:
			var kind: String = KitingRun.ENEMY_MELEE
			var pos: Variant = v
			if v is Dictionary:
				var d: Dictionary = v
				pos = d.get("pos", null)
				kind = str(d.get("type", KitingRun.ENEMY_MELEE))
			_custom_enemy_positions.append(Arena.to_vec3(pos))
			_custom_enemy_types.append(kind)


func _ready() -> void:
	_params = Difficulty.params(_elo)
	if _params == null:
		# D-096: the Survivor has no elo (its result carries none), no warning for it.
		if _submode != KitingRun.SUBMODE_SURVIVOR:
			push_warning("kiting: unknown elo '%s', using %s" % [_elo, DEFAULT_ELO])
		_elo = DEFAULT_ELO
		_params = Difficulty.params(_elo)
	if _submode == KitingRun.SUBMODE_SURVIVOR:
		# D-096: the Survivor ignores the chosen elo (its curve has a base elo).
		_survivor = SurvivorParams.get_default()
		var base: EloParams = Difficulty.params(_survivor.base_elo)
		if base != null:
			_params = base
		_spawn_rng = RandomNumberGenerator.new()
		_spawn_rng.seed = SURVIVOR_SPAWN_SEED
	else:
		# D-096: Range/Melee numbers = the elo's times the submode multipliers (Misto: as is).
		_params = KitingSubmodes.params(_elo, _submode)
	var cam: Camera3D = Arena.build(self, Vector3.ZERO, ARENA_SIZE, CAMERA_ORTHO_SIZE)
	_build_map()
	_player.terrain = _map
	_hud = Arena.build_hud(self)
	_ability_hud = AbilityHud.build(self, _player, AbilityHud.CAMERA_LOCK_HINT)
	_dying_root = Node3D.new()
	_dying_root.name = "Dying"
	add_child(_dying_root)
	_run = KitingRun.new(_elo, _start_phase, _duration_s, _submode)
	_run.ended.connect(_on_run_ended)
	_run.phase_restarted.connect(_on_phase_restarted)
	_player.position = _on_ground(_player_start)
	_player.reset_physics_interpolation()
	# D-086: LoL-style camera (locked follow by default, Y frees it), no fixed clearing view.
	_camera = CameraFollow.attach(self, cam, _player, Vector3.ZERO, _map.bounds, CAMERA_EDGE_MARGIN)
	_player.configure(_params)
	_build_prewarm(_player.position)
	_player.targets = _enemies
	_player.hit_taken.connect(_on_player_hit)
	_player.attach_fx(self)
	_hazards = KitingHazards.attach(self, _player, _params, _on_ground)
	_impacts = ProjectileImpacts.new(KitingProjectile.IMPACT_POOL)
	add_child(_impacts)
	# D-059: nobody stands on top of anybody (runs after every unit moved).
	var sep: UnitSeparation = UnitSeparation.attach(self, _player, [_enemies])
	sep.set_bounds(Vector3.ZERO, ARENA_SIZE)
	sep.terrain = _map
	_fog = FogOfWar.attach(self, _map, _params.vision_radius, _player, [_enemies, _projectiles])
	HeroLight.attach(_player, _fog.vision_radius)  # D-104: warm light following her
	# D-093/D-096: the map collectibles exist in every submode, the Survivor included.
	if _pickups_enabled:
		_pickups = KitingPickups.attach(self, PickupSet.get_default(), _player, _fog, _run, _map,
				_pickup_respawn_override)
	Log.event("kiting", "started", {"elo": _elo, "phase": _run.phase, "submode": _submode})
	if _run.is_survivor():
		_custom_enemy_positions.clear()
		_custom_enemy_types.clear()
		_update_hud()
	else:
		_spawn_phase()


func get_player() -> Player:
	return _player


## D-086: the node that drives the camera (lock/free, edge pan, drag).
func get_camera_controller() -> CameraFollow:
	return _camera


## D-093: the collectibles of the map (node "Pickups"), or null without them.
func get_pickups() -> KitingPickups:
	return _pickups


## D-075: the fog of war of this match.
func get_fog() -> FogOfWar:
	return _fog


## D-074 map queries (tests/CONTRATO_mapa_kiting.md): playable rect (x, z).
func get_map_bounds() -> Rect2:
	return _map.bounds


## D-107: seed of the semantic map of this match.
func get_map_seed() -> int:
	return _map_seed


## D-107: terrain-type field of this match (TerrainField: type_at, weights_at, get_rect).
func get_terrain_field() -> TerrainField:
	return _terrain_field


## The center of a unit may stand at (x, z).
func is_walkable(x: float, z: float) -> bool:
	return _map.is_walkable(x, z)


## Top of the walkable ground at (x, z): 0 on the floor, higher on platforms and ramps.
func get_ground_height(x: float, z: float) -> float:
	return _map.get_ground_height(x, z)


## Terrain (Arena3D, drawn from the layout), its walkable map and wall collisions; the
## placeholder ground plane hides under it.
func _build_map() -> void:
	var ground: Node3D = get_node_or_null(^"Ground") as Node3D
	if ground != null:
		ground.visible = false
	var layout: Dictionary = TerrainBuilder.load_layout(LAYOUT_PATH)
	var library: TerrainLibrary = load(LIBRARY_PATH) as TerrainLibrary
	TerrainBuilder.build(self, layout, library).name = ARENA_NODE
	_map = TerrainMap.for_layout(layout, library)
	# D-107: the semantic map of this match (seed: scenario_setup, else the data, else new).
	var rules: SemanticMapRules = load(SEMANTIC_PATH) as SemanticMapRules
	_map_seed = _seed_override
	if _map_seed < 0:
		_map_seed = rules.map_seed if rules.map_seed >= 0 else (randi() & SEED_MASK)
	var gen: Dictionary = SemanticMapGenerator.generate(layout, library, rules, _map_seed)
	_terrain_field = gen["field"] as TerrainField
	BlendedGround.build(self, layout, library, _terrain_field, rules)
	DecorationBuilder.build(self, gen, library).name = DECORATION_NODE
	_map.build_collision(self, Player.WALL_LAYER)
	Vagalumes.attach(self, _map.bounds)  # D-104: fireflies off the walkable cells (pool)


func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _map.get_ground_height(p.x, p.z), p.z)


## Prewarm (tests/CONTRATO_preaquecimento.md): PackedScenes and shared Materials shown
## later in the match, held for the whole match; built in _ready.
var _prewarm_list: Array = []


func get_prewarm_list() -> Array:
	return _prewarm_list


func _build_prewarm(at: Vector3) -> void:
	var list: Array = Prewarm.base_list()
	Prewarm.add_unit(list, KitingEnemy.MODEL, Palette.TIME_INIMIGO, KitingEnemy.BODY_RADIUS, Palette.TIME_INIMIGO)
	Prewarm.add_all(list, KitingShooter.shared_materials())
	# D-105: the Gosmento and the Atordoador (tints, telegraphs), goo, mark, puddle, the
	# stunning bolt, the shield bubble and the stun sparks.
	Prewarm.add_all(list, KitingShooter.materials_for(KitingRun.ENEMY_GOO))
	Prewarm.add_all(list, KitingShooter.materials_for(KitingRun.ENEMY_STUNNER))
	Prewarm.add_all(list, KitingHazards.shared_materials())
	Prewarm.add_all(list, _player.get_fx().shield_and_stun_materials())
	Prewarm.add_all(list, KitingProjectile.shared_materials())
	Prewarm.add_all(list, TerrainPiece.shared_materials())
	ProjectileVfx.add_prewarm(list, KitingProjectile.VFX_STYLES)
	ProjectileVfx.add_prewarm(list, GOO_VFX_STYLES)
	if _pickups_enabled:
		Prewarm.add_all(list, KitingPickups.shared_materials(PickupSet.get_default()))
	_prewarm_list = list
	var warm: Prewarm = Prewarm.attach(self, list, at)
	ProjectileVfx.add_prewarm_copies(warm, KitingProjectile.VFX_STYLES)
	ProjectileVfx.add_prewarm_copies(warm, GOO_VFX_STYLES)


func get_hud() -> AbilityHud:
	return _ability_hud


func get_enemies() -> Array[Unit]:
	return _enemies


func get_duration_s() -> float:
	return _duration_s


func get_run() -> KitingRun:
	return _run


## D-096: "misto", "range", "melee" or "survivor".
func get_submode() -> String:
	return _submode


## Enemies killed by the heroine in this match.
func get_kills() -> int:
	return _kills


## D-096: the Survivor curve (res://data/survivor.tres; also outside the Survivor).
func get_survivor_params() -> SurvivorParams:
	return _survivor if _survivor != null else SurvivorParams.get_default()


## D-096: the Survivor level now (SurvivorParams.at(match time)).
func get_survivor_level() -> Dictionary:
	return get_survivor_params().at(_run.clock.elapsed)


## D-080: the attack grid (musica.tres bpm, attack_subdivision).
func get_beat_clock() -> BeatClock:
	return _beat


## D-080: music time = match time (sum of fixed physics deltas).
func get_music_time() -> float:
	return _run.clock.elapsed


func get_projectiles() -> Array[KitingProjectile]:
	return _projectiles


## D-105: the numbers in use (submode multipliers applied; the Survivor: its base elo).
func get_params() -> EloParams:
	return _params


## D-105: a goo from `from` that lands on `to` after goo_flight_seconds (the Gosmento's path).
func fire_goo(from: Vector3, to: Vector3, by: String = "test") -> Node3D:
	return _hazards.throw_goo(from, to, by)


## D-105: a stunning bolt from `from` toward `to` (the Atordoador's path).
func fire_stun(from: Vector3, to: Vector3, by: String = "test") -> Node3D:
	var pr: KitingProjectile = _take_projectile()
	pr.launch_stun(from, to, _params, by)
	pr.visible = _fog.is_point_visible(from.x, from.z)
	_projectiles_root.add_child(pr)
	_projectiles.append(pr)
	Log.event("combat", "stun_fired", {"by": by})
	Sfx.play("stun_shot", from)
	return pr


## D-105: a puddle at `at` for `seconds` (< 0 = goo_puddle_seconds).
func spawn_puddle(at: Vector3, seconds: float = -1.0, by: String = "test") -> Node3D:
	return _hazards.spawn_puddle(at, seconds, by)


## D-105: goos in flight.
func get_goo_throws() -> Array[KitingGoo]:
	return _hazards.get_throws()


## D-105: puddles on the ground.
func get_puddles() -> Array[KitingPuddle]:
	return _hazards.get_puddles()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Pooled projectiles are out of the tree: free them with the mode.
		for pr: KitingProjectile in _projectile_pool:
			pr.free()
		_projectile_pool.clear()
		for e: KitingEnemy in _spare:
			e.free()
		_spare.clear()


func _physics_process(delta: float) -> void:
	if _paused or not _run.is_running():
		return
	_run.tick(delta)
	MusicDirector.follow_match_time(_run.clock.elapsed)
	MusicDirector.set_intensity(MusicDirector.intensity_for(_enemies.size()))
	_tick_projectiles(delta)
	_hazards.tick(delta)
	if _run.is_survivor():
		_tick_survivor(delta)
		return
	if _break_left > 0.0 and _run.is_running():
		_break_left -= delta
		if _break_left <= 0.0:
			_break_left = -1.0
			_spawn_phase()


## Starts a new phase: records where the enemies start so a restart can reuse it.
func _spawn_phase() -> void:
	var n: int = _run.enemy_count()
	var types: Array[String] = KitingRun.enemy_types_for_phase(_run.phase, _submode)
	if not _custom_enemy_positions.is_empty():
		n = _custom_enemy_positions.size()
		types = _custom_enemy_types
	_phase_enemy_positions.clear()
	_phase_enemy_types.clear()
	var ring: Vector2 = _spawn_ring(n, _player.position)
	for i: int in n:
		if i < _custom_enemy_positions.size():
			_phase_enemy_positions.append(_custom_enemy_positions[i])
		else:
			_phase_enemy_positions.append(_ring_point(ring, i, n))
		_phase_enemy_types.append(types[i] if i < types.size() else KitingRun.ENEMY_MELEE)
	_custom_enemy_positions.clear()
	_custom_enemy_types.clear()
	_phase_player_position = _player.position
	_place_enemies()
	_fog.sync()
	Log.event("kiting", "phase_started", {"phase": _run.phase, "enemies": n})
	Sfx.play("phase_start")
	_update_hud()


## Bug 1: [radius, rotation] of the spawn ring whose nearest point is at least
## attack range + SPAWN_MARGIN from `player_pos` (rotation 0 radius 8 when the
## player is in the middle, the original layout).
func _spawn_ring(n: int, player_pos: Vector3) -> Vector2:
	var need: float = _player.attack_range + SPAWN_MARGIN
	var best: Vector2 = Vector2(ENEMY_SPAWN_RADIUS, 0.0)
	var best_d: float = -1.0
	for r: float in SPAWN_RADII:
		for k: int in SPAWN_ROTATIONS:
			var rot: float = TAU / float(n) * float(k) / float(SPAWN_ROTATIONS)
			var d: float = INF
			for i: int in n:
				var p: Vector3 = _ring_point(Vector2(r, rot), i, n)
				d = minf(d, Vector2(p.x - player_pos.x, p.z - player_pos.z).length())
			if d > best_d + 0.001:
				best_d = d
				best = Vector2(r, rot)
		if best_d >= need:
			return best
	return best


static func _ring_point(ring: Vector2, i: int, n: int) -> Vector3:
	var a: float = ring.y + TAU * float(i) / float(n)
	return Vector3(cos(a), 0.0, sin(a)) * ring.x


func _place_enemies() -> void:
	for i: int in _phase_enemy_positions.size():
		var kind: String = _phase_enemy_types[i]
		var e: KitingEnemy = _take_spare(kind)
		var reused: bool = e != null
		if not reused:
			e = _new_enemy(kind)
		e.name = "Enemy%d" % i
		e.position = _on_ground(_phase_enemy_positions[i])
		if reused:
			e.reset_state()
		_enemies_root.add_child(e)
		e.reset_physics_interpolation()
		_enemies.append(e)
	for e: KitingEnemy in _spare:
		e.queue_free()
	_spare.clear()


## A new configured enemy of type `kind` (not in the tree yet).
func _new_enemy(kind: String) -> KitingEnemy:
	var e: KitingEnemy
	match kind:
		KitingRun.ENEMY_RANGED:
			var s: KitingShooter = KitingShooter.new()
			s.fired.connect(_on_shooter_fired.bind(s))
			e = s
		KitingRun.ENEMY_GOO:
			var g: KitingGooThrower = KitingGooThrower.new()
			g.fired.connect(_on_goo_fired.bind(g))
			e = g
		KitingRun.ENEMY_STUNNER:
			var st: KitingStunner = KitingStunner.new()
			st.fired.connect(_on_stunner_fired.bind(st))
			e = st
		_:
			e = KitingEnemy.new()
	e.configure(_params, _player)
	e.died.connect(_on_enemy_died.bind(e))
	e.passive = _enemies_passive
	e.terrain = _map
	e.beat = _beat
	e.match_clock = _run.clock
	return e


# --- D-096 Survivor -------------------------------------------------------------

## Spawns one enemy every spawn_interval_s of the current level while fewer than
## max_alive are alive; redraws the HUD clock.
func _tick_survivor(delta: float) -> void:
	if not _run.is_running():
		return
	_since_spawn += delta
	var lv: Dictionary = get_survivor_level()
	if _since_spawn >= float(lv["spawn_interval_s"]) and _enemies.size() < int(lv["max_alive"]):
		if _spawn_survivor_enemy(lv):
			_since_spawn = 0.0
	_hud_left -= delta
	if _hud_left <= 0.0:
		_hud_left = SURVIVOR_HUD_PERIOD
		_update_hud()


## One enemy of level `lv` outside the sight; false when no spawn point was found.
func _spawn_survivor_enemy(lv: Dictionary) -> bool:
	var at: Variant = _survivor_spawn_point()
	if at == null:
		return false
	# Deterministic mix: each share accumulates; the first (shooter, goo, stunner) that reaches
	# 1 is the type of this spawn and loses 1; otherwise a melee (D-105).
	_shooter_acc += float(lv["shooter_share"])
	_goo_acc += float(lv.get("goo_share", 0.0))
	_stunner_acc += float(lv.get("stunner_share", 0.0))
	var kind: String = KitingRun.ENEMY_MELEE
	if _shooter_acc >= 1.0 - 0.000001:
		_shooter_acc -= 1.0
		kind = KitingRun.ENEMY_RANGED
	elif _goo_acc >= 1.0 - 0.000001:
		_goo_acc -= 1.0
		kind = KitingRun.ENEMY_GOO
	elif _stunner_acc >= 1.0 - 0.000001:
		_stunner_acc -= 1.0
		kind = KitingRun.ENEMY_STUNNER
	var e: KitingEnemy = _new_enemy(kind)
	e.move_speed = _params.enemy_move_speed * float(lv["enemy_speed_mult"])
	e.name = "Survivor%d" % _spawned
	_spawned += 1
	e.position = _on_ground(at as Vector3)
	e.visible = false  # outside the sight: the fog shows it when she sees it
	_enemies_root.add_child(e)
	e.reset_physics_interpolation()
	_enemies.append(e)
	Log.event("kiting", "survivor_spawn", {"type": kind, "alive": _enemies.size(), "t": _run.clock.elapsed})
	return true


## A walkable point (x, z) farther from the heroine than her vision radius; null if none.
func _survivor_spawn_point() -> Variant:
	var hero: Vector3 = _player.global_position
	var near: float = _fog.vision_radius + SURVIVOR_SPAWN_MARGIN
	for k: int in SURVIVOR_SPAWN_TRIES:
		var a: float = _spawn_rng.randf() * TAU
		var d: float = _spawn_rng.randf_range(near, near + SURVIVOR_SPAWN_BAND)
		var x: float = hero.x + cos(a) * d
		var z: float = hero.z + sin(a) * d
		if _map.is_walkable(x, z):
			return Vector3(x, 0.0, z)
	var b: Rect2 = _map.bounds
	for k: int in SURVIVOR_SPAWN_TRIES:
		var x: float = _spawn_rng.randf_range(b.position.x, b.end.x)
		var z: float = _spawn_rng.randf_range(b.position.y, b.end.y)
		if Vector2(x - hero.x, z - hero.z).length() > near and _map.is_walkable(x, z):
			return Vector3(x, 0.0, z)
	return null


## A spare (living, off the field) enemy of type `kind`; null when none.
func _take_spare(kind: String) -> KitingEnemy:
	for j: int in _spare.size():
		var e: KitingEnemy = _spare[j]
		if e.enemy_type == kind:
			_spare.remove_at(j)
			return e
	return null


## Takes the living enemies off the field and keeps them for the restart.
func _clear_enemies() -> void:
	for e: Unit in _enemies:
		var k: KitingEnemy = e as KitingEnemy
		k.active = false
		_enemies_root.remove_child(k)
		_spare.append(k)
	_enemies.clear()


func _on_enemy_died(by_player: bool, e: Unit) -> void:
	_enemies.erase(e)
	if by_player:
		_kills += 1
	# The body stays until its death animation ends (Unit frees itself), but it leaves
	# the Enemies container now so counts only see living enemies.
	e.reparent(_dying_root)
	Log.event("kiting", "enemy_killed", {"by_player": by_player, "left": _enemies.size()})
	if _enemies.is_empty() and _run.is_running() and not _run.is_survivor():
		_run.on_phase_cleared()
		if _run.is_running():
			_break_left = PHASE_BREAK_SECONDS
			Sfx.play("phase_cleared")
	_update_hud()


func _take_projectile() -> KitingProjectile:
	if _projectile_pool.is_empty():
		return KitingProjectile.new()
	return _projectile_pool.pop_back() as KitingProjectile


func _on_goo_fired(from: Vector3, aim: Vector3, thrower: KitingGooThrower) -> void:
	fire_goo(from, aim, str(thrower.name))


func _on_stunner_fired(from: Vector3, aim: Vector3, stunner: KitingStunner) -> void:
	fire_stun(from, aim, str(stunner.name))


func _on_shooter_fired(from: Vector3, aim: Vector3, shooter: KitingShooter) -> void:
	var pr: KitingProjectile = _take_projectile()
	pr.launch(from, aim, _params, str(shooter.name))
	pr.visible = _fog.is_point_visible(from.x, from.z)
	_projectiles_root.add_child(pr)
	_projectiles.append(pr)
	Log.event("combat", "projectile_fired", {"by": pr.source})
	Sfx.play("enemy_shot", from)
	# D-080: the shot is a beat of the track (the grid point it lands on).
	MusicDirector.enemy_hit(MusicDirector.enemy_voice(0), _beat.next_grid_time(_run.clock.elapsed))


## Moves the projectiles; a fire hit restarts the phase (D-023), which clears them all; a
## stunning bolt stuns (D-105, not a hit); the E shield blocks both (D-105).
func _tick_projectiles(delta: float) -> void:
	var i: int = _projectiles.size() - 1
	while i >= 0:
		var pr: KitingProjectile = _projectiles[i]
		var flying: bool = pr.advance(delta)
		var touching: bool = pr.ground_distance(_player.global_position) <= pr.hit_radius + Player.BODY_RADIUS
		if touching and _player.is_e_shield_up():
			var at: Vector3 = pr.global_position
			_recycle_projectile(i)
			if can_process():
				_impacts.spawn(at, ProjectileVfx.STYLE_HERO, BLOCK_IMPACT_SIZE)
			Log.event("combat", "projectile_blocked", {"by": pr.source, "kind": pr.kind})
			Sfx.play("e_shield_block", _player.global_position)
			i -= 1
			continue
		if touching and not _player.is_invulnerable():
			_recycle_projectile(i)
			if can_process():  # nothing to draw in a hand-stepped simulation (BalanceRunner)
				_impacts.spawn(_player.global_position, pr.style, pr.vfx_size())
			if pr.kind == KitingProjectile.KIND_STUN:
				Log.event("combat", "stun_hit", {"by": pr.source})
				_player.apply_stun(_params.stun_seconds)
				i -= 1
				continue
			Log.event("combat", "projectile_hit", {"by": pr.source})
			_player.take_hit(pr.damage, pr.source, KitingRun.HIT_PROJECTILE)
			# The hit restarted the phase: the remaining projectiles are already gone.
			i = mini(i - 1, _projectiles.size() - 1)
			continue
		if not flying:
			_recycle_projectile(i)
			var missed: String = "stun_missed" if pr.kind == KitingProjectile.KIND_STUN else "projectile_missed"
			Log.event("combat", missed, {"by": pr.source})
		i -= 1


func _recycle_projectile(index: int) -> void:
	var pr: KitingProjectile = _projectiles[index]
	_projectiles.remove_at(index)
	_projectiles_root.remove_child(pr)
	_projectile_pool.append(pr)


func _clear_projectiles() -> void:
	while not _projectiles.is_empty():
		_recycle_projectile(_projectiles.size() - 1)


## Any enemy damage (auto, projectile, ability) counts as a hit (D-025).
func _on_player_hit(_amount: float, kind: String) -> void:
	_run.on_player_hit(kind)
	# D-096: in the Survivor the hit only took hp; at 0 the match is over.
	if _run.is_survivor() and _player.hp <= 0.0:
		_run.on_player_died()
	_update_hud()


## D-023/D-037: same phase again, everything back to where the phase began.
func _on_phase_restarted(phase: int) -> void:
	_clear_enemies()
	_clear_projectiles()
	_hazards.clear()
	_break_left = -1.0
	_player.reset_to(_phase_player_position)
	# D-093: default weapon again, buffs over (the items on the map stay as they are).
	_player.reset_pickups()
	_player.grant_invulnerability(RESTART_GRACE_SECONDS)
	_place_enemies()
	_fog.sync()
	Log.event("kiting", "phase_restarted", {
		"phase": phase, "enemies": _enemies.size(), "restarts": _run.phase_restarts,
	})


func _on_run_ended(state: String) -> void:
	Sfx.play("match_end")
	Log.event("kiting", "ended", {
		"state": state, "phase": _run.phase, "hits_taken": _run.hits_taken,
		"restarts": _run.phase_restarts, "seconds": _run.clock.elapsed, "elo": _elo,
	})
	_player.set_active(false)
	for e: Unit in _enemies:
		(e as KitingEnemy).active = false
	_update_hud()
	if _run.is_survivor():
		_show_result(MatchResult.survivor(_run.clock.elapsed, _kills))
		return
	var cleared: int = KitingRun.LAST_PHASE if state == KitingRun.STATE_WON else _run.phase - 1
	_show_result(MatchResult.kiting(_elo, state, cleared, _run.phase_restarts, _run.clock.elapsed, _duration_s,
		_submode))


func _update_hud() -> void:
	if _hud == null or _run == null:
		return
	if _run.is_survivor():
		var secs: int = int(_run.clock.elapsed)
		_hud.text = "Survivor  |  Tempo %d:%02d  |  Abates %d  |  Vida %d%s" % [
			secs / 60, secs % 60, _kills, ceili(_player.hp),
			"  -  DERROTA" if _run.state == KitingRun.STATE_DEAD else ""]
		return
	var status: String = ""
	match _run.state:
		KitingRun.STATE_WON:
			status = "  -  VENCEU"
		KitingRun.STATE_TIME_UP:
			status = "  -  TEMPO ESGOTADO"
	var title: String = "Kiting" if _submode == KitingRun.SUBMODE_MISTO else "Kiting " + Flow.submode_name(_submode)
	_hud.text = "%s  %s  |  Fase %d/%d  |  Acertos %d  |  Reinicios %d%s" % [
		title, _elo, _run.phase, KitingRun.LAST_PHASE, _run.hits_taken, _run.phase_restarts, status]


## --- D-047: menu / result navigation -----------------------------------------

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
	return _run != null and _run.is_running()


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(ACTION_MENU_BACK):
		return
	get_viewport().set_input_as_handled()
	if _paused:
		_pause_menu.handle_back()
	elif _can_pause():
		pause()
	else:
		back_to_menu()


func _show_result(result: Dictionary) -> void:
	_result = result
	ProgressStore.record_match(result)
	_result_screen = Flow.show_result(self, result, auto_navigate)
