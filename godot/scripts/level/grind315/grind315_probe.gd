extends Node
## grind315 probe (`--grind315-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --save=<scratch>,
## best with --fixed-fps 60 so a run takes a few minutes): rides every grind rail in level 1 from the intended entry and
## from awkward ones, and writes one row per case. All rails are unlocked for the run.
## Cases (a fresh start each, Vesk placed and launched, then the stick is let go once he is on the rail):
##   run_on    run onto the rail's low end from the floor before it (n/a when there is no floor there)
##   drop_mid  fall onto the middle moving along it (the plain catch)
##   jump_up   jump up from beside and below the middle, drifting onto it (a mid-jump catch)
##   dash_in   an air dash (18 m/s) across the middle at 35 degrees
##   shallow   a jump across the middle at 12 degrees and 9 m/s
##   backward  fall onto it near the far end moving back along it
##   swing     a swing release: 13 m/s along it and rising, from 6 m back and 3 m up
##   jump_mid  ride from the start, jump at the middle with the stick at rest: where he lands
##   pop       ride from the start, jump 2 m before the end: where he lands
##   ride_end  ride from the start to the end with the stick at rest: where he lands
##   hop       (rails with a line beside them) ride, steer towards the other line and jump once it is within 6.5 m
##   hopsweep  the same, jumping at every metre along the rail (steer held 0.4 s, as the traversal case): which
##             jump points reach the other line
##   pause     ride, open the pause menu for 1 s: is the grind loop still heard
##   freeze    ride, then Vesk is frozen for 1 s as a cutscene does: is the grind loop still heard
## Per case: caught (t, catch gap), speed in / on the rail / out, the biggest speed change in one frame on the rail
## (m/s), catch blips (on the rail < 0.25 s), grind loop on while riding and how long it rings after he leaves,
## the camera (frames in a solid, frames Vesk is hidden from the lens, biggest yaw step a frame in degrees, biggest
## lens move a frame in m), the exit (landed / fell, drop m, distance m) and the move toasts asked for.
## `--grind315-only=<rail ids, comma>`  `--grind315-cases=<names, comma>`  `--grind315-trace`

var out := "user://grind315.txt"
var rows: PackedStringArray = []
var L: Node
var P: CharacterBody3D
var only: Array = []
var cases: Array = []
var trace := false
var fell := false
var toasts: Array = []
var _case_t0 := 0.0

