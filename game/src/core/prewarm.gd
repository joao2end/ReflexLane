class_name Prewarm
extends Node3D
## Mode prewarm (D-002, tests/CONTRATO_preaquecimento.md): nothing shown mid-match may
## load or compile something for the first time. Each mode builds its prewarm list in
## _ready (PackedScenes it instances later and the shared Materials it shows later,
## always with the result screen), holds it for the whole match and returns it from
## get_prewarm_list(). attach() also draws tiny copies of every item for a few frames
## at load, so their shaders/pipelines compile before play (like Player's prewarm).
## D-160: the copies stay until the pipeline compilations stop (at least MIN_FRAMES drawn
## frames, then QUIET_FRAMES frames in a row without a new compilation, at most MAX_FRAMES),
## then the node leaves the tree at once and `finished` is emitted (is_prewarm_done()).
## Rendering, the copies show up REVEAL_PER_FRAME at a time (the cold compile of hundreds of
## pipelines spread over frames: the loading screen keeps moving), and an owner may hold() the
## count until it has added every copy (arm()).

signal finished

const FRAMES: int = 3
const MIN_FRAMES: int = 6
const QUIET_FRAMES: int = 4
const MAX_FRAMES: int = 600
const REVEAL_PER_FRAME: int = 8
## World offset (m) the copies move by on odd frames.
const JIGGLE: float = 0.05
const MONITORS: Array[int] = [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
	Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
const SCALE: float = 0.01
const HEIGHT: float = 1.0
const NODE_NAME: String = "ModePrewarm"

static var _mesh: SphereMesh

var _frames: int = 0
var _quiet: int = 0
var _last_compilations: int = -1
var _done: bool = false
var _canvas: CanvasLayer
var _copy_queue: Array[Node] = []
var _copy_next: int = 0
var _copy_seen: Dictionary = {}
var _headless: bool = DisplayServer.get_name() == "headless"
var _held: bool = false
var _pending: Array[Node] = []


func _init() -> void:
	if not _headless:
		# Runs also while its owner is still being built (stopped) behind the loading screen.
		process_mode = Node.PROCESS_MODE_ALWAYS
		child_entered_tree.connect(_on_child_entered)


func _on_child_entered(n: Node) -> void:
	if _done or n.get_parent() != self:
		return
	n.set(&"visible", false)
	_pending.append(n)


## Holds the end of the warm-up until arm() (the owner still adds copies).
func hold() -> void:
	_held = true


func arm() -> void:
	_held = false


## Items every mode needs: the result screen opened at the end of the match.
static func base_list() -> Array:
	return [Flow.result_scene()]


## Appends what a Unit of `scene` shows during the match: its model scene, team ring
## (`team`, `ring_radius`), health bar (`bar` color + background) and stun mark.
static func add_unit(list: Array, scene: PackedScene, team: Color, ring_radius: float, bar: Color) -> void:
	_add(list, scene)
	_add(list, UnitModel.ring_material(team, ring_radius))
	_add(list, UnitRim.overlay(team))
	_add(list, HealthBar.fill_material(bar))
	_add(list, HealthBar.back_material())
	_add(list, Unit.stun_material())


## Appends every item of `items` not already in `list`.
static func add_all(list: Array, items: Array) -> void:
	for item: Variant in items:
		_add(list, item)


static func _add(list: Array, item: Variant) -> void:
	if item != null and not list.has(item):
		list.append(item)


## Draws tiny copies of the 3D items of `items` under `parent` at `at` for FRAMES frames.
static func attach(parent: Node, items: Array, at: Vector3) -> Prewarm:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radial_segments = 8
		_mesh.rings = 4
	var p: Prewarm = Prewarm.new()
	p.name = NODE_NAME
	p.position = Vector3(at.x, HEIGHT, at.z)
	p.scale = Vector3.ONE * SCALE
	for item: Variant in items:
		if item is Material:
			if _is_canvas(item as Material):
				p._add_canvas(item as Material)
				continue
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = _mesh
			mi.material_override = item as Material
			# D-160: with the shadow pass too (the real effect may cast shadows).
			p.add_child(mi)
		elif item is PackedScene and (item as PackedScene).resource_path != Flow.RESULT_SCENE:
			var inst: Node = (item as PackedScene).instantiate()
			if inst is Node3D:
				p.add_child(inst)  # D-160: as the match shows it (shadows on)
			else:
				inst.free()
	parent.add_child(p)
	p._last_compilations = compilations()
	return p


## D-160: tiny copies of every drawable of `root`: the hidden ones (pools, markers, telegraphs,
## vignette, panels) and the shown ones, which may be out of the camera (far world chunks) or
## draw nothing yet (particles at rest). Same mesh (vertex format), materials, shadow and
## transparency as the real node, one per distinct set, so their first show compiles nothing. In slices:
## begin_copy_all(root), then copy_all_step(budget) until it returns false.
func copy_all(root: Node) -> void:
	begin_copy_all(root)
	while copy_all_step(INF):
		pass


func begin_copy_all(root: Node) -> void:
	_variant_cache.clear()
	_copy_seen.clear()
	_copy_queue = root.find_children("*", "", true, false)
	_copy_next = 0


## Copies the next drawables for about `budget_ms`; true while some are left.
func copy_all_step(budget_ms: float) -> bool:
	var until: int = Time.get_ticks_usec() + int(minf(budget_ms, 1.0e9) * 1000.0)
	while _copy_next < _copy_queue.size():
		var n: Node = _copy_queue[_copy_next]
		_copy_next += 1
		if not is_instance_valid(n) or n == self or is_ancestor_of(n):
			continue
		var g: GeometryInstance3D = n as GeometryInstance3D
		if g != null:
			# Everything, shown or not: a shown node out of the camera is not drawn yet (world
			# chunks far away), and particles at rest draw nothing.
			_copy_geometry(g, _copy_seen)
		else:
			var ci: CanvasItem = n as CanvasItem
			if ci != null and ci.material != null and not ci.is_visible_in_tree():
				var k: String = "canvas|" + variant_key(ci.material)
				if not _copy_seen.has(k):
					_copy_seen[k] = true
					_add_canvas(ci.material)
		if (_copy_next & 15) == 0 and Time.get_ticks_usec() >= until:
			return _copy_next < _copy_queue.size()
	_copy_queue.clear()
	_copy_seen.clear()
	return false


func _copy_geometry(g: GeometryInstance3D, seen: Dictionary) -> void:
	# Cheap identity first (most hidden nodes share mesh and materials: world chunks).
	# One copy per distinct mesh + materials + shadow/transparency (resources, not variants: exact).
	var quick: String = _quick_key(g)
	if seen.has(quick):
		return
	seen[quick] = true
	var copy: GeometryInstance3D
	var mi: MeshInstance3D = g as MeshInstance3D
	var mm: MultiMeshInstance3D = g as MultiMeshInstance3D
	if mi != null:
		var c: MeshInstance3D = MeshInstance3D.new()
		c.mesh = mi.mesh
		for s: int in mi.get_surface_override_material_count():
			c.set_surface_override_material(s, mi.get_surface_override_material(s))
		copy = c
	elif mm != null:
		var src: MultiMesh = mm.multimesh
		var m2: MultiMesh = MultiMesh.new()
		m2.transform_format = src.transform_format
		m2.use_colors = src.use_colors
		m2.use_custom_data = src.use_custom_data
		m2.mesh = src.mesh
		m2.instance_count = 1
		if m2.transform_format == MultiMesh.TRANSFORM_3D:
			m2.set_instance_transform(0, Transform3D.IDENTITY)
		else:
			m2.set_instance_transform_2d(0, Transform2D.IDENTITY)
		if m2.use_colors:
			m2.set_instance_color(0, Color.WHITE)
		if m2.use_custom_data:
			m2.set_instance_custom_data(0, Color.WHITE)
		var c2: MultiMeshInstance3D = MultiMeshInstance3D.new()
		c2.multimesh = m2
		copy = c2
	elif g is GPUParticles3D or g is CPUParticles3D:
		copy = g.duplicate(0) as GeometryInstance3D
		for ch: Node in copy.get_children():
			copy.remove_child(ch)
			ch.free()
		copy.set(&"emitting", false)
		copy.set(&"one_shot", false)
	elif g is Label3D or g is SpriteBase3D:
		# Labels and sprites draw with a material made from their flags (price over a chest).
		copy = g.duplicate(0) as GeometryInstance3D
		for ch: Node in copy.get_children():
			copy.remove_child(ch)
			ch.free()
		if copy is Label3D and (copy as Label3D).text == "":
			(copy as Label3D).text = "0"
	else:
		return
	copy.visible = true
	copy.material_override = g.material_override
	copy.material_overlay = g.material_overlay
	copy.cast_shadow = g.cast_shadow
	copy.transparency = g.transparency
	copy.layers = g.layers
	add_child(copy)
	if copy is GPUParticles3D or copy is CPUParticles3D:
		copy.set(&"emitting", true)  # in the tree (live particles draw the pass)


static func _quick_key(g: GeometryInstance3D) -> String:
	var res: Object = null
	var extra: String = ""
	if g is MeshInstance3D:
		res = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D:
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
		if mm == null:
			return "#none"
		res = mm.mesh
		extra = "|%d/%s/%s" % [mm.transform_format, mm.use_colors, mm.use_custom_data]
	elif g is GPUParticles3D:
		var gp: GPUParticles3D = g as GPUParticles3D
		res = gp.process_material
		for i: int in gp.draw_passes:
			var dm: Mesh = gp.get_draw_pass_mesh(i)
			extra += "|%d" % (dm.get_instance_id() if dm != null else 0)
	elif g is CPUParticles3D:
		res = (g as CPUParticles3D).mesh
	elif g is Label3D:
		var l: Label3D = g as Label3D
		res = l.font
		extra = "|%d/%s/%s/%s/%d/%d/%d" % [l.billboard, l.no_depth_test, l.shaded, l.double_sided, l.alpha_cut,
			l.texture_filter, l.render_priority]
	elif g is SpriteBase3D:
		var sp: SpriteBase3D = g as SpriteBase3D
		res = sp.get(&"texture") as Object
		extra = "|%d/%s/%s/%s/%d/%d" % [sp.billboard, sp.no_depth_test, sp.shaded, sp.double_sided, sp.alpha_cut,
			sp.texture_filter]
	var k: String = "#%s|%d|%d|%d|%d|%s" % [g.get_class(), res.get_instance_id() if res != null else 0,
		g.material_override.get_instance_id() if g.material_override != null else 0,
		g.material_overlay.get_instance_id() if g.material_overlay != null else 0, g.cast_shadow, str(g.transparency > 0.0)] + extra
	var mi: MeshInstance3D = g as MeshInstance3D
	if mi != null:
		for s: int in mi.get_surface_override_material_count():
			var m: Material = mi.get_surface_override_material(s)
			k += "|%d" % (m.get_instance_id() if m != null else 0)
	return k


static var _variant_cache: Dictionary = {}


## Shader variant of a material: the Shader of a ShaderMaterial; else class + every stored
## int/bool option (two colors of the same StandardMaterial3D are one variant).
static func variant_key(mat: Material) -> String:
	if mat == null:
		return "-"
	var id: int = mat.get_instance_id()
	if _variant_cache.has(id):
		return _variant_cache[id]
	var out: String
	var sm: ShaderMaterial = mat as ShaderMaterial
	if sm != null:
		out = "shader#%d" % (sm.shader.get_instance_id() if sm.shader != null else id)
	else:
		var parts: PackedStringArray = [mat.get_class()]
		for prop: Dictionary in mat.get_property_list():
			if (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
				continue
			var t: int = int(prop["type"])
			if t == TYPE_BOOL or t == TYPE_INT:
				var pname: String = str(prop["name"])
				if pname != "render_priority":
					parts.append("%s=%s" % [pname, str(mat.get(pname))])
		out = "|".join(parts)
	if mat.next_pass != null:
		out += ">" + variant_key(mat.next_pass)
	if _variant_cache.size() > 4096:
		_variant_cache.clear()
	_variant_cache[id] = out
	return out


static func _is_canvas(mat: Material) -> bool:
	if mat is CanvasItemMaterial:
		return true
	var sm: ShaderMaterial = mat as ShaderMaterial
	return sm != null and sm.shader != null and sm.shader.get_mode() == Shader.MODE_CANVAS_ITEM


## A tiny rect drawing `mat` on a canvas layer of its own (vignette, card panels).
func _add_canvas(mat: Material) -> void:
	if _canvas == null:
		_canvas = CanvasLayer.new()
		_canvas.name = "Canvas"
		add_child(_canvas)
	var r: ColorRect = ColorRect.new()
	r.size = Vector2(4.0, 4.0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = mat
	_canvas.add_child(r)


## Pipeline compilations so far (every source; 0 headless).
static func compilations() -> int:
	var n: int = 0
	for m: int in MONITORS:
		n += int(Performance.get_monitor(m))
	return n


func is_done() -> bool:
	return _done


## 0..1 toward the end of the warm-up (loading bar).
func get_progress() -> float:
	if _done:
		return 1.0
	if _held or not _pending.is_empty():
		return 0.0
	return clampf(float(_frames) / float(MIN_FRAMES + QUIET_FRAMES * 2), 0.0, 0.99)


func _process(_delta: float) -> void:
	if _done:
		return
	var shown: int = 0
	while not _pending.is_empty() and shown < REVEAL_PER_FRAME:
		var n: Node = _pending.pop_front()
		if is_instance_valid(n):
			n.set(&"visible", true)
			shown += 1
	if _held or not _pending.is_empty():
		_last_compilations = compilations()
		_quiet = 0
		return
	_frames += 1
	# D-160: moving every other frame, so the copies are drawn both still and with motion
	# vectors (motion blur): the shrinking click marker or a walking unit uses the latter.
	position.x += JIGGLE if (_frames & 1) == 1 else -JIGGLE
	var c: int = compilations()
	if c != _last_compilations:
		_last_compilations = c
		_quiet = 0
	else:
		_quiet += 1
	if _headless:
		# Nothing compiles without a GPU: the copies keep the old FRAMES lifetime.
		if _frames >= FRAMES:
			finish()
	elif (_frames >= MIN_FRAMES and _quiet >= QUIET_FRAMES) or _frames >= MAX_FRAMES:
		finish()


## Ends the warm-up now: the copies leave the tree at once (freed at the end of the frame).
func finish() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()
	finished.emit()
