extends Node
## Harness (nao e teste): mede o salto da rampa do Reflexo NO JOGO DESENHADO, por quadro
## desenhado (RenderingServer.frame_pre_draw), com a interpolacao de fisica ligada.
## Grava um CSV com, por quadro desenhado: quadro de fisica, fracao de interpolacao, heroina
## (transform interpolado), ossos pelvis e cabeca do modelo (mundo), escala Y do modelo, clipe
## tocando, sombra do salto (visivel, posicao interpolada), camera (interpolada), malha da
## Estrada, e a altura na tela (px) da heroina, pelvis, sombra e do chao sob ela.
## Uso (area de trabalho invisivel, --audio-driver Dummy):
##   godot --audio-driver Dummy --path game --resolution 960x540 --fixed-fps 120 \
##     [--write-movie out/salto/<caso>/f.png] --quit-after 420 res://harness/scenes/salto_probe.tscn \
##     -- --case=parada|andando|barreira --csv=<caminho absoluto>
## Casos: parada = heroina parada, a rampa vem pela estrada e passa por baixo dela;
## andando = ela sobe a rampa andando contra a estrada; barreira = parada, rampa com uma
## barreira logo atras (folga 0,1 m <= ramp_follow_max, mesmas faixas: o padrao da D-088);
## barreira_andando = o mesmo par, com ela subindo a rampa andando contra a estrada.

const ELO: String = "ouro"
const ROAD_SPEED: float = 3.0
const START_S: float = 4.0

var _mode: Node
var _player: Node3D
var _cam: Camera3D
var _shadow: Node3D
var _road: Node3D
var _skel: Skeleton3D
var _model: Node3D
var _ap: AnimationPlayer
var _pelvis: int = -1
var _head: int = -1
var _case: String = "parada"
var _csv: FileAccess
var _frame: int = 0
var _phys: int = 0
var _spawned: bool = false


