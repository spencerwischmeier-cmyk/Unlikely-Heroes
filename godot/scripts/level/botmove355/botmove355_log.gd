extends Node
## botmove355 logger (dev only): `--botmove355-log=<dir>/<tag>` with a fight (`--enemy-test=<mode> --et-bot`, or
## `--enemy-test=zone --story-from=<zone> --et-bot`). Watches every enemy as it is drawn (interpolated transforms, read
## after everything has moved) and logs, per enemy type:
##   WOBBLE   the facing part (roller / crew cap, Crane Bot turret, else the model) turns one way then back, each leg
##            over 3 degrees and the swing back inside 0.25 s: heading jitter at path corners and target switches (not
##            in the wake-up shake or its first 0.4 s after; after a hit it counts as WOBBLE_HIT: enemy122's stagger wobble)
##   FLIP     it faces round more than 100 degrees within 0.2 s (an instant 180)
##   SPIN     (balls) the ball's turn doesn't match the ground it covers: counted as time, rolled-vs-travelled outside
##            0.75-1.33 while it moves over 0.6 m/s, or spinning over 0.5 m/s of surface while standing still
##   BANK     (fliers) the hover body leans against its sideways travel (over 2 degrees, at over 1 m/s sideways)
##   STUTTER  a drawn step that is under 0.4x or over 1.8x what its speed says (physics vs drawn ticks disagreeing)
##   POP      a part of the model jumps against the body in one frame (over 25 degrees or 0.12 m at 60 fps, and 5x its
##            usual step: spinning rotors and balls don't count) with the enemy's state then (attack start / end pops)
## `--botmove355-secs=<s>` (default: until the fight ends / quit) ; `--botmove355-curve=<type>` writes the first enemy of
## that type frame by frame to <tag>.curve_<type>.tsv (facing, travel, ball turn, lean) for the report's curves.
## Writes <tag>.events.tsv and <tag>.summary.txt (every 20 s and at exit).

var out := ""
var secs := -1.0
var curve_type := ""
var curve_id := 0
var curve_f: FileAccess
var t := 0.0
var bots := {}         # instance id -> state
var types := {}        # type -> stats
var events: FileAccess
var sum_t := 20.0

func _ready() -> void:
	process_priority = 100000
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--botmove355-log="): out = a.get_slice("=", 1)
		elif a.begins_with("--botmove355-secs="): secs = float(a.get_slice("=", 1))
		elif a.begins_with("--botmove355-curve="): curve_type = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	events = FileAccess.open(out + ".events.tsv", FileAccess.WRITE)
	events.store_line("t\tkind\ttype\tid\tvalue\tstate\ton_screen\tdist")
	if curve_type != "":
		curve_f = FileAccess.open(out + ".curve_%s.tsv" % curve_type, FileAccess.WRITE)
		curve_f.store_line("t\tface_deg\ttravel_deg\tspeed\tball_surface\tlean_deg\tlat_speed\tstep\twant_step\tplayer_deg\tstate")
	print("[bm355] logging to ", out)

func _st(ty: String) -> Dictionary:
	if not types.has(ty):
		types[ty] = { tracked = 0, secs = 0.0, move_s = 0.0, WOBBLE = 0, WOBBLE_HIT = 0, FLIP = 0, POP = 0, POP_HIT = 0, spin_s = 0.0, spin_bad = 0.0,
			still_spin = 0.0, fly_s = 0.0, bank_bad = 0.0, step_n = 0, STUTTER = 0, turn_sum = 0.0 }
	return types[ty]

func _ev(kind: String, ty: String, id: String, v: float, state: String, on: bool, d: float) -> void:
	_st(ty)[kind] = int(_st(ty).get(kind, 0)) + 1
	events.store_line("%.2f\t%s\t%s\t%s\t%.3f\t%s\t%s\t%.1f" % [t, kind, ty, id, v, state, on, d])

static func _yaw(b: Basis) -> float:
	return atan2(b.z.x, b.z.z)

func _type(b: Node) -> String:
	if b.is_in_group("boss"): return "crane_bot"
	var k := String(b.call("kind")) if b.has_method("kind") else String(b.name)
	if k == "roller" and b.get("plated") == true: k = "plated_roller"
	return k

func _head(b: Node) -> Node3D:
	for n in ["cap", "turn", "model"]:
		var h = b.get(n)
		if h is Node3D and is_instance_valid(h): return h
	return b as Node3D

func _parts(b: Node) -> Array:
	var m = b.get("model")
	var root: Node3D = m if m is Node3D else b
	var arr: Array = []
	for c in root.find_children("*", "Node3D", true, false):
		if c is MeshInstance3D or c.get_child_count() > 0: arr.append(c)
		if arr.size() >= 40: break
	return arr

func _state(b: Node) -> String:
	var s := ""
	for n in ["state", "brain", "attack"]:
		var v = b.get(n)
		if v is String and v != "": s += n + "=" + v + " "
	for n in ["shoot_t", "fuse", "aiming", "build_t", "stun"]:
		var v = b.get(n)
		if v is float and v > 0.0: s += "%s=%.2f " % [n, v]
		elif v is bool and v: s += n + " "
	return s.strip_edges()

