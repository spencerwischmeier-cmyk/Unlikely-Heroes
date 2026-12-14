extends SceneTree
## ssfx372: tiny SSAO / MSAA sanity check (software Vulkan). Args: --ao (SSAO on) --msaa (2x) --nb (normal buffer view)
## --aob (SSAO buffer view). Saves /tmp/ss/min/<args>.png. On lavapipe --nb --msaa comes out flat: the MSAA resolve fails.
var n := 0
func _initialize() -> void:
	var on := OS.get_cmdline_user_args().has("--ao")
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.6, 0.7, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 1.0
	e.ssao_enabled = on; e.ssao_intensity = 4.0; e.ssao_radius = 2.0
	var we := WorldEnvironment.new(); we.environment = e; root.add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm; root.add_child(fl)
	var bx := MeshInstance3D.new(); bx.mesh = BoxMesh.new(); bx.position = Vector3(0, 0.5, 0); root.add_child(bx)
	if OS.get_cmdline_user_args().has("--msaa"): root.msaa_3d = Viewport.MSAA_2X
	if OS.get_cmdline_user_args().has("--nb"): root.debug_draw = Viewport.DEBUG_DRAW_NORMAL_BUFFER
	if OS.get_cmdline_user_args().has("--aob"): root.debug_draw = Viewport.DEBUG_DRAW_SSAO
	var c := Camera3D.new(); root.add_child(c); c.position = Vector3(2, 2, 3); c.look_at(Vector3(0, 0.3, 0)); c.current = true
	RenderingServer.frame_post_draw.connect(func():
		n += 1
		if n == 20:
			root.get_texture().get_image().save_png("/tmp/ss/min/%s.png" % "_".join(OS.get_cmdline_user_args()).replace("-", "")); quit())
