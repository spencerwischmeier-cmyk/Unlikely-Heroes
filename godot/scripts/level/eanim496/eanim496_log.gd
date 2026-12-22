extends Node
## eanim496 logger (dev only): rollers and the Work Crew as they are DRAWN, frame by frame (interpolated transforms), so it can be
## compared at 30, 40 and 60 fps (`--fixed-fps N`). `--eanim496-log=<out.tsv>`; use with `--eanim495-drive=roller,plated` / `crew`.
## Events: SLIDE (an unbroken spell of 0.1 s or more in which the ball's contact point skids over 25% of the ground covered, on the
## floor, moving over 0.6 m/s): value = m skidded; TURN (the head turns faster than 600 deg/s against the body for a drawn
## frame): value = deg in that frame. Summary rows (kind, SUM): metres rolled, metres skidded, % of time sliding, top turn deg/s.
var out := ""
var trace := OS.get_cmdline_user_args().has("--eanim496-trace")
var t := 0.0
var st := {}
var sum := {}
var rows: Array = []

func _ready() -> void:
	process_priority = 100000
	for a in OS.get_cmdline_user_args(): if a.begins_with("--eanim496-log="): out = a.get_slice("=", 1)
	if OS.get_cmdline_user_args().has("--eanim496-drive") or OS.get_cmdline_user_args().has("--eanim496-drive=crew"): _drive()

func _process(dt: float) -> void:
	if dt <= 0.0: return
	t += dt
	if Engine.time_scale < 0.5: st.clear(); return      # hit-stop: nothing moves, a rate means nothing
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") != false or not (b.kind() in ["roller", "crew_roller"]) or b.ball == null: continue
		_one(b, dt)
	for id in st.keys(): if st[id].t < t - 0.0001: _end(st[id]); st.erase(id)

func _tag(b: Node) -> String:
	var s := String(b.state) if b.get("state") != null else ("build" if b.build_t > 0.0 else ("wind" if b.shoot_t >= 0.0 else "move"))
	var ph := int((b.get_meta("f228") as Dictionary).ph) if b.has_meta("f228") else -1
	return "%s%s%s%s%s" % [s, " notice" if ph == 1 else (" idle" if ph == 0 else ""), " stun" if b.stun > 0.0 else "", " dazed" if float(b.get("daze") if b.get("daze") != null else 0.0) > 0.0 else "", " held" if b.paused() else ""]

func _one(b: Node3D, dt: float) -> void:
	var id := b.get_instance_id()
	var k: String = "plated" if b.get("plated") == true else b.kind()
	var x: Transform3D = (b.ball as Node3D).get_global_transform_interpolated()
	var o := x.origin
	var pb: Basis = ((b.ball as Node3D).get_parent() as Node3D).get_global_transform_interpolated().basis      # (a squashed model skews x: take the turn apart from the squash)
	var q := pb.get_rotation_quaternion() * (pb.inverse() * x.basis).get_rotation_quaternion()
	var cap: Node3D = b.cap
	var yaw: float = cap.get_global_transform_interpolated().basis.orthonormalized().get_euler().y
	var root_p := b.get_global_transform_interpolated().origin
	if not sum.has(k): sum[k] = { roll = 0.0, skid = 0.0, time = 0.0, bad = 0.0, turn = 0.0, over = 0 }
	var u: Dictionary = sum[k]
	if st.has(id):
		var s: Dictionary = st[id]
		var mv: Vector3 = root_p - (s.p as Vector3); mv.y = 0.0
		var d := mv.length()
		var tag := _tag(b)
		if d < 2.0 and b.is_on_floor() and s.fl:
			# where the point that touched the floor last frame is now
			var r := E496.height(b, s.bm)
			var c: Vector3 = (q * (s.q as Quaternion).inverse()) * Vector3(0, -r, 0) - Vector3(0, -r, 0)
			var arc := 1.0
			var a: float = (s.q as Quaternion).angle_to(q)
			if a > 0.01: arc = (a * 0.5) / sin(a * 0.5)      # chord -> arc: a big turn in one frame isn't a skid
			var dc: Vector3 = o - (s.o as Vector3); dc.y = 0.0
			var skid := Vector2(dc.x + c.x * arc / maxf(0.2, cos(a * 0.5)), dc.z + c.z * arc / maxf(0.2, cos(a * 0.5))).length()
			if d / dt > 0.6:
				u.roll += d; u.skid += skid; u.time += dt
				if skid > 0.25 * d: u.bad += dt; s.run += skid; s.rt += dt; s.tag = tag
				else: _end(s)
			else: _end(s)
		else: _end(s)
		if k == "crew_roller":      # when the crew notices, starts fighting, winds up and fires (attack timing must not move)
			var c: Node = get_tree().get_first_node_in_group("crews")
			var ph := int((c.get_meta("f228") as Dictionary).ph) if c and c.has_meta("f228") else -1
			if ph != s.get("ph", ph): rows.append([t, k, "PHASE", float(ph), "id %d" % id])
			var cs := String(c.state) if c else ""
			if cs != s.get("cs", cs): rows.append([t, k, "STATE", 0.0, cs])
			s.cs = cs
			var w: bool = b.shoot_t >= 0.0
			if w != s.get("w", w): rows.append([t, k, "WINDUP" if w else "FIRE", b.shoot_t, "id %d" % id])
			s.ph = ph; s.w = w
		var dy := absf(rad_to_deg(angle_difference(s.yaw, yaw)))
		u.turn = maxf(u.turn, dy / dt)
		if trace and tag.begins_with("fuse") and d < 2.0: rows.append([t, k, "TRACE", d, "ball %.3f turn %.3f r %.3f fl %s model %.3f lean %s sc %.2f" % [Vector2(o.x - s.o.x, o.z - s.o.z).length(), (s.q as Quaternion).angle_to(q), E496.height(b, s.bm), b.is_on_floor(), (b.model as Node3D).position.length(), str(b.model.rotation.snapped(Vector3.ONE * 0.01)), b.model.scale.y]])
		if dy / dt > 600.0: u.over += 1; rows.append([t, k, "TURN", dy, tag])
		s.p = root_p; s.o = o; s.q = q; s.yaw = yaw; s.fl = b.is_on_floor(); s.t = t
	else: st[id] = { k = k, p = root_p, o = o, q = q, yaw = yaw, fl = false, t = t, run = 0.0, rt = 0.0, tag = "", bm = B355.ball_mesh(b.ball) }

