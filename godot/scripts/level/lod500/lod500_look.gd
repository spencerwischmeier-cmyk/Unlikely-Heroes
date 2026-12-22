extends Node
## lod500 picture check (dev only, xvfb): `--lod500-look[=dir]`. Once the patches are in, only those groups are drawn and
## the same views are taken with the first groups and with the patches: at full detail (must differ no more than two takes of the same thing) and
## with the player's detail setting. The game is paused, so nothing else changes.
const VIEWS := [Vector3(0, 6, 0), Vector3(-20, 9, 30), Vector3(0, 60, 0), Vector3(60, 4, -20)]
var dir := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lod500-look="): dir = a.get_slice("=", 1)
	var P: Node = get_parent().get_node("Lod500")
	var vp := get_viewport(); vp.disable_3d = true
	while not P.done: await get_tree().process_frame
	await _cam254()
	if OS.get_cmdline_user_args().has("--lod500-look=cam"): get_tree().quit(); return
	var gs: Array = []; var keep := {}
	for g in Game.level.find_children("*", "MultiMeshInstance3D", true, false):
		if g.multimesh and g.multimesh.visible_instance_count == 0 and g.get_child_count() > 0 and String(g.get_child(0).name).begins_with("Patch"):
			gs.append(g); keep[g] = 1
			for c in g.get_children(): keep[c] = 1
	for g in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		if not keep.has(g) and not g is Light3D: g.layers = 0
	# (the compat renderer gives each object 8 lamps at most, so patches would get other ones; Forward+ has no such limit)
	for l in get_tree().root.find_children("*", "Light3D", true, false): if not l is DirectionalLight3D: l.visible = false
	get_tree().paused = true
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	var cam := Camera3D.new(); add_child(cam); cam.fov = 75.0; cam.far = 4000.0; cam.make_current()
	vp.use_taa = false; vp.disable_3d = false; vp.scaling_3d_scale = 1.0
	var thr := vp.mesh_lod_threshold
	print("[lod500-look] %d groups, detail setting %.1f px, picture %s" % [gs.size(), thr, vp.get_visible_rect().size])
	var spots: Array = VIEWS.map(func(v): return v + Game.player.global_position)
	var bad := 0
	for i in spots.size():
		for yaw in [20.0, 200.0]:
			cam.global_position = spots[i]; cam.rotation = Vector3(-0.35 if i == 2 else -0.08, deg_to_rad(yaw), 0)
			var im := {}
			for full in [true, false]:
				vp.mesh_lod_threshold = 0.0 if full else thr
				for on in (["again", false, true] if full else [false, true]):
					for g in gs:
						g.multimesh.visible_instance_count = 0 if on is bool and on else -1
						for c in g.get_children(): c.visible = on is bool and on
					for k in 3: await RenderingServer.frame_post_draw
					im[[full, on]] = vp.get_texture().get_image()
					if dir != "": im[[full, on]].save_png("%s/v%d_%d_%s_%s.png" % [dir, i, int(yaw), "full" if full else "set", str(on)])
			var z := _diff(im[[true, "again"]], im[[true, false]]); var a := _diff(im[[true, false]], im[[true, true]]); var b := _diff(im[[false, false]], im[[false, true]])
			bad += maxi(0, a[1] - 2 * z[1] - 20)      # (shader clocks and shadows flicker a little between any two takes)
			print("[lod500-look] view %d yaw %3.0f: the same twice %d (%d); full detail %d pixels differ (%d by more than 8, most %d of 255); at the setting %d (%.3f%%) by more than 8, most %d" % [i, yaw, z[0], z[1], a[0], a[1], a[2], b[1], 100.0 * b[1] / a[3], b[2]])
	print("[lod500-look] %s" % ("ALL PASS" if bad == 0 else "FAILED: %d pixels at full detail" % bad))
	get_tree().quit()

func _diff(a: Image, b: Image) -> Array:
	a.convert(Image.FORMAT_RGB8); b.convert(Image.FORMAT_RGB8)
	var x := a.get_data(); var y := b.get_data(); var n := 0; var n8 := 0; var w := 0
	for i in range(0, x.size(), 3):
		var d := maxi(absi(x[i] - y[i]), maxi(absi(x[i + 1] - y[i + 1]), absi(x[i + 2] - y[i + 2])))
		n += int(d > 0); n8 += int(d > 8); w = maxi(w, d)
	return [n, n8, w, x.size() / 3]

## a piece the camera hides (cam254) must shrink in its patch, and come back (written transforms can be read a tick later)
func _cam254() -> void:
	var c := Game.level.find_child("Cam254", true, false)
	if c == null: return
	var list: Array = c.handles.filter(func(e): return is_instance_valid(e.h) and not e.hid and not e.inst.is_empty())
	var was: Array = list.map(func(e): return e.inst.map(func(it): return it[0].get_instance_transform(it[1])))
	c.set_process(false)
	for e in list: e.h.visible = false
	c._mirror(null)
	for i in 6: await get_tree().physics_frame
	var small: Array = list.map(func(e): return e.inst.all(func(it): return it[0].get_instance_transform(it[1]).basis.x.length() < 0.001))
	for e in list: e.h.visible = true
	c._mirror(null)
	for i in 6: await get_tree().physics_frame
	c.set_process(true)
	var ok := 0
	for k in list.size():
		var back := true
		for i in list[k].inst.size():
			var it: Array = list[k].inst[i]
			back = back and it[0].get_instance_transform(it[1]).is_equal_approx(was[k][i]) and it[0].visible_instance_count != 0
		ok += int(small[k] and back)
	print("[lod500-look] cam254: %d of %d pieces hide and come back" % [ok, list.size()])
