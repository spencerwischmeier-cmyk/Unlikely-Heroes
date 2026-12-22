extends Node
## `--cam92-test` (headless, with --no-title --no-bots --no-cutscenes --no-capture --save=<name>): stands Vesk on a grid across the
## Junkyard and the Dock Plaza (the two fights the beta video showed blocked), settles the real camera rig at several view
## angles with cam92 off and then on, and counts the spots where scenery stands between the lens and his chest or head. A
## wall may block (the boom pulls in as far as it can); a small prop must be hidden by then. Then, with the view pointing
## up, clears the Plaza and checks the camera ends up level, not at the sky.

var _fails := 0
var _was := {}
var name_dbg := ""
var _ball := SphereShape3D.new()

func _check(name_: String, ok: bool) -> void:
	print("[cam92-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_ball.radius = 0.4
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _floor(space: PhysicsDirectSpaceState3D, x: float, y: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 4.0, z), Vector3(x, y - 3.0, z)); q.collision_mask = 1
	var h := space.intersect_ray(q)
	return h.position.y if (h and h.normal.y > 0.9) else NAN

## settle the rig at `pos` / `yaw`; returns [boom, raw_blocked, solid_blocked, unghosted_prop]
func _sample(cam, pl, pos: Vector3, yaw: float, c92_on: bool) -> Array:
	var dt := 1.0 / 60.0
	cam.yaw = yaw; cam.pitch = -0.08; cam.look_idle = 9.0
	cam._boom_len = 4.3; cam._occl_t = 0.0; cam._boom_v = 0.0; cam._clear_t = 0.0; cam._thr_w = 0.0; cam._quiet_t = 9.0; cam._scan_t = 0.0
	cam._zoom = Vector2.ZERO; cam._fo = Vector3.ZERO; cam._fo_v = Vector3.ZERO; cam._lead_v = Vector3.ZERO; cam.lead = Vector3.ZERO
	cam._cele_t = 0.0; cam._cele_k = 0.0; cam._ex_n = -1
	cam._c92 = (cam.C92.new() if c92_on else null)
	pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true; pl.riding = false
	pl.aim_hold = 0.0; pl.using_pad = false; pl.cam_hold = 0.0; pl.vis_off = Vector3.ZERO; pl.land_t = 0.0; pl.sliding = false
	cam._fall_from = pos.y; cam._ground_y = -INF
	cam.snap(pl)
	for i in 100:
		cam.update(dt, pl)
		cam.camera.global_position = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
	# keep stepping until the rig is at rest (boom no longer easing, no fade mid-way): a fixed 100 frames sampled some spots
	# while the boom was still creeping into a prop's line, a moment a real player never stays in
	var quiet := 0; var prev_b: float = cam.arm.spring_length
	for i in 600:
		cam.update(dt, pl)
		cam.camera.global_position = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
		var moving := absf(cam.arm.spring_length - prev_b) > 0.0002
		prev_b = cam.arm.spring_length
		if cam._c92:
			for e in cam._c92._act: if e.k > 0.05 and e.k < 0.75: moving = true
		quiet = 0 if moving else quiet + 1
		if quiet >= 30: break
	var cp: Vector3 = cam.camera.global_position
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var raw := 0; var solid := 0; var ghost := 0
	if cam._c92: cam._c92._budget = 999
	for hy in [1.0, 1.6]:
		var eye: Vector3 = pos + Vector3(0, hy, 0)
		var ex: Array[RID] = [pl.get_rid()]
		var q := PhysicsRayQueryParameters3D.create(cp, eye, 1, ex)
		var first := true
		for k in 6:
			var h := space.intersect_ray(q)
			if h.is_empty(): break
			if first: raw += 1; first = false
			var rid: RID = h.rid
			if cam._c92 == null or not cam._c92.is_prop(rid, h.collider):
				solid += 1
				if OS.get_cmdline_user_args().has("--cam92-dbg") and c92_on:
					var o: Object = h.collider
					print("  wall hit at ", pos, " yaw %.2f" % yaw, " cam ", cp.distance_to(eye), " by ", (o as Node).get_path() if o is Node else o, " ", h.position, " pivot ", cam.pitch_node.global_position, " cp ", cp, " boom ", cam.arm.spring_length, " body ", PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM), " sh ", PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(rid, 0)), PhysicsServer3D.shape_get_data(PhysicsServer3D.body_get_shape(rid, 0)))
				break
			# a prop in the way: it must be hidden (its mesh list's transparency is up)
			var e: Dictionary = cam._c92._ent.get(rid, {})
			if e.is_empty() or e.ms.is_empty() or e.k < 0.4:
				ghost += 1
				if OS.get_cmdline_user_args().has("--cam92-dbg"):
					var o2: Object = h.collider
					print("  prop not hidden at ", pos, " ", (o2 as Node).get_path() if o2 is Node else o2, " ent ", not e.is_empty(), " ms ", e.ms.size() if not e.is_empty() else -1, " k ", e.get("k", -1.0), " hold ", e.get("hold"), " on ", e.get("on"), " cp ", cp, " eye ", eye, " act ", cam._c92._act.size(), " tgt ", cam.target)
			ex.append(rid); q.exclude = ex
		if cam._c92 and cam.C92.on98():       # cam98: a visual-only pole / plant on the line must be hidden too
			for e in cam._c92.vis_blocking(cp, eye):
				if e.k < 0.4: ghost += 1; print("  visual not hidden at ", pos, " ", e.n.get_path(), " k ", e.k)
	if OS.get_cmdline_user_args().has("--cam92-dbg2") and c92_on and cam.arm.spring_length < 2.3:
		var qq := PhysicsShapeQueryParameters3D.new(); qq.collision_mask = 1; qq.exclude = cam._ex
		var sp := SphereShape3D.new(); qq.shape = sp
		var dir: Vector3 = cam.pitch_node.global_basis.z; var pv: Vector3 = cam.pitch_node.global_position
		var why := []
		for rad in [0.16, 1.1]:
			sp.radius = rad
			qq.transform = Transform3D(Basis(), pv); qq.motion = dir * 4.3
			var rr := space.cast_motion(qq)
			if rr.size() > 0 and rr[0] < 1.0:
				qq.transform = Transform3D(Basis(), pv + dir * 4.3 * (rr[0] + 0.02)); qq.motion = Vector3.ZERO
				var hh := space.intersect_shape(qq, 3)
				for h in hh:
					var rid2: RID = h.rid
					var sz := PhysicsServer3D.body_get_shape_count(rid2)
					why.append("r%.2f@%.2f %s sh%d %s ty%d %s mode%d" % [rad, rr[0], (h.collider as Node).get_path() if h.collider is Node else h.collider, sz, PhysicsServer3D.body_get_state(rid2, PhysicsServer3D.BODY_STATE_TRANSFORM).origin, PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(rid2, 0)), PhysicsServer3D.shape_get_data(PhysicsServer3D.body_get_shape(rid2, 0)), PhysicsServer3D.body_get_mode(rid2)])
		print("  TIGHT ", name_dbg, " ", pos, " boom %.2f " % cam.arm.spring_length, why)
	# cam113: a wall face within 0.6 m straight ahead of the lens fills the screen
	var ahead := 0
	var fw: Vector3 = -cam.pitch_node.global_basis.z
	var aq := PhysicsRayQueryParameters3D.create(cp, cp + fw * 0.6, 1, [pl.get_rid()])
	var ah := space.intersect_ray(aq)
	if not ah.is_empty():
		ahead = 1
		if cam._c92:
			var ae: Dictionary = cam._c92._ent.get(ah.rid, {})
			if cam._c92.is_prop(ah.rid, ah.collider) and not ae.is_empty() and ae.k >= 0.4: ahead = 0
	if ahead == 1 and OS.get_cmdline_user_args().has("--cam92-dbg3") and c92_on:
		print("  FACE AHEAD at ", pos, " yaw %.2f" % yaw, " boom %.2f" % cam.arm.spring_length, " lens ", cp, " hit ", ah.position, " by ", (ah.collider as Node).get_path() if ah.collider is Node else "?")
	if cam._c92: cam._c92.reset()
	return [cam.arm.spring_length, minf(raw, 1), minf(solid, 1), minf(ghost, 1), 1 if cam.arm.spring_length < 2.3 else 0, ahead]

