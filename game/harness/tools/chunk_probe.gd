extends Node
## D-129 measurement probe (not a test): prepares the Kiting world like the loading screen
## (prepare_step once per frame, mode out of the tree, then handover), then walks the heroine
## out and back in 8 directions twice (pass 1 cold, pass 2 warm), crossing many chunk
## boundaries. The chunk node's own _process is turned off and this probe calls
## Blocos.update_focus with the same focus, timing it. Per frame: wall ms, update us, whether
## the active set changed, OBJECT_COUNT delta, pipeline compilations (first material/shader
## use), MultiMesh instances re-sent (sum of instance_count of the MultiMeshes whose buffer
## changed). Optional --shots=<dir>: saves the frames around chunk changes (pass 2) and the
## mean pixel difference to the previous frame (flicker / misplaced models).
## Args after --: --out=<abs json> --seed=N --dist=48 --shots=<abs dir> --speed=1.0

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const DIRS: int = 8
const PIPE: PackedStringArray = ["PIPELINE_COMPILATIONS_CANVAS", "PIPELINE_COMPILATIONS_MESH",
	"PIPELINE_COMPILATIONS_SURFACE", "PIPELINE_COMPILATIONS_DRAW", "PIPELINE_COMPILATIONS_SPECIALIZATION"]
const DIFF_W: int = 160
const DIFF_H: int = 90

var _mode: Node
var _chunks: Node
var _out: String = ""
var _shots: String = ""
var _dist: float = 48.0
var _speed_mul: float = 1.0
var _phase: String = "load"
var _load_frames: Array = []
var _frames: Array = []
var _last_us: int = 0
var _frame: int = 0
var _route: Array[Vector3] = []
var _ri: int = 0
var _pass: int = 1
var _last_focus: Vector2 = Vector2.INF
var _last_objs: int = 0
var _pipe_last: Array[int] = []
var _pipe_ids: Array[int] = []
var _mm_sig: Dictionary = {}
var _prev_small: Image
var _shot_left: int = 0
var _shot_n: int = 0
var _stuck: int = 0
var _last_pos: Vector3 = Vector3.INF


