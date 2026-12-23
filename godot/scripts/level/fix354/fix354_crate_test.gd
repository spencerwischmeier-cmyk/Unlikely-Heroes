extends Node
## fix354 test (`--fix354-crate-test`, with `--enemy-test=boss --et-bot`): 8 s into the Crane Bot fight every live magnet crate is put at the
## lens (one at a time, then all together, then at 2 to 3.5 m ahead where they fill the picture), and after 0.4 s it counts how many of each
## crate's meshes are still drawn (render layers on). 0 drawn = hidden. Prints "[fix354-crate]" lines and quits.
func _ready() -> void:
	_run.call_deferred()

func _drawn(n: Node) -> int:
	var k := 0
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null and (m as MeshInstance3D).layers != 0: k += 1
	return k

func _crates() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("magnet_crate"):
		if is_instance_valid(n) and not bool(n.get("dead")) and not bool(n.get("dropping")): out.append(n)
	return out

var still := ""                    # --fix354-crate-still=<prefix> (xvfb): a 1280x720 frame of the "all at the lens" case, the first one with a crate drawn (else frame 26)
func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	print("[fix354-crate] still ", path, " ", img.get_size())

func _run() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--fix354-crate-still="): still = a.substr(21)
	await get_tree().create_timer(8.0).timeout
	var cs := _crates()
	print("[fix354-crate] crates %d, meshes each %s" % [cs.size(), str(cs.map(func(c): return (c as Node).find_children("*", "MeshInstance3D", true, false).size()))])
	if cs.is_empty(): print("[fix354-crate] FAILED: no crate to test"); get_tree().quit(1); return
	var cam := get_viewport().get_camera_3d()
	var bad := 0; var lens := 0
	var cases: Array = [["one at the lens", 1, 0.9], ["all at the lens", 9, 1.1], ["one 2.4 m ahead", 1, 2.4], ["all 2.6-3.4 m ahead", 9, 2.6]]
	var nframes := 40
	if still != "": cases = [cases[1]]; nframes = 40       # a still run (xvfb is slow): just the all-at-the-lens case
	for case in cases:
		cs = _crates()
		var k: int = mini(case[1], cs.size())
		var seq := ""
		var drawn := 0
		var late := 0
		for f in nframes:                       # the crates are held at the lens as it moves (the bot runs about), 40 frames
			cam = get_viewport().get_camera_3d()
			for i in k:
				var fwd := -cam.global_transform.basis.z
				var r := cam.global_transform.basis.x
				var c: Vector3 = cam.global_position + fwd * (float(case[2]) + 0.25 * i) + r * (0.5 * i - 1.0 if k > 1 else 0.0)
				(cs[i] as Node3D).global_position = Vector3(c.x, maxf(c.y - 0.8, 0.0), c.z)
			await get_tree().process_frame
			drawn = 0
			for i in k:
				if is_instance_valid(cs[i]): drawn += _drawn(cs[i])
			seq += "1" if drawn > 0 else "0"
			if still != "" and case[0] == "all at the lens" and ((f >= 4 and drawn > 0 and not FileAccess.file_exists(still + ".png")) or (f == 12 and not FileAccess.file_exists(still + ".png"))):
				_grab(still + ".png")
			if f >= 4 and drawn > 0: late += 1
		print("[fix354-crate]   drawn per frame: ", seq)
		print("[fix354-crate] %s: %d crate(s), drawn in %d of the last %d frames %s" % [case[0], k, late, nframes - 4, "(FILLS THE LENS)" if late > 0 else "(hidden)"])
		if late > 0: bad += 1; lens += int(String(case[0]).ends_with("at the lens"))
		await get_tree().create_timer(1.2).timeout
	print("[fix354-crate] RESULT cases with a crate still drawn: %d of %d" % [bad, cases.size()])
	# t859: a verdict. Right at the lens a crate has to go; the two cases further out are only measured
	print("[fix354-crate] %s" % ("ALL PASS: no crate at the lens is drawn" if lens == 0 else "FAILED: drawn in %d of the cases at the lens" % lens))
	get_tree().quit(0 if lens == 0 else 1)