const ALL := ["run_on", "drop_mid", "jump_up", "dash_in", "shallow", "backward", "swing", "jump_mid", "pop", "ride_end", "hop", "hopsweep", "pause", "freeze"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grind315-probe="): out = a.substr(17)
		if a.begins_with("--grind315-only="): only = Array(a.substr(16).split(","))
		if a.begins_with("--grind315-cases="): cases = Array(a.substr(17).split(","))
		if a == "--grind315-trace": trace = true
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[grind315] ", s)

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _rel() -> void:
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash"]: Input.action_release(a)

## hold the stick towards a world direction (length 0..1)
func _stick(d: Vector3) -> void:
	for a in ["move_forward", "move_left", "move_right", "move_back"]: Input.action_release(a)
	if d.length() < 0.05: return
	var yaw: float = P.cam.yaw
	var fwd := Vector3(sin(yaw), 0, cos(yaw)); var right := Vector3(-cos(yaw), 0, sin(yaw))
	var vy := d.dot(fwd); var vx := d.dot(right)
	if vy > 0.02: Input.action_press("move_forward", clampf(vy, 0, 1))
	elif vy < -0.02: Input.action_press("move_back", clampf(-vy, 0, 1))
	if vx > 0.02: Input.action_press("move_right", clampf(vx, 0, 1))
	elif vx < -0.02: Input.action_press("move_left", clampf(-vx, 0, 1))

func _tap_jump() -> void:
	Input.action_press("jump"); await _frames(3); Input.action_release("jump")

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _frames(180)
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.player_fell.connect(func(): fell = true)
	Game.input_locked = false
	for i in L.rails.size(): L.set_rail_locked(i, false)
	for g in L.gates.keys(): L.open_gate(g)     # the level as it is once every gate is open (free roam)
	await _frames(30)
	_row("rails %d  grind315 %s" % [L.rails.size(), "OFF" if OS.get_cmdline_user_args().has("--no-grind315") else "on"])
	for i in L.rails.size():
		if not only.is_empty() and not only.has(str(i)): continue
		var r: Dictionary = L.rails[i]
		var a := _q(r, 0.0); var b := _q(r, r.length)
		_row("rail %d len %.1f  (%.1f,%.1f,%.1f) -> (%.1f,%.1f,%.1f)  twin %s" % [i, r.length, a.x, a.y, a.z, b.x, b.y, b.z, str(_twin(i))])
		for c in ALL:
			if not cases.is_empty() and not cases.has(c): continue
			if (c == "hop" or c == "hopsweep") and _twin(i) < 0: continue
			if c == "hopsweep": await _hopsweep(i); continue
			await _case(i, c)
	_row("done")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

# ---------------------------------------------------------------- rail geometry
func _q(r: Dictionary, u: float) -> Vector3:
	return r.path.to_global(r.curve.sample_baked(clampf(u, 0.0, r.length)))

func _t(r: Dictionary, u: float) -> Vector3:
	var a := _q(r, u - 0.3); var b := _q(r, u + 0.3)
	return (b - a).normalized()

func _th(r: Dictionary, u: float) -> Vector3:
	var t := _t(r, u); t.y = 0.0
	return t.normalized()

## the other rail that runs beside this one (closest approach < 7 m for 3 m or more), or -1
func _twin(i: int) -> int:
	var r: Dictionary = L.rails[i]
	for j in L.rails.size():
		if j == i: continue
		var o: Dictionary = L.rails[j]
		var close := 0.0
		var u := 0.0
		while u < r.length:
			var p := _q(r, u)
			var lp: Vector3 = o.path.to_local(p)
			var w: Vector3 = o.path.to_global(o.curve.sample_baked(o.curve.get_closest_offset(lp)))
			if w.distance_to(p) < 7.0 and absf(w.y - p.y) < 2.5 and _th(r, u).dot(_th(o, o.curve.get_closest_offset(lp))) > 0.8: close += 0.5
			u += 0.5
		if close >= 3.0: return j
	return -1

func _floor(from: Vector3, depth: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -depth, 0)); q.collision_mask = 1; q.exclude = [P.get_rid()]
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.7: return Vector3.INF
	return h.position

# ---------------------------------------------------------------- one case
func _reset(pos: Vector3, vel: Vector3, face: Vector3) -> void:
	_rel()
	P.riding = false; P.swing_hook = null; P.rail_cool = 0.0; P.last_rail = null; P.last_rail_t = 0.0
	P.dash_t = 0.0; P.dash_cd = 0.0; P.sliding = false; P.carry_t = 0.0; P.jump_buf = 0.0; P.dash_buf = 0.0
	P.vault_dur = 0.0; P.h81 = {}; P.long_jump = false; P.vis_off = Vector3.ZERO
	P.global_position = pos; P.velocity = vel
	P.grounded = false; P.jumps = 1
	if face.length() > 0.1: P.cam.yaw = atan2(face.x, face.z); P.face_yaw = P.cam.yaw
	P.cam.look_idle = 9.0
	if P.cam.has_method("snap"): P.cam.snap(P)
	fell = false
	for k in Game.data.collected.keys():
		if str(k).begins_with("hint:rail"): Game.data.collected.erase(k)

