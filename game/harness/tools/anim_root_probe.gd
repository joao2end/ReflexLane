extends SceneTree
## Harness (nao e teste): mede o deslocamento do osso raiz/quadril em cada clipe da heroina
## (root motion embutido no clipe). Uso:
##   godot --headless --path game -s res://harness/tools/anim_root_probe.gd

func _init() -> void:
	var scene: PackedScene = load("res://assets/models/heroina.glb")
	var root: Node3D = scene.instantiate()
	get_root().add_child(root)
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	print("skeleton path: ", root.get_path_to(sk), " bones=", sk.get_bone_count(), " root bone0=", sk.get_bone_name(0), " parent0=", sk.get_bone_parent(0))
	for b: int in mini(sk.get_bone_count(), 4):
		print("bone ", b, " ", sk.get_bone_name(b), " rest=", sk.get_bone_rest(b).origin)
	for anim_name: StringName in ap.get_animation_list():
		var a: Animation = ap.get_animation(anim_name)
		var pos_tracks: PackedStringArray = []
		for t: int in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				pos_tracks.append(str(a.track_get_path(t)))
		var line: String = "%s len=%.3f pos_tracks=%d %s" % [anim_name, a.length, pos_tracks.size(), ",".join(pos_tracks.slice(0, 4))]
		print(line)
		for t: int in a.get_track_count():
			if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
				continue
			var n: int = a.track_get_key_count(t)
			var lo: Vector3 = Vector3.INF
			var hi: Vector3 = -Vector3.INF
			var samples: PackedStringArray = []
			for k: int in n:
				var v: Vector3 = a.track_get_key_value(t, k)
				lo = lo.min(v)
				hi = hi.max(v)
			var steps: int = 8
			for i: int in steps + 1:
				var tt: float = a.length * float(i) / float(steps)
				var v2: Vector3 = a.position_track_interpolate(t, tt)
				samples.append("t%.2f:(%.2f,%.2f,%.2f)" % [tt, v2.x, v2.y, v2.z])
			print("   ", a.track_get_path(t), " keys=", n, " range y=[%.3f,%.3f] z=[%.3f,%.3f] x=[%.3f,%.3f]" % [lo.y, hi.y, lo.z, hi.z, lo.x, hi.x])
			print("      ", " ".join(samples))
	quit()