func _grid(rect: Rect2, y: float, step: float) -> Array:
	var out: Array = []
	var space: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	var x := rect.position.x + 2.0
	while x < rect.end.x - 2.0:
		var z := rect.position.y + 2.0
		while z < rect.end.y - 2.0:
			var fy := _floor(space, x, y, z)
			if not is_nan(fy):
				# standing room: nothing solid at chest height
				var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = _ball; sq.collision_mask = 1
				var ok := true
				for hy in [0.5, 1.2, 1.9]:
					sq.transform = Transform3D(Basis(), Vector3(x, fy + hy, z))
					if not space.intersect_shape(sq, 1).is_empty(): ok = false
				if ok: out.append(Vector3(x, fy + 0.05, z))
			z += step
		x += step
	return out

## cam110: a scripted fight-like walk (Vesk strolls between standing spots, the view swings left and right and tilts) with the real
## rig, frame by frame: counts the frames the lens ends inside a collider or inside a prop that is not hidden, and the biggest
## one-frame boom extension
func _orbit(cam, pl, spots: Array, on_: bool, frames: int) -> Dictionary:
	var dt := 1.0 / 60.0
	cam._c92 = (cam.C92.new() if on_ else null)
	cam._ex_n = -1; cam._boom_len = 4.3; cam._boom_v = 0.0; cam._occl_t = 0.0; cam._clear_t = 0.0
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var sq := PhysicsShapeQueryParameters3D.new(); sq.collision_mask = 1; sq.shape = _ball
	var small := SphereShape3D.new(); small.radius = 0.03; sq.shape = small
	var near_bad := 0; var near_shown := 0; var fq := PhysicsShapeQueryParameters3D.new(); fq.collision_mask = 1; var fball := SphereShape3D.new(); fball.radius = 0.05; fq.shape = fball
	var bad := 0; var bad_wall := 0; var bad_prop := 0; var worst_ext := 0.0; var prev := -1.0; var shown := 0
	var si := 0; var pos: Vector3 = spots[0]; var tgt: Vector3 = spots[1]
	pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true
	cam.yaw = 0.3; cam.pitch = -0.08; cam.look_idle = 9.0
	# (cam496: being put here from the last area is not a drop off a ledge; body414 would push the boom out for 1.5 s)
	cam.set_meta(&"b414_gy", pos.y); cam.set_meta(&"b414_drop", -100.0)
	cam.snap(pl)
	Game.input_locked = true
	for f in frames:
		var t := f * dt
		var d := tgt - pos
		if d.length() < 0.3:
			si = (si + 7) % spots.size(); tgt = spots[si]
		else:
			pos += d.normalized() * minf(6.5 * dt, d.length())
		pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true
		cam.yaw = 0.3 + sin(t * 0.9) * 2.4 + t * 0.35
		cam.pitch = -0.08 + sin(t * 1.3) * 0.22
		cam.look_idle = 0.0
		cam.update(dt, pl)
		var cp: Vector3 = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
		cam.camera.global_position = cp
		var ex: Array[RID] = [pl.get_rid()]
		sq.transform = Transform3D(Basis(), cp); sq.exclude = ex
		var inside := false
		# (a frame where the pivot itself sits in a solid is the walk's fault, Vesk can't be there: skip it)
		var pq0 := PhysicsShapeQueryParameters3D.new(); pq0.collision_mask = 1; pq0.shape = small; pq0.exclude = ex
		pq0.transform = Transform3D(Basis(), cam.pitch_node.global_position)
		var pin0 := false
		for h0 in space.intersect_shape(pq0, 4):
			if not (cam._c92 and cam._c92.is_prop(h0.rid, h0.collider)): pin0 = true
		for h in ([] if pin0 else space.intersect_shape(sq, 8)):
			var rid: RID = h.rid
			if cam._c92:
				cam._c92._budget = 999
				if cam._c92.is_prop(rid, h.collider):
					var e: Dictionary = cam._c92._ent.get(rid, {})
					if not e.is_empty() and e.k >= 0.4: continue
					bad_prop += 1; inside = true; break
			if cam.arm.spring_length > 0.12: bad_wall += 1; inside = true
			break
		if not inside and cam._c92 and cam.C92.on98():
			for e in cam._c92._reg:
				if e.box.has_point(cp) and e.k < 0.4:
					bad_prop += 1; inside = true
					if OS.get_cmdline_user_args().has("--cam92-dbg") and shown < 6:
						shown += 1
						print("  lens in visual ", (e.n as Node).get_path(), " frame ", f, " k %.2f hold %.2f on %s" % [e.k, e.hold, e.on], " in near ", cam._c92._near.has(e), " near n ", cam._c92._near.size(), " lens ", cp, " pivot ", cam.pitch_node.global_position, " dist %.1f" % (e.c as Vector3).distance_to(cam.pitch_node.global_position), " box ", e.box)
					break
		if inside:
			bad += 1
			if shown < 6 and OS.get_cmdline_user_args().has("--cam92-dbg"):
				shown += 1
				var hs := space.intersect_shape(sq, 4)
				var pq := PhysicsShapeQueryParameters3D.new(); pq.collision_mask = 1; pq.shape = small; pq.exclude = ex; pq.transform = Transform3D(Basis(), cam.pitch_node.global_position)
				var pin := space.intersect_shape(pq, 4).size()
				print("  lens inside at frame ", f, " ", cp, " boom %.2f" % cam.arm.spring_length, " vesk ", pos, " pivot-inside ", pin, " by ", hs.map(func(h): return [(h.collider as Node).get_path() if h.collider is Node else 0, PhysicsServer3D.body_get_state(h.rid, PhysicsServer3D.BODY_STATE_TRANSFORM).origin, cam._c92.is_prop(h.rid, h.collider) if cam._c92 else -1]))
		# cam113: nothing solid (or an unhidden mesh) within near + 0.05 m straight ahead of the lens
		var fwd: Vector3 = -cam.pitch_node.global_basis.z
		fq.transform = Transform3D(Basis(), cp); fq.motion = fwd * 0.12; fq.exclude = ex
		var near_hit := false
		if not pin0 and cam.arm.spring_length > 0.3:      # (a lens squeezed to 0.05 m between two walls is a spot, not a frame we can help)
			var rr := space.cast_motion(fq)
			if rr.size() > 0 and rr[0] < 1.0:
				# (the 0.05 sphere starts clear; find what it ran into and let a hidden prop go)
				fq.transform = Transform3D(Basis(), cp + fwd * 0.12 * (rr[0] + 0.01)); fq.motion = Vector3.ZERO
				near_hit = false
				for hh in space.intersect_shape(fq, 4):
					var hrid: RID = hh.rid
					if cam._c92 and cam._c92.is_prop(hrid, hh.collider):
						var ee: Dictionary = cam._c92._ent.get(hrid, {})
						if not ee.is_empty() and ee.k >= 0.4: continue
					near_hit = true
					if OS.get_cmdline_user_args().has("--cam92-dbg"): print("  near hit by ", (hh.collider as Node).get_path() if hh.collider is Node else "?", " prop ", cam._c92.is_prop(hrid, hh.collider) if cam._c92 else -1, " ent ", cam._c92._ent.get(hrid, {}).get("k", "none") if cam._c92 else "-", " groups ", (hh.collider as Node).get_groups() if hh.collider is Node else "")
			if not near_hit and cam._c92 and cam.C92.on98():
				for e2 in cam._c92._reg:
					if e2.k < 0.4 and e2.box.intersects_segment(cp, cp + fwd * 0.12) != null: near_hit = true
		if near_hit:
			near_bad += 1
			if near_shown < 5 and OS.get_cmdline_user_args().has("--cam92-dbg"):
				near_shown += 1; print("  surface right ahead at frame ", f, " lens ", cp, " boom %.2f" % cam.arm.spring_length, " vesk ", pos)
		var bl: float = cam.arm.spring_length
		if prev >= 0.0: worst_ext = maxf(worst_ext, bl - prev)
		prev = bl
	if cam._c92: cam._c92.reset()
	return {bad = bad, wall = bad_wall, prop = bad_prop, ext = worst_ext, near = near_bad}