func _end(s: Dictionary) -> void:
	if s.rt >= 0.1: rows.append([t, s.k, "SLIDE", s.run, "%.2fs %s" % [s.rt, s.tag]])
	s.run = 0.0; s.rt = 0.0

func _exit_tree() -> void:
	if out == "": return
	var f := FileAccess.open(out, FileAccess.WRITE)
	for r in rows: f.store_line("%.2f\t%s\t%s\t%.3f\t%s" % r)
	for k in sum:
		var u: Dictionary = sum[k]
		f.store_line("0\t%s\tSUM\t%.1f\tm rolled, %.1f m skidded (%.1f%%), sliding %.1f%% of the time, top turn %.0f deg/s, frames over 600 deg/s %d" % [k, u.roll, u.skid, 100.0 * u.skid / maxf(0.01, u.roll), 100.0 * u.bad / maxf(0.01, u.time), u.turn, u.over])

const E496 := preload("res://scripts/level/eanim496/eanim496.gd")
const B355 := preload("res://scripts/level/botmove355/botmove355.gd")

# ---- driver: `--eanim496-drive` (with --no-title --no-cutscenes --no-bots). Rollers left to light their fuse, bots that notice Vesk
# with their heads turned away, and Vesk put on the far side of bots that are rolling at him. About 40 s.
func _wait(s: float) -> void:
	for i in int(s * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if Game.combat: Game.combat.hull = Game.combat.max_hull

func _put(kind: String, n: int, d: float) -> Array:
	var p: Node3D = Game.player
	var f := -get_viewport().get_camera_3d().global_basis.z; f.y = 0; f = f.normalized()
	var l: Array = []
	for i in n:
		var at := p.global_position + f * d + Vector3(f.z, 0, -f.x) * (i - (n - 1) * 0.5) * 2.0
		var b: Node = Game.main.spawn_bot(kind, at, Rect2(at.x - 20, at.z - 20, 40, 40))
		if b.get("members") != null: l.append_array(b.members)
		else: l.append(b)
	return l

func _drive() -> void:
	await _wait(6.0)
	var home: Vector3 = Game.player.global_position
	var crew_only := OS.get_cmdline_user_args().has("--eanim496-drive=crew")
	for i in (0 if crew_only else 2):
		var a := _put("roller" if i == 0 else "plated", 2, 5.0)
		await _wait(5.0)
		for b in a: if is_instance_valid(b) and not b.dead: b.die(true)
		await _wait(0.5)
	for kind in (["crew"] if crew_only else ["roller", "plated", "crew"]):
		var l := _put(kind, 2 if kind != "crew" else 1, 14.0 if kind != "crew" else 12.5)
		var done := false
		for i in 900:                         # until it notices: that moment its head is facing the other way
			await get_tree().physics_frame
			for b in l:
				var m: Node = b if kind != "crew" else get_tree().get_first_node_in_group("crews")
				if m and m.has_meta("f228") and int((m.get_meta("f228") as Dictionary).ph) == 0:
					if b.is_on_floor() and i > 260:
						var to: Vector3 = Game.player.global_position - b.global_position
						b.cap.rotation.y = atan2(-to.x, -to.z)
						if b.get("face_dir") != null: b.face_dir = -to.normalized()
						if i == 300: (m.get_meta("f228") as Dictionary)["alerted"] = true
				elif m and i > 300: done = true
			if done: break
		await _wait(2.0 if kind != "crew" else 7.0)
		var mid := Vector3.ZERO
		var n := 0
		for b in l: if is_instance_valid(b) and not b.dead: mid += b.global_position; n += 1
		if n > 0:
			mid /= n
			Game.player.global_position = home + (mid - home) * 1.8 + Vector3(0, 0.2, 0)      # Vesk is behind them now
			Game.player.reset_physics_interpolation()
		await _wait(2.5)
		for b in l: if is_instance_valid(b) and not b.dead: b.die(true)
		Game.player.global_position = home; Game.player.reset_physics_interpolation()
		await _wait(0.6)
	print("[eanim496-drive] done t=%.1f" % t)
	get_tree().quit()
