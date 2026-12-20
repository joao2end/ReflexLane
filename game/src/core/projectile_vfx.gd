class_name ProjectileVfx
extends Node3D
## D-073: the flight visual of one projectile (tests/CONTRATO_projeteis_vfx.md). A glowing
## camera-facing core (energy bolt for the heroine, flame for enemies), a ribbon trail
## (ImmediateMesh strip rebuilt from a fixed ring buffer of world points) and a few sparks
## (GPUParticles3D, world coordinates). Lives with its projectile in the projectile's pool:
## launch() on every shot, stop() when it ends. It follows an anchor node (top_level, so the
## owner's scale/rotation never touch it) after the owner moved it (late physics priority).
## D-002: every node, mesh and material is created up front; the per-frame functions only
## write into fixed buffers. Shared materials per style are prewarmed by the modes
## (add_prewarm/add_prewarm_copies).

const GROUP: StringName = &"projectile_vfx"
const STYLE_HERO: int = 0
const STYLE_HERO_STRONG: int = 1
const STYLE_HERO_LANCE: int = 2
const STYLE_FLAME: int = 3
const STYLE_ALLY: int = 4
const STYLE_VOID: int = 5
const STYLE_BUBBLE: int = 6
const STYLE_POKE: int = 7
## D-105: the Atordoador's stunning bolt (electric violet) and the Gosmento's goo (toxic green).
const STYLE_STUN: int = 8
const STYLE_GOO: int = 9
## D-167: the goo is dark toxic water, not a bright bolt: darker owner color, no white core (the glow
## stays at the D-073 minimum so it still reads in the fog).
const GOO_DARKEN: float = 0.4
const GOO_ENERGY: float = 2.0
const GOO_CORE_WHITE: float = 0.05
## D-126: one style per weapon of the heroine (ids in modelos_itens.tres "projectile").
const STYLE_W_JATO: int = 10
const STYLE_W_FLECHA: int = 11
const STYLE_W_VIROTE: int = 12
const STYLE_W_BOLA: int = 13
const STYLE_W_DISCO: int = 14
const STYLE_W_ORBE: int = 15
const STYLE_W_GELO: int = 16
const STYLE_COUNT: int = 17
const WEAPON_STYLES: PackedInt32Array = [STYLE_W_JATO, STYLE_W_FLECHA, STYLE_W_VIROTE, STYLE_W_BOLA,
	STYLE_W_DISCO, STYLE_W_ORBE, STYLE_W_GELO]
const HERO_STYLES: PackedInt32Array = [STYLE_HERO, STYLE_HERO_STRONG, STYLE_W_JATO, STYLE_W_FLECHA,
	STYLE_W_VIROTE, STYLE_W_BOLA, STYLE_W_DISCO, STYLE_W_ORBE, STYLE_W_GELO]
## D-126 descriptors of the weapon styles, indexed by (style - STYLE_W_JATO): style id (data),
## core shape, trail kind and impact kind (tests/CONTRATO_projetil_arma_d126.md).
const W_STYLE_IDS: PackedStringArray = ["jato", "flecha", "virote", "bola", "disco", "orbe", "gelo"]
const W_SHAPE_IDS: PackedStringArray = ["gota", "flecha", "virote", "bola", "disco", "esfera", "lasca"]
const W_TRAIL_IDS: PackedStringArray = ["agua", "fino", "curto", "pesado", "giro", "violeta", "frio"]
const W_IMPACT_IDS: PackedStringArray = ["respingo", "cravada", "faisca", "area", "corte", "salto", "estilhaco"]
## Core: hue (deg, water family: 165..196 keeps >= 60 deg from every enemy hue), saturation,
## value and emission energy. The violet/cold of the Orbe/Lanca live in the accent only.
const W_HUE: PackedFloat32Array = [175.0, 183.0, 168.0, 188.0, 179.0, 191.0, 186.0]
const W_SAT: PackedFloat32Array = [0.78, 0.62, 0.8, 0.86, 0.6, 0.72, 0.42]
const W_VAL: PackedFloat32Array = [0.84, 0.95, 0.9, 0.72, 0.92, 0.86, 1.0]
const W_ENERGY: PackedFloat32Array = [3.0, 3.4, 3.4, 2.4, 3.2, 3.0, 3.4]
const W_CORE_WHITE: PackedFloat32Array = [0.5, 0.6, 0.55, 0.35, 0.5, 0.5, 0.6]
## Core quad (m at size 1): length along the flight x width.
const W_CORE_SIZE: PackedVector2Array = [Vector2(1.6, 1.0), Vector2(2.1, 0.6), Vector2(1.25, 0.6),
	Vector2(1.25, 1.25), Vector2(1.5, 1.5), Vector2(1.5, 1.5), Vector2(1.9, 0.75)]
