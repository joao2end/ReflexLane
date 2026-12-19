class_name KitingWorldPrep
extends RefCounted
## D-122: builds the open world of a Kiting match in short steps, before the mode enters the
## tree (the loading screen calls KitingMode.prepare_step once per frame).
## 1. the map data (library, rules, result screen) loads with ResourceLoader's threaded loads;
## 2. the models are baked on the main thread, a few per step (TerrainBuilder caches them;
##    baking reads mesh arrays back from the RenderingServer, which a worker thread can only
##    do one frame at a time), their scenes held so the generator never loads on its thread;
## 3. the generator (SemanticMapGenerator.generate_world, ~1 s for a new seed) runs whole on
##    a WorkerThreadPool task, wrapped, not split;
## 4..6. the scene parts (blended ground, chunks, resources) are built on the main thread, one
##    per step (each well under the 40 ms of a step).
## Without steps (scenarios, bots, old tests) finish() does everything at once, as before.
## Contract: tests/CONTRATO_menu_d122.md.

const STAGE_NAMES: PackedStringArray = [
	"Carregando os modelos", "Gerando o terreno", "Pintando o chão", "Montando os blocos",
	"Preparando os recursos",
]
const STAGE_MODELS: int = 0
const STAGE_GENERATE: int = 1
const STAGE_GROUND: int = 2
const STAGE_CHUNKS: int = 3
const STAGE_RESOURCES: int = 4
const STAGE_DONE: int = 5
const NOT_STARTED: int = -1
## Progress reached at the end of each stage (the generator is most of the work).
const STAGE_END_PROGRESS: PackedFloat32Array = [0.15, 0.65, 0.75, 0.9, 1.0]
## Progress once the data task is handed to the pool.
const STARTED_PROGRESS: float = 0.02
## Main-thread time (ms) spent baking models in one step (at least one model per step).
const BAKE_BUDGET_MS: float = 12.0
## D-129: main-thread time (ms) spent building chunks in one step.
const CHUNK_BUDGET_MS: float = 14.0
## Poll period (us) while waiting for a worker, and how long (ms) one step may wait for it.
const WAIT_POLL_USEC: int = 1000
const WAIT_BUDGET_MS: float = 12.0
## New seeds stay positive 31-bit ints.
const SEED_MASK: int = 0x7fffffff

## Generator task running on the pool (only the main thread reads or writes this), -1 when
## none: the generator keeps static caches, so never two generations at once.
static var _running_task: int = -1

var world: Dictionary = {}
var chunks: WorldChunks
var generation_count: int = 0
## D-129: false for a hand-stepped simulation (BalanceRunner): nothing is drawn, the chunk
## nodes are not built.
var build_chunks: bool = true
## Seed of the world (resolved with the data when the mode asked for none).
var map_seed: int = 0

var _rules_path: String
var _library_path: String
var _seed_override: int = -1
var _rules: SemanticMapRules
var _library: TerrainLibrary
var _focus: Vector2 = Vector2.ZERO
var _stage: int = NOT_STARTED
var _progress: float = 0.0
var _task: int = -1
var _models: Array[String] = []
var _models_total: int = 0
## Written by the worker tasks, read on the main thread only after the task completed.
var _task_world: Dictionary = {}
var _warm_result: Resource
var _loading: bool = false
## Nature model scenes held while the generator runs (it loads them by path).
var _held: Array[Resource] = []


## `seed_override` < 0 = the data's seed, or a new one when the data has none.
func _init(rules_path: String, library_path: String, seed_override: int, focus: Vector2) -> void:
	_rules_path = rules_path
	_library_path = library_path
	_seed_override = seed_override
	_focus = focus


func get_progress() -> float:
	return _progress


## Index (STAGE_NAMES) of the stage running now (the last one once done).
func get_stage() -> int:
	return clampi(_stage, STAGE_MODELS, STAGE_RESOURCES)


func is_done() -> bool:
	return _stage == STAGE_DONE


## True once the world data exists (the TerrainMap can be read).
func has_world() -> bool:
	return not world.is_empty()


