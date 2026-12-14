extends Node
## sitlean373 logger (`--sitlean373-log=<dir>/<tag>`, `--sitlean373-secs=N` quits after N s). On the root.
## At 5 Hz, for every crowd person on a seat or a wall (sitlean373), measured from the scene itself (the body's
## model node, the bench's spot frame and the kit bench mesh's surfaces, rays at the wall), against the clip's own
## body profile (the worst case over that clip, retarget_cit.gd):
##   SIT_S / LEAN_S   seconds settled on a seat / against a wall; SEATS_USED / RAILS_USED: spots used 5 s or more
##   SINK / FLOAT     a seated body's underside more than 1 cm into the seat / more than 3 cm above it
##   BACK_IN          a seated body more than 1 cm into the backrest; FEET_IN: feet more than 2 cm into the floor
##   WALL_IN / WALL_OFF  a leaning body more than 1 cm into the wall / not touching it (more than 5 cm off)
##   YAW_OFF          a settled body turned more than 12 deg off its seat / wall
##   DOWNS / UPS / QUICK / POP  sit-downs and leans started, natural stand-ups, quick (yield) stand-ups, take-overs
##   ENDLESS          one person on a seat / wall for over 60 s
##   SYNC_UP          3+ people within 8 m getting up in the same 0.6 s with no danger near
## Each checked sample also notes the worst seat / back / wall gap in the summary (cm).
const SL := preload("res://scripts/level/sitlean373/sitlean373.gd")
const U := preload("res://scripts/level/use371/use371.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")
const B := 0.05
const Z0 := -1.0
var out := ""
var secs_cap := 0.0
var t := 0.0
var tick := 0.0
var sum_t := 30.0
var f_ev: FileAccess
var k := { SIT_S = 0.0, LEAN_S = 0.0, SINK = 0, FLOAT = 0, BACK_IN = 0, FEET_IN = 0, WALL_IN = 0, WALL_OFF = 0, YAW_OFF = 0,
	DOWNS = 0, UPS = 0, QUICK = 0, POP = 0, ENDLESS = 0, SYNC_UP = 0, CHECKS = 0, LEAN_CHECKS = 0 }
var worst := { seat_in = 0.0, seat_off = 0.0, back_in = 0.0, wall_in = 0.0, wall_off = 0.0 }
var spot_s := {}               # spot index -> seconds settled
var on_since := {}             # person id -> t settled
var flags := {}                # person id + kind -> active (events once per run of samples)
var ups: Array = []            # [t, pos]
var last_stats := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sitlean373-log="): out = a.substr(17)
		if a.begins_with("--sitlean373-secs="): secs_cap = a.substr(18).to_float()
	if out == "": queue_free(); return
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	f_ev = FileAccess.open(out + ".events.tsv", FileAccess.WRITE)
	f_ev.store_line("t\tevent\twho\tdetail\tx\tz")
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ev(e: String, who: String, detail: String, p: Vector3) -> void:
	f_ev.store_line("%.2f\t%s\t%s\t%s\t%.1f\t%.1f" % [t, e, who, detail, p.x, p.z])

func _once(key: String, on: bool) -> bool:
	var was: bool = flags.get(key, false)
	flags[key] = on
	return on and not was

func _process(dt: float) -> void:
	if f_ev == null or get_tree().paused: return
	t += dt
	if secs_cap > 0.0 and t > secs_cap: _summary(); f_ev.flush(); get_tree().quit(); return
	sum_t -= dt
	if sum_t <= 0.0: sum_t = 30.0; _summary(); f_ev.flush()
	tick -= dt
	if tick > 0.0: return
	tick = 0.2
	if SL.inst == null or U.inst == null: return
	_counts()
	_sample(0.2)

func _counts() -> void:
	var st: Dictionary = SL.inst.stats
	for key in ["sit", "lean", "ups", "quick", "pop"]:
		var d: int = int(st[key]) - int(last_stats.get(key, 0))
		if d <= 0: continue
		match key:
			"sit", "lean": k.DOWNS += d
			"ups": k.UPS += d
			"quick": k.QUICK += d
			"pop":
				k.POP += d
				for q in SL.inst.pops.slice(maxi(0, SL.inst.pops.size() - d)):
					_ev("POP", "-", "%s %s %s" % [q[3], q[1], q[2]], Vector3.ZERO)
	last_stats = st.duplicate()