## Whole shot size (x the HeroFx shot size).
const W_SIZE: PackedFloat32Array = [1.0, 0.95, 0.85, 1.1, 1.0, 1.05, 1.0]
## In-plane spin of the core (rad/s): the Disco turns in flight.
const W_SPIN: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 16.0, 0.0, 0.0]
const W_ACCENT_MIX: PackedFloat32Array = [0.15, 0.35, 0.2, 0.25, 0.3, 0.55, 0.45]
## Trail length and width (x the base), how much of the tail turns to the accent, flicker
## (water ripple) and dashes (the Disco's spinning streaks).
const W_TRAIL_LEN: PackedFloat32Array = [1.0, 1.35, 0.55, 0.8, 0.9, 1.0, 1.2]
const W_TRAIL_WIDTH: PackedFloat32Array = [1.0, 0.32, 0.6, 1.5, 0.8, 1.0, 0.7]
const W_TRAIL_TAIL: PackedFloat32Array = [0.25, 0.0, 0.1, 0.3, 0.35, 0.8, 0.65]
const W_TRAIL_FLICKER: PackedFloat32Array = [0.4, 0.0, 0.0, 0.2, 0.0, 0.15, 0.0]
const W_TRAIL_DASHES: PackedFloat32Array = [0.0, 0.0, 3.0, 0.0, 7.0, 0.0, 0.0]
## Impact size (x the shot's impact size).
const W_IMPACT_SIZE: PackedFloat32Array = [1.0, 0.7, 0.8, 1.5, 1.0, 1.15, 1.1]
const TEAM_HERO: String = "hero"
const TEAM_ALLY: String = "ally"
const TEAM_ENEMY: String = "enemy"

## Runs after the owners moved their projectiles in the same physics frame.
const LATE_PRIORITY: int = 100
## Core: camera-facing quad this wide (m) at size 1; its bright part reads as ~CORE_RADIUS.
const CORE_QUAD: float = 1.5
const CORE_RADIUS: float = 0.3
## Trail: ring buffer of world points (one per physics frame), cut at TRAIL_LENGTH x size.
const TRAIL_CAP: int = 16
const TRAIL_LENGTH: float = 2.4
const TRAIL_MAX_LENGTH: float = 4.5
const TRAIL_WIDTH: float = 0.75
## Tail keeps this fraction of the head width.
const TRAIL_TAPER: float = 0.15
## Sparks along the path (world coordinates: they stay behind).
const SPARK_AMOUNT: int = 28
const SPARK_LIFETIME: float = 0.4
const SPARK_QUAD: float = 0.42
## Particle visibility box half-size (m, scaled with the node): sparks never go farther.
const SPARK_BOX: float = 1.6
const GLOW_SHADER: Shader = preload("res://src/core/vfx_glow.gdshader")
const TRAIL_SHADER: Shader = preload("res://src/core/vfx_trail.gdshader")
## D-126: weapon cores (drop, arrow, bolt, ball, disc, orb, shard) drawn along the flight.
const BOLT_SHADER: Shader = preload("res://src/core/vfx_bolt.gdshader")

static var _built: bool = false
static var _core_quad: QuadMesh
static var _core_meshes: Array[QuadMesh] = []
static var _core_mats: Array[ShaderMaterial] = []
static var _impact_mats: Array[ShaderMaterial] = []
static var _trail_mats: Array[ShaderMaterial] = []
static var _spark_quads: Array[QuadMesh] = []
static var _spark_process: Array[ParticleProcessMaterial] = []
static var _burst_process: Array[ParticleProcessMaterial] = []
static var _render: bool = true