## One bounded step; true while there is work left. `parent` receives the scene parts.
func step(parent: Node3D) -> bool:
	match _stage:
		NOT_STARTED:
			# D-156: the water data loads on the main thread, first: its noise normal maps generate in
			# the background while the rest loads (the generator task reads it).
			WaterParams.get_default()
			for path: String in _data_paths():
				ResourceLoader.load_threaded_request(path)
			_loading = true
			_stage = STAGE_MODELS
			_progress = STARTED_PROGRESS
		STAGE_MODELS:
			if _loading:
				if not _wait_until(_loads_done):
					return true
				_take_loaded()
				_list_models()
				return true
			_bake_some(BAKE_BUDGET_MS)
			# D-151: one Texture2DArray of the ground/rock photos per step.
			var arrays_left: bool = TextureLayers.warm_step(_texture_sets())
			if _models.is_empty() and not arrays_left:
				_end_stage(STAGE_MODELS)
		STAGE_GENERATE:
			if _task < 0:
				_wait_running()
				_task = WorkerThreadPool.add_task(_generate_task, false, "Kiting world")
				_running_task = _task
				return true
			if not _wait_until(_task_done):
				return true
			_take_task_result()
		STAGE_GROUND:
			var ground: Node3D = parent.get_node_or_null(^"Ground") as Node3D
			if ground != null:
				ground.visible = false
			BlendedGround.build_world(parent, world, _rules)
			_end_stage(STAGE_GROUND)
		STAGE_CHUNKS:
			# D-129: every chunk built whole while loading, a few per step.
			if chunks == null:
				chunks = WorldChunks.attach(parent, world, _library, _rules, _focus, false, true)
				return true
			# D-160: the chunk materials a slice per step too (cold, they are tens of ms).
			if chunks.collect_materials_step(CHUNK_BUDGET_MS):
				return true
			if build_chunks and chunks.build_step(CHUNK_BUDGET_MS):
				return true
			_end_stage(STAGE_CHUNKS)
		STAGE_RESOURCES:
			WaterSurface.build(parent, world)  # D-156: the water surface (Agua3D), its own step
			Vagalumes.attach(parent, (world["map"] as TerrainMap).bounds)  # D-104 pool
			Flow.result_scene()  # the end-of-match screen (already in the loader cache)
			_end_stage(STAGE_RESOURCES)
	return _stage != STAGE_DONE


## Finishes whatever is left right now (the mode's _ready without a loading screen).
func finish(parent: Node3D) -> void:
	if _stage == NOT_STARTED:
		_load_task()
		_wait_running()
		world = _generate()
		generation_count += 1
		_stage = STAGE_GROUND
		_progress = STAGE_END_PROGRESS[STAGE_GENERATE]
	elif _stage == STAGE_MODELS:
		if _loading:
			_take_loaded()
			_list_models()
		_bake_some(INF)
		while TextureLayers.warm_step(_texture_sets()):
			pass
		_end_stage(STAGE_MODELS)
	if _stage == STAGE_GENERATE:
		if _task < 0:
			_wait_running()
			world = _generate()
			generation_count += 1
			_end_stage(STAGE_GENERATE)
		else:
			_take_task_result()
	while step(parent):
		pass


## Waits for a running task (call before the owner goes away).
func cancel() -> void:
	if _loading:
		_take_loaded()  # never leave a threaded load request behind
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_release_task()


## Waits until another prep's generator task is over (never two generations at once). Only
## polls: the owner of the task is the one that waits for (and releases) it.
static func _wait_running() -> void:
	if _running_task < 0:
		return
	while not WorkerThreadPool.is_task_completed(_running_task):
		OS.delay_usec(WAIT_POLL_USEC)


## Polls `done` for up to WAIT_BUDGET_MS (sleeping, so the worker gets the CPU): a step that
## waits on a worker spends a slice of its frame instead of returning at once, so the
## loading takes about the same number of frames whatever the frame rate.
func _wait_until(done: Callable) -> bool:
	var t0: int = Time.get_ticks_usec()
	while not bool(done.call()):
		if float(Time.get_ticks_usec() - t0) / 1000.0 >= WAIT_BUDGET_MS:
			return false
		OS.delay_usec(WAIT_POLL_USEC)
	return true