func _ready() -> void:
	ProgressStore.set_default_path("user://preview_progresso.json")
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_case = a.substr(7)
		elif a.begins_with("--csv="):
			_csv = FileAccess.open(a.substr(6), FileAccess.WRITE)
	_mode = Flow.build_mode("reflexo", ELO, {
		"terrain": "manual", "road_speed": ROAD_SPEED, "spawn": "manual", "augments": "off",
		"max_hits": 100000, "player_pos": [0, 0, START_S],
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D
	var t: Node = _mode.find_child("TerrenoDinamico", true, false)
	_shadow = t.find_child("SombraSalto", true, false) as Node3D
	_road = t.find_child("Estrada", true, false) as Node3D
	_model = _player.find_child("Model", false, false) as Node3D
	_skel = _player.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_ap = _player.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_pelvis = _skel.find_bone("pelvis")
	_head = _skel.find_bone("Head")
	if _head < 0:
		_head = _skel.find_bone("head")
	RenderingServer.frame_pre_draw.connect(_sample)
	if _csv:
		_csv.store_line("frame,phys,frac,s_hero,hero_y,hero_y_phys,air,pelvis_y,head_y,model_sy,clip,clip_pos,shadow_vis,shadow_s,shadow_y,cam_s,cam_y,road_shift,scr_hero,scr_pelvis,scr_shadow,scr_floor,hits,ramp_s,ramp_surf,bar_s,road_uniform")
	print("SALTO_PROBE case=", _case, " pelvis=", _pelvis, " head=", _head, " anims=", _ap.get_animation_list())


func _dir() -> Vector3:
	return _mode.call(&"get_road_direction") as Vector3


func _at(s: float, c: float = 0.0) -> Vector3:
	var d: Vector3 = _dir()
	var x: Vector3 = Vector3(-d.z, 0.0, d.x)
	return d * s + x * c


func _physics_process(_delta: float) -> void:
	_phys += 1
	if _spawned or _phys < 30:
		return
	_spawned = true
	var length: float = 3.0
	var s0: float = _player.global_position.dot(_dir())
	match _case:
		"andando":
			_mode.call(&"add_terrain", "rampa", _at(s0 - 4.0 - length * 0.5))
			_player.call(&"command_move", _at(-16.0))
		"barreira_andando":
			var rs2: float = s0 - 4.0 - length * 0.5
			_mode.call(&"add_terrain", "rampa", _at(rs2))
			_mode.call(&"add_terrain", "barreira", _at(rs2 - length * 0.5 - 0.1 - 0.4), 4.0)
			_player.call(&"command_move", _at(-16.0))
		"barreira":
			var rs: float = s0 - 1.5 - length * 0.5
			_mode.call(&"add_terrain", "rampa", _at(rs))
			## barreira (0,8 m de fundo) logo atras: folga 0,1 m (ramp_follow_max = 0,2)
			_mode.call(&"add_terrain", "barreira", _at(rs - length * 0.5 - 0.1 - 0.4), 4.0)
		_:
			_mode.call(&"add_terrain", "rampa", _at(s0 - 1.5 - length * 0.5))


func _screen_y(cam_xf: Transform3D, w: Vector3) -> float:
	var l: Vector3 = cam_xf.affine_inverse() * w
	if l.z >= -0.001:
		return NAN
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var f: float = 1.0 / tan(deg_to_rad(_cam.fov) * 0.5)
	return vp.y * 0.5 - (l.y / -l.z) * f * vp.y * 0.5


func _sample() -> void:
	_frame += 1
	if _csv == null:
		return
	_cam = get_viewport().get_camera_3d()
	var d: Vector3 = _dir()
	var hx: Transform3D = _player.get_global_transform_interpolated()
	var sx: Transform3D = _skel.get_global_transform_interpolated()
	var pel: Vector3 = sx * _skel.get_bone_global_pose(_pelvis).origin
	var hd: Vector3 = sx * _skel.get_bone_global_pose(_head).origin if _head >= 0 else Vector3.ZERO
	var shx: Transform3D = _shadow.get_global_transform_interpolated()
	var cx: Transform3D = _cam.get_global_transform_interpolated()
	var air: bool = bool(_player.call(&"is_airborne"))
	var st: Dictionary = _mode.call(&"get_stats") as Dictionary
	var cols: Array = [
		_frame, Engine.get_physics_frames(), "%.3f" % Engine.get_physics_interpolation_fraction(),
		"%.4f" % hx.origin.dot(d), "%.4f" % hx.origin.y, "%.4f" % _player.global_position.y, int(air),
		"%.4f" % pel.y, "%.4f" % hd.y, "%.4f" % _model.scale.y, str(_ap.current_animation),
		"%.3f" % (_ap.current_animation_position if _ap.is_playing() else -1.0),
		int(_shadow.visible), "%.4f" % shx.origin.dot(d), "%.4f" % shx.origin.y,
		"%.4f" % cx.origin.dot(d), "%.4f" % cx.origin.y,
		"%.4f" % _road.get_global_transform_interpolated().origin.dot(d),
		"%.1f" % _screen_y(cx, hx.origin), "%.1f" % _screen_y(cx, pel), "%.1f" % _screen_y(cx, shx.origin),
		"%.1f" % _screen_y(cx, Vector3(hx.origin.x, 0.0, hx.origin.z)),
		str(st.get("hits", st.get("hit", -1))),
	]
	## Rampa desenhada (no interpolado) e a superficie dela sob a heroina desenhada; uniform do piso.
	var ramp_s: float = NAN
	var surf: float = NAN
	var bar_s: float = NAN
	for p: Dictionary in _mode.call(&"get_terrain_patches") as Array:
		var n: Node3D = p.get("node") as Node3D
		if n == null:
			continue
		var ns: float = n.get_global_transform_interpolated().origin.dot(d)
		if str(p.get("type")) == "rampa":
			ramp_s = ns
			var r: Rect2 = p.get("rect") as Rect2
			var depth: float = absf(Vector2(r.size.x, r.size.y).dot(Vector2(d.x, d.z)))
			var front: float = ns + depth * 0.5
			var u: float = (front - hx.origin.dot(d)) / depth
			surf = clampf(u, 0.0, 1.0) * 1.5 if u >= 0.0 and u <= 1.0 else 0.0
		elif str(p.get("type")) == "barreira":
			bar_s = ns
	var mat: ShaderMaterial = (_road as MeshInstance3D).material_override as ShaderMaterial
	cols.append("%.4f" % ramp_s)
	cols.append("%.4f" % surf)
	cols.append("%.4f" % bar_s)
	cols.append("%.4f" % float(mat.get_shader_parameter(&"road_offset")) if mat else "nan")
	_csv.store_line(",".join(PackedStringArray(cols.map(func(v: Variant) -> String: return str(v)))))
	_csv.flush()