var _style: int = STYLE_HERO
var _size: float = 1.0
var _anchor: Node3D
var _core: MeshInstance3D
var _trail: MeshInstance3D
var _ribbon: ImmediateMesh
var _sparks: GPUParticles3D
## Ring buffer: _pts[_head] is the newest point, _count valid points.
var _pts: PackedVector3Array = PackedVector3Array()
var _head: int = 0
var _count: int = 0


func _init() -> void:
	ensure_shared()
	name = "ProjectileVfx"
	add_to_group(GROUP)
	top_level = true
	visible = false
	process_physics_priority = LATE_PRIORITY
	set_physics_process(false)
	_pts.resize(TRAIL_CAP)
	_core = MeshInstance3D.new()
	_core.name = "Core"
	_core.mesh = _core_quad
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_ribbon = ImmediateMesh.new()
	_trail = MeshInstance3D.new()
	_trail.name = "Trail"
	_trail.mesh = _ribbon
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	_sparks = GPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.amount = SPARK_AMOUNT
	_sparks.lifetime = SPARK_LIFETIME
	_sparks.local_coords = false
	_sparks.fixed_fps = 0
	_sparks.emitting = false
	_sparks.visibility_aabb = AABB(-Vector3.ONE * SPARK_BOX, Vector3.ONE * SPARK_BOX * 2.0)
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)
	_apply_style(STYLE_HERO)


# --- contract API ---------------------------------------------------------------------

func get_team() -> String:
	return team_of(_style)


func get_core() -> GeometryInstance3D:
	return _core


func get_trail() -> GeometryInstance3D:
	return _trail


## D-126 descriptors ("" / 0 / the owner color for the non-weapon styles).
func get_style_id() -> String:
	return style_id_of(_style)


func get_shape_id() -> String:
	var k: int = _w(_style)
	return W_SHAPE_IDS[k] if k >= 0 else ""


func get_trail_id() -> String:
	var k: int = _w(_style)
	return W_TRAIL_IDS[k] if k >= 0 else ""


func get_spin_rate() -> float:
	var k: int = _w(_style)
	return W_SPIN[k] if k >= 0 else 0.0


func get_accent_color() -> Color:
	return accent_of(_style)


## Points the core along the flight (the weapon cores are drawn along their local -Z).
func aim(dir: Vector3) -> void:
	var len_sq: float = dir.length_squared()
	if len_sq > 0.000001 and dir.y * dir.y < len_sq * 0.998:
		_core.basis = Basis.looking_at(dir)


## World points of the trail, oldest first; the newest is the core.
func get_trail_points() -> PackedVector3Array:
	var rev: PackedVector3Array = PackedVector3Array()
	if _count == 0:
		rev.append(position)
		return rev
	var max_len: float = _max_length()
	var walked: float = 0.0
	var idx: int = _head
	var prev: Vector3 = _pts[idx]
	for i: int in _count:
		var p: Vector3 = _pts[idx]
		var seg: float = prev.distance_to(p)
		if i > 0 and walked + seg >= max_len and seg > 0.0:
			rev.append(prev.lerp(p, (max_len - walked) / seg))
			break
		walked += seg
		rev.append(p)
		prev = p
		idx = (idx - 1 + TRAIL_CAP) % TRAIL_CAP
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in range(rev.size() - 1, -1, -1):
		out.append(rev[i])
	return out


# --- owner API ------------------------------------------------------------------------

## Starts a flight: follows `anchor` from `start` (world point; used while the projectile
## is still out of the tree), with the look of `style`, `size` x the base size.
func launch(anchor: Node3D, style: int, size: float, start: Vector3) -> void:
	if style != _style:
		_apply_style(style)
	_anchor = anchor
	_size = maxf(size, 0.05)
	scale = Vector3.ONE * _size
	var at: Vector3 = start
	if anchor != null and anchor.is_inside_tree():
		at = anchor.global_position
	position = at
	_head = 0
	_count = 1
	_pts[0] = at
	_ribbon.clear_surfaces()
	visible = true
	reset_physics_interpolation()
	_sparks.emitting = true
	_sparks.restart()
	set_physics_process(true)


