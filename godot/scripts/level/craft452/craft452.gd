extends Node
## craft452 (level 1): air traffic and sky craft move believably. Measured with craft452_log.gd over story-auto runs
## (report: /mnt/project-files/manager/craft452/report.md). Existing craft and code only; the movers keep their own
## scripts and this node adjusts them around their step (a pre pass before them, a post pass after them and sky208).
##   cars     the panic sky cars of a lane all fly one way, each at its own speed (16-26 m/s) in a random slot (+-3 m
##            sideways, +-2 m up), so faster cars flew straight through slower ones in the same slot (in the logger,
##            cars closer than a car's length to another in about 1 sample in 5). Now a car closing on the car ahead in
##            its slot eases to that car's speed and keeps a 9-14 m gap (a jam), and picks its own speed back up once
##            the road ahead is clear. Cars in other slots pass by as before.
##   ships    the take-off ships (shuttles, airships, freighters) were drawn for one frame at the far end of their last
##            climb when they relaunched (a 1.3-1.7 km jump), appeared from nothing on their pad in view, and about
##            half of the district launches began inside a district building and rose out through its roof. Now a
##            launch is placed where it will be drawn in the same frame, is picked again (up to 8 times) while its pad
##            is on screen within 500 m of the lens, starts on the roof of a building it would be inside (the roof is
##            its pad), and is turned to its way out before it shows.
##   evac     the evacuation shuttle appeared from nothing 115 m from Pier A and vanished 400 m out. It now comes in from
##            about 400 m out and leaves to about 800 m, growing in from / shrinking to a speck over its first / last
##            second (the way sky208 ends the far lanes).
## `--no-craft452` turns it all off.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-craft452")
const GAP := 9.0          # m kept behind the car ahead in the same slot
const LOOK := 26.0        # m ahead a car looks for one in its slot
const SLOT_SIDE := 2.4
const SLOT_UP := 1.7
const EASE := 7.0         # m/s2 a car changes speed by at most

var L: Node3D
var traffic: Node = null
var evac: Node = null
var sky208: Node = null
var _pre: Node = null
var _base := {}           # car index -> its own speed (abs); atmos497 writes it after the boss (jam easing: atmos497.gd _traffic_apply)
var _u := {}              # ship index -> last u
var _ev_state := ""
var _ev_t0 := 0.0
var stats := { follow = 0, relaunch = 0, repick = 0, roof = 0, evac = 0 }
var _log := OS.get_cmdline_user_args().has("--craft452-debug")
var _interp_done := false
var _lanes_done := false

class Pre extends Node:
	var c452
	func _process(dt: float) -> void: c452._cars_pre(dt)

func _ready() -> void:
	process_priority = 20
	_pre = Pre.new(); _pre.c452 = self; _pre.process_priority = -20; _pre.name = "Craft452Pre"
	add_child(_pre)

func _find() -> void:
	var P := L.get_node_or_null("Panic") if L else null
	if P == null and L: P = L.find_child("Panic", false, false)
	if P:
		traffic = P.get_node_or_null("Traffic")
		evac = P.get_node_or_null("Evac")
	if sky208 == null and L:
		for n in L.get_children():
			if n.get_script() and String(n.get_script().resource_path).ends_with("sky208/sky208.gd"): sky208 = n; break
		# the far airships out of sky208's box gather (it starts 3 s in): see real_boxes below
		if sky208 and not bool((sky208.get("stats") as Dictionary).get("ready", false)):
			var docks := _docks_anim(L)
			if docks:
				var sk: Array = sky208.get("_skip")
				for ln in docks.get("lanes"): sk.append(ln.node)
				stats["ships_unboxed"] = (docks.get("lanes") as Array).size()

