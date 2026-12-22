extends Node
## grind495 probe (`--grind495-probe[=out.tsv]`, headless, with --no-title --no-cutscenes --no-bots --no-capture
## --fixed-fps 60 --save=<scratch>): how a rail ride LOOKS and reads, tick by tick (grind315_probe.gd covers whether the
## catches, exits and hops work). Every rail is ridden forwards and backwards with the stick at rest, then caught from slow,
## jump-buffered and look-aside entries. `--grind495-only=<rails>`, `--grind495-cases=<names>`, `--grind495-shots=<dir>`.
## Per case: gap from boots to the rail's top (front / back foot, m), body pitch against the rail's slope (deg), bank against
## what the bend asks for (deg), the view's yaw off the line ahead (deg), speed on, sparks in the air, speed jump at the catch.

const FEET := ["foot_l", "foot_r", "LeftFoot", "RightFoot"]
var out := "user://grind495.tsv"
var only: Array = []
var cases: Array = []
var shots := ""
var said: Array = []
var trace := OS.get_cmdline_user_args().has("--grind495-trace")
var P: CharacterBody3D
var L: Node
var rows: PackedStringArray = []
var feet: Array[int] = []
var fell := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grind495-probe="): out = a.substr(17)
		elif a.begins_with("--grind495-only="): only = Array(a.substr(16).split(","))
		elif a.begins_with("--grind495-cases="): cases = Array(a.substr(17).split(","))
		elif a.begins_with("--grind495-shots="): shots = a.substr(17); DirAccess.make_dir_recursive_absolute(shots)
	if shots != "": RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[grind495] ", s)

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _q(r: Dictionary, u: float) -> Vector3:
	return r.path.to_global(r.curve.sample_baked(clampf(u, 0.0, r.length)))

func _t(r: Dictionary, u: float) -> Vector3:
	return (_q(r, u + 0.4) - _q(r, u - 0.4)).normalized()

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z).normalized()

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _frames(240)
	if shots != "": RenderingServer.render_loop_enabled = false
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.player_fell.connect(func(): fell = true)
	Game.input_locked = false
	for i in L.rails.size(): L.set_rail_locked(i, false)
	for g in L.gates.keys(): L.open_gate(g)
	for i in P.skel.get_bone_count():
		var n: String = P.skel.get_bone_name(i)
		if n.to_lower().contains("foot") and not n.to_lower().contains("end"): feet.append(i)
	print("[grind495] feet bones ", feet.map(func(i): return P.skel.get_bone_name(i)))
	print("[grind495] foot rest %.3f m" % (P._feet_rest * P.skel.global_basis.get_scale().y))
	await _frames(30)
	_row("rail\tcase\tslope_max\tticks\tfoot_lo\tfoot_hi\tfoot_side\tpitch_err_p95\tpitch_err_max\tbank_want_max\tbank_err_p95\tview_off_p95\tview_off_max\tspd_in\tspd_on\tspd_mid\tspd_out\tcatch_jump\tsparks_mean\tfov_max\tframe_y_max\tout_pct\tfoot_early\tpop_catch\tpop_ride\tpop_air\tnote")
	for i in L.rails.size():
		if not only.is_empty() and not only.has(str(i)): continue
		for c in ["fwd", "back", "slow", "buffer", "aside", "run"]:
			if not cases.is_empty() and not cases.has(c): continue
			await _case(i, c)
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	print("[grind495] done")
	get_tree().quit()