func stop() -> void:
	_anchor = null
	visible = false
	_sparks.emitting = false
	_ribbon.clear_surfaces()
	_count = 0
	set_physics_process(false)


func is_flying() -> bool:
	return visible and _anchor != null


# --- per frame ------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if _anchor == null or not is_instance_valid(_anchor) or not _anchor.is_inside_tree():
		return
	var to: Vector3 = _anchor.global_position
	aim(to - position)
	position = to
	_advance_trail()


func _advance_trail() -> void:
	_head = (_head + 1) % TRAIL_CAP
	_pts[_head] = position
	_count = mini(_count + 1, TRAIL_CAP)
	if _render:
		_update_ribbon()


## Camera-facing strip from the head (core) back along the recorded points, cut at the
## trail length; UV.x fades 1 -> 0 toward the tail, the width tapers.
func _update_ribbon() -> void:
	_ribbon.clear_surfaces()
	if _count < 2:
		return
	var max_len: float = _max_length()
	var k: int = _w(_style)
	var half: float = TRAIL_WIDTH * 0.5 * _size * (W_TRAIL_WIDTH[k] if k >= 0 else 1.0)
	var eye: Vector3 = position + Vector3.UP * 10.0
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam != null:
		eye = cam.global_position
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var walked: float = 0.0
	var idx: int = _head
	var prev: Vector3 = _pts[idx]
	var tangent: Vector3 = _pts[idx] - _pts[(idx - 1 + TRAIL_CAP) % TRAIL_CAP]
	for i: int in _count:
		var p: Vector3 = _pts[idx]
		var seg: float = prev.distance_to(p)
		var last: bool = false
		if i > 0 and walked + seg >= max_len and seg > 0.0:
			p = prev.lerp(p, (max_len - walked) / seg)
			seg = max_len - walked
			last = true
		walked += seg
		if i > 0 and seg > 0.0001:
			tangent = prev - p
		var along: float = 1.0 - walked / max_len
		var side: Vector3 = tangent.cross(eye - p)
		if side.length_squared() > 0.0000001:
			side = side.normalized() * half * lerpf(TRAIL_TAPER, 1.0, along)
		_ribbon.surface_set_uv(Vector2(along, 0.0))
		_ribbon.surface_add_vertex(p - side)
		_ribbon.surface_set_uv(Vector2(along, 1.0))
		_ribbon.surface_add_vertex(p + side)
		if last:
			break
		prev = p
		idx = (idx - 1 + TRAIL_CAP) % TRAIL_CAP
	_ribbon.surface_end()


# --- styles ---------------------------------------------------------------------------

func _max_length() -> float:
	var k: int = _w(_style)
	return minf(TRAIL_LENGTH * _size * (W_TRAIL_LEN[k] if k >= 0 else 1.0), TRAIL_MAX_LENGTH)


func _apply_style(style: int) -> void:
	_style = style
	_core.mesh = _core_meshes[style]
	_core.basis = Basis.IDENTITY
	_core.material_override = _core_mats[style]
	_trail.material_override = _trail_mats[style]
	_sparks.process_material = _spark_process[style]
	_sparks.draw_pass_1 = _spark_quads[style]


## Index of a weapon style in the W_* tables (-1 for the other styles).
static func _w(style: int) -> int:
	return style - STYLE_W_JATO if style >= STYLE_W_JATO and style <= STYLE_W_GELO else -1


## D-126: weapon style of a style id from the data ("jato", ...); unknown ids use the jet.
static func style_from_id(id: String) -> int:
	var k: int = W_STYLE_IDS.find(id)
	return STYLE_W_JATO + k if k >= 0 else STYLE_W_JATO


static func style_id_of(style: int) -> String:
	var k: int = _w(style)
	return W_STYLE_IDS[k] if k >= 0 else ""


static func impact_id_of(style: int) -> String:
	var k: int = _w(style)
	return W_IMPACT_IDS[k] if k >= 0 else ""


