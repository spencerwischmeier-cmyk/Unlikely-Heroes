extends Node
## zone585 picture check (dev only, xvfb): `--zone585-look=dir`. Only the groups it took are drawn, lamps off, game paused; each view is
## saved whole (as before) and in patches. Views at the story places, and around the distance where the first groups end.
var dir := ""
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--zone585-look="): dir = a.get_slice("=", 1)
	var vp := get_viewport(); vp.disable_3d = true      # (nothing to see while it builds)
	await get_tree().process_frame
	var z := get_parent().get_node("Zone585")
	while not z.done: await get_tree().create_timer(1.0).timeout
	var gs: Array = []; var keep := {}
	for s in Game.level.find_children("Past*", "MultiMeshInstance3D", true, false):
		var g := s.get_parent() as MultiMeshInstance3D; gs.append(g); keep[g] = true
		for c in g.get_children(): keep[c] = true
	for g in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		if g is DirectionalLight3D or keep.has(g): continue
		if g is Light3D: g.visible = false
		else: g.layers = 0
	get_tree().paused = true
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	var cam := Camera3D.new(); add_child(cam); cam.fov = 75.0; cam.far = 4000.0; cam.make_current()
	vp.use_taa = false; vp.disable_3d = false
	var views: Array = []
	var spots: Array = [Game.player.global_position]
	for q in Game.story.zones: if q.has("rect"): var c: Vector2 = (q.rect as Rect2).get_center(); spots.append(Vector3(c.x, float(q.get("y", 0.0)), c.y))
	for p in spots: for yaw in [40.0, 160.0, 280.0]: views.append([p + Vector3(0, 2.6, 0), Vector3(-0.08, deg_to_rad(yaw), 0)])
	for i in [0, gs.size() / 2, gs.size() - 1]:        # walking out of a group's range and back in
		var g: MultiMeshInstance3D = gs[i]; var mid := (g.global_transform * g.get_node("Past").custom_aabb as AABB).get_center()
		for d in [-20.0, -4.0, 4.0, 20.0, 4.0, -4.0, -20.0]: views.append([mid + Vector3(g.visibility_range_end + d, 6, 0), Vector3(-0.05, PI * 0.5, 0)])
	print("[zone585-look] %d groups, %d views" % [gs.size(), views.size()])
	for i in views.size():
		cam.global_position = views[i][0]; cam.rotation = views[i][1]
		for whole in [true, false]:
			for g in gs:
				g.multimesh.visible_instance_count = -1 if whole else 0
				for c in g.get_children(): if c.name != "Past": c.layers = 0 if whole else g.layers
			for k in 3: await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("%s/v%02d_%s.png" % [dir, i, "whole" if whole else "patch"])
	print("[zone585-look] saved"); get_tree().quit()
