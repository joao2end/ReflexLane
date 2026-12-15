extends Node
## Measurement (not a test): cost of the spawn-point search of the Kiting at many heroine
## positions of the world (ms per call of _ring_spawns and _ring_point_near).

func _ready() -> void:
	var seeds: Array = [7, 11, 23]
	for sd: int in seeds:
		var mode: Node = (load("res://src/modes/kiting/kiting_mode.tscn") as PackedScene).instantiate()
		mode.call(&"scenario_setup", {"map_seed": sd, "enemies_passive": true, "submode": "survivor"})
		var t0: int = Time.get_ticks_usec()
		add_child(mode)
		var build_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		var map: TerrainMap = mode.call(&"get_terrain_map")
		var b: Rect2 = map.bounds
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 5
		var ring: Array = []
		var one: Array = []
		var n: int = 0
		while n < 60:
			var x: float = b.position.x + rng.randf() * b.size.x
			var z: float = b.position.y + rng.randf() * b.size.y
			if not map.is_walkable(x, z):
				continue
			n += 1
			var hero: Vector3 = Vector3(x, 0, z)
			var t: int = Time.get_ticks_usec()
			mode.call(&"_ring_spawns", 5, hero, rng)
			ring.append(float(Time.get_ticks_usec() - t) / 1000.0)
			t = Time.get_ticks_usec()
			mode.call(&"_ring_point_near", hero, rng.randf() * TAU, rng, 40)
			one.append(float(Time.get_ticks_usec() - t) / 1000.0)
		var near: Array = []
		var far: Array = []
		var calls: int = 0
		var pts: PackedVector3Array = PackedVector3Array()
		while near.size() < 300:
			var a: Vector3 = Vector3(b.position.x + rng.randf() * b.size.x, 0, b.position.y + rng.randf() * b.size.y)
			if not map.is_walkable(a.x, a.z):
				continue
			var ang: float = rng.randf() * TAU
			var c: Vector3 = a + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(5.0, 25.0)
			var t2: int = Time.get_ticks_usec()
			map.find_path(a, c, pts)
			near.append(float(Time.get_ticks_usec() - t2) / 1000.0)
			var d: Vector3 = Vector3(b.position.x + rng.randf() * b.size.x, 0, b.position.y + rng.randf() * b.size.y)
			t2 = Time.get_ticks_usec()
			map.find_path(a, d, pts)
			far.append(float(Time.get_ticks_usec() - t2) / 1000.0)
		near.sort()
		far.sort()
		print("PATH seed=%d click<=25m p50=%.2f p99=%.2f max=%.2f | anywhere p50=%.2f p99=%.2f max=%.2f" % [sd, near[150], near[297], near[299], far[150], far[297], far[299]])
		ring.sort()
		one.sort()
		print("SPAWN seed=%d build=%.0fms ring5 p50=%.1f p90=%.1f max=%.1f | one p50=%.1f p90=%.1f max=%.1f" % [
			sd, build_ms, ring[30], ring[54], ring[59], one[30], one[54], one[59]])
		mode.queue_free()
		await get_tree().process_frame
	get_tree().quit(0)