static func size_of(style: int) -> float:
	var k: int = _w(style)
	return W_SIZE[k] if k >= 0 else 1.0


static func impact_size_of(style: int) -> float:
	var k: int = _w(style)
	return W_IMPACT_SIZE[k] if k >= 0 else 1.0


## Second color of a weapon style (fletching, rim, trail tail, sparks): the Orbe's violet and
## the Lanca's frost live here, never in the core.
static func accent_of(style: int) -> Color:
	match style:
		STYLE_W_FLECHA:
			return Palette.TIME_ALIADO.lerp(Color.WHITE, 0.25)
		STYLE_W_VIROTE:
			return Color.from_hsv(0.47, 0.3, 1.0)
		STYLE_W_BOLA:
			return Color.from_hsv(0.56, 0.85, 0.8)
		STYLE_W_DISCO:
			return Palette.AGUA_ACENTO.lerp(Palette.TIME_ALIADO, 0.15)
		STYLE_W_ORBE:
			return Color.from_hsv(280.0 / 360.0, 0.62, 1.0)
		STYLE_W_GELO:
			return Color.from_hsv(200.0 / 360.0, 0.32, 1.0)
	return Palette.AGUA_ACENTO


static func team_of(style: int) -> String:
	if style == STYLE_HERO or style == STYLE_HERO_STRONG or style == STYLE_HERO_LANCE or _w(style) >= 0:
		return TEAM_HERO
	if style == STYLE_ALLY:
		return TEAM_ALLY
	return TEAM_ENEMY


## Owner hue of each style (D-073/D-019): water for the heroine, flame (enemy red toward
## crystal amber) for enemies, team blue for allied towers, void for the orb/poke, electric
## violet for the stunning bolt and toxic green for the goo (D-105).
static func color_of(style: int) -> Color:
	var k: int = _w(style)
	if k >= 0:
		return Color.from_hsv(W_HUE[k] / 360.0, W_SAT[k], W_VAL[k])
	match style:
		STYLE_STUN:
			return Palette.VAZIO_ACENTO.lerp(Palette.CRISTAL_ACENTO, 0.4)
		STYLE_GOO:
			# D-167: dark toxic green (realistic acid, no neon).
			return Palette.PLANTA_BASE.lerp(Palette.CRISTAL_BASE, 0.2).darkened(GOO_DARKEN)
		STYLE_FLAME:
			return Palette.TIME_INIMIGO.lerp(Palette.CRISTAL_BASE, 0.4)
		STYLE_ALLY:
			return Palette.TIME_ALIADO
		STYLE_VOID:
			return Palette.VAZIO_BASE
		STYLE_POKE:
			return Palette.VAZIO_ACENTO
	return Palette.AGUA_BASE


static func _energy_of(style: int) -> float:
	var k: int = _w(style)
	if k >= 0:
		return W_ENERGY[k]
	match style:
		STYLE_HERO_STRONG:
			return 5.0
		STYLE_HERO_LANCE, STYLE_FLAME, STYLE_STUN:
			return 4.0
		STYLE_GOO:
			return GOO_ENERGY
		STYLE_BUBBLE:
			return 2.5
	return 3.2