func _case(i: int, c: String) -> void:
	var r: Dictionary = L.rails[i]
	var mid: float = r.length * 0.5
	var th := _th(r, mid)
	var side := Vector3(-th.z, 0, th.x)
	var pos: Vector3; var vel: Vector3; var stick := Vector3.ZERO
	var start_ride := false   # a case that begins with a catch at the start
	match c:
		"run_on":
			var t0 := _th(r, 0.5)
			var f := _floor(_q(r, 0.0) - t0 * 3.0 + Vector3(0, 1.5, 0), 3.5)
			if f == Vector3.INF or f.y < _q(r, 0.0).y - 1.2:
				_row("  %-2d %-8s n/a (no floor at rail height 3 m before the start)" % [i, c]); return
			pos = f + Vector3(0, 0.1, 0); vel = Vector3.ZERO; stick = t0; th = t0
		"drop_mid":
			pos = _q(r, mid) + Vector3(0, 2.0, 0) - th * 1.0; vel = th * 8.0 + Vector3(0, -2.0, 0); stick = th
		"jump_up":
			pos = _q(r, mid - 2.0) - side * 1.6 + Vector3(0, -1.4, 0); vel = th * 5.0 + side * 3.0 + Vector3(0, P.JUMP, 0); stick = (th + side * 0.5).normalized()
		"dash_in":
			var dir := (th * cos(deg_to_rad(35.0)) + side * sin(deg_to_rad(35.0))).normalized()
			pos = _q(r, mid - 4.0 * cos(deg_to_rad(35.0))) - side * 4.0 * sin(deg_to_rad(35.0)) + Vector3(0, 0.3, 0); vel = dir * 18.0; stick = dir
		"shallow":
			var dir2 := (th * cos(deg_to_rad(12.0)) + side * sin(deg_to_rad(12.0))).normalized()
			pos = _q(r, mid - 6.0 * cos(deg_to_rad(12.0))) - side * 6.0 * sin(deg_to_rad(12.0)) + Vector3(0, 0.9, 0); vel = dir2 * 9.0 + Vector3(0, 2.0, 0); stick = dir2
		"backward":
			var tb := _th(r, r.length - 4.0)
			pos = _q(r, r.length - 4.0) + Vector3(0, 1.5, 0) + tb * 1.0; vel = -tb * 8.0 + Vector3(0, -2.0, 0); stick = -tb; th = -tb
		"swing":
			pos = _q(r, mid - 6.0) + Vector3(0, 3.0, 0); vel = th * 13.0 + Vector3(0, 5.0, 0); stick = th
		_:
			start_ride = true
			var t1 := _th(r, 1.0)
			pos = _q(r, 1.0) + Vector3(0, 0.25, 0) - t1 * 0.3; vel = t1 * 8.0 + Vector3(0, -1.0, 0); stick = Vector3.ZERO; th = t1
	_reset(pos, vel, th)
	if OS.get_cmdline_user_args().has("--grind315-settle"):   # rail499: hold him where he was put until the lens has caught up, so the catch itself can be judged
		for k in 90:   # (pinned, not switched off: the player drives the camera)
			P.riding = false; P.rail_cool = 1.0; P.global_position = pos; P.velocity = Vector3.ZERO
			await get_tree().physics_frame
		P.rail_cool = 0.0; P.global_position = pos; P.velocity = vel; P.vis_off = Vector3.ZERO; P.grounded = false; P.jumps = 1; P.jump_buf = 0.0
	_stick(stick)
	var acc := { caught = -1.0, gap = 0.0, rail = -1, sin = Vector2(vel.x, vel.z).length(), son = 0.0, sout = 0.0, dmax = 0.0, blips = 0,
		loop_on = 0, ride_f = 0, ring = -1.0, cam_in = 0, cam_hid = 0, yaw_max = 0.0, lens_max = 0.0, exit = Vector3.INF, land = Vector3.INF,
		landed = false, frames_air = 0, other = -1, paused_loud = -99.0, frozen_loud = -99.0, ride_t = 0.0 }
	toasts.clear()
	_case_t0 = Teach.inst.t if Teach.inst else 0.0
	if Teach.inst: Teach.inst.queue.clear()
	var t := 0.0
	var prev_speed := -1.0
	var prev_yaw: float = P.cam.yaw
	var cam3 := get_viewport().get_camera_3d()
	var prev_lens := cam3.global_position if cam3 else Vector3.ZERO
	var was := false
	var on_t := 0.0
	var acted := false
	var left_t := -1.0
	var floor_f := 0
	var limit := 14.0 if start_ride or c == "run_on" else 10.0
	while t < limit:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		cam3 = get_viewport().get_camera_3d()
		if P.riding:
			if not was:
				on_t = 0.0
				if acc.caught < 0.0:
					acc.caught = t; acc.rail = L.rails.find(P.rail)
					acc.son = P.rail_speed
					var lp: Vector3 = P.rail.path.to_local(P.global_position)
					acc.gap = P.global_position.distance_to(P.rail.path.to_global(P.rail.curve.sample_baked(P.rail.curve.get_closest_offset(lp))))
				elif L.rails.find(P.rail) != acc.rail: acc.other = L.rails.find(P.rail)
				_rel()   # stick at rest once on
				prev_speed = P.rail_speed
			on_t += dt; acc.ride_t += dt; acc.ride_f += 1
			if Snd.loops.has("grind_loop") and (Snd.loops["grind_loop"] as AudioStreamPlayer).playing: acc.loop_on += 1
			if prev_speed >= 0.0: acc.dmax = maxf(acc.dmax, absf(P.rail_speed - prev_speed))
			prev_speed = P.rail_speed
			if cam3 and t > 0.4: _cam(acc, cam3, prev_yaw, prev_lens)   # (the first 0.4 s the lens is still catching up with the placement)
			# the riding cases' actions
			var rr: Dictionary = P.rail
			var left: float = rr.length - P.rail_off if P.rail_dir > 0.0 else P.rail_off
			var done_u: float = P.rail_off if P.rail_dir > 0.0 else rr.length - P.rail_off
			if not acted and acc.rail == i:
				if c == "jump_mid" and done_u >= r.length * 0.5: acted = true; _tap_jump()
				elif c == "pop" and left <= 2.0: acted = true; _tap_jump()
				elif c == "hop" and _hop_now(i, rr):
					acted = true
					var o: Dictionary = L.rails[_twin(i)]
					var w: Vector3 = o.path.to_global(o.curve.sample_baked(o.curve.get_closest_offset(o.path.to_local(P.global_position))))
					var d := w - P.global_position; d.y = 0
					var tt: Vector3 = _th(rr, P.rail_off) * P.rail_dir
					_stick((d - tt * d.dot(tt)).normalized())
					_tap_jump()
				elif c == "pause" and acc.ride_t > 0.6:
					acted = true
					get_tree().paused = true
					var t0 := Time.get_ticks_msec()
					while Time.get_ticks_msec() - t0 < 1000: await get_tree().process_frame
					acc.paused_loud = _loop_db()
					get_tree().paused = false
				elif c == "freeze" and acc.ride_t > 0.6:
					acted = true
					P.process_mode = Node.PROCESS_MODE_DISABLED
					for k in 60: await get_tree().physics_frame
					acc.frozen_loud = _loop_db()
					P.process_mode = Node.PROCESS_MODE_INHERIT
		else:
			if was:
				if on_t < 0.25: acc.blips += 1
				acc.sout = Vector2(P.velocity.x, P.velocity.z).length()
				acc.exit = P.global_position; left_t = t
				if c == "hop": _stick(Vector3.ZERO)
			if left_t >= 0.0:
				if acc.ring < 0.0 and not (Snd.loops.has("grind_loop") and (Snd.loops["grind_loop"] as AudioStreamPlayer).playing): acc.ring = t - left_t
				if P.is_on_floor():
					floor_f += 1
					if floor_f >= 3 and not acc.landed: acc.landed = true; acc.land = P.global_position
				else: floor_f = 0
				if fell: break
				if acc.landed and acc.ring >= 0.0 and t - left_t > 0.6: break
				if t - left_t > 6.0: break
			elif acc.caught < 0.0 and (fell or (t > 3.0)): break
		_note_toasts()
		was = P.riding
		if trace and (Engine.get_physics_frames() % 3 == 0 or (cam3 and cam3.global_position.distance_to(prev_lens) > 1.0)):
			var lp: Vector3 = r.path.to_local(P.global_position)
			var qq: Vector3 = r.path.to_global(r.curve.sample_baked(r.curve.get_closest_offset(lp)))
			print("   t=%.2f pos=(%.1f,%.1f,%.1f) v=(%.1f,%.1f,%.1f) riding=%s off=%.1f spd=%.1f | rail dy %.2f dxz %.2f | lens (%.1f,%.1f,%.1f) step %.2f boom %s" % [t, P.global_position.x, P.global_position.y, P.global_position.z, P.velocity.x, P.velocity.y, P.velocity.z, P.riding, P.rail_off, P.rail_speed,
				P.global_position.y - qq.y, Vector2(P.global_position.x - qq.x, P.global_position.z - qq.z).length(), cam3.global_position.x if cam3 else 0.0, cam3.global_position.y if cam3 else 0.0, cam3.global_position.z if cam3 else 0.0, cam3.global_position.distance_to(prev_lens) if cam3 else 0.0, "%.2f arm %.2f" % [float(P.cam.get("_boom_len")), P.cam.arm.get_hit_length()]])
		if trace and not P.riding:
			for k in P.get_slide_collision_count():
				var sc := P.get_slide_collision(k)
				var cc: Node = sc.get_collider()
				if sc.get_normal().y < 0.7: print("   hit %s at %s normal %s" % [L.get_path_to(cc) if cc and L.is_ancestor_of(cc) else str(cc), sc.get_position(), sc.get_normal()])
		if trace and cam3 and cam3.global_position.distance_to(prev_lens) > 1.0:
			var rq := PhysicsRayQueryParameters3D.create(P.cam.global_position, prev_lens); rq.collision_mask = 1; rq.exclude = [P.get_rid()]
			var hh := P.get_world_3d().direct_space_state.intersect_ray(rq)
			if not hh.is_empty(): print("   lens blocked by %s at %s (pivot %s)" % [L.get_path_to(hh.collider) if L.is_ancestor_of(hh.collider) else str(hh.collider), hh.position, P.cam.global_position])
		if cam3: prev_yaw = P.cam.yaw; prev_lens = cam3.global_position
	_rel()
	var ex := "-"
	if acc.exit != Vector3.INF:
		if fell: ex = "FELL"
		elif acc.landed: ex = "landed drop %.1f dist %.1f" % [acc.exit.y - acc.land.y, Vector2(acc.land.x - acc.exit.x, acc.land.z - acc.exit.z).length()]
		else: ex = "in air at 6 s"
	var pl := ""
	if c == "pause": pl = " | loop in pause %s" % _db(acc.paused_loud)
	if c == "freeze": pl = " | loop while frozen %s" % _db(acc.frozen_loud)
	var hop := ""
	if c == "hop": hop = " | other line %s" % ("CAUGHT %d" % acc.other if acc.other >= 0 else "missed")
	var rail_s := ("rail %d" % acc.rail) if acc.rail == i or acc.rail < 0 else ("OTHER rail %d" % acc.rail)
	_row("  %-2d %-8s %s %s gap %.2f | spd in %.1f on %.1f out %.1f, max step %.2f, blips %d | loop %d/%d frames, rings %s s after | cam solid %d hid %d yaw %.1f deg lens %.2f m | exit %s%s%s | toasts %s" % [
		i, c, ("caught t=%.2f" % acc.caught) if acc.caught >= 0.0 else "MISSED", rail_s, acc.gap, acc.sin, acc.son, acc.sout, acc.dmax, acc.blips,
		acc.loop_on, acc.ride_f, ("%.2f" % acc.ring) if acc.ring >= 0.0 else "?", acc.cam_in, acc.cam_hid, acc.yaw_max, acc.lens_max, ex, hop, pl, str(_toasts())])
	# settle: stand him somewhere safe between cases
	P.riding = false; P.velocity = Vector3.ZERO
	P.global_position = L.start_pos if L.get("start_pos") != null else Vector3(0, 1, 0)
	await _frames(20)