## what cut the boom short this tick: the solids along it
func _who_blocks(t: float, was: float) -> void:
	var rig = P.cam
	var back: Vector3 = rig.arm.global_basis.z.normalized()
	print("[grind495] cut t %.2f arm %.2f -> %.2f, boom %.2f sight %s of %s occl %.2f" % [t, was, rig.arm.spring_length, rig._boom_len, rig._sight, rig._sight_tot, rig._occl_t])
	for hy in [1.0, 1.6]:
		var rq := PhysicsRayQueryParameters3D.create(P.global_position + Vector3(0, hy, 0), rig.arm.global_position + back * 4.2); rq.collision_mask = 1; rq.exclude = [P.get_rid()]
		var h: Dictionary = P.get_world_3d().direct_space_state.intersect_ray(rq)
		if h: print("[grind495]   sight %.1f: %s at %s" % [hy, str(h.collider.get_path()).right(110), h.position])
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new(); sh.radius = 1.0; q.shape = sh; q.collision_mask = 1; q.exclude = [P.get_rid()]
	for k in 14:
		q.transform.origin = rig.arm.global_position + back * (k * 0.35)
		for h in P.get_world_3d().direct_space_state.intersect_shape(q, 4):
			var c: Node = h.collider
			if said.has(c) and t < 0.68: continue
			said.append(c)
			for cs in c.get_children(): if cs is CollisionShape3D: print("[grind495]   shape ", (cs.shape as BoxShape3D).size if cs.shape is BoxShape3D else cs.shape, " at ", cs.global_position, " disabled ", cs.disabled, " metas ", c.get_meta_list(), " layer ", c.collision_layer)
			print("[grind495] boom cut at t %.2f (%.2f -> %.2f): %s at %.1f m along, spot %s" % [t, was, rig.arm.spring_length, str(c.get_path()).right(110), k * 0.35, q.transform.origin.snapped(Vector3.ONE * 0.1)])

## where his boots are drawn
func _feet() -> Array:
	return feet.map(func(k): return P.skel.global_transform * P.skel.get_bone_global_pose(k).origin)

func _hop(a: Array, b: Array, dt: float) -> float:
	var m := 0.0
	for k in a.size(): m = maxf(m, (a[k] as Vector3 + P.velocity * dt).distance_to(b[k]))
	return m

func _p95(a: Array) -> float:
	if a.is_empty(): return 0.0
	a.sort()
	return a[int((a.size() - 1) * 0.95)]