func _ready() -> void:
	var cfg: Dictionary = {"submode": "misto", "map_seed": 7, "duration_s": 900.0, "enemies_passive": true}
	for a: String in OS.get_cmdline_user_args():
		var k: String = a.get_slice("=", 0)
		var v: String = a.get_slice("=", 1)
		match k:
			"--out": _out = v
			"--shots": _shots = v
			"--seed": cfg["map_seed"] = v.to_int()
			"--dist": _dist = v.to_float()
			"--speed": _speed_mul = v.to_float()
			"--flicker": _flicker = v.to_float()
			"--dense": _dense = v == "1"
	for n: String in PIPE:
		if ClassDB.class_has_integer_constant(&"Performance", n):
			_pipe_ids.append(ClassDB.class_get_integer_constant(&"Performance", n))
	_pipe_last.resize(_pipe_ids.size())
	_mode = (load(KITING) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", cfg)
	_last_us = Time.get_ticks_usec()


func _pipes() -> Array[int]:
	var out: Array[int] = []
	for id: int in _pipe_ids:
		out.append(int(Performance.get_monitor(id)))
	return out


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var wall: float = float(now - _last_us) / 1000.0
	_last_us = now
	_frame += 1
	if _phase == "load":
		var t0: int = Time.get_ticks_usec()
		var more: bool = bool(_mode.call(&"prepare_step"))
		_load_frames.append({"f": _frame, "wall": snappedf(wall, 0.01),
			"step_ms": snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01),
			"stage": int(_mode.call(&"get_prepare_stage"))})
		if not more:
			_phase = "handover"
		return
	if _phase == "handover":
		var t0: int = Time.get_ticks_usec()
		add_child(_mode)
		_load_frames.append({"f": _frame, "wall": snappedf(wall, 0.01), "handover_ms": snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)})
		_chunks = _mode.get_node(^"Blocos")
		_chunks.set_process(false)
		var p: Node3D = _mode.call(&"get_player")
		p.call(&"grant_invulnerability", 9999.0)
		p.set(&"move_speed", float(p.get(&"move_speed")) * _speed_mul)
		if _dense:
			_center = _dense_spot()
			p.call(&"reset_to", _center)
			p.global_position = _center
		_build_route()
		_pipe_last = _pipes()
		_last_objs = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		_mm_sig = _mm_signatures()
		_phase = "settle" if _flicker < -1.5 else "flicker"
		_frame = 0
		return
	if _phase == "flicker":
		_flicker_step()
		return
	if _phase == "settle":
		_chunk_update()
		if _frame > 90:
			_phase = "walk"
			_pipe_last = _pipes()
		return
	# walk
	var player: Node3D = _mode.call(&"get_player")
	var p3: Vector3 = player.global_position
	var target: Vector3 = _route[_ri]
	if Vector2(p3.x - target.x, p3.z - target.z).length() < 1.5 or _stuck > 4:
		_stuck = 0
		_ri += 1
		if _ri >= _route.size():
			_ri = 0
			_pass += 1
			if _pass > 2:
				_write()
				get_tree().quit(0)
				set_process(false)
				return
		player.call(&"command_move", _route[_ri])
	elif _frame % 30 == 0:
		player.call(&"command_move", target)
	if _frame % 120 == 0:
		_stuck = _stuck + 1 if p3.distance_to(_last_pos) < 0.5 else 0
		_last_pos = p3
	var upd: Dictionary = _chunk_update()
	var objs: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var pipes: Array[int] = _pipes()
	var pd: Array[int] = []
	var pipe_total: int = 0
	for i: int in pipes.size():
		pd.append(pipes[i] - _pipe_last[i])
		pipe_total += pipes[i] - _pipe_last[i]
	_pipe_last = pipes
	var sig: Dictionary = _mm_signatures() if upd["changed"] else _mm_sig
	var resent: int = 0
	var mm_changed: int = 0
	if upd["changed"]:
		for k: Variant in sig:
			if not _mm_sig.has(k) or _mm_sig[k] != sig[k]:
				mm_changed += 1
				resent += int((sig[k] as Array)[0])
		_mm_sig = sig
	var rec: Dictionary = {"pass": _pass, "f": _frame, "wall": snappedf(wall, 0.01), "delta": snappedf(delta * 1000.0, 0.01),
		"upd_us": upd["us"], "changed": upd["changed"], "n_active": upd["n"],
		"objs_d": objs - _last_objs, "pipe_d": pd, "pipe_total": pipe_total,
		"mm_changed": mm_changed, "inst_resent": resent,
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"proc": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"phys": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
		"enemies": (_mode.call(&"get_enemies") as Array).size(),
		"pos": [snappedf(p3.x, 0.1), snappedf(p3.z, 0.1)]}
	_last_objs = objs
	if _shots != "" and _pass == 2:
		_capture(rec, upd["changed"])
	_frames.append(rec)


## Same focus as WorldChunks._process; calls update_focus and times it.
func _chunk_update() -> Dictionary:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var out: Dictionary = {"us": 0, "changed": false, "n": 0}
	if cam == null:
		return out
	var o: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	if absf(fwd.y) < 0.0001:
		return out
	var t: float = -o.y / fwd.y
	var f: Vector2 = Vector2(o.x + fwd.x * t, o.z + fwd.z * t)
	if f.distance_squared_to(_last_focus) < 0.25:
		out["n"] = (_chunks.call(&"get_active_chunks") as Array).size()
		return out
	_last_focus = f
	var before: Array = _chunks.call(&"get_active_chunks")
	var t0: int = Time.get_ticks_usec()
	_chunks.call(&"update_focus", f)
	out["us"] = Time.get_ticks_usec() - t0
	var after: Array = _chunks.call(&"get_active_chunks")
	out["changed"] = after != before
	out["n"] = after.size()
	return out


## {mmi instance id: [instance_count, buffer hash]} of the two chunk layers.
func _mm_signatures() -> Dictionary:
	var out: Dictionary = {}
	for layer: String in ["Arena3D", "Decoracao3D"]:
		var root: Node = _mode.get_node_or_null(NodePath(layer))
		if root == null:
			continue
		for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			if mm != null:
				out[n.get_instance_id()] = [mm.instance_count, hash(mm.buffer)]
	return out


var _dense: bool = false
var _center: Vector3 = Vector3.ZERO


func _build_route() -> void:
	var c: Vector3 = _center
	for i: int in DIRS:
		var a: float = TAU * float(i) / float(DIRS) + 0.2
		var d: Vector2 = Vector2(cos(a), sin(a))
		var far: Vector3 = Vector3.ZERO
		var r: float = _dist
		while r > 8.0:
			if bool(_mode.call(&"is_walkable", c.x + d.x * r, c.z + d.y * r)):
				far = Vector3(c.x + d.x * r, 0.0, c.z + d.y * r)
				break
			r -= 2.0
		_route.append(far if far != Vector3.ZERO else c)
		_route.append(c)