func _sample(dt: float) -> void:
	var space := get_viewport().get_world_3d().direct_space_state
	var g: Dictionary = SL.inst.geom
	var seen := {}
	for p in SL.inst.active:
		if not p.has("sl") or not p.has("u371"): continue
		var sl: Dictionary = p.sl
		var id := str(p.node.get_instance_id())
		var node: Node3D = p.node
		var m: Node3D = sl.m
		if not is_instance_valid(m): continue
		var s: Dictionary = U.inst.spots[int(p.u371)]
		if sl.ph == "out" and _once(id + "up", true): ups.append([t, p.pos])
		if sl.ph != "on" or not p.get("active", true):          # (past the crowd's active range people stand frozen, by design)
			continue
		flags[id + "up"] = false
		seen[id] = true
		if not on_since.has(id): on_since[id] = t
		if t - float(on_since[id]) > 60.0 and _once(id + "endless", true): k.ENDLESS += 1; _ev("ENDLESS", id, sl.mode, p.pos)
		spot_s[int(p.u371)] = float(spot_s.get(int(p.u371), 0.0)) + dt
		var lib: AnimationLibrary = SL.lib_for(p.species)
		var fit: Dictionary = (lib.get_meta("fit") as Dictionary).get(String(p.anim).trim_prefix("sl/"), {})
		if fit.is_empty(): continue
		var kp: float = node.scale.y
		var fwd: Vector3 = node.global_basis.z; fwd.y = 0; fwd = fwd.normalized()
		var mp: Vector3 = m.global_position
		var want: Vector3 = sl.face
		var yaw_err := rad_to_deg(absf(fwd.signed_angle_to(want, Vector3.UP)))
		if _once(id + "yaw", yaw_err > 12.0):
			k.YAW_OFF += 1
			_ev("YAW_OFF", id, "%.0f deg (p.yaw %.2f node %.2f want %.2f, state %s %s)" % [yaw_err, float(p.yaw), node.rotation.y, atan2(want.x, want.z), p.state, p.anim], p.pos)
		if sl.mode == "sit":
			k.SIT_S += dt; k.CHECKS += 1
			var pr: Dictionary = s.prop
			var bk: float = float(pr.hx) / 0.98
			var az: Vector3 = pr.az
			var o: Vector3 = (pr.c as Vector3) - az * (float(g.cz) * bk); o.y = float(pr.base_y)
			var seat_y: float = o.y + float(g.seat_y) * bk
			var back0: float = float(g.back_z) * bk
			var depth: float = (float(g.front_z) - float(g.back_z)) * bk
			var hb: float = o.y + float(g.top_y) * bk
			var zb: float = (mp - o).dot(az) - back0          # body origin in front of the backrest
			var under: PackedFloat32Array = fit.under
			var behind: PackedFloat32Array = fit.behind
			var low := 99.0
			for i in under.size():
				var z := zb + kp * (Z0 + (i + 0.5) * B)
				if z < 0.0 or z > depth or under[i] > 90.0: continue
				low = minf(low, mp.y + kp * under[i])
			var gap := low - seat_y
			var bgap := 99.0
			for i in behind.size():
				var y := mp.y + kp * (i + 0.5) * B
				if y < seat_y + 0.02 or y > hb or behind[i] > 90.0: continue
				bgap = minf(bgap, zb + kp * behind[i])
			worst.seat_in = minf(worst.seat_in, gap); worst.seat_off = maxf(worst.seat_off, gap)
			if bgap < 90.0: worst.back_in = minf(worst.back_in, bgap)
			if _once(id + "sink", gap < -0.01): k.SINK += 1; _ev("SINK", id, "%.1f cm %s" % [gap * 100.0, p.anim], mp)
			if _once(id + "float", gap > 0.03): k.FLOAT += 1; _ev("FLOAT", id, "%.1f cm %s" % [gap * 100.0, p.anim], mp)
			if _once(id + "back", bgap < -0.01): k.BACK_IN += 1; _ev("BACK_IN", id, "%.1f cm %s" % [bgap * 100.0, p.anim], mp)
			var fy: float = mp.y + kp * float(fit.foot)
			var floor_y: float = float((s.pos as Vector3).y)
			if _once(id + "feet", fy < floor_y - 0.02): k.FEET_IN += 1; _ev("FEET_IN", id, "%.1f cm" % ((fy - floor_y) * 100.0), mp)
		else:
			k.LEAN_S += dt; k.LEAN_CHECKS += 1
			# the wall behind, by rays from in front of the body back through its height bands
			var behind2: PackedFloat32Array = fit.behind
			var wmin := 99.0
			var y := 0.075
			while y < kp * float(fit.top):
				var i := int(y / kp / B)
				if i < behind2.size() and behind2[i] < 90.0:
					var a: Vector3 = Vector3(mp.x, (s.pos as Vector3).y + y, mp.z) + fwd * 0.6
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - fwd * 2.0, 1))
					if not hit.is_empty():
						var wd: float = (a - (hit.position as Vector3)).dot(fwd) - 0.6     # wall's distance behind the body origin
						wmin = minf(wmin, wd + kp * behind2[i])
				y += B
			if wmin < 90.0:
				worst.wall_in = minf(worst.wall_in, wmin); worst.wall_off = maxf(worst.wall_off, wmin)
				if _once(id + "wallin", wmin < -0.01): k.WALL_IN += 1; _ev("WALL_IN", id, "%.1f cm %s" % [wmin * 100.0, p.anim], mp)
				if _once(id + "walloff", wmin > 0.05): k.WALL_OFF += 1; _ev("WALL_OFF", id, "%.1f cm %s" % [wmin * 100.0, p.anim], mp)
	for id in on_since.keys():
		if not seen.has(id): on_since.erase(id); flags[id + "endless"] = false
	# synchronous stand-ups
	while ups.size() > 0 and t - float(ups[0][0]) > 0.6: ups.pop_front()
	if ups.size() >= 3:
		var c: Vector3 = ups[ups.size() - 1][1]
		var n := 0
		for u in ups: n += 1 if (u[1] as Vector3).distance_to(c) < 8.0 else 0
		if n >= 3 and D364.danger_at(U.inst.crowd, c) == Vector3.INF:
			k.SYNC_UP += 1; _ev("SYNC_UP", "-", "%d" % n, c); ups.clear()

func _summary() -> void:
	var f := FileAccess.open(out + ".summary.tsv", FileAccess.WRITE)
	f.store_line("measure\tvalue")
	for key in k: f.store_line("%s\t%s" % [key, str(snappedf(float(k[key]), 0.01))])
	var seats := 0; var rails := 0
	for i in spot_s:
		if float(spot_s[i]) < 5.0: continue
		var kind: String = U.inst.spots[int(i)].kind if U.inst else ""
		if kind == "bench": seats += 1
		else: rails += 1
	f.store_line("SEATS_USED\t%d" % seats)
	f.store_line("RAILS_USED\t%d" % rails)
	for key in worst: f.store_line("WORST_%s_cm\t%.1f" % [key.to_upper(), float(worst[key]) * 100.0])
	f.store_line("SECS\t%.0f" % t)
	f.close()