## Particle color ramp: hot center color -> owner color -> dark, transparent end.
static func _ramp_of(style: int) -> PackedColorArray:
	var hot: Color = Color.WHITE
	var mid: Color = Palette.AGUA_ACENTO
	var body: Color = Palette.AGUA_BASE
	var end: Color = Palette.TIME_ALIADO
	if _w(style) >= 0:
		# D-126: white-hot -> accent -> core color -> dark water.
		mid = accent_of(style).lerp(Color.WHITE, 0.3)
		body = color_of(style)
		end = color_of(style).lerp(accent_of(style), 0.5).darkened(0.45)
	match style:
		STYLE_FLAME:
			hot = Palette.CRISTAL_BASE.lerp(Color.WHITE, 0.6)
			mid = Palette.CRISTAL_BASE
			body = Palette.TIME_INIMIGO
			end = Palette.DANO.darkened(0.6)
		STYLE_ALLY:
			mid = Palette.TIME_ALIADO.lerp(Color.WHITE, 0.5)
			body = Palette.TIME_ALIADO
			end = Palette.TIME_ALIADO.darkened(0.5)
		STYLE_STUN:
			hot = Color.WHITE
			mid = Palette.VAZIO_ACENTO.lerp(Color.WHITE, 0.4)
			body = color_of(STYLE_STUN)
			end = Palette.CRISTAL_ACENTO.darkened(0.5)
		STYLE_GOO:
			hot = color_of(STYLE_GOO).lightened(0.15)
			mid = color_of(STYLE_GOO)
			body = Palette.PLANTA_BASE.darkened(0.55)
			end = Palette.PLANTA_BASE.darkened(0.8)
		STYLE_VOID, STYLE_POKE:
			hot = Palette.VAZIO_ACENTO.lerp(Color.WHITE, 0.5)
			mid = Palette.VAZIO_ACENTO
			body = Palette.VAZIO_BASE
			end = Palette.VAZIO_BASE.darkened(0.5)
	end.a = 0.0
	return PackedColorArray([hot, mid, body, end])


static func ensure_shared() -> void:
	if _built:
		return
	_built = true
	_render = DisplayServer.get_name() != "headless"
	_core_quad = QuadMesh.new()
	_core_quad.size = Vector2.ONE * CORE_QUAD
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	var shrink_tex: CurveTexture = CurveTexture.new()
	shrink_tex.curve = shrink
	for style: int in STYLE_COUNT:
		var col: Color = color_of(style)
		var flame: bool = style == STYLE_FLAME
		var k: int = _w(style)
		var core: ShaderMaterial = ShaderMaterial.new()
		var impact: ShaderMaterial = core
		if k >= 0:
			# D-126: the weapon's own core (shape drawn by vfx_bolt) and impact flash.
			core.shader = BOLT_SHADER
			core.set_shader_parameter(&"emission_color", col)
			core.set_shader_parameter(&"emission_energy", W_ENERGY[k])
			core.set_shader_parameter(&"core_white", W_CORE_WHITE[k])
			core.set_shader_parameter(&"accent_color", accent_of(style))
			core.set_shader_parameter(&"accent_mix", W_ACCENT_MIX[k])
			core.set_shader_parameter(&"shape", k)
			core.set_shader_parameter(&"spin", W_SPIN[k])
			var quad: QuadMesh = QuadMesh.new()
			quad.size = W_CORE_SIZE[k]
			_core_meshes.append(quad)
			impact = ShaderMaterial.new()
			impact.shader = GLOW_SHADER
			impact.set_shader_parameter(&"emission_color", col.lerp(accent_of(style), W_ACCENT_MIX[k]))
			impact.set_shader_parameter(&"emission_energy", W_ENERGY[k] * 1.1)
			impact.set_shader_parameter(&"core_white", 0.5 + 0.4 * W_CORE_WHITE[k])
			impact.set_shader_parameter(&"flicker", 0.6 if W_IMPACT_IDS[k] == "estilhaco" or W_IMPACT_IDS[k] == "faisca" else 0.1)
		else:
			core.shader = GLOW_SHADER
			core.set_shader_parameter(&"emission_color", col)
			core.set_shader_parameter(&"emission_energy", _energy_of(style))
			core.set_shader_parameter(&"core_white", GOO_CORE_WHITE if style == STYLE_GOO else 0.75)
			core.set_shader_parameter(&"flicker", 1.0 if flame else 0.25)
			_core_meshes.append(_core_quad)
		_core_mats.append(core)
		_impact_mats.append(impact)
		var trail: ShaderMaterial = ShaderMaterial.new()
		trail.shader = TRAIL_SHADER
		trail.set_shader_parameter(&"emission_color", col)
		trail.set_shader_parameter(&"emission_energy", _energy_of(style) * 0.9)
		trail.set_shader_parameter(&"core_white", 0.55)
		trail.set_shader_parameter(&"flicker", 1.0 if flame else (W_TRAIL_FLICKER[k] if k >= 0 else 0.0))
		if k >= 0:
			trail.set_shader_parameter(&"tail_color", accent_of(style))
			trail.set_shader_parameter(&"tail_mix", W_TRAIL_TAIL[k])
			trail.set_shader_parameter(&"dashes", W_TRAIL_DASHES[k])
		_trail_mats.append(trail)
		var spark: ShaderMaterial = ShaderMaterial.new()
		spark.shader = GLOW_SHADER
		spark.set_shader_parameter(&"emission_color", Color.WHITE)
		spark.set_shader_parameter(&"emission_energy", 2.5)
		spark.set_shader_parameter(&"core_white", 0.3)
		spark.set_shader_parameter(&"flicker", 0.0)
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * SPARK_QUAD
		quad.material = spark
		_spark_quads.append(quad)
		var ramp: Gradient = Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.55, 1.0])
		ramp.colors = _ramp_of(style)
		var ramp_tex: GradientTexture1D = GradientTexture1D.new()
		ramp_tex.gradient = ramp
		var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.12
		pm.direction = Vector3.UP
		pm.spread = 180.0
		pm.initial_velocity_min = 0.2
		pm.initial_velocity_max = 0.9
		pm.gravity = Vector3.UP * (2.2 if flame else (-3.0 if style == STYLE_GOO else 0.0))
		pm.damping_min = 1.0
		pm.damping_max = 2.5
		pm.scale_min = 0.6
		pm.scale_max = 1.25
		pm.scale_curve = shrink_tex
		pm.color_ramp = ramp_tex
		_spark_process.append(pm)
		var burst: ParticleProcessMaterial = ParticleProcessMaterial.new()
		burst.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		burst.emission_sphere_radius = 0.1
		burst.direction = Vector3.UP
		burst.spread = 180.0
		burst.initial_velocity_min = 2.5
		burst.initial_velocity_max = 5.5
		burst.gravity = Vector3.UP * (3.0 if flame else -4.0)
		burst.damping_min = 6.0
		burst.damping_max = 9.0
		burst.scale_min = 0.7
		burst.scale_max = 1.4
		burst.scale_curve = shrink_tex
		burst.color_ramp = ramp_tex
		if k >= 0:
			_tune_weapon_particles(k, pm, burst)
		_burst_process.append(burst)


