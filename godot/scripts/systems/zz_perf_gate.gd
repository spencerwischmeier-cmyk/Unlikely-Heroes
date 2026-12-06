extends Node
## perf51 phone performance gate probe: `-- --perf-gate` (use with --at=<spot> --quality=phone --no-title
## --no-cutscenes, gl_compatibility under xvfb). Waits for the static batcher, lets the view settle, then
## points the camera at 8 headings and prints ONE machine-readable line and quits:
##   [gate] draws_avg=.. draws_max=.. objs_avg=.. prims_k=.. nodes=.. vis_inst=.. mm_inst=.. lights=..
## draws/objs/prims are the renderer's own frame counters averaged over frames 3-12 per heading; nodes is the
## whole scene tree; vis_inst counts visible mesh/multimesh nodes within 120 m of Vesk (what the culler walks)
## and mm_inst the multimesh instances among them. tools/perf_gate.sh runs it per area and checks perf_budget.txt.
## `--perf-gate-wait=<s>` settle time (default 20). Debug only: does nothing without --perf-gate.

func _ready() -> void:
	var on := false
	var wait := 20.0
	for a in OS.get_cmdline_user_args():
		if a == "--perf-gate": on = true
		elif a.begins_with("--perf-gate-wait="): wait = float(a.substr(17))
	if not on: return
	_run(wait)

func _vis(n: Node3D) -> bool:
	while n:
		if not n.visible: return false
		n = n.get_parent() as Node3D
	return true

func _run(wait: float) -> void:
	await get_tree().create_timer(3.0).timeout
	for n in get_parent().get_children():
		if n.get_script() and String(n.get_script().resource_path).ends_with("zzz_batcher.gd"):
			var w := 0.0
			while not n.done and w < 120.0:
				await get_tree().create_timer(0.25).timeout; w += 0.25
	await get_tree().create_timer(wait).timeout
	var vp := get_viewport().get_viewport_rid()
	var draws := []
	var objs := 0.0
	var prims := 0.0
	for k in 8:
		if Game.cam: Game.cam.yaw = PI + k * PI / 4.0
		var d := 0.0
		var cnt := 0
		for f in 12:
			await get_tree().process_frame
			if f >= 3:
				d += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				objs += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
				prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
				cnt += 1
		draws.append(d / cnt)
	var sum := 0.0
	for d in draws: sum += d
	var cam: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	var vis := 0
	var mm := 0
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D) or not _vis(g): continue
		if (g as Node3D).global_position.distance_to(cam) > 120.0: continue
		vis += 1
		if g is MultiMeshInstance3D and g.multimesh:
			var m: MultiMesh = g.multimesh
			mm += m.instance_count if m.visible_instance_count < 0 else m.visible_instance_count
	var lights := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if not (l is DirectionalLight3D) and _vis(l) and (l as Light3D).light_energy > 0.0 and (l as Node3D).global_position.distance_to(cam) < 60.0: lights += 1
	print("[gate] draws_avg=%.0f draws_max=%.0f objs_avg=%.0f prims_k=%.0f nodes=%d vis_inst=%d mm_inst=%d lights=%d" % [sum / 8.0, draws.max(), objs / 64.0, prims / 64.0 / 1000.0,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), vis, mm, lights])
	get_tree().quit()
