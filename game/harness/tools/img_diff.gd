extends SceneTree
## Visual regression: compares two PNGs.
## godot --headless -s res://harness/tools/img_diff.gd -- <actual.png> <golden.png> <diff_out.png> [max_changed_pct] [pixel_threshold]
## Exit 0 = within tolerance, 1 = regression, 2 = usage/load error.


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		printerr("usage: -- actual.png golden.png diff.png [max_changed_pct=0.5] [pixel_threshold=0.08]")
		quit(2)
		return
	var max_pct: float = args[3].to_float() if args.size() > 3 else 0.5
	var px_thr: float = args[4].to_float() if args.size() > 4 else 0.08
	var a: Image = Image.load_from_file(args[0])
	var g: Image = Image.load_from_file(args[1])
	if a == null or g == null:
		printerr("img_diff: cannot load images")
		quit(2)
		return
	if a.get_size() != g.get_size():
		printerr("img_diff: size mismatch %s vs %s" % [a.get_size(), g.get_size()])
		quit(1)
		return
	a.convert(Image.FORMAT_RGB8)
	g.convert(Image.FORMAT_RGB8)
	var w: int = a.get_width()
	var h: int = a.get_height()
	var diff: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	var changed: int = 0
	for y: int in h:
		for x: int in w:
			var ca: Color = a.get_pixel(x, y)
			var cg: Color = g.get_pixel(x, y)
			var d: float = maxf(absf(ca.r - cg.r), maxf(absf(ca.g - cg.g), absf(ca.b - cg.b)))
			if d > px_thr:
				changed += 1
				diff.set_pixel(x, y, Color(1, 0, 1))
			else:
				diff.set_pixel(x, y, cg.darkened(0.7))
	diff.save_png(args[2])
	var pct: float = 100.0 * float(changed) / float(w * h)
	print("img_diff: changed=%.3f%% (limit %.3f%%) diff=%s" % [pct, max_pct, args[2]])
	quit(0 if pct <= max_pct else 1)
