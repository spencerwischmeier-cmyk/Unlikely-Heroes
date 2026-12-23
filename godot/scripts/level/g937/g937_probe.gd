extends Node
## g937 (`--g937-shots=<prefix>`, dev; xvfb + gl_compatibility + --quality=pc --draw309-pc --shadow498-force --pop222-force --no-draw498):
## where a sun shadow stops short of the sun's own reach. A camera stands at SPOTS places along the story route, looking ahead, and
## each view is drawn as it is (<n>_a.png) and with every shadow's draw distance lifted (<n>_b.png): what differs was cut off.
## `--g937-spots=3,4,5` = only those (about 1.2 GB a view on llvmpipe: four a run). `--g937-own`: lifts only shadows whose prop is still drawn there (a prop that has gone may take its shadow).
const SPOTS := 12
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g937-shots="): return a.get_slice("=", 1)
	return ""

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _go.call_deferred()

func _go() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var own := OS.get_cmdline_user_args().has("--g937-own")
	var only: Array = []; var bad := OS.get_cmdline_user_args().has("--g937-control")
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g937-spots="): only = Array(a.get_slice("=", 1).split(",")).map(func(x): return int(x))
	RenderingServer.render_loop_enabled = false            # (llvmpipe: only the stills are drawn)
	if not await F.wait(self, 75.0): return
	var L := get_parent()
	var D := L.get_node_or_null("Draw506")
	if D: D.set_physics_process(false); D.set_process(false)       # (it copies the prop's own draw distance back)
	var path: Array[Vector3] = []
	for z in L.zones:
		if z.has("rect"):
			var r: Rect2 = z.rect
			var c := Vector3(r.get_center().x, float(z.get("y", 0.0)) + 3.2, r.get_center().y)
			if path.is_empty() or Vector2(c.x - path[-1].x, c.z - path[-1].z).length() > 4.0: path.append(c)
	var cast: Array = []                 # [shadow node, its limit, margin, its parent path, prop, the prop's limit]
	for g: GeometryInstance3D in L.find_children("*", "GeometryInstance3D", true, false):
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			if g.visibility_range_end > 0.0 or not g.visibility_parent.is_empty():
				var o := g.get_parent() as GeometryInstance3D
				cast.append([g, g.visibility_range_end, g.visibility_range_end_margin, g.visibility_parent, o, o.visibility_range_end if o else 0.0])
		elif g.visibility_range_end > 0.0 and g.visibility_range_begin <= 0.0 and (g is MeshInstance3D or g is MultiMeshInstance3D):
			var t := g.duplicate(0) as GeometryInstance3D
			for c in t.get_children(): c.free()
			t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; t.visibility_range_end = 0.0; t.visible = false
			t.transform = Transform3D.IDENTITY; g.add_child(t)
			cast.append([t, -1.0, 0.0, NodePath(), g, g.visibility_range_end])
	var short := 0
	for c in cast:
		if c[1] > 0.0 and c[4] and (c[5] <= 0.0 or c[1] + c[2] < c[5] - 0.5):
			short += 1
			print("[g937] shadow ends before its prop: %s, %.0f m of %.0f, box %s" % [c[4].get_path(), c[1], c[5], (c[4].global_transform * c[4].get_aabb()).size.snapped(Vector3.ONE * 0.1)])
	print("[g937] %d shadows with a limit, %d end before their prop; %d route points" % [cast.size(), short, path.size()])
	var cam := Camera3D.new(); add_child(cam); cam.fov = 70.0; cam.far = 700.0
	Game.player.visible = false
	for i in SPOTS:
		if not only.is_empty() and not i in only: continue
		var f := float(i) / SPOTS * (path.size() - 1); var k := int(f)
		var at := path[k].lerp(path[k + 1], f - k); var fwd := path[k + 1] - path[k]; fwd.y = 0.0
		cam.global_position = at; cam.look_at(at + fwd.normalized() * 10.0 + Vector3(0, -1.2, 0)); cam.make_current()
		if not await F.wait(self, 0.3): return
		for lift in [false, true]:
			for c in cast:
				if not is_instance_valid(c[0]): continue
				var up: bool = lift and (not own or c[5] <= 0.0 or at.distance_to((c[4].global_transform * c[4].get_aabb()).get_center()) < c[5])
				if c[1] < 0.0: c[0].visible = up
				else: c[0].visibility_range_end = 0.0 if up else (minf(c[1], 30.0) if bad else c[1]); c[0].visibility_parent = NodePath() if up else c[3]
			cam.make_current()
			for n in 3: RenderingServer.force_draw(false, 0.016)
			get_viewport().get_texture().get_image().save_png("%s%02d_%s.png" % [arg(), i, "b" if lift else "a"])
		print("[g937] still %d at %s toward %s" % [i, at.snapped(Vector3.ONE * 0.1), (at + fwd.normalized() * 10.0).snapped(Vector3.ONE * 0.1)])
	get_tree().quit()