## Readiness, not a wall-clock guess: the level, player and camera exist, and the scene tree has stopped growing (late area
## builds add their props over several frames) for 2 s of physics frames in a row. Counted in physics frames, so a slow or
## loaded machine waits longer in wall time but sees the same finished world.
func _wait_ready() -> void:
	while Game.level == null or Game.player == null or Game.cam == null or Game.level.get("zones") == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var last := -1; var stable := 0
	for i in 3600:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		var n := get_tree().get_node_count()
		if n == last: stable += 1
		else: stable = 0; last = n
		if stable >= 120: break
	print("[cam92-test] world ready after settling (%d nodes, stable %d frames)" % [last, stable])

## Moving bodies on the world layer (a lift, a tweened platform) are not scenery: their phase when the test starts would
## decide whether a spot reads as walled-in. Park them off the world layer for the run (and say how many).
func _park_movers(rects: Array) -> int:
	var space: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	var n := 0
	for r in rects:
		var q := PhysicsShapeQueryParameters3D.new(); q.collision_mask = 1
		var bs := BoxShape3D.new(); bs.size = Vector3(r.size.x + 8.0, 80.0, r.size.y + 8.0); q.shape = bs
		q.transform = Transform3D(Basis(), Vector3(r.get_center().x, 10.0, r.get_center().y)); q.exclude = [Game.player.get_rid()]
		for h in space.intersect_shape(q, 512):
			var o: Object = h.collider
			if o is CollisionObject3D and PhysicsServer3D.body_get_mode(h.rid) != PhysicsServer3D.BODY_MODE_STATIC:
				if (o as CollisionObject3D).collision_layer & 1 and not o.is_in_group("targets"):
					print("[cam92-test] parked mover ", (o as Node).get_path()); (o as CollisionObject3D).collision_layer &= ~1; n += 1
	return n

