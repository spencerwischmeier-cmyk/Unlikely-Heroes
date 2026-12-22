extends Node
## o628 view (dev): `--o628-view=<file prefix>`: once the grouping is done, stops the game and draws a few set views, for on/off pairs:
## a still, draw calls, triangles and time per frame of each. xvfb line in o628_census.gd, with `--resolution 640x360`.
const V := [["plaza", Vector3(0, 2.8, 40), 0.0], ["plaza_back", Vector3(0, 2.8, 40), PI], ["docks", Vector3(39, 2.8, 24), -PI / 2], ["terrace", Vector3(-32, 2.8, 40), PI / 2],
	["gardens", Vector3(-23, 11.5, -36), PI / 2], ["yard", Vector3(0, 2.8, -62), 0.0]]
const FRAMES := 3
var out := ""
var t := 0.0
var cam: Camera3D
var i := -1
var f := 0
var t0 := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 5000
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o628-view="): out = a.get_slice("=", 1)

func _process(dt: float) -> void:
	var vp := get_viewport()
	if i < 0:
		t += dt; vp.disable_3d = true
		if t < 60.0: return
		for n in ["Draw498", "Draw506"]:
			var d := Game.level.get_node_or_null(n)
			if d and d._state != 3 and t < 300.0: return
		get_tree().paused = true
		cam = Camera3D.new(); add_child(cam); cam.fov = 70; cam.far = vp.get_camera_3d().far
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
		vp.disable_3d = false
		i = 0; f = 0
	if i >= V.size(): return
	if f == 0: cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, V[i][2], 0)), V[i][1]); cam.make_current()
	if f == 3: t0 = Time.get_ticks_usec()
	if f == 3 + FRAMES:
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
		print("[o628] VIEW %s: %.0f ms a frame, draw calls %d, triangles %d k" % [V[i][0], ms, vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
		vp.get_texture().get_image().save_png("%s_%s.png" % [out, V[i][0]])
		i += 1; f = -1
		if i >= V.size(): get_tree().quit()
	f += 1
