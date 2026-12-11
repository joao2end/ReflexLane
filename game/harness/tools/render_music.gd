extends SceneTree
## D-080 tool: offline render of the generated soundtrack (20 s: intensity 0.15, 0.5, 1.0,
## with enemy hits on the grid) to the WAV named by env RL_WAV_OUT, plus a level report
## (peak, clipped samples, RMS per segment). Never plays audio.
## Run: godot --headless --path game -s res://harness/tools/render_music.gd

var _done: bool = false


## Runs on the first frame, when the autoloads (Log, MusicDirector) are in the tree.
func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		_render(get_root().get_node(^"MusicDirector"))
	return true


func _render(d: Node) -> void:
	d.call(&"reset")
	var p: Resource = d.call(&"get_params")
	var rate: int = int(p.get("mix_rate"))
	var seconds: float = 20.0
	var total: int = int(seconds * rate)
	var data: PackedByteArray = PackedByteArray()
	var done: int = 0
	var peak: float = 0.0
	var clips: int = 0
	var seg_acc: Array[float] = [0.0, 0.0, 0.0]
	var seg_n: Array[int] = [0, 0, 0]
	var grid: float = 60.0 / float(p.get("bpm")) / float(p.get("attack_subdivision"))
	var next_hit: float = 1.0
	var hit_i: int = 0
	while done < total:
		var t: float = float(done) / rate
		var seg: int = 0 if t < 6.0 else (1 if t < 12.0 else 2)
		d.call(&"set_intensity", [0.15, 0.5, 1.0][seg])
		if t >= next_hit:
			d.call(&"enemy_hit", str(d.call(&"enemy_voice", hit_i % 2)), ceilf(t / grid) * grid)
			hit_i += 1
			next_hit += 0.9 + 0.35 * float(hit_i % 3)
		var n: int = mini(512, total - done)
		var buf: PackedVector2Array = d.call(&"render_block", n)
		for i: int in n:
			var v: Vector2 = buf[i]
			peak = maxf(peak, maxf(absf(v.x), absf(v.y)))
			if absf(v.x) >= 0.999 or absf(v.y) >= 0.999:
				clips += 1
			seg_acc[seg] += v.x * v.x + v.y * v.y
			seg_n[seg] += 2
			for c: float in [v.x, v.y]:
				var s: int = clampi(roundi(c * 32767.0), -32768, 32767)
				data.append(s & 0xff)
				data.append((s >> 8) & 0xff)
		done += n
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = rate
	wav.data = data
	var out: String = OS.get_environment("RL_WAV_OUT")
	print("save ", wav.save_to_wav(out), " -> ", out)
	print("peak %.3f (%.1f dBFS) clips %d" % [peak, linear_to_db(peak), clips])
	for s: int in 3:
		var r: float = sqrt(seg_acc[s] / maxf(seg_n[s], 1))
		print("segment %d rms %.4f (%.1f dBFS)" % [s, r, linear_to_db(r)])
