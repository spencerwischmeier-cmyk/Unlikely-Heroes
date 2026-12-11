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
	var maxw := 120.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf-gate-maxw="): maxw = float(a.substr(17))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	for n in get_parent().get_children():
		if n.get_script() and String(n.get_script().resource_path).ends_with("zzz_batcher.gd"):
			var w := 0.0
			while not n.done and w < maxw:
				await get_tree().create_timer(0.25).timeout; w += 0.25
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, wait): return
	var vp := get_viewport().get_viewport_rid()
	var draws := []
	var objs := 0.0
	var prims := 0.0
	for k in 8:
		if Game.cam: Game.cam.yaw = PI + k * PI / 4.0
		var d := 0.0
		var cnt := 0
		for f in 12:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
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
	var eff := 0   # perf62: visible instances that are also inside their own visibility_range_end
	var top := {}
	var vb := {}
	var samp := []
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D) or not _vis(g): continue
		if (g as Node3D).global_position.distance_to(cam) > 120.0: continue
		vis += 1
		var dd := (g as Node3D).global_position.distance_to(cam)
		var ve := (g as GeometryInstance3D).visibility_range_end
		if ve <= 0.0 or dd <= ve:
			eff += 1
			var k := _top(g)
			if k.begins_with("@>@Mesh") and samp.size() < 6 and randf() < 0.01: samp.append(str(g.get_path()) + " m=" + str((g as MeshInstance3D).mesh.resource_name if (g as MeshInstance3D).mesh else "") + " vend=" + str(ve) + " sh=" + str((g as GeometryInstance3D).cast_shadow))
			var surf := 1
			if g is MeshInstance3D and (g as MeshInstance3D).mesh: surf = maxi(1, (g as MeshInstance3D).mesh.get_surface_count())
			elif g is MultiMeshInstance3D: surf = 1
			top[k] = int(top.get(k, 0)) + surf
			var b := "none" if ve <= 0.0 else ("<=40" if ve <= 40.0 else ("<=60" if ve <= 60.0 else ("<=90" if ve <= 90.0 else ("<=140" if ve <= 140.0 else ">140"))))
			if dd > 45.0: b += "_far"
			vb[b] = int(vb.get(b, 0)) + surf
		if g is MultiMeshInstance3D and g.multimesh:
			var m: MultiMesh = g.multimesh
			mm += m.instance_count if m.visible_instance_count < 0 else m.visible_instance_count
	var lights := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if not (l is DirectionalLight3D) and _vis(l) and (l as Light3D).light_energy > 0.0 and (l as Node3D).global_position.distance_to(cam) < 60.0: lights += 1
	var keys := top.keys()
	keys.sort_custom(func(a, b): return top[a] > top[b])
	var tl := ""
	for i in mini(22, keys.size()): tl += " %s=%d" % [keys[i], top[keys[i]]]
	print("[gate-top]" + tl)
	var vl := ""
	var vk := vb.keys(); vk.sort()
	for k in vk: vl += " %s=%d" % [k, vb[k]]
	print("[gate-vis]" + vl)
	for sm in samp: print("[gate-samp] " + sm)
	print("[gate] eff_inst=%d draws_avg=%.0f draws_max=%.0f objs_avg=%.0f prims_k=%.0f nodes=%d vis_inst=%d mm_inst=%d lights=%d" % [eff, sum / 8.0, draws.max(), objs / 64.0, prims / 64.0 / 1000.0,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), vis, mm, lights])
	get_tree().quit()

## name of the child of the level root (or of Main) that owns this instance; digits stripped so repeats group
func _top(n: Node) -> String:
	var lv: Node = Game.level
	var p := n
	var chain := []
	while p and p.get_parent() != null:
		chain.append(p)
		if p.get_parent() == lv: break
		p = p.get_parent()
	var r := RegEx.new(); r.compile("[0-9@_]+$")
	var nm := ""
	chain.reverse()
	for i in mini(2, chain.size()): nm += (">" if i > 0 else "") + r.sub(String((chain[i] as Node).name), "")
	if chain.size() > 0 and String((chain[0] as Node).name).begins_with("@") and chain.size() > 1: nm = "@>" + r.sub(String((chain[chain.size() - 1] as Node).name), "") + ":" + (chain[chain.size() - 1] as Node).get_class()
	return nm
