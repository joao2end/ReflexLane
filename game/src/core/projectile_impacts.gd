class_name ProjectileImpacts
extends Node3D
## D-073: fixed pool of ProjectileImpact flashes owned by a mode (or by HeroFx). All nodes
## are built up front; when every one is busy the one closest to its end is reused, so the
## node count never grows (D-002). World coordinates (top_level).

var _impacts: Array[ProjectileImpact] = []


func _init(count: int) -> void:
	name = "ProjectileImpacts"
	top_level = true
	for i: int in count:
		var n: ProjectileImpact = ProjectileImpact.new()
		n.name = "Impact%d" % i
		add_child(n)
		_impacts.append(n)


## Shows an impact of `style` at the ground point `at`.
func spawn(at: Vector3, style: int, size: float = 1.0) -> void:
	if _impacts.is_empty():
		return
	var best: ProjectileImpact = _impacts[0]
	for n: ProjectileImpact in _impacts:
		if not n.is_playing():
			best = n
			break
		if n.time_left() < best.time_left():
			best = n
	best.play(at, style, size)


func clear() -> void:
	for n: ProjectileImpact in _impacts:
		n.stop()
