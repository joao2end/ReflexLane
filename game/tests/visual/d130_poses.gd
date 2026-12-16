extends Node
## D-130/D-128: capturas da arma na mao da heroina no Kiting real (rodar escondido, D-022):
## para cada arma equipavel hoje, as poses parada, andando e no quadro da soltura do ataque,
## cada uma de frente, de lado e de costas, com camera proxima. Imprime as medidas de
## tests/_support/pose_arma_d130.gd em cada pose (linhas "D130 ...").
##   (escondido, sem Movie Maker; ver CONTRATO_arma_na_mao_d130.md secao 4)
##   . .\scripts\_env.ps1; Invoke-Hidden (Get-GodotBin) @('--audio-driver','Dummy','--path',$GameDir,
##       '--resolution','1280x720','res://tests/visual/d130_poses.tscn') 600
## PNGs em out/shots/d130_<arma>_<pose>_<vista>.png (ou --out=<dir>).
## Nao e teste (nao comeca com test_). Contrato: tests/CONTRATO_arma_na_mao_d130.md.

const Pose := preload("res://tests/_support/pose_arma_d130.gd")
const WEAPONS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare"]
const PICKUPS: String = "res://data/coletaveis_kiting.tres"
const ARSENAL: String = "res://data/arsenal.tres"
const PROGRESS_FILE: String = "user://preview_progresso_d130.json"
const TARGET: Vector3 = Vector3(6.0, 0.0, 0.0)
const VIEWS: Dictionary = {"frente": 0.0, "lado": 90.0, "costas": 180.0}

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _cam: Camera3D
var _noshots: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a == "--noshots":
			_noshots = true
	ProgressStore.set_default_path(PROGRESS_FILE)
	_mode = Flow.build_mode("kiting", "ouro", {"player_pos": [0, 0, 0],
		"enemies": [[TARGET.x, 0, TARGET.z]], "enemies_passive": true, "pickups": false})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	_run.call_deferred()


func _run() -> void:
	await _frames(40)
	var p: Node3D = _mode.call(&"get_player") as Node3D
	p.call(&"grant_invulnerability", 999.0)
	var e: Node3D = (_mode.call(&"get_enemies") as Array)[0] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	_cam.make_current()
	var sk: Skeleton3D = Pose.skeleton(p)
	var bones: PackedStringArray = []
	for i: int in sk.get_bone_count():
		var b: String = sk.get_bone_name(i)
		if b.contains("spine") or b.contains("hand") or b.contains("arm") or b.contains("clavicle") or b == "pelvis":
			bones.append(b)
	print("D130 bones ", ", ".join(bones))
	print("D130 model rot ", (p.find_child("Model", false, false) as Node3D).rotation, " facing ", p.get("_facing"))
	for id: String in WEAPONS:
		_equip(p, id)
		# Parada.
		p.call(&"stop")
		p.global_position = Vector3.ZERO
		await _frames(45)
		await _views(p, id, "parada", Vector3.ZERO)
		# Andando (para longe do inimigo).
		p.call(&"command_move", Vector3(-12.0, 0.0, 0.0))
		await _frames(24)
		await _views(p, id, "andando", Vector3.ZERO, true)
		p.call(&"stop")
		p.global_position = Vector3.ZERO
		await _frames(40)
		# Soltura do ataque: o quadro de fisica em que o tiro aparece; o modo fica parado (pose
		# congelada) enquanto as 3 vistas sao capturadas.
		await _frames(70)
		var fx: Object = p.call(&"get_fx")
		p.call(&"command_attack", e)
		for i: int in 120:
			await get_tree().physics_frame
			if int(fx.call(&"active_shots")) > 0:
				break
		_mode.process_mode = Node.PROCESS_MODE_DISABLED
		var aim: Vector3 = e.global_position - p.global_position
		aim.y = 0.0
		print("D130 %s soltura %s" % [id, Pose.fmt(Pose.describe(p, aim.normalized()))])
		for view: String in VIEWS:
			_place(p, float(VIEWS[view]))
			await _shot("d130_%s_soltura_%s" % [id, view])
		_mode.process_mode = Node.PROCESS_MODE_INHERIT
		p.call(&"stop")
		await _frames(30)
	print("D130 done")
	get_tree().quit()


func _views(p: Node3D, id: String, pose: String, aim: Vector3, _moving: bool = false) -> void:
	_mode.process_mode = Node.PROCESS_MODE_DISABLED
	print("D130 %s %s %s" % [id, pose, Pose.fmt(Pose.describe(p, aim))])
	for view: String in VIEWS:
		_place(p, float(VIEWS[view]))
		await _shot("d130_%s_%s_%s" % [id, pose, view])
	_mode.process_mode = Node.PROCESS_MODE_INHERIT


## Camera a 2,6 m da heroina, na altura do peito, girada `deg` graus em volta dela a partir da frente.
func _place(p: Node3D, deg: float) -> void:
	var f: Vector3 = Pose.facing(p).rotated(Vector3.UP, deg_to_rad(deg))
	var c: Vector3 = p.global_position + Vector3(0.0, 1.1, 0.0)
	_cam.global_position = c + f * 2.6 + Vector3(0.0, 0.35, 0.0)
	_cam.look_at(c)


func _equip(p: Node, id: String) -> void:
	if id == "jato_agua":
		p.call(&"equip_weapon", null)
		return
	if ResourceLoader.exists(ARSENAL):
		var a: Resource = load(ARSENAL)
		if a != null and a.has_method("get_weapon"):
			var w: Resource = a.call(&"get_weapon", id) as Resource
			if w != null:
				p.call(&"equip_weapon", w)
				return
	for v: Variant in (load(PICKUPS) as Resource).get("items") as Array:
		var it: Resource = v as Resource
		if it != null and str(it.get("id")) == id:
			p.call(&"equip_weapon", it)
			return
	print("D130 no item ", id)


func _until(cond: Callable, frames: int) -> void:
	for i: int in frames:
		if bool(cond.call()):
			return
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if _noshots:
		await get_tree().process_frame
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