func _capture(rec: Dictionary, changed: bool) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var small: Image = img.duplicate() as Image
	small.resize(DIFF_W, DIFF_H, Image.INTERPOLATE_BILINEAR)
	if _prev_small != null:
		var s: float = 0.0
		for y: int in DIFF_H:
			for x: int in DIFF_W:
				var c0: Color = small.get_pixel(x, y)
				var c1: Color = _prev_small.get_pixel(x, y)
				s += absf(c0.r - c1.r) + absf(c0.g - c1.g) + absf(c0.b - c1.b)
		rec["img_diff"] = snappedf(s / float(DIFF_W * DIFF_H) * 255.0 / 3.0, 0.01)
	if changed and _shot_n < 16:
		_shot_n += 1
		_shot_left = 3
		if _prev_small != null:
			_prev_img.save_png(_shots.path_join("c%02d_0_antes.png" % _shot_n))
	if _shot_left > 0:
		img.save_png(_shots.path_join("c%02d_%d.png" % [_shot_n, 4 - _shot_left]))
		_shot_left -= 1
	_prev_small = small
	_prev_img = img


var _prev_img: Image
## --flicker=<blur intensity> (-1 = game default): camera and heroine still next to many models; the
## chunk focus jumps 16-24 m (the visible chunks stay active, the MultiMesh buffers are rebuilt and
## reordered); saves the frame before (A), the 1st and 2nd frames after (B, B2) and one 40 frames
## later (C), and prints the mean pixel difference of each to A.
var _flicker: float = -2.0
var _ff: int = 0
var _fa: Image
var _fc: int = 0
var _fdiffs: Array = []
const FLICKER_OFFS: Array[Vector2] = [Vector2(20, 0), Vector2(0, 20), Vector2(-20, 0), Vector2(0, -20), Vector2(16, 16), Vector2(-16, -16)]


func _flicker_step() -> void:
	_ff += 1
	var player: Node3D = _mode.call(&"get_player")
	if _ff == 1:
		var spot: Vector3 = _dense_spot()
		player.call(&"reset_to", spot)
		player.global_position = spot
		print("FLICKER spot ", spot)
		return
	if _ff == 150:
		var drv: Node = _mode.find_child("MotionBlurDriver", true, false)
		if drv != null and _flicker >= 0.0:
			drv.call(&"set_active", false)
			var eff: Object = drv.get("_effect")
			if eff != null:
				eff.set("intensity", _flicker)
		_chunks.set_process(false)
		return
	if _ff < 160:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam.global_transform.basis.z
	var t: float = -cam.global_position.y / fwd.y
	var focus: Vector2 = Vector2(cam.global_position.x + fwd.x * t, cam.global_position.z + fwd.z * t)
	var k: int = (_ff - 160) % 100
	if _fc >= FLICKER_OFFS.size():
		print("FLICKER diffs (blur %.2f) %s" % [_flicker, JSON.stringify(_fdiffs)])
		get_tree().quit(0)
		set_process(false)
		return
	var img: Image = get_viewport().get_texture().get_image()
	if k == 0:
		_fa = img
		img.save_png(_shots.path_join("fl%02d_A.png" % _fc))
		var before: Dictionary = _mm_signatures()
		_chunks.call(&"update_focus", focus + FLICKER_OFFS[_fc])
		var after: Dictionary = _mm_signatures()
		var ch: int = 0
		for key: Variant in after:
			if before.get(key) != after[key]:
				ch += 1
		_fdiffs.append({"off": str(FLICKER_OFFS[_fc]), "mm_changed": ch})
	elif k == 1 or k == 2 or k == 40:
		var tag: String = {1: "B", 2: "B2", 40: "C"}[k]
		img.save_png(_shots.path_join("fl%02d_%s.png" % [_fc, tag]))
		(_fdiffs[-1] as Dictionary)[tag] = snappedf(_img_diff(_fa, img), 0.001)
	elif k == 41:
		_chunks.call(&"update_focus", focus)
	elif k == 99:
		_fc += 1


