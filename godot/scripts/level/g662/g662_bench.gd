extends Node
## Shows the places g662_cut.gd saved with the PC renderer, under the game's own sky, sun and grade: <n>_0 without, <n>_1 with g662.
##   xvfb-run godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 res://tools/g662_bench.tscn -- <dir> <place,place..>
const G := preload("res://scripts/level/g662/g662.gd")
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	preload("res://scripts/level/wind225/wind225.gd").ensure()
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.ssr_enabled = false; mn.env.ssil_enabled = false; get_viewport().msaa_3d = Viewport.MSAA_DISABLED; get_viewport().use_taa = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); add_child(c)
	var cam := Camera3D.new(); cam.fov = 60; add_child(cam); cam.make_current()
	var g := G.new(); add_child(g)
	for t in a[1].split(","):
		var w: Node3D = (ResourceLoader.load("%s/%s.scn" % [a[0], t], "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate(); add_child(w)
		cam.position = w.get_meta("cam"); cam.look_at(w.get_meta("at"))
		print("[g662-bench] ", t)
		for on in 2:
			g.show_all(on > 0)
			for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [a[0], t, on], 0.92)
		w.free()
	print("[g662-bench] all done"); get_tree().quit()