func _hopsweep(i: int) -> void:
	var r: Dictionary = L.rails[i]
	var o: Dictionary = L.rails[_twin(i)]
	var marks := ""
	var ok := 0; var n := 0
	var u := 2.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--grind315-u="): u = float(a.substr(13))
	while u < r.length - 1.0:
		var t1 := _th(r, 1.0)
		_reset(_q(r, 1.0) + Vector3(0, 0.25, 0) - t1 * 0.3, t1 * 8.0 + Vector3(0, -1.0, 0), t1)
		var t := 0.0; var jumped := false; var got := false; var gone := false; var steer_t := 0.0; var air_t := 0.0
		while t < 8.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if P.riding and P.rail == r and not jumped:
				var done_u: float = P.rail_off if P.rail_dir > 0.0 else r.length - P.rail_off
				if done_u >= u:
					jumped = true
					var w: Vector3 = o.path.to_global(o.curve.sample_baked(o.curve.get_closest_offset(o.path.to_local(P.global_position))))
					var d := w - P.global_position; d.y = 0
					var tt: Vector3 = _th(r, P.rail_off) * P.rail_dir
					_stick((d - tt * d.dot(tt)).normalized()); steer_t = 0.4
					_tap_jump()
			if jumped and steer_t > 0.0:
				steer_t -= get_physics_process_delta_time()
				if steer_t <= 0.0: _stick(Vector3.ZERO)
			if trace and jumped:
				var ou: float = o.curve.get_closest_offset(o.path.to_local(P.global_position))
				var w3: Vector3 = o.path.to_global(o.curve.sample_baked(ou))
				print("   hs u=%.0f t=%.2f pos=(%.2f,%.2f,%.2f) v=(%.1f,%.1f,%.1f) other dy %.2f dxz %.2f cool %.2f" % [u, t, P.global_position.x, P.global_position.y, P.global_position.z, P.velocity.x, P.velocity.y, P.velocity.z, P.global_position.y - w3.y, Vector2(P.global_position.x - w3.x, P.global_position.z - w3.z).length(), P.rail_cool])
			if P.riding and P.rail == o: got = true; break
			if jumped and not P.riding: air_t += get_physics_process_delta_time()
			if jumped and (fell or (air_t > 0.2 and P.is_on_floor()) or air_t > 3.0): gone = true; break
			if not jumped and t > 6.0: break
		_rel()
		n += 1
		if got: ok += 1
		var w2: Vector3 = o.path.to_global(o.curve.sample_baked(o.curve.get_closest_offset(o.path.to_local(_q(r, u)))))
		marks += "%s%.0f(%.1fm)" % ["+" if got else ("-" if jumped else "?"), u, Vector2(w2.x - _q(r, u).x, w2.z - _q(r, u).z).length()]
		marks += " "
		P.riding = false; P.velocity = Vector3.ZERO; P.global_position = L.start_pos
		await _frames(10)
		u += 1.0
	_row("  %-2d %-8s caught the other line from %d of %d jump points: %s" % [i, "hopsweep", ok, n, marks])

