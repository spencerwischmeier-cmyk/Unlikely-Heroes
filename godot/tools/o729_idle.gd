extends SceneTree
## o729: leaves the game on its title and logs, once a game minute, what could grow (memory, objects, nodes, tweens, draws,
## video memory, ms per frame). `godot --path . --fixed-fps 60 -s res://tools/o729_idle.gd -- --title --idle=<min> [--idle-3d=0]`
var t := 0.0; var next := 0.0; var mins := 30.0; var f := 0; var wall := 0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--idle="): mins = float(a.substr(7))
		if a == "--idle-3d=0": root.disable_3d = true
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")); wall = Time.get_ticks_msec()
func _process(dt: float) -> bool:
	t += dt; f += 1
	if t < next: return false
	next += 60.0
	var M := func(i): return Performance.get_monitor(i)
	var rss := ""; for l in FileAccess.get_file_as_string("/proc/self/status").split("\n"): if l.begins_with("VmRSS"): rss = l.get_slice(":", 1).strip_edges()
	var vp := root.get_viewport_rid()
	print("[idle] min %.0f frames %d ms/frame %.1f | static %.2f MB rss %s | obj %d res %d nodes %d orph %d tweens %d | draws %d prims %d vmem %.1f tex %.1f buf %.1f | proc %.2f ms phys %.2f ms | canvas %d paused %s fps %d" % [t / 60.0, f, float(Time.get_ticks_msec() - wall) / maxf(1, f), M.call(Performance.MEMORY_STATIC) / 1048576.0, rss,
		M.call(Performance.OBJECT_COUNT), M.call(Performance.OBJECT_RESOURCE_COUNT), M.call(Performance.OBJECT_NODE_COUNT), M.call(Performance.OBJECT_ORPHAN_NODE_COUNT), get_processed_tweens().size(),
		M.call(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), M.call(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), M.call(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, M.call(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, M.call(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		M.call(Performance.TIME_PROCESS) * 1000.0, M.call(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), paused, Engine.max_fps])
	f = 0; wall = Time.get_ticks_msec()
	if t >= mins * 60.0: quit(); return true
	return false