func _process(dt: float) -> void:
	if out == "" or dt <= 0.0: return
	t += dt
	var cam := get_viewport().get_camera_3d()
	var list: Array = get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss")
	var seen := {}
	for b in list:
		if not is_instance_valid(b) or not (b is Node3D) or not b.is_inside_tree() or bool(b.get("dead")): continue
		if not (b as Node3D).is_visible_in_tree(): continue
		var id: int = b.get_instance_id()
		seen[id] = true
		var ty := _type(b)
		var st := _st(ty)
		var s: Dictionary = bots.get(id, {})
		var bt: Transform3D = (b as Node3D).get_global_transform_interpolated()
		var head := _head(b)
		var hb: Basis = head.get_global_transform_interpolated().basis.orthonormalized()
		var yaw := _yaw(hb)
		if s.is_empty():
			st.tracked += 1
			s = { id = "%s#%d" % [b.name, id % 100000], p = bt.origin, yaw = yaw, ext = yaw, ext_t = t, leg = 0.0, dir = 0,
				hist = [], parts = _parts(b), pl = {}, ball = null, bq = Quaternion.IDENTITY, age = 0.0 }
			var ball = b.get("ball")
			if ball is Node3D:
				s.ball = ball
				s.bq = (ball as Node3D).get_global_transform_interpolated().basis.get_rotation_quaternion()
				s.bm = preload("res://scripts/level/botmove355/botmove355.gd").ball_mesh(ball)
			bots[id] = s
			continue
		s.age += dt
		var step: Vector3 = bt.origin - s.p
		var hstep := Vector2(step.x, step.z).length()
		if hstep > 2.0:                     # put somewhere (respawn, relocate): start again from here
			s.p = bt.origin; s.yaw = yaw; s.ext = yaw; s.ext_t = t; s.dir = 0; bots[id] = s; continue
		var on := cam != null and cam.is_position_in_frustum(bt.origin + Vector3(0, 0.6, 0))
		var dist := cam.global_position.distance_to(bt.origin) if cam else 0.0
		var hs := hstep / dt
		st.secs += dt
		var moving := hs > 0.6
		if moving: st.move_s += dt
		var state := _state(b)
		if state.contains("wake") or state.contains("drop"): s.wake_t = t     # the wake-up shake is a shake by design
		if state.contains("stun"): s.hit_t = t
		elif t - float(s.get("hit_t", -9.0)) < 0.8: state += " after_hit"     # enemy122's stagger wobble / flinch springs back
		# heading: wobble / flip
		var dy := angle_difference(float(s.yaw), yaw)
		st.turn_sum += absf(dy)
		var hist: Array = s.hist
		hist.append([t, yaw])
		while hist.size() > 2 and t - float(hist[0][0]) > 0.2: hist.pop_front()
		if absf(angle_difference(float(hist[0][1]), yaw)) > deg_to_rad(100.0) and t - float(s.get("flip_t", -9.0)) > 0.4 and not state.contains("wake"):
			s.flip_t = t
			_ev("FLIP", ty, s.id, rad_to_deg(absf(angle_difference(float(hist[0][1]), yaw))), state, on, dist)
		var d := signi(int(signf(dy))) if absf(dy) > 0.0005 else 0
		if d != 0:
			if int(s.dir) != 0 and d != int(s.dir):
				# turned back: the leg that just ended is ext -> previous yaw
				var leg := absf(angle_difference(float(s.ext), float(s.yaw)))
				if leg > deg_to_rad(3.0) and float(s.leg) > deg_to_rad(3.0) and t - float(s.ext_t) < 0.25 and t - float(s.get("wake_t", -9.0)) > 0.4:
					_ev("WOBBLE_HIT" if state.contains("stun") or state.contains("after_hit") else "WOBBLE", ty, s.id, rad_to_deg(minf(leg, float(s.leg))), state, on, dist)
				s.leg = leg; s.ext = s.yaw; s.ext_t = t
			s.dir = d
		# ball spin vs ground
		var surf := 0.0
		if s.ball != null and is_instance_valid(s.ball):
			var q: Quaternion = (s.ball as Node3D).get_global_transform_interpolated().basis.get_rotation_quaternion()
			var a: float = (s.bq as Quaternion).angle_to(q)
			s.bq = q
			surf = a * preload("res://scripts/level/botmove355/botmove355.gd").ball_radius(s.bm) / dt
			var hit := state.contains("stun") or state.contains("after_hit")    # knocked about: the model twists the ball
			if hit: pass
			elif moving and (b as CharacterBody3D == null or (b as CharacterBody3D).is_on_floor()):
				st.spin_s += dt
				var ratio := surf / hs
				if ratio < 0.75 or ratio > 1.33: st.spin_bad += dt
			elif hs < 0.1 and surf > 0.5: st.still_spin += dt
		# fliers: lean against sideways travel
		var lean := 0.0
		var lat := 0.0
		var inner = b.get("inner")
		if b.get("flier") == true and inner is Node3D:
			st.fly_s += dt
			var bb: Basis = bt.basis.orthonormalized()
			var up_l: Vector3 = bb.inverse() * (inner as Node3D).get_global_transform_interpolated().basis.orthonormalized().y
			var v_l: Vector3 = bb.inverse() * (step / dt)
			lean = up_l.x; lat = v_l.x
			if absf(lat) > 1.0 and absf(lean) > 0.035 and signf(lean) != signf(lat): st.bank_bad += dt
		# drawn steps vs speed (physics vs drawn ticks)
		var want := 0.0
		var cb := b as CharacterBody3D
		var v3: Vector3 = cb.get_real_velocity() if cb else Vector3.ZERO
		if b.get("velocity") is Vector3 and (cb == null): v3 = b.get("velocity")
		want = Vector2(v3.x, v3.z).length() * dt
		if want > 1.2 * dt and on and not state.contains("stun") and not state.contains("after_hit"):   # (knock-backs aren't ticks)
			st.step_n += 1
			var r2 := hstep / want
			if r2 < 0.4 or r2 > 1.8:
				st.STUTTER += 1
		# parts popping against the body
		var bi := bt.affine_inverse()
		var pl: Dictionary = s.pl
		var k60 := dt * 60.0
		for p in s.parts:
			if not is_instance_valid(p) or not (p as Node3D).is_visible_in_tree() or String(p.name).contains("wing"): continue   # wings flap by design
			var lt: Transform3D = bi * (p as Node3D).get_global_transform_interpolated()
			var pid: int = p.get_instance_id()
			if pl.has(pid):
				var o: Array = pl[pid]
				var lo: Transform3D = o[0]
				var ang := lo.basis.orthonormalized().get_rotation_quaternion().angle_to(lt.basis.orthonormalized().get_rotation_quaternion()) / k60
				var mv := lo.origin.distance_to(lt.origin) / k60
				var ema_a: float = o[1]; var ema_p: float = o[2]
				if s.age > 0.5 and ((ang > deg_to_rad(25.0) and ang > ema_a * 5.0) or (mv > 0.12 and mv > ema_p * 5.0)):
					if t - float(s.get("pop_t", -9.0)) > 0.25:
						s.pop_t = t
						_ev("POP_HIT" if state.contains("stun") or state.contains("after_hit") else "POP", ty, s.id, rad_to_deg(ang) if ang > deg_to_rad(25.0) else mv, "%s|%s" % [state, p.name], on, dist)
				pl[pid] = [lt, lerpf(ema_a, ang, 0.1), lerpf(ema_p, mv, 0.1)]
			else: pl[pid] = [lt, 0.0, 0.0]
		if curve_f and ty == curve_type and (curve_id == 0 or curve_id == id):
			curve_id = id
			var pdeg := 0.0
			var plr = b.get("player")
			if plr is Node3D:
				var tp: Vector3 = (plr as Node3D).global_position - bt.origin
				pdeg = rad_to_deg(atan2(tp.x, tp.z))
			curve_f.store_line("%.3f\t%.1f\t%.1f\t%.2f\t%.2f\t%.1f\t%.2f\t%.4f\t%.4f\t%.1f\t%s" % [t, rad_to_deg(yaw), rad_to_deg(atan2(step.x, step.z)) if hstep > 0.002 else 0.0, hs, surf, rad_to_deg(asin(clampf(lean, -1, 1))), lat, hstep, want, pdeg, state])
		s.p = bt.origin; s.yaw = yaw
		bots[id] = s
	for id in bots.keys():
		if not seen.has(id): bots.erase(id)
	sum_t -= dt
	if sum_t <= 0.0: sum_t = 20.0; _summary()
	if secs > 0.0 and t >= secs: _summary(); get_tree().quit()

