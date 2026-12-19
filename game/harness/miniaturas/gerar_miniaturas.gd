extends Node
## D-162: pre-renders the thumbnails of the Loja/Montagem pieces into res://assets/miniaturas/<id>.png
## (256x256, transparent background) and writes manifest.json saying which model each one came from.
## Assets are code: this script is the source of truth; rerun it when a model changes with
##   .\scripts\miniaturas.ps1
## (real renderer on an invisible desktop, D-022; then --import). It is never run by the game.
##   - weapons: the very model the heroine holds (res://data/modelos_itens.tres, D-120), one fixed
##     orthographic camera and light for all of them; the model is laid along the image diagonal
##     by its own bounding box (longest side diagonal, thinnest side toward the camera).
##   - armors: the heroine wearing the outfit (res://data/armaduras_vestidas.tres, D-159), hips up,
##     3/4 front, one fixed perspective camera for the 4 of them.
##   - passive items sold in the Loja (D-158 phase 3, the ones that start locked): their model
##     res://assets/itens/passivos/<id>.glb (art/blender/itens_passivos.py), upright, one fixed
##     3/4 orthographic camera for all of them.
##   - weapon slots and the Seletor: simple 2D icons in the green ramp of the HUD (D-137).
## Warm clearing light (MenuFundoParams sun), no emission, no glow. User args:
##   --saida=<absolute dir>   where the PNGs go (default res://assets/miniaturas/)
##   --so=<id>                renders only that piece (manifest untouched)

const OUT_DIR: String = "res://assets/miniaturas/"
const SELF_PATH: String = "res://harness/miniaturas/gerar_miniaturas.gd"
const HERO_MODEL: String = "res://assets/models/heroina.glb"
const HERO_ANIM: StringName = &"idle"
## Rendered at RENDER px and reduced to SIZE px (smooth edges).
const RENDER: int = 512
const SIZE: int = 256
const WARMUP_FRAMES: int = 6
## Weapons: margin around the model (fraction of the image), tilt for a 3/4 look (degrees).
const WEAPON_MARGIN: float = 1.12
const WEAPON_TILT: Vector3 = Vector3(-18.0, 28.0, 0.0)
## Per weapon: "flip" turns it end-for-end along the diagonal, "zoom" > 1 crops into the model
## (thin staffs/spears read better close up), "giro" extra roll around the diagonal (degrees).
const WEAPON_TWEAKS: Dictionary = {
	"jato_agua": {"zoom": 1.55, "foco": 0.28},
	"lanca_geada": {"zoom": 1.08, "diagonal": -1},
	"besta_rapida": {"diagonal": -1},
}
## Weapons get a dark contour (px at SIZE) so thin bows and staffs read at 64 px (D-121), in the
## HUD shadow colour.
const CONTOUR_PX: int = 5
const CONTOUR_ALPHA: float = 0.85
## Armor: camera yaw from the heroine's front (3/4), field of view, look slightly down.
const ARMOR_YAW_DEG: float = 32.0
const ARMOR_FOV: float = 30.0
const ARMOR_PITCH_DEG: float = -6.0
## Hips-up frame: from a bit under the pelvis to above the head (m, heroine scale).
const ARMOR_BOTTOM_BELOW_PELVIS: float = 0.06
const ARMOR_TOP_ABOVE_HEAD: float = 0.32
const ARMOR_MARGIN: float = 1.06
## Passive items: where their models are, the 3/4 view (degrees) and the margin.
const ITEM_MODEL_DIR: String = "res://assets/itens/passivos/"
const ITEM_VIEW: Vector3 = Vector3(14.0, -28.0, 0.0)
const ITEM_MARGIN: float = 1.14
## Icons.
const ICON_IDS: PackedStringArray = ["slot_2", "slot_3", "seletor"]

var _vp: SubViewport
var _world: Node3D
var _camera: Camera3D
var _canvas: Node2D
var _t: HudTheme
var _out_dir: String = ""
var _only: String = ""


func _ready() -> void:
	_t = HudTheme.get_default()
	_out_dir = ProjectSettings.globalize_path(OUT_DIR)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--saida="):
			_out_dir = a.trim_prefix("--saida=")
		elif a.begins_with("--so="):
			_only = a.trim_prefix("--so=")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_build_stage()
	await _run()
	get_tree().quit(0)