func _case(i: int, c: String) -> void:
	var r: Dictionary = L.rails[i]
	var dir := -1.0 if c == "back" else 1.0
	var u0: float = r.length - 1.0 if c == "back" else 1.0
	var t0 := _flat(_t(r, u0)) * dir
	var spd := 3.0 if c == "slow" else 8.0
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash"]: Input.action_release(a)
	P.riding = false; P.swing_hook = null; P.rail_cool = 0.0; P.last_rail = null; P.last_rail_t = 0.0
	P.dash_t = 0.0; P.dash_cd = 0.0; P.sliding = false; P.carry_t = 0.0; P.jump_buf = 0.0; P.dash_buf = 0.0
	P.vault_dur = 0.0; P.h81 = {}; P.long_jump = false; P.vis_off = Vector3.ZERO
	P.global_position = _q(r, u0) + Vector3(0, 0.5, 0) - t0 * 0.3
	P.velocity = t0 * spd + Vector3(0, -2.0, 0)
	P.grounded = false; P.jumps = 1
	if c == "run":      # runs onto its start from the floor before it
		var fq := PhysicsRayQueryParameters3D.create(_q(r, 0.0) - t0 * 3.5 + Vector3(0, 1.5, 0), _q(r, 0.0) - t0 * 3.5 - Vector3(0, 2.0, 0)); fq.collision_mask = 1; fq.exclude = [P.get_rid()]
		var fh: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(fq)
		if fh.is_empty(): return
		P.global_position = fh.position + Vector3(0, 0.05, 0) + t0.cross(Vector3.UP) * 0.5; P.velocity = Vector3.ZERO
		Input.action_press("move_forward")
	P.cam.yaw = atan2(t0.x, t0.z) + (1.2 if c == "aside" else 0.0); P.face_yaw = atan2(t0.x, t0.z)
	P.cam.look_idle = 9.0
	if P.cam.has_method("snap"): P.cam.snap(P)
	fell = false
	if c == "buffer": P.jump_buf = 0.1
	var lo := INF; var hi := -INF; var side := 0.0
	var pe: Array = []; var be: Array = []; var vo: Array = []
	var parm := 0.0
	var early := 0.0; var pop := 0.0; var popc := 0.0; var popx := 0.0      # boots: worst gap in the first 0.3 s, worst one-tick jump off his own path (catch, ride, in the air after)
	var was_f: Array = []
	var fy := 0.0; var fout := 0
	var slope := 0.0; var bw := 0.0; var fov := 0.0
	var on := 0; var t := 0.0; var son := 0.0; var smid := 0.0; var sout := 0.0; var cj := 0.0; var sp := 0
	var prev_t := Vector3.ZERO; var rate := 0.0
	var next_shot := 0.35
	var note := ""
	var last_v := P.velocity
	while t < 12.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if not P.riding:
			if on > 0:
				sout = Vector2(P.velocity.x, P.velocity.z).length(); note = "left after %.2f s" % (on * dt)
				for n in 72:
					var fx := _feet()
					if not was_f.is_empty(): popx = maxf(popx, _hop(was_f, fx, dt))
					was_f = fx
					if P.grounded: break      # (running: the legs swing)
					await get_tree().physics_frame
				break
			if fell or t > 2.0: note = "no catch"; break
			last_v = P.velocity
			was_f = _feet()
			continue
		if on == 0: Input.action_release("move_forward"); son = P.rail_speed; cj = P.rail_speed - last_v.dot(_t(P.rail, P.rail_off) * P.rail_dir)
		on += 1
		var rr: Dictionary = P.rail
		var tan: Vector3 = _t(rr, P.rail_off) * P.rail_dir
		var fl: Vector3 = _flat(tan)
		var rp: float = rad_to_deg(asin(clampf(tan.y, -1, 1)))
		slope = maxf(slope, absf(rp))
		if P.rail_off * P.rail_dir > (rr.length * 0.5) * P.rail_dir and smid == 0.0: smid = P.rail_speed
		if prev_t != Vector3.ZERO: rate = lerpf(rate, atan2(prev_t.z * fl.x - prev_t.x * fl.z, prev_t.dot(fl)) / dt, 0.1)
		prev_t = fl
		fov = maxf(fov, P.cam.camera.fov)
		for ch in FX.get_children():
			if ch is CPUParticles3D and ch.visible and ch.emitting and (ch as Node3D).global_position.distance_to(P.global_position) < 5.0:
				sp += 1
				if on == 60 and OS.get_cmdline_user_args().has("--grind495-who"): print("[grind495] emitter n %d life %.2f %s one_shot %s d %.1f" % [ch.amount, ch.lifetime, (ch.material_override as StandardMaterial3D).albedo_color if ch.material_override is StandardMaterial3D else ch.material_override, ch.one_shot, ch.global_position.distance_to(P.global_position)])
		var c3: Camera3D = P.cam.camera
		var sy: float = (c3.unproject_position(P.global_position + Vector3(0, 0.9, 0)) / get_viewport().get_visible_rect().size).y
		fy = maxf(fy, sy)
		if trace and on % 12 == 0: print("[grind495] t %.2f y %.2f cam_y %.2f pivot %.2f arm %.2f/%.2f pitch %.2f node %.2f lens %s frame_y %.2f idle %.1f vy %.1f yaw %.2f" % [on * dt, P.global_position.y, P.cam.cam_y, P.cam.global_position.y, P.cam.arm.get_hit_length(), P.cam.arm.spring_length, P.cam.pitch, P.cam.pitch_node.rotation.x, c3.global_position.snapped(Vector3.ONE * 0.1), sy, P.cam.look_idle, P.velocity.y, P.cam.yaw])
		if sy > 0.95: fout += 1
		if trace and on * dt > 0.3 and P.cam.arm.spring_length < parm - 0.01: _who_blocks(on * dt, parm)
		parm = P.cam.arm.spring_length
		var fnow := _feet()
		if on * dt < 0.1: popc = maxf(popc, _hop(was_f, fnow, dt))
		else: pop = maxf(pop, _hop(was_f, fnow, dt))
		was_f = fnow
		if on * dt < 0.3 and on > 1:
			for w: Vector3 in fnow:
				var ou: float = rr.curve.get_closest_offset(rr.path.to_local(w))
				early = maxf(early, absf((w - _q(rr, ou)).y - 0.13))
		if on * dt < 0.3: continue      # (the catch eases on)
		var nrm: Vector3 = tan.cross(Vector3.UP).normalized().cross(tan).normalized()
		for k in feet:
			var w: Vector3 = P.skel.global_transform * P.skel.get_bone_global_pose(k).origin
			var ou: float = rr.curve.get_closest_offset(rr.path.to_local(w))
			if ou <= 0.05 or ou >= rr.length - 0.05: continue
			var d := w - _q(rr, ou)
			lo = minf(lo, d.dot(nrm) - 0.13); hi = maxf(hi, d.dot(nrm) - 0.13)
			side = maxf(side, absf(d.dot(tan.cross(Vector3.UP).normalized())))
		var up: Vector3 = P.body.global_basis.y.normalized()
		var right := fl.cross(Vector3.UP).normalized()
		var bp := rad_to_deg(asin(clampf(-up.dot(fl), -1, 1)))      # + leaning back = nose up
		pe.append(absf(bp - rp))
		var want := clampf(rad_to_deg(atan(P.rail_speed * rate / 28.0)), -30, 30)      # lean into the bend (+ left)
		var bank := rad_to_deg(asin(clampf(-up.dot(right), -1, 1)))
		bw = maxf(bw, absf(want)); be.append(absf(bank - want))
		vo.append(rad_to_deg(absf(angle_difference(P.cam.yaw, atan2(fl.x, fl.z)))))
		if shots != "" and on * dt >= next_shot:
			next_shot += 0.6
			await _shot("r%d_%s_%.1f" % [i, c, on * dt])
	var vm := 0.0
	for v in vo: vm = maxf(vm, v)
	var pm := 0.0
	for v in pe: pm = maxf(pm, v)
	_row("%d\t%s\t%.0f\t%d\t%.2f\t%.2f\t%.2f\t%.1f\t%.1f\t%.1f\t%.1f\t%.0f\t%.0f\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f\t%.2f\t%.1f\t%.2f\t%d\t%.2f\t%.1f\t%.1f\t%.1f\t%s" % [i, c, slope, on, lo, hi, side, _p95(pe), pm, bw, _p95(be), _p95(vo), vm, spd, son, smid, sout, cj, float(sp) / maxi(on, 1), fov, fy, 100 * fout / maxi(on, 1), early, popc * 100.0, pop * 100.0, popx * 100.0, note])
	P.riding = false; P.velocity = Vector3.ZERO
	P.global_position = L.start_pos if L.get("start_pos") != null else Vector3(0, 1, 0)
	await _frames(20)

## stills (xvfb): the game is held for each one, and nothing is drawn in between, so a software-rendered run stays short
var _orbit: Camera3D
func _grab(path: String) -> void:
	for k in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.85)

func _shot(tag: String) -> void:
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	await _grab("%s/%s_cam.jpg" % [shots, tag])
	var was := get_viewport().get_camera_3d()
	if _orbit == null:
		_orbit = Camera3D.new(); _orbit.fov = 40.0; _orbit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(_orbit)
	var c := P.global_position + Vector3(0, 0.7, 0)
	var s := _flat(P.velocity).cross(Vector3.UP)
	_orbit.global_position = c + s * 3.6 + Vector3(0, 0.5, 0)
	_orbit.look_at(c, Vector3.UP); _orbit.current = true
	await _grab("%s/%s_side.jpg" % [shots, tag])
	_orbit.current = false
	was.current = true
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false
	var cam: Camera3D = was
	var v := cam.unproject_position(P.global_position + Vector3(0, 0.9, 0)) / get_viewport().get_visible_rect().size
	print("[grind495] shot %s: Vesk at %s of the frame, lens %.1f m off" % [tag, v.snapped(Vector2.ONE * 0.01), cam.global_position.distance_to(P.global_position)])
