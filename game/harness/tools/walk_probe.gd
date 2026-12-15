extends Node
## Measurement probe (not a test): walks the heroine across the open world of the Kiting and
## records the frame time of every frame, tagging what changed in the spike frames (active
## chunks, enemies, phase). Optional screenshots along the walk.
## Args after --: --out=<abs json> --submode=misto|survivor --seconds=40 --seed=N
##   --shots=<abs dir> --passive=1

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const WARMUP_FRAMES: int = 30

var _mode: Node
var _out: String = ""
var _shots: String = ""
var _seconds: float = 40.0
var _t: float = 0.0
var _frame: int = 0
var _frames: Array = []
var _wp: Array[Vector3] = []
var _wi: int = 0
var _last_chunks: int = -1
var _last_chunk_sig: String = ""
var _last_enemies: int = 0
var _next_shot: float = 3.0
var _shot_n: int = 0
var _last_us: int = 0
var _last_objs: int = 0
var _chunkshot: bool = false
var _cs_pending: int = -1
var _cs_n: int = 0
var _reorder: bool = false
var _fight: bool = false
var _movshot: bool = false
var _ms_wait: int = -1
var _ms_n: int = 0
var _kill: bool = false
var _next_kill: float = 4.0


func _ready() -> void:
	var cfg: Dictionary = {"submode": "misto", "map_seed": 7, "duration_s": 600.0}
	for a: String in OS.get_cmdline_user_args():
		var k: String = a.get_slice("=", 0)
		var v: String = a.get_slice("=", 1)
		match k:
			"--out": _out = v
			"--shots": _shots = v
			"--seconds": _seconds = v.to_float()
			"--submode": cfg["submode"] = v
			"--seed": cfg["map_seed"] = v.to_int()
			"--passive": cfg["enemies_passive"] = v == "1"
			"--chunkshot": _chunkshot = v == "1"
			"--reorder": _reorder = v == "1"
			"--fight": _fight = v == "1"
			"--movshot": _movshot = v == "1"
			"--kill": _kill = v == "1"
	_mode = (load(KITING) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", cfg)
	add_child(_mode)
	var b: Rect2 = _mode.call(&"get_map_bounds")
	var c: Vector2 = b.get_center()
	var r: float = minf(b.size.x, b.size.y) * 0.38
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		_wp.append(Vector3(c.x + cos(a) * r * (1.0 if i % 2 == 0 else 0.55), 0.0, c.y + sin(a) * r * (1.0 if i % 2 == 0 else 0.55)))
	_last_us = Time.get_ticks_usec()


func _process(delta: float) -> void:
	if _reorder:
		_reorder_step()
		return
	var now: int = Time.get_ticks_usec()
	var wall_ms: float = float(now - _last_us) / 1000.0
	_last_us = now
	_t += delta
	_frame += 1
	var player: Node3D = _mode.call(&"get_player")
	if player != null and player.is_inside_tree():
		var p: Vector3 = player.global_position
		if Vector2(p.x - _wp[_wi].x, p.z - _wp[_wi].z).length() < 4.0 or _frame % 240 == 0:
			if Vector2(p.x - _wp[_wi].x, p.z - _wp[_wi].z).length() < 4.0:
				_wi = (_wi + 1) % _wp.size()
		if _frame % 10 == 0 and _cs_pending <= 0:
			player.call(&"command_attack_move" if _fight else &"command_move", _wp[_wi])
	if _kill and _t >= _next_kill:
		_next_kill += 4.0
		for e: Node in (_mode.call(&"get_enemies") as Array).duplicate():
			e.call(&"take_damage", 99999.0, true)
	var chunks: Array = _mode.call(&"get_active_chunks")
	var sig: String = str(chunks.size()) + ":" + str(chunks.hash())
	var enemies: int = (_mode.call(&"get_enemies") as Array).size()
	var tags: Array[String] = []
	if sig != _last_chunk_sig and _last_chunk_sig != "":
		tags.append("chunks")
	var objs: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	if absi(objs - _last_objs) > 20:
		tags.append("objs %+d" % (objs - _last_objs))
	_last_objs = objs
	if enemies != _last_enemies:
		tags.append("enemies %d->%d" % [_last_enemies, enemies])
	if _chunkshot and _shots != "":
		if _cs_pending > 0:
			_cs_pending -= 1
			if _cs_pending == 0:
				get_viewport().get_texture().get_image().save_png(_shots.path_join("chunk_%02d_b_depois.png" % _cs_n))
				player.call(&"command_move", _wp[_wi])
		elif "chunks" in tags and _cs_n < 8 and _t > 2.0:
			_cs_n += 1
			player.call(&"stop")
			get_viewport().get_texture().get_image().save_png(_shots.path_join("chunk_%02d_a_troca.png" % _cs_n))
			_cs_pending = 90
	if _movshot and _shots != "" and _t > 3.0 and _ms_n < 6:
		if _ms_wait > 0:
			_ms_wait -= 1
			if "chunks" in tags:
				_ms_wait = 12
			elif _ms_wait == 0:
				get_viewport().get_texture().get_image().save_png(_shots.path_join("mov_%02d_b_normal.png" % _ms_n))
		elif "chunks" in tags:
			_ms_n += 1
			get_viewport().get_texture().get_image().save_png(_shots.path_join("mov_%02d_a_troca.png" % _ms_n))
			_ms_wait = 12
	_last_chunk_sig = sig
	_last_enemies = enemies
	if _frame > WARMUP_FRAMES:
		_frames.append({
			"f": _frame, "t": snappedf(_t, 0.001), "ms": snappedf(delta * 1000.0, 0.01),
			"wall": snappedf(wall_ms, 0.01),
			"proc": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
			"phys": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
			"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			"prims": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			"objs": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			"tags": tags,
			"pos": [snappedf(player.global_position.x, 0.1), snappedf(player.global_position.z, 0.1)] if player else [],
		})
	if _shots != "" and _t >= _next_shot:
		_next_shot += 6.0
		_shot_n += 1
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(_shots.path_join("walk_%02d.png" % _shot_n))
	if _t >= _seconds:
		_write()
		get_tree().quit(0)
		set_process(false)


func _write() -> void:
	var ms: Array = []
	for f: Dictionary in _frames:
		ms.append(float(f["wall"]))
	ms.sort()
	var spikes: Array = []
	var med: float = float(ms[ms.size() / 2]) if not ms.is_empty() else 0.0
	for f: Dictionary in _frames:
		if float(f["wall"]) > maxf(med * 3.0, 12.0):
			spikes.append(f)
	var rep: Dictionary = {
		"frames": _frames.size(),
		"p50": med,
		"p99": float(ms[int(ms.size() * 0.99)]) if not ms.is_empty() else 0.0,
		"max": float(ms[-1]) if not ms.is_empty() else 0.0,
		"spike_count": spikes.size(),
		"spikes": spikes,
		"all": _frames,
	}
	var fa: FileAccess = FileAccess.open(_out, FileAccess.WRITE)
	fa.store_string(JSON.stringify(rep, " "))
	fa.close()
	print("WALK p50=%.2f p99=%.2f max=%.2f spikes=%d" % [rep["p50"], rep["p99"], rep["max"], spikes.size()])


## Camera still; at a frame the chunk focus is moved 16 m (the visible area stays active
## but the instance order of the MultiMesh buffers changes). Saves the frame rendered right
## after it and one 60 frames later (same camera).
var _rf: int = 0
func _reorder_step() -> void:
	_rf += 1
	var ch: Node = _mode.get_node(^"Blocos")
	if _rf == 100:
		var drv: Node = _mode.find_child("MotionBlurDriver", true, false)
		if drv != null:
			drv.call(&"set_active", false)
			var eff: Object = drv.get("_effect")
			if eff != null:
				eff.set("intensity", 0.9)
				print("BLUR forced 0.9")
	if _rf == 120:
		ch.set_process(false)
		get_viewport().get_texture().get_image().save_png(_shots.path_join("reorder_0_antes.png"))
		ch.call(&"update_focus", Vector2(24.0, 24.0))
	elif _rf == 121:
		get_viewport().get_texture().get_image().save_png(_shots.path_join("reorder_1_logo_depois.png"))
	elif _rf == 200:
		get_viewport().get_texture().get_image().save_png(_shots.path_join("reorder_2_assentado.png"))
		get_tree().quit(0)