func _hop_now(i: int, rr: Dictionary) -> bool:
	var o: Dictionary = L.rails[_twin(i)]
	var w: Vector3 = o.path.to_global(o.curve.sample_baked(o.curve.get_closest_offset(o.path.to_local(P.global_position))))
	var d := w - P.global_position
	return d.length() < 6.5 and absf(d.y) < 1.5

func _cam(acc: Dictionary, cam3: Camera3D, prev_yaw: float, prev_lens: Vector3) -> void:
	var cp := cam3.global_position
	var ss := P.get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new(); q.position = cp; q.collision_mask = 1; q.exclude = [P.get_rid()]
	if not ss.intersect_point(q, 1).is_empty(): acc.cam_in += 1
	var rq := PhysicsRayQueryParameters3D.create(cp, P.global_position + Vector3(0, 0.9, 0)); rq.collision_mask = 1; rq.exclude = [P.get_rid()]
	if not ss.intersect_ray(rq).is_empty(): acc.cam_hid += 1
	acc.yaw_max = maxf(acc.yaw_max, rad_to_deg(absf(angle_difference(prev_yaw, P.cam.yaw))))
	acc.lens_max = maxf(acc.lens_max, cp.distance_to(prev_lens))

func _loop_db() -> float:
	if not Snd.loops.has("grind_loop"): return -99.0
	var p: AudioStreamPlayer = Snd.loops["grind_loop"]
	return p.volume_db if p.playing else -99.0

func _db(v: float) -> String:
	return "silent" if v <= -39.0 else "%.0f dB" % v

const Teach := preload("res://scripts/systems/teach.gd")
func _note_toasts() -> void:
	var ti = Teach.inst
	if ti == null: return
	for q in ti.queue:
		if not toasts.has(str(q.key)): toasts.append(str(q.key))
	for e in ti.shown_log:
		if not toasts.has(str(e[1])) and float(e[0]) >= _case_t0: toasts.append(str(e[1]))

func _toasts() -> Array:
	return toasts
