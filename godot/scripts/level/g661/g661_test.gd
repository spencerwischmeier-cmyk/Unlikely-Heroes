extends Node
## g661 check in the real level, no window needed: godot --headless --fixed-fps 60 --path . --quit-after 6000 -- --no-title --no-bots --no-cutscenes --quality=pc
##   --g661-force --g661-test --save=g661_t      ("[g661-test] ALL PASS" or FAIL lines). Headless draws nothing, so this checks
## what is found and picked, and what it costs; the picture is checked by g661_bench.gd --fix.
var g: Node
var bad := 0

func _ok(what: String, yes: bool, more := "") -> void:
	print("[g661-test] %s: %s %s" % ["pass" if yes else "FAIL", what, more]); bad += int(not yes)

## which kinds are treated over `n` frames, with every mover taken as in view
func _treated(n: int, at := Vector3.INF) -> Dictionary:
	if at == Vector3.INF: at = eye.global_position
	var o := {}
	for i in n:
		await get_tree().process_frame
		g._n += 1
		for p in g.pick(g.movers, at, get_process_delta_time()): o[p.kind] = int(o.get(p.kind, 0)) + 1
	return o
var eye: Camera3D

func _ready() -> void:
	g = get_parent()
	while g.looks < 2: await get_tree().process_frame
	eye = get_viewport().get_camera_3d(); var L := g.get_parent(); var far := eye.far
	for k: String in ["birds", "drone", "fan", "turbine"]: _ok(k + " found", int(g.found.get(k, 0)) > 0, str(g.found.get(k, 0)))
	g.set_process(false); await _treated(20)
	var before: Array = g.movers.map(func(p) -> Transform3D: return p.g.global_transform if is_instance_valid(p.g) else Transform3D())
	var o := await _treated(30)
	_ok("birds, drones and fans are treated, turbines this far off keep TAA (kit.gd turns them at 1.8 rad/s)", o.has("birds") and o.has("drone") and o.has("fan") and int(o.get("turbine", 0)) == 0, str(o))
	_ok("(they do move)", before != g.movers.map(func(p) -> Transform3D: return p.g.global_transform if is_instance_valid(p.g) else Transform3D()))
	var from: Vector3 = L.turbines[0].rotor.global_position + Vector3(0, 12, 0)
	var tb: Dictionary = L.turbines[0]; var idle: float = tb.spin      # f785: a turbine without power idles too slowly to need it
	tb.spin = 9.0; tb.now = 9.0
	o = await _treated(30, from); tb.spin = idle; tb.now = idle
	_ok("a turbine 12 m away is treated", o.has("turbine"), str(o))
	await _treated(20); o = await _treated(10); _ok("and left alone again", int(o.get("turbine", 0)) == 0, str(o))
	_ok("the camera's far plane is left alone", eye.far == far, str(far))
	_ok("the rope is left alone", not g.movers.any(func(p) -> bool: return p.g == Game.player.rope))
	# what it costs from where the player stands, and with everything in view
	var sc := get_viewport().world_3d.scenario
	for all in [false, true]:
		var us := 0; var pcs := 0
		for i in 120:
			await get_tree().process_frame
			RenderingServer.instances_cull_aabb(AABB(Vector3.ZERO, Vector3.ONE * 0.01), sc)      # (what else moved in the level: drawing would have dealt with it before)
			var t := Time.get_ticks_usec(); g._n += 1
			var go = g.pick(g.movers if all else g.gather(eye), eye.global_position, get_process_delta_time()); g.refresh(go, sc)
			us += Time.get_ticks_usec() - t; pcs = maxi(pcs, go.size())
		print("[g661-test] cost %s: mean %d us a frame, %d pieces at most" % ["with all of them in view" if all else "from here", us / 120, pcs])
	print("[g661-test] ", "ALL PASS" if bad == 0 else "FAILED %d" % bad)
