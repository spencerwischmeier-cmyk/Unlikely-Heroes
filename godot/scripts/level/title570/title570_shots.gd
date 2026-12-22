extends Node
## `--title570-shots=<dir>` (xvfb, --no-capture --quality=pc --draw309-pc): the title screen once the camera has settled, then a second
## picture of the overlay alone over plain grey, where hard edges and bands show.
var dir := ""

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	RenderingServer.render_loop_enabled = false
	var U: Node = null
	while U == null or U.title_t0 < 0.0 or U._rt() - U.title_t0 < 9.0:
		await get_tree().process_frame
		for n in Game.main.get_children(): if "title_t0" in n: U = n
	U.set_process(false); U.title_t0 = U._rt() - 9.0; U.menus.cam_t = 9.0
	for shot in ["title", "overlay"]:
		if shot == "overlay":
			var g := ColorRect.new(); g.color = Color(0.45, 0.5, 0.55); g.set_anchors_preset(Control.PRESET_FULL_RECT); U.menus.title_root.add_child(g); U.menus.title_root.move_child(g, 0)
			for c in U.menus.title_root.get_children(): c.visible = c == g or c == U.fx or c is TextureRect
		U.title_t0 = U._rt() - 9.0; U.fx.queue_redraw()
		RenderingServer.render_loop_enabled = true
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, shot]); print("[title570-shots] ", shot)
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
