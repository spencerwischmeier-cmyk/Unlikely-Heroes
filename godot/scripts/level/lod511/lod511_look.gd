extends Node
## lod511 picture check (dev only, xvfb): `--lod511-look=dir`. Only the props with far versions are drawn, lamps off, game paused; the same
## views are taken with every prop in full (lod_bias up) and at the player's detail setting. Views are taken at each story place.
## `--lod511-what=sph` looks at sph557's spheres instead, `cap` at cap584's capsules and rings, `--lod511-what=batch` at lod556's merged pieces.
const A := preload("res://scripts/level/lod511/lod511.gd")
var dir := ""
var what := ""
var only: Array = []   # `--lod511-spots=0,5`: just these places (to split the check over two runs)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lod511-look="): dir = a.get_slice("=", 1)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lod511-spots="): only = Array(a.get_slice("=", 1).split(",")).map(func(v): return int(v))
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lod511-what="): what = a.get_slice("=", 1)
	var vp := get_viewport(); vp.disable_3d = true
	await get_tree().create_timer(28.0 if what == "" else 40.0).timeout
	print("[lod511-look] %s" % str(A.stats))
	var gs: Array = []
	for g in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null)
		if m and (A.made.has(m.get_instance_id()) if what == "" else (m is SphereMesh if what == "sph" else (m is CapsuleMesh or m is TorusMesh) if what == "cap" else String(g.name).begins_with("Batch"))): gs.append(g)
		elif not g is Light3D: g.layers = 0
		elif not g is DirectionalLight3D: g.visible = false
	get_tree().paused = true
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	var cam := Camera3D.new(); add_child(cam); cam.fov = 75.0; cam.far = 4000.0; cam.make_current()
	vp.use_taa = false; vp.disable_3d = false
	print("[lod511-look] %d props, detail setting %.1f px" % [gs.size(), vp.mesh_lod_threshold])
	var spots: Array = [Game.player.global_position]
	for z in Game.story.zones: if z.has("rect"): var c: Vector2 = (z.rect as Rect2).get_center(); spots.append(Vector3(c.x, float(z.get("y", 0.0)), c.y))
	var n := 0
	for i in spots.size():
		if not only.is_empty() and not only.has(i): continue
		for yaw in [40.0, 220.0]:
			cam.global_position = spots[i] + Vector3(0, 2.6, 0); cam.rotation = Vector3(-0.08, deg_to_rad(yaw), 0)
			var im: Array = []
			for bias in [128.0, 1.0]:
				for g in gs: if is_instance_valid(g): g.lod_bias = bias
				for k in 3: await RenderingServer.frame_post_draw
				var p := vp.get_texture().get_image(); p.convert(Image.FORMAT_RGB8); im.append(p)
			var x: PackedByteArray = im[0].get_data(); var y: PackedByteArray = im[1].get_data(); var d8 := 0; var d40 := 0
			for q in range(0, x.size(), 3):
				var d := maxi(absi(x[q] - y[q]), maxi(absi(x[q + 1] - y[q + 1]), absi(x[q + 2] - y[q + 2])))
				d8 += int(d > 8); d40 += int(d > 40)
			print("[lod511-look] spot %d %s yaw %3.0f: %.3f%% of pixels differ by more than 8, %.3f%% by more than 40" % [i, spots[i].round(), yaw, 300.0 * d8 / x.size(), 300.0 * d40 / x.size()])
			im[0].save_png("%s/s%02d_%d_full.png" % [dir, i, int(yaw)]); im[1].save_png("%s/s%02d_%d_set.png" % [dir, i, int(yaw)]); n += 1
	get_tree().quit()