func _exit_tree() -> void:
	if out != "": _summary()

func _summary() -> void:
	var f := FileAccess.open(out + ".summary.txt", FileAccess.WRITE)
	f.store_line("type\ttracked\tsecs\tmove_s\tWOBBLE\twobble_per_move_min\tWOBBLE_HIT\tFLIP\tPOP\tPOP_HIT\tspin_bad_pct\tstill_spin_s\tbank_bad_pct\tSTUTTER_pct\tturn_deg_per_s")
	var ks := types.keys(); ks.sort()
	for k in ks:
		var s: Dictionary = types[k]
		f.store_line("%s\t%d\t%.0f\t%.0f\t%d\t%.2f\t%d\t%d\t%d\t%d\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f" % [k, s.tracked, s.secs, s.move_s, s.WOBBLE,
			s.WOBBLE / maxf(s.move_s / 60.0, 0.01), s.WOBBLE_HIT, s.FLIP, s.POP, s.POP_HIT, 100.0 * s.spin_bad / maxf(s.spin_s, 0.01), s.still_spin,
			100.0 * s.bank_bad / maxf(s.fly_s, 0.01), 100.0 * s.STUTTER / maxf(s.step_n, 1), rad_to_deg(s.turn_sum) / maxf(s.secs, 0.01)])
	f.close()
	if events: events.flush()