func _img_diff(a: Image, b: Image) -> float:
	var sa: Image = a.duplicate() as Image
	var sb: Image = b.duplicate() as Image
	sa.resize(DIFF_W * 2, DIFF_H * 2, Image.INTERPOLATE_BILINEAR)
	sb.resize(DIFF_W * 2, DIFF_H * 2, Image.INTERPOLATE_BILINEAR)
	var s: float = 0.0
	for y: int in DIFF_H * 2:
		for x: int in DIFF_W * 2:
			var c0: Color = sa.get_pixel(x, y)
			var c1: Color = sb.get_pixel(x, y)
			s += absf(c0.r - c1.r) + absf(c0.g - c1.g) + absf(c0.b - c1.b)
	return s / float(DIFF_W * DIFF_H * 4) * 255.0 / 3.0


## Walkable point next to the densest 16 m cell of the drawn blockers + decoration.
func _dense_spot() -> Vector3:
	var cells: Dictionary = {}
	for layer: String in ["Arena3D", "Decoracao3D"]:
		for n: Node in _mode.get_node(NodePath(layer)).find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			for i: int in mm.instance_count:
				var o: Vector3 = mm.get_instance_transform(i).origin
				if Vector2(o.x, o.z).length() > 45.0:
					continue
				var c: Vector2i = Vector2i(floori(o.x / 16.0), floori(o.z / 16.0))
				cells[c] = int(cells.get(c, 0)) + 1
	var best: Vector2i = Vector2i.ZERO
	for c: Vector2i in cells:
		if int(cells[c]) > int(cells.get(best, 0)):
			best = c
	var q: Vector2 = (Vector2(best) + Vector2(0.5, 0.5)) * 16.0
	for r: int in 20:
		for i: int in range(-r, r + 1):
			for j: int in range(-r, r + 1):
				if bool(_mode.call(&"is_walkable", q.x + i, q.y + j)):
					return Vector3(q.x + i, 0.0, q.y + j)
	return Vector3.ZERO


func _write() -> void:
	var rep: Dictionary = {"load": _load_frames, "passes": {}}
	for ps: int in [1, 2]:
		var walls: Array = []
		var change_walls: Array = []
		var upd: Array = []
		var worst: Array = []
		var pipes: int = 0
		var objs_on_change: int = 0
		var resent: int = 0
		var changes: int = 0
		for r: Dictionary in _frames:
			if int(r["pass"]) != ps:
				continue
			walls.append(float(r["wall"]))
			pipes += int(r["pipe_total"])
			if r["changed"]:
				changes += 1
				change_walls.append(float(r["wall"]))
				upd.append(float(r["upd_us"]) / 1000.0)
				objs_on_change += absi(int(r["objs_d"]))
				resent += int(r["inst_resent"])
			worst.append(r)
		worst.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["wall"]) > float(b["wall"]))
		walls.sort()
		change_walls.sort()
		upd.sort()
		rep["passes"][str(ps)] = {
			"frames": walls.size(), "p50": walls[walls.size() / 2] if walls.size() > 0 else 0.0,
			"p99": walls[int(walls.size() * 0.99)] if walls.size() > 0 else 0.0,
			"max": walls[-1] if walls.size() > 0 else 0.0,
			"chunk_changes": changes,
			"change_frame_wall_p50": change_walls[change_walls.size() / 2] if change_walls.size() > 0 else 0.0,
			"change_frame_wall_max": change_walls[-1] if change_walls.size() > 0 else 0.0,
			"update_ms_p50": upd[upd.size() / 2] if upd.size() > 0 else 0.0,
			"update_ms_max": upd[-1] if upd.size() > 0 else 0.0,
			"pipeline_compilations": pipes, "objs_delta_on_change_sum": objs_on_change,
			"instances_resent_total": resent, "worst": worst.slice(0, 12),
		}
	rep["all"] = _frames
	var fa: FileAccess = FileAccess.open(_out, FileAccess.WRITE)
	fa.store_string(JSON.stringify(rep, " "))
	fa.close()
	for ps: String in rep["passes"]:
		var s: Dictionary = rep["passes"][ps]
		print("PASS %s frames=%d p50=%.2f p99=%.2f max=%.2f changes=%d change_wall_max=%.2f upd_p50=%.2f upd_max=%.2f pipes=%d resent=%d" % [
			ps, s["frames"], s["p50"], s["p99"], s["max"], s["chunk_changes"], s["change_frame_wall_max"],
			s["update_ms_p50"], s["update_ms_max"], s["pipeline_compilations"], s["instances_resent_total"]])
