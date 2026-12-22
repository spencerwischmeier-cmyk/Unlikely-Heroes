extends "res://scripts/level/roam496/roam496_probe.gd"
## roam498 probe: the City Runs by thumb, and what they add to a phone's memory. `--quality=phone --ping273-phone --auto-continue --no-cutscenes --no-capture
## --save=<copy of a finished save> --roam498-probe[=id,id..]`: every run is started and finished twice with fake touches only, through
## touch_controls.gd: the stick (finger 0), a look drag (finger 1), the JUMP button (finger 2). Then 30 starts and stops, for the memory.
const TC := "systems/touch_controls.gd"
var tc: Node
var look := Vector2.ZERO
var looking := false
var stick := false
var jumping := false
var used := { stick = 0, look = 0, jump = 0 }

func _ready() -> void:
	mode = "touch"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--roam498-probe="): only = Array(a.get_slice("=", 1).split(",", false))
	process_physics_priority = -55
	_run.call_deferred()

func _run() -> void:
	var ms := Time.get_ticks_msec()
	while R.inst == null or R.inst.pads.is_empty():
		await get_tree().physics_frame
		if Time.get_ticks_msec() - ms > 900000: _check(false, "the pads never came"); _end(); return
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with(TC): tc = n
	_check(tc != null and tc.enabled and tc._mode() == "play", "TOUCH the on-screen controls are up")
	_row("MEMORY pads %.1f KB when they were built" % (R.inst.built_bytes / 1024.0))
	await _wait(1.5)
	P.inst.bake_now()
	for r in R.RUNS: if only.is_empty() or r.id in only: await _course(r)
	_check(used.stick > 0 and used.look > 0 and (not only.is_empty() or used.jump > 0), "TOUCH fingers used: %s" % used)
	await _memory()
	_end()

func _at(p: Vector2) -> Vector2: return (tc.pad as Control).get_global_transform_with_canvas() * p

func _steer(to: Vector3) -> void:
	var s: Vector2 = tc.pad.size
	var d := Vector2(to.x - _pp().x, to.z - _pp().z).normalized()
	# the view follows with a drag of at most 45 px a tick
	var err := angle_difference(Game.cam.yaw, atan2(d.x, d.y))
	if not looking or look.x < s.x * 0.45 or look.x > s.x * 0.7:
		if looking: tc._fake_touch(1, _at(look), false)
		look = Vector2(s.x * 0.57, s.y * 0.35); tc._fake_touch(1, _at(look), true); looking = true; used.look += 1
	if absf(err) > 0.02:
		look.x -= clampf(err / tc.LOOK_SENS * 0.35, -45.0, 45.0); tc._fake_drag(1, _at(look))
	# the thumb points the way relative to the view
	var y: float = Game.cam.yaw
	var v := Vector2(d.dot(Vector2(-cos(y), sin(y))), -d.dot(Vector2(sin(y), cos(y))))
	var o := Vector2(250, s.y - 230)
	if not stick: tc._fake_touch(0, _at(o), true); stick = true; used.stick += 1
	tc.stick_origin = o; tc._fake_drag(0, _at(o + v * tc.STICK_R))

func _jump(down: bool) -> void:
	if down == jumping: return
	jumping = down
	if down: used.jump += 1
	tc._fake_touch(2, _at(tc._btn_pos(tc.buttons.jump)), down)

## walk on from 4 m off, then lift the thumb
func _board(at: Vector3) -> void:
	if at.y > 15.0:       # the mast's deck is small and its east edge is 2 m from the pad: start where there is floor under his feet all the way
		var sp := (Game.player as Node3D).get_world_3d().direct_space_state
		var from := Vector3.ZERO
		for i in 16:
			var o := Vector3(3.0, 0, 0).rotated(Vector3.UP, TAU * i / 16.0); var flat := true
			for k in [0.4, 0.7, 1.0, 1.15]:
				var q := PhysicsRayQueryParameters3D.create(at + o * k + Vector3(0, 1.5, 0), at + o * k - Vector3(0, 0.5, 0)); q.exclude = [Game.player.get_rid()]
				var h := sp.intersect_ray(q); flat = flat and not h.is_empty() and absf(h.position.y - at.y) < 0.1
			if flat: from = o; break
		_check(from != Vector3.ZERO, "TOUCH there is floor to walk to the pad on, from %s" % from.snapped(Vector3.ONE * 0.1))
		_go(at + from); await _wait(0.3)
	var e := t + 6.0
	while t < e and Vector2(at.x - _pp().x, at.z - _pp().z).length() > 0.7: _steer(at); await get_tree().physics_frame
	_rel()

func _rel() -> void:
	if tc == null: return
	if stick: tc._fake_touch(0, Vector2.ZERO, false); stick = false
	if looking: tc._fake_touch(1, Vector2.ZERO, false); looking = false
	_jump(false)

func _memory() -> void:
	var I: Node = R.inst
	var id: String = "yard"
	_go((I.pads[id].node as Node3D).global_position + Vector3(4, 0.5, 0)); await _wait(1.0)
	var one := 0
	var first := 0; var last := 0
	for i in 30:
		var a := OS.get_static_memory_usage()
		I._start(id)
		one = maxi(one, OS.get_static_memory_usage() - a)
		await _wait(0.1); I._off(""); await _wait(0.1)
		if i == 4: first = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
		if i == 29: last = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	for r in R.RUNS:       # a phone stops drawing small things early: is each ring still drawn from the one before it?
		I.set_physics_process(false)       # (or the run ends at once: Vesk isn't on its pad)
		I._start(r.id); await _wait(0.3)
		var prev: Vector3 = (I.pads[r.id].node as Node3D).global_position; var worst := INF
		for g in I.gates:
			var end: float = (g.node.get_child(0) as MeshInstance3D).visibility_range_end
			worst = minf(worst, (end if end > 0.0 else 500.0) - prev.distance_to(g.pos)); prev = g.pos
		_check(worst > 10.0 and worst < 1000.0, "SEEN %s: every ring is drawn from the one before it, with %.0f m to spare" % [r.id, worst])
		I._off(""); I.set_physics_process(true)
	var verts := 0
	for m in I._shapes.values(): verts += ((m as PrimitiveMesh).get_mesh_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	_check(I.built_bytes + one < 2 * 1024 * 1024, "MEMORY pads %.1f KB, the biggest course's gates %.1f KB while it runs; %d shared shapes, %d corners, about %.0f KB on the graphics side" % [I.built_bytes / 1024.0, one / 1024.0, I._shapes.size(), verts, verts * 40.0 / 1024.0])
	_check(last - first < 12, "MEMORY nothing piles up (under one for every two starts; the city itself adds a few): %d resources after 5 starts, %d after 30" % [first, last])
