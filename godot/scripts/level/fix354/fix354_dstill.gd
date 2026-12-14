extends Node
## fix354 stills for the report (`--fix354-dstill=<prefix>`, xvfb, in a real fight with `--fix354-prebuild --fix354-pc`): saves a 1280x720 frame of the game
## camera the moment Dodger's 0.3 m body is inside a cell of fly339's map (up to 3, 3 s apart), and with `--fix354-near=x,y,z` up to 3 more while he is
## within 2.5 m of that point (the "after" frame at the same place). Light: no triangle copy of the level.
const F := preload("res://scripts/level/fly339/fly339.gd")
var prefix := ""
var near := Vector3.INF
var n_in := 0
var n_near := 0
var last := -10.0
var t := 0.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix354-dstill="): prefix = a.substr(16)
		if a.begins_with("--fix354-near="):
			var f := a.substr(14).split_floats(","); near = Vector3(f[0], f[1], f[2])
func _process(dt: float) -> void:
	t += dt
	var m = F.me
	if m == null or not m.built or t - last < 3.0: return
	var d = Game.main.get_node_or_null("Dodger") if Game.main else null
	var dr = d.get("drone") if d != null else null
	if dr == null or not (dr as Node3D).is_visible_in_tree(): return
	var p: Vector3 = (dr as Node3D).global_position
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(p): return
	var tag := ""
	if n_in < 3 and m.blocked_at(p, 0.3): n_in += 1; tag = "enter_%d" % n_in
	elif near != Vector3.INF and n_near < 3 and p.distance_to(near) < 2.5: n_near += 1; tag = "near_%d" % n_near
	if tag == "": return
	last = t
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := "%s_%s.png" % [prefix, tag]
	img.save_png(path)
	print("[fix354-dstill] ", path, " Dodger ", p.snapped(Vector3.ONE * 0.1), " in map ", m.blocked_at(p, 0.3))
