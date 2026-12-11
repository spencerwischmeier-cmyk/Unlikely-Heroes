extends Node
## Debug: `-- --sign-tour=<dir> [--sign-filter=text] [--sign-max=N] [--sign-skip=N]` (run with a window,
## e.g. the compat renderer under xvfb) puts a camera square in front of each sign in turn and saves
## <dir>/sNNN.png plus <dir>/index.txt (number, text). Two-sided copies of the same sign are visited once.
## Used for the sign look pass's before/after sheets.

var dir := ""
var signs: Array = []
var i := -1
var wait := 0
var cam: Camera3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var filt := ""
	var mx := 9999
	var skip := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sign-tour="): dir = a.substr(12)
		elif a.begins_with("--sign-filter="): filt = a.substr(14).to_upper()
		elif a.begins_with("--sign-max="): mx = int(a.substr(11))
		elif a.begins_with("--sign-skip="): skip = int(a.substr(12))
	DirAccess.make_dir_recursive_absolute(dir)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var seen: Array = []
	for l: Label3D in get_tree().current_scene.find_children("*", "Label3D", true, false):
		if not l.is_visible_in_tree() or l.text.strip_edges() == "": continue
		if l.has_meta("sign_skip"): continue
		if filt != "":
			var hit := false
			for part in filt.split("|"):
				if part != "" and l.text.to_upper().contains(part): hit = true
			if not hit: continue
		var dup := false
		for s: Label3D in seen:
			if s.text == l.text and s.global_position.distance_to(l.global_position) < 1.5: dup = true; break
		if dup: continue
		seen.append(l)
	signs = seen.slice(skip, skip + mx)
	print("[sign-tour] %d signs" % signs.size())
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.05; get_tree().current_scene.add_child(cam); cam.current = true
	for c in get_tree().current_scene.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var f := FileAccess.open(dir + "/index.txt", FileAccess.WRITE)
	for k in signs.size(): f.store_line("%03d\t%s" % [k, (signs[k] as Label3D).text.replace("\n", " / ")])
	f.close()
	_next()

func _next() -> void:
	i += 1
	if i >= signs.size():
		print("[sign-tour] done"); get_tree().quit(); return
	var l: Label3D = signs[i]
	var ab := l.get_aabb()
	var sc := l.global_basis.get_scale()
	var span := maxf(ab.size.x * sc.x, ab.size.y * sc.y)
	var centre := l.global_transform * ab.get_center()
	var n := l.global_basis.z.normalized()
	var dist := clampf(span * 1.15 + 0.8, 1.6, 30.0)
	var pos := centre + n * dist
	if absf(n.dot(Vector3.UP)) > 0.8:
		# floor lettering: look down at it from the side it reads from
		var up_read := -l.global_basis.y.normalized()
		pos = centre + Vector3.UP * dist * 0.7 + up_read * dist * 0.7
	else:
		pos += Vector3.UP * dist * 0.08
	cam.global_position = pos
	var upv := Vector3.UP if absf((centre - pos).normalized().dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	cam.look_at(centre, upv)
	wait = 4

func _process(_dt: float) -> void:
	if wait <= 0: return
	wait -= 1
	if wait == 0:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2)
		img.save_png("%s/s%03d.png" % [dir, i])
		_next()