func _run() -> void:
	var manifest: Dictionary = {}
	var models: ItemModels = ItemModels.load_default()
	var arsenal: Arsenal = Arsenal.get_default()
	for w: WeaponDef in arsenal.weapons:
		var entry: Dictionary = models.get_weapon(w.id)
		var scene: String = str(entry.get(ItemModels.KEY_SCENE, ""))
		manifest[w.id] = {"tipo": "arma", "modelo": scene, "camera": "ortogonal, diagonal",
			"inclinacao_graus": [WEAPON_TILT.x, WEAPON_TILT.y, WEAPON_TILT.z], "ajuste": WEAPON_TWEAKS.get(w.id, {})}
		if _wants(w.id):
			await _shoot_weapon(w.id, scene)
	var outfits: ArmorOutfits = ArmorOutfits.get_default()
	for a: ArmorDef in arsenal.armors:
		var scenes: Array = []
		for p: Variant in outfits.pieces_of(a.id):
			var sc: PackedScene = (p as ArmorPiece).scene
			if sc != null and not scenes.has(sc.resource_path):
				scenes.append(sc.resource_path)
		manifest[a.id] = {"tipo": "armadura", "vestida": true, "modelos": scenes, "heroina": HERO_MODEL,
			"camera": "perspectiva 3/4, quadril para cima", "giro_graus": ARMOR_YAW_DEG, "fov": ARMOR_FOV}
		if _wants(a.id):
			await _shoot_armor(a.id)
	var loot: LootParams = LootParams.get_default()
	if loot != null:
		for it: PassiveItemDef in loot.items:
			var path: String = ITEM_MODEL_DIR + it.id + ".glb"
			if it.starts_unlocked or not ResourceLoader.exists(path):
				continue
			manifest[it.id] = {"tipo": "item", "modelo": path, "camera": "ortogonal 3/4, em pe",
				"vista_graus": [ITEM_VIEW.x, ITEM_VIEW.y, ITEM_VIEW.z]}
			if _wants(it.id):
				await _shoot_item(it.id, path)
	for id: String in ICON_IDS:
		manifest[id] = {"tipo": "icone", "desenho": _icon_desc(id)}
		if _wants(id):
			await _shoot_icon(id)
	if _only == "":
		var doc: Dictionary = {"gerador": SELF_PATH, "tamanho": SIZE, "pecas": manifest}
		var f: FileAccess = FileAccess.open(_out_dir.path_join("manifest.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(doc, "  ", true) + "\n")
		f.close()
	print("miniaturas: %d pecas em %s" % [manifest.size(), _out_dir])


func _wants(id: String) -> bool:
	return _only == "" or _only == id


# --- stage ------------------------------------------------------------------------------

func _build_stage() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(RENDER, RENDER)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_8X
	_vp.msaa_2d = Viewport.MSAA_8X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var p: MenuFundoParams = MenuFundoParams.get_default()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = p.sky_horizon_color.lerp(p.sun_color, 0.5)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	# Warm key light (the clearing sun), a soft cool fill and a rim from behind.
	_light(p.sun_color, p.sun_energy * 1.25, Vector3(-38.0, 35.0, 0.0), true)
	_light(p.sky_horizon_color, 0.35, Vector3(-10.0, -60.0, 0.0), false)
	_light(p.sun_color, 0.6, Vector3(-20.0, 170.0, 0.0), false)
	_world = Node3D.new()
	_vp.add_child(_world)
	_camera = Camera3D.new()
	_camera.current = true
	_vp.add_child(_camera)
	_canvas = Node2D.new()
	_vp.add_child(_canvas)


func _light(color: Color, energy: float, rot_deg: Vector3, shadow: bool) -> void:
	var l: DirectionalLight3D = DirectionalLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.rotation_degrees = rot_deg
	l.shadow_enabled = shadow
	_vp.add_child(l)


func _clear() -> void:
	for c: Node in _world.get_children():
		_world.remove_child(c)
		c.queue_free()
	for c: Node in _canvas.get_children():
		_canvas.remove_child(c)
		c.queue_free()


func _save(id: String, contour: bool = false) -> void:
	for i: int in WARMUP_FRAMES:
		await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	_clean_alpha(img)
	if contour:
		_contour(img, CONTOUR_PX, HudTheme.with_alpha(_t.sombra, CONTOUR_ALPHA))
	var path: String = _out_dir.path_join(id + ".png")
	var err: Error = img.save_png(path)
	print("miniatura %s -> %s (%s)" % [id, path, error_string(err)])


## Near-transparent pixels become fully transparent (the corners stay clean after the resize).
## Puts `color` under the model within `radius` px of it (square max filter on the alpha, two passes).
static func _contour(img: Image, radius: int, color: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var data: PackedByteArray = img.get_data()
	var alpha: PackedFloat32Array = PackedFloat32Array()
	alpha.resize(w * h)
	for i: int in w * h:
		alpha[i] = float(data[i * 4 + 3]) / 255.0
	var tmp: PackedFloat32Array = PackedFloat32Array()
	tmp.resize(w * h)
	for y: int in h:
		for x: int in w:
			var m: float = 0.0
			for k: int in range(maxi(x - radius, 0), mini(x + radius, w - 1) + 1):
				m = maxf(m, alpha[y * w + k])
			tmp[y * w + x] = m
	var out: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var m: float = 0.0
			for k: int in range(maxi(y - radius, 0), mini(y + radius, h - 1) + 1):
				m = maxf(m, tmp[k * w + x])
			var under: Color = Color(color.r, color.g, color.b, color.a * m)
			out.set_pixel(x, y, under.blend(img.get_pixel(x, y)))
	img.copy_from(out)


static func _clean_alpha(img: Image) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.02:
				img.set_pixel(x, y, Color(0, 0, 0, 0))


## World-space bounds of every mesh under `root`.
static func _bounds(root: Node3D) -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


# --- weapons ------------------------------------------------------------------------------

func _shoot_weapon(id: String, scene_path: String) -> void:
	_clear()
	var ps: PackedScene = load(scene_path) as PackedScene
	if ps == null:
		push_error("miniaturas: sem modelo para %s (%s)" % [id, scene_path])
		return
	var tw: Dictionary = WEAPON_TWEAKS.get(id, {}) as Dictionary
	var pivot: Node3D = Node3D.new()
	_world.add_child(pivot)
	var model: Node3D = ps.instantiate() as Node3D
	pivot.add_child(model)
	# Lay the model along the image diagonal by its own box: longest side -> up-right diagonal,
	# middle side -> the other diagonal, thinnest side -> toward the camera.
	var box: AABB = _bounds(model)
	var axes: Array = [[box.size.x, Vector3.RIGHT], [box.size.y, Vector3.UP], [box.size.z, Vector3.BACK]]
	axes.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var src: Basis = Basis(axes[0][1] as Vector3, axes[1][1] as Vector3, axes[2][1] as Vector3)
	if src.determinant() < 0.0:
		src.z = -src.z
	var side: float = float(tw.get("diagonal", 1))
	var diag: Vector3 = Vector3(side, 1.0, 0.0).normalized()
	var other: Vector3 = Vector3(-side, 1.0, 0.0).normalized()
	var dst: Basis = Basis(diag, other, Vector3.BACK)
	var flip: bool = bool(tw.get("flip", false))
	if flip:
		dst = Basis(-diag, -other, Vector3.BACK)
	var lay: Basis = dst * src.inverse()
	var roll: Basis = Basis(diag, deg_to_rad(float(tw.get("giro", 0.0))))
	var tilt: Basis = Basis.from_euler(Vector3(deg_to_rad(WEAPON_TILT.x), deg_to_rad(WEAPON_TILT.y),
		deg_to_rad(WEAPON_TILT.z)))
	model.position = -box.get_center()
	pivot.basis = tilt * roll * lay
	var view: AABB = _bounds(model)
	var zoom: float = float(tw.get("zoom", 1.0))
	var extent: float = maxf(view.size.x, view.size.y) * WEAPON_MARGIN / zoom
	var center: Vector3 = view.get_center()
	# zoom > 1 frames the far (upper-right) end, where the head of a staff or spear is.
	var foco: float = float(tw.get("foco", 0.0))
	center += Vector3(view.size.x * side, view.size.y, 0.0) * 0.5 * foco
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = extent
	_camera.position = Vector3(center.x, center.y, view.end.z + 5.0)
	_camera.near = 0.05
	_camera.far = 50.0
	_camera.basis = Basis.IDENTITY
	await _save(id, true)


# --- passive items --------------------------------------------------------------------------

func _shoot_item(id: String, path: String) -> void:
	_clear()
	var pivot: Node3D = Node3D.new()
	_world.add_child(pivot)
	var model: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	pivot.add_child(model)
	model.position = -_bounds(model).get_center()
	pivot.basis = Basis.from_euler(Vector3(deg_to_rad(ITEM_VIEW.x), deg_to_rad(ITEM_VIEW.y), deg_to_rad(ITEM_VIEW.z)))
	var view: AABB = _bounds(model)
	var center: Vector3 = view.get_center()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = maxf(view.size.x, view.size.y) * ITEM_MARGIN
	_camera.position = Vector3(center.x, center.y, view.end.z + 5.0)
	_camera.near = 0.05
	_camera.far = 50.0
	_camera.basis = Basis.IDENTITY
	await _save(id, true)


# --- armors -------------------------------------------------------------------------------

func _shoot_armor(id: String) -> void:
	_clear()
	var hero: Node3D = Node3D.new()
	_world.add_child(hero)
	var model: Node3D = (load(HERO_MODEL) as PackedScene).instantiate() as Node3D
	hero.add_child(model)
	var outfit: HeroOutfit = HeroOutfit.attach(model, id)
	var def: ArmorDef = Arsenal.get_default().get_armor(id)
	if outfit != null and def != null:
		outfit.paint_emblem(def.color)
	var found: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if not found.is_empty():
		var player: AnimationPlayer = found[0] as AnimationPlayer
		if player.has_animation(HERO_ANIM):
			player.play(HERO_ANIM)
			player.seek(0.0, true)
			player.pause()
	await get_tree().process_frame
	var skel: Skeleton3D = outfit.skeleton if outfit != null else null
	var bottom: float = 0.9
	var top: float = 1.8
	if skel != null:
		var pel: int = skel.find_bone("pelvis")
		var head: int = skel.find_bone("Head")
		if pel >= 0:
			bottom = (skel.global_transform * skel.get_bone_global_pose(pel)).origin.y - ARMOR_BOTTOM_BELOW_PELVIS
		if head >= 0:
			top = (skel.global_transform * skel.get_bone_global_pose(head)).origin.y + ARMOR_TOP_ABOVE_HEAD
	var height: float = (top - bottom) * ARMOR_MARGIN
	var look: Vector3 = Vector3(0.0, (top + bottom) * 0.5, 0.0)
	if skel != null and skel.find_bone("spine_03") >= 0:
		var chest: Vector3 = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("spine_03"))).origin
		look.x = chest.x
		look.z = chest.z
	var dist: float = height * 0.5 / tan(deg_to_rad(ARMOR_FOV) * 0.5)
	var yaw: float = deg_to_rad(ARMOR_YAW_DEG)
	var pitch: float = deg_to_rad(ARMOR_PITCH_DEG)
	var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch))
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = ARMOR_FOV
	_camera.near = 0.05
	_camera.far = 50.0
	_camera.position = look + dir * dist
	_camera.look_at(look, Vector3.UP)
	await _save(id)


