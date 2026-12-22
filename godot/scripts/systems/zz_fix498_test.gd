extends Node
## fix498 dev test, prints "[fix498] PASS/FAIL ..." and quits:
##   `--fix498-test=sky`    with `--no-title --no-bots --no-cutscenes`: takes a mesh out of the level while sky208 lists it
##   `--fix498-test=title`  with `--fixed-fps 240` before `--` and `--title`: how evenly the title view moves from frame to frame
##   `--fix498-test=beat`   with `--fixed-fps 240` before `--` and `--no-title --no-bots --no-cutscenes`: a second beat's first frames
var bad := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 4000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix498-test="): call_deferred("_" + a.substr(14))

func _ok(what: String, ok: bool, more := "") -> void:
	if not ok: bad += 1
	print("[fix498] %s %s %s" % ["PASS" if ok else "FAIL", what, more])
func _done() -> void: print("[fix498] done, %d failed" % bad); get_tree().quit(1 if bad else 0)
## the camera as it is drawn (get_camera_transform gives the interpolated one outside physics)
func _seen(c: Camera3D) -> Vector3: return c.get_camera_transform().origin

func _sky() -> void:
	var S: Node = null; var t := 0.0
	while S == null and t < 30.0:
		await get_tree().process_frame; t += get_process_delta_time()
		for n in Game.main.find_children("*", "", true, false):
			if n.get_script() and (n.get_script() as Script).resource_path.ends_with("/sky208.gd"): S = n; break
	if S == null: _ok("sky208 is there", false); _done(); return
	while S._step != 1 and t < 60.0: await get_tree().process_frame; t += get_process_delta_time()
	var out: MeshInstance3D = null
	for i in range(S._ni, S._nodes.size()):
		var n = S._nodes[i]
		if n is int: n = instance_from_id(n)
		if n is MeshInstance3D and n.mesh != null and not (n.mesh is QuadMesh) and not (n.material_override is ShaderMaterial) and n.is_visible_in_tree() and not S._skipped(n): out = n; break
	_ok("a mesh still to be looked at was found", out != null)
	if out:
		out.get_parent().remove_child(out)
		t = 0.0
		while S._step == 1 and t < 20.0: await get_tree().process_frame; t += get_process_delta_time()
		_ok("sky208 gets past a mesh taken out of the level", S._step != 1, "%.1f s" % t)
		out.free()
	_done()

func _title() -> void:
	var m: Node = Game.main.get_node("Menus")
	var t := 0.0
	while (m.title_cam == null or t < 6.0) and t < 40.0: await get_tree().process_frame; t += get_process_delta_time()
	var last := Vector3.INF; var steps: Array = []
	for i in 288:
		await get_tree().process_frame
		var p := _seen(m.title_cam)
		if last != Vector3.INF: steps.append(p.distance_to(last))
		last = p
	var sum := 0.0
	for s in steps: sum += s
	var mean := sum / steps.size()
	print("[fix498] title camera, %d frames: mean step %.4f m, smallest %.4f, biggest %.4f" % [steps.size(), mean, steps.min(), steps.max()])
	_ok("the title view moves evenly", steps.max() < mean * 1.2 and steps.min() > mean * 0.8)
	_done()

func _beat() -> void:
	var sp: Node = null
	for n in Game.main.find_children("*", "", true, false):
		if n.get_script() and (n.get_script() as Script).resource_path.ends_with("/setpieces.gd"): sp = n; break
	await get_tree().create_timer(5.0).timeout
	var a := Game.player.global_position + Vector3(0, 6, 8)
	sp._beat(a, a + Vector3(0, 0, -5), a + Vector3(1, 0, 0), a + Vector3(0, 0, -5), 0.6)
	while not sp.beat.is_empty(): await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	await get_tree().physics_frame
	var b := a + Vector3(40, 0, 0)
	sp._beat(b, b + Vector3(0, 0, -5), b + Vector3(1, 0, 0), b + Vector3(0, 0, -5), 0.6)
	var far := 0.0; var n_off := 0
	for i in 20:
		await get_tree().process_frame
		var d := _seen(sp.beat_cam).distance_to(b)
		far = maxf(far, d)
		if d > 2.0: n_off += 1
	_ok("a second beat starts where it should", n_off == 0, "%d of 20 frames off, up to %.1f m" % [n_off, far])
	_done()