## D-126: sparks of the flight (`pm`) and of the impact (`burst`) of weapon style index `k`.
static func _tune_weapon_particles(k: int, pm: ParticleProcessMaterial, burst: ParticleProcessMaterial) -> void:
	match W_STYLE_IDS[k]:
		"jato":  # drops falling off the jet; splash
			pm.gravity = Vector3.DOWN * 3.5
			burst.gravity = Vector3.DOWN * 7.0
		"flecha":  # a thin line of motes; few sparks where it sticks
			pm.initial_velocity_max = 0.3
			pm.scale_min = 0.35
			pm.scale_max = 0.6
			burst.initial_velocity_min = 1.0
			burst.initial_velocity_max = 2.5
			burst.spread = 35.0
			burst.scale_max = 0.8
		"virote":  # short and fast: quick sparks
			pm.initial_velocity_max = 1.6
			pm.scale_min = 0.3
			pm.scale_max = 0.7
			burst.initial_velocity_min = 5.0
			burst.initial_velocity_max = 9.0
			burst.scale_min = 0.3
			burst.scale_max = 0.7
			burst.damping_min = 4.0
		"bola":  # heavy drips; wide splash
			pm.gravity = Vector3.DOWN * 6.0
			pm.scale_min = 0.9
			pm.scale_max = 1.6
			burst.initial_velocity_min = 3.0
			burst.initial_velocity_max = 6.5
			burst.gravity = Vector3.DOWN * 9.0
			burst.scale_min = 1.0
			burst.scale_max = 1.8
		"disco":  # spinning ring of motes; a flat slicing fan
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			pm.emission_ring_axis = Vector3.UP
			pm.emission_ring_radius = 0.35
			pm.emission_ring_inner_radius = 0.25
			pm.emission_ring_height = 0.02
			burst.direction = Vector3.RIGHT
			burst.spread = 180.0
			burst.flatness = 0.9
			burst.gravity = Vector3.ZERO
		"orbe":  # slow orbiting glow; the hop rises
			pm.initial_velocity_max = 0.4
			pm.gravity = Vector3.UP * 0.8
			burst.initial_velocity_min = 1.5
			burst.initial_velocity_max = 3.0
			burst.gravity = Vector3.UP * 2.0
		"gelo":  # frost dust; shards falling
			pm.initial_velocity_max = 0.5
			pm.gravity = Vector3.DOWN * 0.6
			pm.scale_min = 0.3
			pm.scale_max = 0.8
			burst.initial_velocity_min = 3.0
			burst.initial_velocity_max = 6.0
			burst.gravity = Vector3.DOWN * 6.0
			burst.scale_min = 0.4
			burst.scale_max = 1.0


