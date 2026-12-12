extends RefCounted
## cam293: late file. Fight camera blocks from beta passes 43-44 (scripts/level/cam293/, `--no-cam293`);
## `--cam293-cases[=names]` / `--cam293-stills=<dir>` add the scripted case runner (cam293_cases.gd).
## (This name sorts after the area files but before the w_/x_/y_ late files, so the marks wait for the end of the build frame:
## after w_secrets puts up its hint signs, before the static batcher.)
static func build(L) -> void:
	_after_build.call_deferred(L)
	var args := " ".join(OS.get_cmdline_user_args())
	if args.contains("--cam293-cases") or args.contains("--cam293-stills") or args.contains("--cam293-case=") or args.contains("--cam293-sweep") or args.contains("--cam293-count") or args.contains("--cam293-live") or args.contains("--cam293-diff"):
		var p: Node = load("res://scripts/level/cam293/cam293_cases.gd").new(); p.name = "Cam293Cases"
		L.add_child(p)

static func _after_build(L) -> void:
	if not is_instance_valid(L): return
	var C := preload("res://scripts/level/cam293/cam293.gd")
	var n := C.register_signs(L)
	if OS.get_cmdline_user_args().has("--cam293-count"): print("[cam293] hint sign units %d" % n)
	if OS.get_cmdline_user_args().has("--cam293-count"):
		for u in C._signs:
			var bx := AABB(); var f := true
			for m in u.ms: var b: AABB = m.global_transform * m.get_aabb(); bx = b if f else bx.merge(b); f = false
			print("[cam293] sign %s box %s %s meshes %d text %s" % [u.root.name, bx.position.snapped(Vector3.ONE * 0.1), bx.size.snapped(Vector3.ONE * 0.1), u.ms.size(), (u.lb[0] as Label3D).text.left(24) if not u.lb.is_empty() else ""])
	if n > 0 and not preload("res://scripts/device.gd").phone():
		var s: Node = load("res://scripts/level/cam293/cam293_signs.gd").new(); s.name = "Cam293Signs"; L.add_child(s)