# --- icons (2D, green ramp of the HUD) --------------------------------------------------------

func _icon_desc(id: String) -> String:
	match id:
		"slot_2":
			return "duas laminas lado a lado"
		"slot_3":
			return "tres laminas lado a lado"
		_:
			return "peneira com graos caindo"


func _shoot_icon(id: String) -> void:
	_clear()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position = Vector3(0.0, 0.0, 100.0)
	match id:
		"slot_2":
			_blades(2)
		"slot_3":
			_blades(3)
		_:
			_sieve()
	await _save(id)


func _ramp(i: int) -> Color:
	return _t.icone_rampa[clampi(i, 0, _t.icone_rampa.size() - 1)]


func _poly(points: PackedVector2Array, color: Color) -> void:
	var p: Polygon2D = Polygon2D.new()
	p.polygon = points
	p.color = color
	p.antialiased = true
	_canvas.add_child(p)


func _outline(points: PackedVector2Array, color: Color, width: float) -> void:
	var l: Line2D = Line2D.new()
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	l.points = closed
	l.width = width
	l.default_color = color
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.antialiased = true
	_canvas.add_child(l)


## `n` upright blades side by side (a short sword: two-tone blade, guard, grip, pommel).
func _blades(n: int) -> void:
	var r: float = float(RENDER)
	var gap: float = r * (0.27 if n == 2 else 0.24)
	var x0: float = r * 0.5 - gap * float(n - 1) * 0.5
	var w: float = r * (0.085 if n == 2 else 0.075)
	for i: int in n:
		var cx: float = x0 + gap * float(i)
		var tip: float = r * 0.12
		var base: float = r * 0.66
		var left: PackedVector2Array = [Vector2(cx, tip), Vector2(cx, base), Vector2(cx - w, base),
			Vector2(cx - w, tip + w * 2.2)]
		var right: PackedVector2Array = [Vector2(cx, tip), Vector2(cx + w, tip + w * 2.2), Vector2(cx + w, base),
			Vector2(cx, base)]
		_poly(left, _ramp(3))
		_poly(right, _ramp(2))
		_outline(PackedVector2Array([Vector2(cx, tip), Vector2(cx + w, tip + w * 2.2), Vector2(cx + w, base),
			Vector2(cx - w, base), Vector2(cx - w, tip + w * 2.2)]), _ramp(0), r * 0.012)
		var gw: float = w * (2.6 if n == 2 else 2.2)
		var guard: PackedVector2Array = [Vector2(cx - gw, base), Vector2(cx + gw, base),
			Vector2(cx + gw, base + r * 0.045), Vector2(cx - gw, base + r * 0.045)]
		_poly(guard, _ramp(1))
		_outline(guard, _ramp(0), r * 0.01)
		var grip: PackedVector2Array = [Vector2(cx - w * 0.55, base + r * 0.045), Vector2(cx + w * 0.55, base + r * 0.045),
			Vector2(cx + w * 0.55, base + r * 0.2), Vector2(cx - w * 0.55, base + r * 0.2)]
		_poly(grip, _t.contorno)
		_poly(_circle(Vector2(cx, base + r * 0.225), w * 0.85, 20), _ramp(1))