## Shared look of the impact of `style`: [flash material, burst process, burst quad].
static func core_material(style: int) -> ShaderMaterial:
	ensure_shared()
	return _core_mats[style]


## Flash of the impact of `style` (the weapon styles have their own; others reuse the core).
static func impact_material(style: int) -> ShaderMaterial:
	ensure_shared()
	return _impact_mats[style]


static func trail_material(style: int) -> ShaderMaterial:
	ensure_shared()
	return _trail_mats[style]


static func burst_process(style: int) -> ParticleProcessMaterial:
	ensure_shared()
	return _burst_process[style]


static func spark_quad(style: int) -> QuadMesh:
	ensure_shared()
	return _spark_quads[style]


static func core_quad() -> QuadMesh:
	ensure_shared()
	return _core_quad


# --- prewarm --------------------------------------------------------------------------

## Appends the spatial materials of `styles` (core, trail, sparks) to a prewarm list.
static func add_prewarm(list: Array, styles: PackedInt32Array) -> void:
	ensure_shared()
	for s: int in styles:
		for item: Material in [_core_mats[s], _trail_mats[s], _spark_quads[s].material, _impact_mats[s]]:
			if not list.has(item):
				list.append(item)


## Tiny visible copies under `parent` of every mesh, material and particle shader of
## `styles` (projectile and impact), so their shaders/pipelines compile at load.
static func add_prewarm_copies(parent: Node3D, styles: PackedInt32Array) -> void:
	ensure_shared()
	for s: int in styles:
		var core: MeshInstance3D = MeshInstance3D.new()
		core.mesh = _core_meshes[s]
		core.material_override = _core_mats[s]
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(core)
		if _impact_mats[s] != _core_mats[s]:
			var flash: MeshInstance3D = MeshInstance3D.new()
			flash.mesh = _core_quad
			flash.material_override = _impact_mats[s]
			flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(flash)
		var strip: ImmediateMesh = ImmediateMesh.new()
		strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k: int in 4:
			strip.surface_set_uv(Vector2(float(k >> 1), float(k & 1)))
			strip.surface_add_vertex(Vector3(float(k >> 1), float(k & 1), 0.0) * 0.1)
		strip.surface_end()
		var trail: MeshInstance3D = MeshInstance3D.new()
		trail.mesh = strip
		trail.material_override = _trail_mats[s]
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(trail)
		for pm: ParticleProcessMaterial in [_spark_process[s], _burst_process[s]]:
			var gp: GPUParticles3D = GPUParticles3D.new()
			gp.amount = 1
			gp.lifetime = 0.1
			gp.local_coords = false
			gp.fixed_fps = 0
			gp.process_material = pm
			gp.draw_pass_1 = _spark_quads[s]
			gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gp.emitting = true
			parent.add_child(gp)


## A self-freeing Prewarm node at `at` (under `parent`) with the copies of `styles`.
static func attach_prewarm(parent: Node, styles: PackedInt32Array, at: Vector3) -> Node3D:
	var p: Prewarm = Prewarm.new()
	p.name = "ProjectileFxPrewarm"
	p.position = Vector3(at.x, Prewarm.HEIGHT, at.z)
	p.scale = Vector3.ONE * Prewarm.SCALE
	add_prewarm_copies(p, styles)
	parent.add_child(p)
	return p
