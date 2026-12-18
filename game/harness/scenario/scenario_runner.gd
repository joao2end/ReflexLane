class_name ScenarioRunner
extends RefCounted
## Runs a test scenario (JSON, see game/tests/scenarios/README.md) against a scene.
## Used headless by GUT (tests/scenarios/test_scenarios.gd) and in a window by
## harness/scenario/scenario_player.tscn (scripts/scenario.ps1 -Watch).
##
## Time is simulated in physics frames: t (seconds) = frames / physics_ticks_per_second.
## Result: {"ok": bool, "failures": Array[String], "frames": int}

const OPS: PackedStringArray = ["==", "!=", "<", "<=", ">", ">=", "approx", "approx_xz"]

var _root: Node
var _tree: SceneTree
var _failures: Array[String] = []
var _shot_dir: String = ""


static func load_file(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"_error": "JSON invalido em %s" % path}
	var d: Dictionary = parsed
	d["_path"] = path
	return d


## shot_dir: where "shot" steps save PNGs (empty = ignore shots, e.g. headless).
func run(tree: SceneTree, data: Dictionary, shot_dir: String = "") -> Dictionary:
	_tree = tree
	_shot_dir = shot_dir
	_failures.clear()
	if data.has("_error"):
		return {"ok": false, "failures": [str(data["_error"])], "frames": 0}
	var scene_path: String = str(data.get("scene", ""))
	if not ResourceLoader.exists(scene_path):
		return {"ok": false, "failures": ["cena nao existe ainda: %s" % scene_path], "frames": 0}
	var packed: PackedScene = load(scene_path) as PackedScene
	seed(int(data.get("seed", 1)))
	Log.clear_buffer()
	_root = packed.instantiate()
	if _root.has_method(&"scenario_setup"):
		_root.call(&"scenario_setup", data.get("setup", {}))
	tree.root.add_child(_root)

	var tps: float = float(Engine.physics_ticks_per_second)
	var steps: Array = data.get("steps", []).duplicate()
	steps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("t", 0.0)) < float(b.get("t", 0.0)))
	var max_t: float = float(data.get("max_seconds", 10.0))
	var frame: int = 0
	var released: Array[String] = []
	while frame / tps <= max_t:
		for action: String in released:
			Input.action_release(action)
		released.clear()
		var now: float = frame / tps
		while not steps.is_empty() and float(steps[0].get("t", 0.0)) <= now:
			var step: Dictionary = steps.pop_front()
			_exec(step, released)
		if steps.is_empty():
			break
		await tree.physics_frame
		frame += 1
	for action: String in InputMap.get_actions():
		Input.action_release(action)
	_root.queue_free()
	await tree.process_frame
	return {"ok": _failures.is_empty(), "failures": _failures.duplicate(), "frames": frame}


func _exec(step: Dictionary, released: Array[String]) -> void:
	var t: float = float(step.get("t", 0.0))
	var kind: String = str(step.get("do", ""))
	if kind == "":
		kind = "expect" if step.has("expect") else ("expect_log" if step.has("expect_log") else "")
	match kind:
		"press":
			Input.action_press(str(step["action"]))
		"release":
			Input.action_release(str(step["action"]))
		"tap":
			Input.action_press(str(step["action"]))
			released.append(str(step["action"]))
		"click":
			_click(step)
		"call":
			var n: Node = _node(str(step.get("node", ".")), t)
			if n != null:
				n.callv(str(step["method"]), _coerce_args(step.get("args", [])))
		"set":
			var n2: Node = _node(str(step.get("node", ".")), t)
			if n2 != null:
				n2.set_indexed(NodePath(str(step["prop"])), _coerce(step["value"]))
		"log":
			Log.event("scenario", str(step.get("ev", "marker")), step.get("data", {}))
		"shot":
			_shot(str(step.get("name", "shot_%.2f" % t)))
		"expect":
			_expect(step["expect"], t)
		"expect_log":
			_expect_log(step["expect_log"], t)
		_:
			_failures.append("t=%.2f passo desconhecido: %s" % [t, step])


func _node(path: String, t: float) -> Node:
	var n: Node = _root if path == "." else _root.get_node_or_null(NodePath(path))
	if n == null:
		_failures.append("t=%.2f no nao encontrado: %s" % [t, path])
	return n