func _run() -> void:
	await _wait_ready()
	var pl = Game.player; var cam = Game.cam
	pl.set_physics_process(false); Game.input_locked = true
	await _frames(3)
	var L = Game.level
	var junk: Rect2 = Rect2()
	for z in L.zones: if z.id == "junkyard": junk = z.rect
	_park_movers([junk, L.islands.plaza, L.islands.pier_a])
	await _frames(2)
	# the camera's own lazy scan may have walked a half-built level: forget it and scan the finished one in full
	cam.C92._scan_i = 0; cam.C92._reg.clear(); cam.C92._stk.clear()
	cam.C92.new().scan(0, true)
	print("[cam92-test] cam98 visual-only occluders found: ", cam.C92._reg.size())
	var areas := {junkyard = [junk, 0.1, 4.0], plaza = [L.islands.plaza, 0.1, 4.0], docks = [L.islands.pier_a, 0.1, 2.0]}
	var res := {}
	for name_ in areas:
		name_dbg = name_
		var spots := _grid(areas[name_][0], areas[name_][1], areas[name_][2])
		print("[cam92-test] ", name_, ": ", spots.size(), " spots x 6 views")
		for on_ in [false, true]:
			var n := 0; var face := 0; var tight := 0; var raw := 0; var solid := 0; var ghost := 0; var boom := 0.0
			for s in spots:
				for k in 6:
					var r := _sample(cam, pl, s, k * TAU / 6.0 + 0.3, on_)
					if OS.get_cmdline_user_args().has("--cam92-spots"):
						var key := "%s_%s_%d" % [name_, s, k]
						if not on_: _was[key] = r[0]
						elif _was.get(key, 9.0) < 2.3 and r[0] > 3.5: print("  SPOT ", name_, " ", s, " yaw %.2f" % (k * TAU / 6.0 + 0.3), " boom ", _was[key], " -> ", r[0])
					n += 1; face += int(r[5]); tight += int(r[4]); boom += r[0]; raw += int(r[1]); solid += int(r[2]); ghost += int(r[3])
			res["%s_%s" % [name_, on_]] = {face = face, n = n, tight = tight, raw = raw, solid = solid, ghost = ghost, boom = boom / maxf(n, 1)}
			print("[cam92-test] %s cam92 %s: %d views, boom avg %.2f m, line blocked %d (%.1f%%), by walls %d, props not hidden %d, boom pulled in under 2.4 m: %d, a face within 0.6 m ahead of the lens: %d" % [
				name_, "ON " if on_ else "off", n, boom / maxf(n, 1), raw, 100.0 * raw / maxf(n, 1), solid, ghost, tight, face])
	for name_ in areas:
		var a: Dictionary = res[name_ + "_false"]; var b: Dictionary = res[name_ + "_true"]
		_check("%s: every view with a prop in the way is hidden (%d not), nothing blocked by a wall (%d)" % [name_, b.ghost, b.solid], b.ghost == 0 and b.solid == 0)
		_check("%s: fewer views pulled in tight by scenery (%d -> %d of %d)" % [name_, a.tight, b.tight, b.n], b.tight <= a.tight)
		_check("%s: wall-blocked views stay under 3%% (%d of %d)" % [name_, b.solid, b.n], b.solid <= int(ceil(0.03 * b.n)))
		_check("%s: no wall face fills the screen right ahead of the lens (%d of %d views)" % [name_, b.face, b.n], b.face <= int(ceil(0.005 * b.n)))
		_check("%s: the lens is no closer in than before (boom %.2f vs %.2f m)" % [name_, b.boom, a.boom], b.boom >= a.boom - 0.05)
	# cam110: the lens never ends a frame inside solid geometry or an unhidden prop
	var oc := Vector3(L.islands.plaza.get_center().x, 0.1, L.islands.plaza.get_center().y)
	var ospots := _grid(L.islands.plaza, 0.1, 3.0)
	ospots.sort_custom(func(a, b): return atan2(a.z - oc.z, a.x - oc.x) < atan2(b.z - oc.z, b.x - oc.x))
	var jspots := _grid(junk, 0.1, 3.0)
	jspots.sort_custom(func(a, b): return atan2(a.z - junk.get_center().y, a.x - junk.get_center().x) < atan2(b.z - junk.get_center().y, b.x - junk.get_center().x))
	var dspots := _grid(L.islands.pier_a, 0.1, 3.0)
	var dc: Vector2 = L.islands.pier_a.get_center()
	dspots.sort_custom(func(a, b): return atan2(a.z - dc.y, a.x - dc.x) < atan2(b.z - dc.y, b.x - dc.x))
	for pair in [["plaza", ospots], ["junkyard", jspots], ["docks", dspots]]:
		if pair[1].size() < 8: continue
		var o_off := _orbit(cam, pl, pair[1], false, 2400)
		var o_on := _orbit(cam, pl, pair[1], true, 2400)
		print("[cam92-test] orbit ", pair[0], ": frames with the lens inside geometry: off %d (walls %d, props %d), ON %d (walls %d, props %d); biggest one-frame boom extension: off %.3f m, ON %.3f m; frames with a surface within 0.17 m ahead of the lens: off %d, ON %d" % [o_off.bad, o_off.wall, o_off.prop, o_on.bad, o_on.wall, o_on.prop, o_off.ext, o_on.ext, o_off.near, o_on.near])
		_check("orbit %s: no surface right in front of the lens (%d frames)" % [pair[0], o_on.near], o_on.near == 0)
		_check("orbit %s: the lens is never inside a wall or an unhidden prop (%d frames)" % [pair[0], o_on.bad], o_on.bad == 0)
		_check("orbit %s: the boom never extends more than 0.12 m in one frame (%.3f)" % [pair[0], o_on.ext], o_on.ext <= 0.12)
	# after the Plaza clear: the view was left pointing at the sky
	var pc := Vector3(L.islands.plaza.get_center().x, 0.1, L.islands.plaza.get_center().y)
	var spots2 := _grid(Rect2(pc.x - 3, pc.z - 3, 6, 6), 0.1, 3.0)
	if not spots2.is_empty(): pc = spots2[0]
	for on_ in [false, true]:
		cam._c92 = cam.C92.new() if on_ else null
		cam._cele_t = 0.0; cam._cele_k = 0.0; cam._thr_w = 0.0
		pl.global_position = pc; pl.grounded = true; pl.velocity = Vector3.ZERO
		cam.yaw = PI; cam.pitch = 0.5; cam.look_idle = 9.0
		cam.snap(pl)
		Game.input_locked = false
		Game.zone_cleared.emit("plaza")
		for i in 360: cam.update(1.0 / 60.0, pl)
		var up: float = -cam.camera.global_basis.z.y
		print("[cam92-test] after the plaza clear, cam92 %s: pitch %.2f, lens looks %s (y %.2f), boom %.2f" % ["ON" if on_ else "off", cam.pitch, "UP" if up > 0.0 else "level/down", up, cam.arm.spring_length])
		if on_: _check("after the plaza clear the view is level, not on the sky (pitch %.2f, aim y %.2f)" % [cam.pitch, up], cam.pitch < 0.0 and up < 0.0)
	print("[cam92-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails else 0)
