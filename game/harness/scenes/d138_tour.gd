extends Node
## Visual check of D-138 in the real Kiting mode (run hidden, D-022/D-128): one match per
## formation, the heroine invulnerable, the formations in motion. Saves the cerco closing in, the
## barrier with the ranged rank behind the melee line, the wedge tip charging (glow) and in the
## middle of its dash, and an escort channeling the ground circle around the boss.
## PNGs go to user arg --out=<dir> (default out/shots).
##   .\scripts\shot.ps1 -Name d138 -Scene res://harness/scenes/d138_tour.tscn -Frames 6000

const PROGRESS_FILE: String = "user://preview_progresso.json"

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	ProgressStore.set_default_path(PROGRESS_FILE)
	_run.call_deferred()


func _start(cfg: Dictionary) -> Node:
	if _mode != null:
		_mode.queue_free()
		await _frames(2)
	var full: Dictionary = {"pickups": false, "day_night_start": 30.0, "map_seed": 1001}
	full.merge(cfg, true)
	_mode = Flow.build_mode("kiting", "medio", full)
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	await _frames(5)
	(_mode.call(&"get_player") as Node).call(&"grant_invulnerability", 1.0e6)
	return _mode


func _run() -> void:
	# 1) Cerco: the ring closes in, slow and in step, the gap stays open.
	await _start({"formation": "cerco", "submode": "melee", "phase": 5})
	await _seconds(2.4)
	await _shot("d138_cerco_fechando")
	# 2) Barreira: guards up in a line, the ranged rank behind them.
	await _start({"formation": "barreira", "submode": "misto", "phase": 5})
	await _seconds(4.5)
	await _shot("d138_barreira_ranged_atras")
	# 3) Cunha: the tip crouches and charges (growing glow), then dashes.
	await _start({"formation": "cunha", "submode": "melee", "phase": 4})
	var tip: Node3D = _role("ponta")
	if tip != null:
		await _until(func() -> bool: return str(tip.get("formation_state")) == "charge" \
				and float(tip.call(&"get_telegraph_progress")) > 0.7, 60 * 25)
		await _shot("d138_cunha_carga_brilho")
		await _until(func() -> bool: return str(tip.get("formation_state")) == "dash", 60 * 5)
		await _physics(3)
		await _shot("d138_cunha_investida")
	# 4) Escolta: the boss comes with its guards; one channels the circle where she stands.
	await _start({"submode": "misto", "phase": 1})
	for e: Variant in (_mode.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _physics(3)
	var guard: Node3D = _role("escolta")
	if guard != null:
		var p: Node3D = _mode.call(&"get_player") as Node3D
		var to_g: Vector3 = guard.global_position - p.global_position
		to_g.y = 0.0
		p.call(&"reset_to", guard.global_position - to_g.normalized() * 3.0)
		p.call(&"grant_invulnerability", 1.0e6)
		await _until(func() -> bool:
			for e: Variant in _mode.call(&"get_enemies"):
				if str((e as Object).get("formation_state")) == "channel" \
						and float((e as Object).call(&"get_telegraph_progress")) > 0.6:
					return true
			return false, 60 * 10)
		await _shot("d138_escolta_circulo")
	print("TOUR done")
	get_tree().quit()


func _role(role: String) -> Node3D:
	for e: Variant in _mode.call(&"get_enemies"):
		if str((e as Object).get("formation_role")) == role:
			return e as Node3D
	return null


func _until(cond: Callable, frames: int) -> void:
	for i: int in frames:
		if bool(cond.call()):
			return
		await get_tree().physics_frame


func _seconds(s: float) -> void:
	await _physics(int(s * float(Engine.physics_ticks_per_second)))


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