func _loads_done() -> bool:
	for path: String in _data_paths():
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true


func _task_done() -> bool:
	return WorkerThreadPool.is_task_completed(_task)


func _release_task() -> void:
	if _running_task == _task:
		_running_task = -1
	_task = -1


func _take_task_result() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_release_task()
	world = _task_world
	_task_world = {}
	generation_count += 1
	_end_stage(STAGE_GENERATE)


func _end_stage(stage: int) -> void:
	_progress = maxf(_progress, STAGE_END_PROGRESS[stage])
	_stage = stage + 1


## Every model the generator may place: the library modules and the nature models.
func _list_models() -> void:
	_models.clear()
	for m: TerrainModule in _library.modules:
		if m != null and m.id != "":
			_models.append(m.id)
	for dir: String in DecorationBuilder.MODEL_DIRS:
		for f: String in ResourceLoader.list_directory(dir):
			if f.get_extension() == "glb":
				_models.append(f.get_basename())
	_models_total = _models.size()


## Bakes models (cached by TerrainBuilder) for up to `budget_ms`, at least one.
func _bake_some(budget_ms: float) -> void:
	var t0: int = Time.get_ticks_usec()
	while not _models.is_empty():
		var id: String = _models.pop_back()
		var nature: String = DecorationBuilder.model_path(id)
		if _library.get_module(id) == null and nature != "":
			_held.append(load(nature))
		DecorationBuilder.model_mesh(id, _library)
		if float(Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			break
	if _models_total > 0:
		var done: float = 1.0 - float(_models.size()) / float(_models_total)
		_progress = maxf(_progress, lerpf(STARTED_PROGRESS, STAGE_END_PROGRESS[STAGE_MODELS], done))


## D-151: [textures, dropped mips] of every Texture2DArray of the ground layers and the rocks.
static func _texture_sets() -> Array:
	var out: Array = []
	var lp: GroundLayersParams = GroundLayersParams.get_default()
	if lp != null:
		out.append_array([[lp.albedo_textures, lp.albedo_drop_mips], [lp.normal_textures, lp.normal_drop_mips],
			[lp.roughness_textures, lp.roughness_drop_mips]])
	var rp: RockTextureParams = RockTextureParams.get_default()
	if rp != null:
		out.append_array([[rp.albedo_textures, rp.albedo_drop_mips], [rp.normal_textures, rp.normal_drop_mips],
			[rp.roughness_textures, rp.roughness_drop_mips]])
	return out


func _data_paths() -> PackedStringArray:
	# D-151: the photo layers of the ground and the rocks load off the main thread too.
	return [_library_path, _rules_path, Flow.RESULT_SCENE, GroundLayersParams.PATH, RockTextureParams.PATH]


## Collects the threaded loads (blocks only if one is still running: finish()).
func _take_loaded() -> void:
	_loading = false
	_library = ResourceLoader.load_threaded_get(_library_path) as TerrainLibrary
	_rules = ResourceLoader.load_threaded_get(_rules_path) as SemanticMapRules
	_warm_result = ResourceLoader.load_threaded_get(Flow.RESULT_SCENE)  # main-thread load = cache hit


## Loads the map data now (no loading screen).
func _load_task() -> void:
	_library = load(_library_path) as TerrainLibrary
	_rules = load(_rules_path) as SemanticMapRules


func _generate_task() -> void:
	_task_world = _generate()
	# D-117: the ground mesh arrays and masks too (CPU only), off the main thread.
	BlendedGround.prepare_world(_task_world)
	WaterSurface.prepare(_task_world)  # D-156: the water mesh arrays


## Resolves the seed and runs the generator (models already baked: no RenderingServer reads).
func _generate() -> Dictionary:
	map_seed = _seed_override
	if map_seed < 0:
		map_seed = _rules.map_seed if _rules.map_seed >= 0 else (randi() & SEED_MASK)
	return SemanticMapGenerator.generate_world(_rules, _library, map_seed)