# ------------------------------------------------------------------ cars: follow the car ahead in your slot
func _cars_pre(dt: float) -> void:
	if traffic == null or not is_instance_valid(traffic): _find()
	if traffic == null or not traffic.is_visible_in_tree(): return
	var cars: Array = traffic.cars
	var lanes: Array = traffic.lanes
	# per lane, the cars in lane mode in order along it
	var by := {}
	for i in cars.size():
		var c: Dictionary = cars[i]
		if not _base.has(i): _base[i] = absf(c.speed)
		if c.mode != "lane": continue
		if not by.has(c.lane): by[c.lane] = []
		by[c.lane].append(i)
	for li in by:
		var idx: Array = by[li]
		var ln: float = lanes[li].len
		var dir := signf(cars[idx[0]].speed)
		# positions along the travel direction
		idx.sort_custom(func(a, b): return fposmod(cars[a].d * dir, ln) < fposmod(cars[b].d * dir, ln))
		var n := idx.size()
		for k in n:
			var c: Dictionary = cars[idx[k]]
			var me := fposmod(c.d * dir, ln)
			var want: float = _base[idx[k]]
			# the nearest car ahead in my slot (wrapping round the loop)
			for j in range(1, n):
				var o: Dictionary = cars[idx[(k + j) % n]]
				var gap := fposmod(fposmod(o.d * dir, ln) - me, ln)
				if gap > LOOK: break
				if absf(float(o.side) - float(c.side)) > SLOT_SIDE or absf(float(o.up) - float(c.up)) > SLOT_UP: continue
				var lead := absf(float(o.speed))
				if gap < GAP + 5.0:
					want = minf(want, lead + (gap - GAP) * 1.2)
					stats.follow += 1
				break
			want = clampf(want, 4.0, _base[idx[k]])
			var cur := absf(float(c.speed))
			cur = move_toward(cur, want, EASE * dt)
			c.speed = dir * cur

# ------------------------------------------------------------------ after the movers
func _process(dt: float) -> void:
	if traffic == null or not is_instance_valid(traffic): _find()
	if traffic and traffic.is_visible_in_tree(): _ships()
	if evac and is_instance_valid(evac) and evac.is_visible_in_tree(): _evac(dt)

func _cam() -> Camera3D:
	return get_viewport().get_camera_3d()

func _seen(p: Vector3, far: float) -> bool:
	var cam := _cam()
	if cam == null: return false
	if cam.global_position.distance_to(p) > far: return false
	if cam.is_position_behind(p): return false
	return get_viewport().get_visible_rect().grow(80).has_point(cam.unproject_position(p))

var _real: Array = []
func _boxes() -> Array:
	if sky208 == null or not is_instance_valid(sky208): return []
	var st = sky208.get("stats")
	if not (st is Dictionary) or not st.get("ready", false): return []
	if _real.is_empty(): _real = real_boxes(L, sky208.get("boxes")); stats["ghost_boxes"] = (sky208.get("boxes") as Array).size() - _real.size()
	return _real

## the roof of a building the climb column would start inside (or the pad itself)
func _roof(p: Vector3, boxes: Array) -> float:
	var y := p.y
	for b in boxes:
		var bb := (b as AABB).abs()
		if bb.size.x < 2.0 or bb.size.z < 2.0: continue
		if p.x > bb.position.x and p.x < bb.end.x and p.z > bb.position.z and p.z < bb.end.z and bb.end.y > y - 1.0 and bb.position.y < y + 40.0:
			y = maxf(y, bb.end.y + 1.5)
	return y