func _click(step: Dictionary) -> void:
	var cam: Camera3D = _root.get_viewport().get_camera_3d()
	var screen: Vector2
	if step.has("ground") and cam != null:
		# D-117: the ground point at (x, z) (the ground has relief): y from the scene root.
		var g: Array = step["ground"]
		var gx: float = float(g[0])
		var gz: float = float(g[1])
		var gy: float = float(_root.call(&"get_ground_height", gx, gz)) if _root.has_method(&"get_ground_height") else 0.0
		screen = cam.unproject_position(Vector3(gx, gy, gz))
	elif step.has("world") and cam != null:
		var w: Array = step["world"]
		screen = cam.unproject_position(Vector3(float(w[0]), float(w[1]), float(w[2])))
	elif step.has("screen"):
		var s: Array = step["screen"]
		screen = Vector2(float(s[0]), float(s[1]))
	var button: MouseButton = MOUSE_BUTTON_RIGHT if str(step.get("button", "right")) == "right" else MOUSE_BUTTON_LEFT
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = screen
		ev.global_position = screen
		Input.parse_input_event(ev)


func _actual(e: Dictionary, t: float) -> Variant:
	var n: Node = _node(str(e.get("node", ".")), t)
	if n == null:
		return null
	if e.has("call"):
		return n.callv(str(e["call"]), _coerce_args(e.get("args", [])))
	return n.get_indexed(NodePath(str(e["prop"])))


func _expect(e: Dictionary, t: float) -> void:
	var actual: Variant = _actual(e, t)
	var expected: Variant = _coerce(e.get("value"))
	var op: String = str(e.get("op", "=="))
	var tol: float = float(e.get("tol", 0.01))
	if not _compare(actual, op, expected, tol):
		var what: String = str(e.get("call", e.get("prop", "?")))
		var msg: String = str(e.get("msg", ""))
		_failures.append("t=%.2f %s.%s = %s, esperado %s %s %s" % [t, e.get("node", "."), what, actual, op, expected, msg])


func _expect_log(e: Dictionary, t: float) -> void:
	var count: int = Log.find(str(e.get("cat", "")), str(e.get("ev", ""))).size()
	var op: String = str(e.get("op", ">="))
	var expected: int = int(e.get("count", 1))
	if not _compare(count, op, expected, 0.0):
		_failures.append("t=%.2f log %s/%s apareceu %d vezes, esperado %s %d" % [t, e.get("cat", ""), e.get("ev", ""), count, op, expected])


func _compare(a: Variant, op: String, b: Variant, tol: float) -> bool:
	match op:
		"==":
			return a == b
		"!=":
			return a != b
		"<":
			return a < b
		"<=":
			return a <= b
		">":
			return a > b
		">=":
			return a >= b
		"approx":
			if a is Vector3 or a is Vector2:
				return a.distance_to(b) <= tol
			return absf(float(a) - float(b)) <= tol
		"approx_xz":
			# D-117: positions on a ground with relief: only x and z count.
			if a is Vector3 and b is Vector3:
				return Vector2(a.x - b.x, a.z - b.z).length() <= tol
			if a is Vector3 and b is Vector2:
				return Vector2(a.x - b.x, a.z - b.y).length() <= tol
			return false
	_failures.append("operador desconhecido %s" % op)
	return false


func _coerce(v: Variant) -> Variant:
	if v is Array:
		var arr: Array = v
		if arr.size() == 3 and arr.all(func(x: Variant) -> bool: return x is float or x is int):
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		if arr.size() == 2 and arr.all(func(x: Variant) -> bool: return x is float or x is int):
			return Vector2(float(arr[0]), float(arr[1]))
	if v is float and is_equal_approx(v, roundf(v)) and absf(v) < 1e9:
		return v  # keep floats as floats; JSON has no int type
	return v


func _coerce_args(args: Array) -> Array:
	var out: Array = []
	for a: Variant in args:
		out.append(_coerce(a))
	return out


func _shot(name: String) -> void:
	if _shot_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img: Image = _root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	img.save_png(_shot_dir.path_join(name + ".png"))