## A sieve: a bowl with a mesh of holes and grains falling through it.
func _sieve() -> void:
	var r: float = float(RENDER)
	var c: Vector2 = Vector2(r * 0.46, r * 0.36)
	var rim_w: float = r * 0.38
	var depth: float = r * 0.3
	var bowl: PackedVector2Array = []
	for k: int in 25:
		var a: float = PI * float(k) / 24.0
		bowl.append(c + Vector2(cos(a) * rim_w, sin(a) * depth))
	_poly(bowl, _ramp(1))
	_outline(bowl, _ramp(0), r * 0.014)
	# Rim: a flat ellipse on top.
	var rim: PackedVector2Array = _ellipse(c, rim_w, r * 0.07, 32)
	_poly(rim, _ramp(3))
	_outline(rim, _ramp(0), r * 0.014)
	# Holes of the mesh.
	for row: int in 3:
		var y: float = c.y + depth * (0.28 + 0.22 * float(row))
		var half: float = sqrt(maxf(1.0 - pow((y - c.y) / depth, 2.0), 0.0)) * rim_w * 0.78
		var count: int = 5 - row
		for k: int in count:
			var x: float = c.x - half + (2.0 * half) * (float(k) + 0.5) / float(count)
			_poly(_circle(Vector2(x, y), r * 0.022, 12), _ramp(0))
	# Grains falling.
	var grains: Array = [[-0.12, 0.78], [0.02, 0.86], [0.14, 0.76], [-0.04, 0.95], [0.1, 0.93]]
	for g: Array in grains:
		_poly(_circle(Vector2(r * (0.5 + float(g[0])), r * float(g[1])), r * 0.028, 14), _ramp(2))
	# Handle on the right.
	var h0: Vector2 = c + Vector2(rim_w, 0.0)
	var handle: PackedVector2Array = [h0 + Vector2(-r * 0.01, -r * 0.025), h0 + Vector2(r * 0.1, -r * 0.05),
		h0 + Vector2(r * 0.1, -r * 0.005), h0 + Vector2(-r * 0.01, r * 0.025)]
	_poly(handle, _t.contorno)


static func _circle(center: Vector2, radius: float, sides: int) -> PackedVector2Array:
	return _ellipse(center, radius, radius, sides)


static func _ellipse(center: Vector2, rx: float, ry: float, sides: int) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for k: int in sides:
		var a: float = TAU * float(k) / float(sides)
		out.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return out