func _ships() -> void:
	var ships: Array = traffic.ships
	var boxes := _boxes()
	if not _interp_done:
		# moved every drawn frame by traffic.gd: drawn as placed (with physics interpolation on they were blended
		# between ticks, a long streak on every relaunch)
		for sh in ships: (sh.node as Node3D).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_interp_done = true
	if not _lanes_done and not boxes.is_empty(): _lift_lanes(boxes)
	_lift_step(get_process_delta_time())
	for i in ships.size():
		var s: Dictionary = ships[i]
		var u0: float = _u.get(i, s.u)
		_u[i] = s.u
		if not (s.u < u0 - 0.5 or (s.u < 0.02 and u0 >= 1.0)): continue
		# a launch this frame
		stats.relaunch += 1
		var tries := 0
		while _seen(s.p0, 500.0) and tries < 8:
			traffic._launch(s); tries += 1; stats.repick += 1
		if not boxes.is_empty():
			var y := _roof(s.p0, boxes)
			if y > (s.p0 as Vector3).y + 0.1:
				var dy: float = y - (s.p0 as Vector3).y
				s.p0 = (s.p0 as Vector3) + Vector3(0, dy, 0); s.p1 = (s.p1 as Vector3) + Vector3(0, dy, 0)
				stats.roof += 1
		_u[i] = s.u
		var p: Vector3 = traffic._bez(s, minf(s.u, 1.0))
		s.last = p
		var n: Node3D = s.node
		n.position = p
		var out: Vector3 = ((s.p2 as Vector3) - (s.p0 as Vector3)) * Vector3(1, 0, 1)
		if out.length() > 1.0: n.basis = Basis.looking_at(out.normalized(), Vector3.UP)
		n.reset_physics_interpolation()

# ------------------------------------------------------------------ sky car lanes over buildings
## traffic.gd bends its lanes round its own far towers only; where a lane ran through a building (sky208's box list of
## solid things: piers, district blocks, vista islands) the cars flew through it. Once, when sky208 has its boxes: each
## lane is resampled every 4 m and lifted over what it would pass through (top + 4.5 m, wide enough for the cars' +-3 m
## slots), the lift eased in and out at no more than 1 in 3. Cars keep their place (d is kept as a share of the lane).
func _lift_lanes(boxes: Array) -> void:
	_lanes_done = true
	var lanes: Array = traffic.lanes
	var hi: Array = []
	for b in boxes:
		var bb := (b as AABB).abs()
		if bb.size.x > 1.0 and bb.size.z > 1.0 and bb.size.y > 1.0: hi.append(bb)
	var lifted := 0
	for li in lanes.size():
		var ln: Dictionary = lanes[li]
		var cv: Curve3D = ln.curve
		var L0: float = ln.len
		var n := int(L0 / 4.0)
		if n < 8: continue
		var pts: Array = []
		var need := PackedFloat32Array(); need.resize(n)
		var any := false
		for i in n:
			var p := cv.sample_baked(L0 * i / n, true)
			pts.append(p)
			var want := 0.0
			for bb in hi:
				var b := bb as AABB
				if p.x < b.position.x - 6.0 or p.x > b.end.x + 6.0 or p.z < b.position.z - 6.0 or p.z > b.end.z + 6.0: continue
				if p.y < b.position.y - 4.0 or p.y > b.end.y + 4.5: continue
				want = maxf(want, b.end.y + 4.5 - p.y)
			need[i] = want
			if want > 0.0: any = true
		if not any: continue
		# ease: a lift spreads to its neighbours at 1 in 3 (both ways round the loop)
		for pass_ in 2:
			for i in range(n * 2):
				var a := i % n; var b2 := (i + 1) % n
				need[b2] = maxf(need[b2], need[a] - 4.0 / 3.0)
			for i in range(n * 2, 0, -1):
				var a := i % n; var b2 := (i - 1 + n) % n
				need[b2] = maxf(need[b2], need[a] - 4.0 / 3.0)
		# and round off the ramps (no kink where a lift starts), never below what clears the building
		var raw := need.duplicate()
		for pass_ in 4:
			var sm := PackedFloat32Array(); sm.resize(n)
			for i in n:
				sm[i] = (need[(i - 2 + n) % n] + need[(i - 1 + n) % n] + need[i] + need[(i + 1) % n] + need[(i + 2) % n]) / 5.0
			for i in n: need[i] = maxf(sm[i], raw[i])
		_lifts.append({ li = li, pts = pts, need = need, bi = cv.bake_interval })
		lifted += 1
	if _log: print("[craft452] lanes lifted over buildings: %d of %d (%d far-airship ghost boxes left out)" % [lifted, lanes.size(), int(stats.get("ghost_boxes", 0))])
	stats["lanes"] = lifted

