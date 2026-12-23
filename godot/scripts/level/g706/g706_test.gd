extends Node
## g706 check, no window needed: godot --headless --path . --quit-after 6000 -- --no-title --no-cutscenes --quality=pc --g706-force --g706-test
##   --save=g706_t      ("[g706-test] ALL PASS" or FAIL lines). Headless draws nothing, so this checks what gets picked and that
## the bots themselves are left alone; the picture is checked by g661_bench.gd --g706.
var g: Node
const HOLD_OUT := 10
var bad := 0
var _keep := []

func _ok(what: String, yes: bool, more := "") -> void:
	print("[g706-test] %s: %s %s" % ["pass" if yes else "FAIL", what, more]); bad += int(not yes)

func _frames(n: int) -> void: for i in n: await get_tree().process_frame

func _bot(path: String) -> Node3D:
	var b: Node3D = load(path).new(); g.get_parent().add_child(b); b.global_position = Vector3(0, 60, 0); b.set_physics_process(false); b.set_process(false); _keep.append(b); return b

## how many of the bot's pieces are treated after `n` frames of `step`
func _count(b: Node3D, step: Callable, n := 20) -> Array:
	var got := {}; var all := {}
	for i in n:
		await get_tree().process_frame
		RenderingServer.instances_cull_aabb(AABB(Vector3.ZERO, Vector3.ONE * 0.01), get_viewport().world_3d.scenario)      # (what else moved in the level: drawing would have dealt with it before)
		g._after(); step.call(i / 60.0)      # (the frame before has been put together by now, as after a drawn one)
		if i < 10 or not g._bots.has(b.get_instance_id()): continue
		for p in g._bots[b.get_instance_id()][1]:
			all[p.g.name] = true
			if p.hold > 0: got[p.g.name] = true
	return [got.keys(), all.size()]

func _ready() -> void:
	g = get_parent(); g.set_process(false); await _frames(120)
	var eye := get_viewport().get_camera_3d()
	var h := _bot("res://scripts/enemy_hornet.gd"); await _frames(3)
	h.process_mode = Node.PROCESS_MODE_DISABLED; h.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	h.global_position = eye.global_position + Vector3(0, 0, -12)
	var at := h.global_position
	var r: Array = await _count(h, func(_c: float) -> void: pass)
	_ok("a hornet standing still keeps TAA", r[0].is_empty(), str(r))
	r = await _count(h, func(c: float) -> void: h._flap(1.0); h.t = c)
	_ok("only its wings when it hovers", r[0].size() == 2 and r[0].all(func(n: String) -> bool: return "wing" in n), str(r))
	r = await _count(h, func(c: float) -> void: h.global_position = at + Vector3(8.0 * c, 0, 0))
	_ok("all of it when it darts", r[0].size() == r[1], str(r))
	r = await _count(h, func(c: float) -> void: h.global_position = at + Vector3(0.5 * c, 0, 0))
	_ok("none of it when it drifts", r[0].is_empty(), str(r))
	_ok("the wings' last place is where they are", g._bots[h.get_instance_id()][1].all(func(p) -> bool: return p.last.origin.distance_to(p.g.get_global_transform_interpolated().origin) < 0.05))
	var id := h.get_instance_id(); h.free(); await _frames(2); g._after()
	_ok("a bot that is gone is forgotten", not g._bots.has(id))
	# the Crane Bot: all that swings on a sweep, not the tracks; and what the whole thing costs with six hornets about
	var c := _bot("res://scripts/cranebot.gd"); c.process_mode = Node.PROCESS_MODE_DISABLED; c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	c.visible = true; c.global_position = eye.global_position + Vector3(0, -3, -16); var hs := []
	for i in 6: hs.append(_bot("res://scripts/enemy_hornet.gd")); hs[i].process_mode = Node.PROCESS_MODE_DISABLED; hs[i].global_position = c.global_position + Vector3(i, 4, 0)
	r = await _count(c, func(_t: float) -> void: pass)
	_ok("a standing Crane Bot keeps TAA", r[0].is_empty(), str(r))
	r = await _count(c, func(t: float) -> void: c.turn.rotation.y = 3.1 * t)
	_ok("its turret and jib on a sweep", g._bots[c.get_instance_id()][1].any(func(p) -> bool: return p.hold > 0 and p.many.size() >= 20 and c.boom.is_ancestor_of(p.g)) \
		and c.base_model.find_children("*", "MeshInstance3D", true, false).all(func(m: MeshInstance3D) -> bool: return not r[0].has(m.name)), "%d of %d" % [r[0].size(), r[1]])
	for p in g._bots[c.get_instance_id()][1]: if p.many.size() > 0: print("[g706-test] as one: ", c.get_path_to(p.g), " ", p.many.size())
	g.us = 0; g._n = 0; g.most = 0
	await _count(c, func(t: float) -> void:
		c.turn.rotation.y = 3.1 * t
		for x in hs: x._flap(1.0); x.t = t, 120)
	var sweep := [g.us / g._n, g.most, g.busy]; g.us = 0; g._n = 0; g.most = 0; g.busy = 0; await _frames(HOLD_OUT)
	await _count(c, func(t: float) -> void: for x in hs: x._flap(1.0); x.t = t, 120)
	print("[g706-test] cost, six hornets, the Crane Bot standing: mean %d us, worst %d us a frame, %d pieces at once" % [g.us / g._n, g.most, g.busy])
	for x in hs: x.free()
	c.free(); g.us = 0; g._n = 0; g.most = 0; g.busy = 0; await _frames(3)
	for i in 60: g._after(); await get_tree().process_frame
	print("[g706-test] cost with no bot about: mean %d us" % [g.us / g._n])
	print("[g706-test] cost, a sweep with six hornets: mean %d us, worst %d us a frame, %d pieces at once" % sweep)
	print("[g706-test] ", g.stats, " worst ", g.most, " us"); print("[g706-test] ", "ALL PASS" if bad == 0 else "FAILED %d" % bad); get_tree().quit(1 if bad else 0)