var _lifts: Array = []
var _lift_k := 0.0

## the lift rises in over LIFT_S seconds (the lane rebuilt each frame till then): cars already in the air climb to
## the new lane instead of jumping up to it
const LIFT_S := 4.0
func _lift_step(dt: float) -> void:
	if _lifts.is_empty() or _lift_k >= 1.0: return
	_lift_k = minf(_lift_k + dt / LIFT_S, 1.0)
	var k := smoothstep(0.0, 1.0, _lift_k)
	var lanes: Array = traffic.lanes
	for l in _lifts:
		var ln: Dictionary = lanes[int(l.li)]
		var pts: Array = l.pts; var need: PackedFloat32Array = l.need
		var c2 := Curve3D.new(); c2.bake_interval = float(l.bi)
		for i in pts.size(): c2.add_point((pts[i] as Vector3) + Vector3(0, need[i] * k, 0))
		c2.add_point((pts[0] as Vector3) + Vector3(0, need[0] * k, 0))
		var L0: float = ln.len
		var L1 := c2.get_baked_length()
		for c in traffic.cars:
			if int(c.lane) == int(l.li): c.d = fposmod(float(c.d), L0) / L0 * L1
		ln.curve = c2; ln.len = L1

# ------------------------------------------------------------------ the evacuation shuttle
func _evac(dt: float) -> void:
	var ship: Node3D = evac.ship
	var st: String = evac.state
	var dock: Vector3 = evac.DOCK
	if ship.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF:
		ship.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every drawn frame by evac.gd
	if st != _ev_state:
		if st == "arrive":
			evac.p_from = dock + ((evac.p_from as Vector3) - dock) * 3.5
			ship.position = evac.p_from
			stats.evac += 1
		elif st == "leave":
			evac.p_to = dock + ((evac.p_to as Vector3) - dock) * 2.0
		_ev_state = st
		_ev_t0 = 0.0
	_ev_t0 += dt
	var k := 1.0
	if st == "arrive": k = clampf(_ev_t0 / 1.0, 0.0, 1.0)
	elif st == "leave": k = clampf(float(evac.t) / 1.0, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var sc := Vector3.ONE * maxf(k, 0.001)
	if not ship.scale.is_equal_approx(sc): ship.scale = sc

# ------------------------------------------------------------------ sky208's box list without the far airships
## sky208 gathered its boxes while the far airships (docks/sky.gd, under SkyWorld, not under its skipped DocksAnim) stood
## somewhere on their lanes: each ship left a box on its lane that nothing is in. They are left out here (centre on a far
## lane line, ship-sized), so neither the car lift nor the take-off roofs go over a ship that has long gone.
static func real_boxes(L: Node, boxes: Array) -> Array:
	var docks := _docks_anim(L)
	if docks == null: return boxes
	var segs: Array = []
	for ln in docks.get("lanes"): segs.append([ln.a, ln.b])
	var r: Array = []
	for b in boxes:
		var bb := (b as AABB).abs()
		var c := bb.get_center()
		var ghost := false
		if bb.size.x < 45.0 and bb.size.z < 45.0 and bb.size.y < 25.0:
			for sg in segs:
				var a: Vector3 = sg[0]; var e: Vector3 = sg[1]
				var ab := Vector3(e.x - a.x, 0, e.z - a.z)
				var u := clampf(Vector3(c.x - a.x, 0, c.z - a.z).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var on := a.lerp(e, u)
				if Vector2(c.x - on.x, c.z - on.z).length() < 6.0 and absf(c.y - on.y) < 14.0: ghost = true; break
		if not ghost: r.append(b)
	return r

static func _docks_anim(L: Node) -> Node:
	if L == null: return null
	var d := L.find_child("DocksAnim", true, false)
	if d and d.get_script() and String(d.get_script().resource_path).ends_with("docks/anim.gd"): return d
	for n in L.find_children("*", "Node3D", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("docks/anim.gd"): return n
	return null

# ------------------------------------------------------------------ far airship lanes: drawn bent, and over a tower top
## The far airships (docks/sky.gd) are moved by DocksAnim in _physics_process along straight lanes. sky208 bends each
## lane sideways round what it crosses, but it writes the bent spot in _process: with physics interpolation on, what is
## drawn is the blend of the physics-tick spots, so the bend never showed (the log saw lane 3 run through the top of the
## east tower block, P(207,18.5,-57) S(35,33,35), ~440 frames a ship, and other lanes through what sky208 bent round).
## Here, each physics tick after DocksAnim, the ship is put on sky208's bent lane (the same sum sky208 does), and lifted
## over any box it would still cross: top + 3 m + half the biggest ship, the lift falling off at 1 in 3 outside the box
## (a slope, not a step), rising in over LIFT_S. Only boxes within 90 m of a lane are tested (found once).
var _far_boxes: Array = []
var _far_done := false
var _far_k := 0.0
const FAR_R := 10.0           # half the biggest freighter (22 m)

func _physics_process(dt: float) -> void:
	_far(dt)

func _far(dt: float) -> void:
	if not _far_done:
		var boxes := _boxes()
		if boxes.is_empty(): return
		_far_done = true
		process_physics_priority = 20      # after DocksAnim (0)
		var docks := _docks_anim(L)
		if docks == null: return
		for ln in docks.get("lanes"):
			var a: Vector3 = ln.a; var b: Vector3 = ln.b
			for bx in boxes:
				var bb := (bx as AABB).abs()
				if bb.size.x < 2.0 or bb.size.z < 2.0 or bb.size.y < 2.0 or _far_boxes.has(bb): continue
				var c := bb.get_center()
				var ab := Vector3(b.x - a.x, 0, b.z - a.z)
				var u := clampf(Vector3(c.x - a.x, 0, c.z - a.z).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var on := a.lerp(b, u)
				if Vector2(c.x - on.x, c.z - on.z).length() - bb.size.length() * 0.5 > 90.0: continue
				if on.y > bb.end.y + 30.0 or on.y < bb.position.y - 30.0: continue
				_far_boxes.append(bb)
		stats["far_boxes"] = _far_boxes.size()
		if _log: print("[craft452] far airships: %d boxes near their lanes" % _far_boxes.size())
	if sky208 == null or not is_instance_valid(sky208): return
	var A = sky208.get("_A")
	var tt: float = A.t if A else 0.0
	_far_k = minf(_far_k + dt / LIFT_S, 1.0)
	var k := smoothstep(0.0, 1.0, _far_k)
	if _far_lanes.is_empty():
		# take the far lanes over from sky208 (it wrote them between ticks, half the time over this tick's spot)
		var sl: Array = sky208.get("_lanes")
		if sl.is_empty(): return
		_far_lanes = sl.duplicate(); sl.clear()
		_far_smooth(_far_lanes)
	var lanes := _far_lanes
	for li in lanes.size():
		var e: Dictionary = lanes[li]
		var fp: Dictionary = _far_paths[li]
		var ln: Dictionary = e.ln
		var node := ln.node as Node3D
		if not is_instance_valid(node): continue
		# sky208._dock_lanes' spot on the bent lane (its bends rounded off)
		var sd: float = clampf(ln.u, 0.0, 1.0) * float(fp.len)
		var pts: PackedVector3Array = fp.pts; var cum: PackedFloat32Array = fp.cum
		var i := 1
		if C469.ON: i = C469.seg(cum, sd, int(fp.get("i", 1))); fp.i = i      # cpu469: from last tick's segment
		if not C469.ON or C469.CHECK:
			var i0 := 1
			while i0 < cum.size() - 1 and cum[i0] < sd: i0 += 1
			if C469.CHECK: C469.count("far_seg", i0 == i)
			i = i0
		var seg := maxf(cum[i] - cum[i - 1], 0.001)
		var p: Vector3 = pts[i - 1].lerp(pts[i], clampf((sd - cum[i - 1]) / seg, 0.0, 1.0))
		p.y += sin(tt * 0.4 + float(ln.bob)) * 1.5
		var lift := 0.0
		if C469.ON and not fp.has("bx"): fp.bx = C469.lane_boxes(pts, _far_boxes, FAR_R, 1.5)
		for bx in (fp.bx if C469.ON and not C469.CHECK else _far_boxes):   # cpu469: only the boxes that can lift this lane
			var bb := bx as AABB
			if p.y < bb.position.y - FAR_R or p.y > bb.end.y + FAR_R: continue
			var dx := maxf(maxf(bb.position.x - FAR_R - p.x, p.x - bb.end.x - FAR_R), 0.0)
			var dz := maxf(maxf(bb.position.z - FAR_R - p.z, p.z - bb.end.z - FAR_R), 0.0)
			lift = maxf(lift, bb.end.y + 3.0 + FAR_R * 0.5 - p.y - Vector2(dx, dz).length() / 3.0)
		if C469.CHECK:
			var l2 := 0.0
			for bx in fp.bx:
				var bb := bx as AABB
				if p.y < bb.position.y - FAR_R or p.y > bb.end.y + FAR_R: continue
				var dx := maxf(maxf(bb.position.x - FAR_R - p.x, p.x - bb.end.x - FAR_R), 0.0)
				var dz := maxf(maxf(bb.position.z - FAR_R - p.z, p.z - bb.end.z - FAR_R), 0.0)
				l2 = maxf(l2, bb.end.y + 3.0 + FAR_R * 0.5 - p.y - Vector2(dx, dz).length() / 3.0)
			C469.count("far_lift", maxf(l2, 0.0) == maxf(lift, 0.0))
		p.y += maxf(lift, 0.0) * k
		if not C495.ON: node.position = p     # perf495: written once, below, with its heading
		var v := float(ln.speed)
		if not C495.ON or i != int(fp.get("p495_i", -1)) or v != float(fp.p495_v):     # perf495: once per path leg
			fp.p495_t = _far_turn(pts, cum, i, float(e.d0), v); fp.p495_i = i; fp.p495_v = v
		var turn: Array = fp.p495_t
		if C495.CHECK: C495.count("far_turn", turn == _far_turn(pts, cum, i, float(e.d0), v))
		var yaw := lerp_angle(float(fp.yaw), float(turn[0]), FPS338.w(0.1, dt))
		var up := (fp.up as Vector3).lerp(turn[1], FPS338.w(0.15, dt)).normalized()
		if not C495.ON or yaw != float(fp.yaw) or up != fp.up or not fp.has("p495_b"):      # perf495: kept while it holds its heading
			fp.p495_b = _far_basis(up, yaw)
		fp.yaw = yaw; fp.up = up
		var bs: Basis = fp.p495_b
		if C495.CHECK: C495.count("far_basis", bs == _far_basis(up, yaw))
		# sky208's fade at the lane ends
		var f := smoothstep(0.0, 45.0, sd) * smoothstep(0.0, 45.0, float(fp.len) - sd)
		if f < 0.02:
			if C495.ON: node.position = p
			if node.visible: node.visible = false
		else:
			if not node.visible:
				if C495.ON: node.position = p
				node.visible = true; node.reset_physics_interpolation()
			if C495.ON: node.transform = Transform3D(bs.scaled_local(Vector3.ONE * f), p)
			else: node.basis = bs.scaled_local(Vector3.ONE * f)
		# back to the lane's start: drawn there at once (the tick blend would streak it back across the sky)
		if float(ln.u) < float(fp.u) - 0.5: node.reset_physics_interpolation()
		fp.u = float(ln.u)
		if _log and p.x > 200.0 and p.x < 250.0 and p.z > -65.0 and p.z < -15.0 and p.y < 70.0 and _tr < 30:
			_tr += 1; print("[craft452far] %s p %s lift %.1f k %.2f" % [node.name, p, lift, k])
var _tr := 0

## A far airship's heading and lean on leg `i` of its path: [yaw, up]
static func _far_turn(pts: PackedVector3Array, cum: PackedFloat32Array, i: int, d0: float, v: float) -> Array:
	var tg: Vector3 = pts[i] - pts[i - 1]
	# lean into the swing round a detour: the path's sideways pull (tangent change over two 10 m steps x speed^2), at
	# 0.8 of a plane's bank, at most 0.3 rad, eased
	var j0 := maxi(i - 1, 1); var j1 := mini(i + 1, pts.size() - 1)
	var t0 := (pts[j0] - pts[j0 - 1]).normalized()
	var t1 := (pts[j1] - pts[j1 - 1]).normalized()
	var span := maxf(0.5 * (cum[j1] + cum[j1 - 1] - cum[j0] - cum[j0 - 1]), 1.0)
	var lat := (t1 - t0) / span * v * v
	lat.y = 0.0
	var up := (Vector3.UP + lat / 9.8 * 0.8).normalized()
	var h := Vector3(up.x, 0.0, up.z)
	if h.length() > 0.2955: up = (h.normalized() * 0.2955 + Vector3.UP * 0.9553).normalized()   # at most 0.3 rad
	return [atan2(tg.x, tg.z) - d0, up]

static func _far_basis(up: Vector3, yaw: float) -> Basis:
	var lean := Basis()
	var ax := Vector3.UP.cross(up)
	if ax.length() > 1e-4: lean = Basis(ax.normalized(), Vector3.UP.angle_to(up))
	return lean * Basis(Vector3.UP, yaw)

## sky208's detours are offsets per 10 m with no easing, so the airships yawed hard where a detour starts and ends
## (5k "flat hard turns" in the log once the bend was drawn). The sideways offsets are rounded off (12 passes of a
## 1-2-1 average, never pulled back towards the lane where sky208 needed them most) and the length re-summed.
var _far_paths: Array = []
var _far_lanes: Array = []
const FPS338 := preload("res://scripts/level/fps338/fps338.gd")
const C495 := preload("res://scripts/level/perf495/perf495.gd")
const C469 := preload("res://scripts/level/cpu469/cpu469.gd")
func _far_smooth(lanes: Array) -> void:
	_far_paths.clear()
	for e in lanes:
		var ln: Dictionary = e.ln
		var a: Vector3 = ln.a; var b: Vector3 = ln.b
		var src: PackedVector3Array = e.pts
		var n := src.size() - 1
		var d := b - a; var nrm := Vector3(-d.z, 0, d.x).normalized()
		var off := PackedFloat32Array(); off.resize(n + 1)
		for i in n + 1: off[i] = (src[i] - a.lerp(b, float(i) / n)).dot(nrm)
		var raw := off.duplicate()
		for pass_ in 12:
			var sm := off.duplicate()
			for i in range(1, n): sm[i] = (off[i - 1] + 2.0 * off[i] + off[i + 1]) * 0.25
			off = sm
		for i in n + 1:
			# keep at least the detour sky208 found, on its side
			if absf(raw[i]) > 0.5 and absf(off[i]) < absf(raw[i]) and signf(off[i]) == signf(raw[i]): off[i] = raw[i]
		# round again over the kept peaks, without dropping below them
		for pass_ in 4:
			var sm := off.duplicate()
			for i in range(1, n): sm[i] = (off[i - 1] + 2.0 * off[i] + off[i + 1]) * 0.25
			for i in range(1, n): off[i] = sm[i] if absf(sm[i]) >= absf(raw[i]) or signf(sm[i]) != signf(raw[i]) or absf(raw[i]) <= 0.5 else raw[i]
		var pts := PackedVector3Array(); var cum := PackedFloat32Array(); var acc := 0.0
		for i in n + 1:
			var q: Vector3 = a.lerp(b, float(i) / n) + nrm * off[i]
			if i > 0: acc += q.distance_to(pts[i - 1])
			pts.append(q); cum.append(acc)
		_far_paths.append({ pts = pts, cum = cum, len = acc, u = 0.0, yaw = (ln.node as Node3D).rotation.y, up = Vector3.UP })
