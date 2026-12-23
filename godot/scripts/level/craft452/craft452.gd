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
const P496 := preload("res://scripts/level/perf496/perf496.gd")
const F615 := preload("res://scripts/level/first615/first615.gd")
const L764 := preload("res://scripts/level/l764/l764.gd")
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
	func _process(dt: float) -> void:
		var t0 := Time.get_ticks_usec(); c452._cars_pre(dt)
		if P496.LOG: P496.spent("craft452 cars", t0)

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
const O702 := preload("res://scripts/level/o702/o702.gd")
func _cars_pre(frame: float) -> void:
	var dt := O702.follow(frame)      # o702: a few times less often
	if dt <= 0.0: return
	if traffic == null or not is_instance_valid(traffic): _find()
	if traffic == null or not traffic.is_visible_in_tree(): return
	var cars: Array = traffic.cars
	var lanes: Array = traffic.lanes
	if P496.ON: _cars496(cars, lanes, dt); return
	_cars_old(cars, lanes, dt)

func _cars_old(cars: Array, lanes: Array, dt: float) -> void:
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

## perf496: the same rule on the same order, without a script comparator: each car's place on its lane is worked out once
## a frame, and last frame's order is kept while it still holds (from whichever car leads now). Two cars at the very
## same place: that lane is sorted the old way (sort_custom's own order among equals).
var _ord := {}               # lane -> its cars, in order along it
var _mode := PackedByteArray()   # 1: the car was in lane mode
func _cars496(cars: Array, lanes: Array, dt: float) -> void:
	var olds: Array = []
	if P496.CHECK:
		var keep := []
		for c in cars: keep.append(c.speed)
		_cars_old(cars, lanes, dt)
		for i in cars.size(): olds.append(cars[i].speed); cars[i].speed = keep[i]
	var same := _mode.size() == cars.size()
	if not same: _mode.resize(cars.size())
	for i in cars.size():
		var c: Dictionary = cars[i]
		if not _base.has(i): _base[i] = absf(c.speed)
		var m := 1 if c.mode == "lane" else 0
		if m != _mode[i]: _mode[i] = m; same = false
	if not same:
		_ord.clear()
		for i in cars.size():
			if _mode[i] == 0: continue
			var li = cars[i].lane
			if not _ord.has(li): _ord[li] = PackedInt32Array()
			var l: PackedInt32Array = _ord[li]; l.append(i); _ord[li] = l
	for li in _ord:
		var idx: PackedInt32Array = _ord[li]
		var ln: float = lanes[li].len
		var n := idx.size()
		var dir := signf(cars[idx[0]].speed)
		var at := PackedFloat64Array(); at.resize(n)
		for k in n: at[k] = fposmod(cars[idx[k]].d * dir, ln)
		if not _in_order(at):
			idx = _sorted496(idx, at, cars, dir, ln)
			for k in n: at[k] = fposmod(cars[idx[k]].d * dir, ln)
			_ord[li] = idx
		for k in n:
			var c: Dictionary = cars[idx[k]]
			var me := at[k]
			var own: float = _base[idx[k]]
			var want := own
			for j in range(1, n):
				var q := (k + j) % n
				var gap := fposmod(at[q] - me, ln)
				if gap > LOOK: break
				var o: Dictionary = cars[idx[q]]
				if absf(float(o.side) - float(c.side)) > SLOT_SIDE or absf(float(o.up) - float(c.up)) > SLOT_UP: continue
				if gap < GAP + 5.0:
					want = minf(want, absf(float(o.speed)) + (gap - GAP) * 1.2)
					stats.follow += 1
				break
			c.speed = dir * move_toward(absf(float(c.speed)), clampf(want, 4.0, own), EASE * dt)
	if P496.CHECK:
		for i in cars.size(): P496.check("craft452 cars", olds[i] == cars[i].speed)

static func _in_order(at: PackedFloat64Array) -> bool:
	for k in range(1, at.size()): if at[k] <= at[k - 1]: return false
	return true

func _sorted496(idx: PackedInt32Array, at: PackedFloat64Array, cars: Array, dir: float, ln: float) -> PackedInt32Array:
	# nearly in order (one passed another, or the leader came round): each car is put in from the back
	var n := idx.size()
	var r := idx.duplicate(); var a := at.duplicate()
	var s := 0
	for k in range(1, n): if a[k] < a[k - 1]: s = k; break
	r = r.slice(s) + r.slice(0, s); a = a.slice(s) + a.slice(0, s)
	for k in range(1, n):
		var v := a[k]; var q := r[k]; var j := k - 1
		while j >= 0 and a[j] > v: a[j + 1] = a[j]; r[j + 1] = r[j]; j -= 1
		a[j + 1] = v; r[j + 1] = q
	if _in_order(a): return r
	var l: Array = Array(idx); l.sort()
	l.sort_custom(func(x, y): return fposmod(cars[x].d * dir, ln) < fposmod(cars[y].d * dir, ln))
	return PackedInt32Array(l)

# ------------------------------------------------------------------ after the movers
func _process(dt: float) -> void:
	if not P496.LOG: _post(dt); return
	var t0 := Time.get_ticks_usec(); _post(dt); P496.spent("craft452 ships", t0)

func _post(dt: float) -> void:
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

var _pads: L764.Pads = null      # l764: clear ways up for the take-off ships
var _pad_i := 0
func _ready_pads(ships: Array) -> void:
	if _pads == null: _pads = L764.Pads.new(L, sky208); if _log: print("[l764] pads ", _pads.stats)
	elif _pad_i < ships.size():      # the ones that were on their way before the city was known, one a frame
		var s: Dictionary = ships[_pad_i]; _pad_i += 1
		if s.u < 1.0 and not s.get("home", false) and not _seen(s.node.position, 500.0) and not _pads.clear(traffic, s): _hold(s)

func _hold(s: Dictionary) -> void:
	s.u = 1.0; s.wait = 1.0; (s.node as Node3D).visible = false

var _real: Array = []
## spike498: starts the worker thread's lists once, takes them over when they are done
var _setup: S498.Setup = null
var _step: S498.Step = null
func _setup_done() -> bool:
	if _setup == null:
		_setup = S498.Setup.new()
		_setup.start(sky208.get("boxes"), _docks_anim(L))
	if not _setup.done(): return false
	_real = _setup.real; stats["ghost_boxes"] = _setup.boxes.size() - _real.size()
	if S498.CHECK: S498.check("boxes", _real == real_boxes(L, sky208.get("boxes")))
	return true

const R495 := preload("res://scripts/level/roam495/roam495.gd")
func _boxes() -> Array:
	if sky208 == null or not is_instance_valid(sky208): return []
	var st = sky208.get("stats")
	if not (st is Dictionary) or not st.get("ready", false): return []
	if S498.ON and _real.is_empty() and not _setup_done(): return []      # spike498: the one-off lists on a worker thread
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
	if not _lanes_done and not boxes.is_empty():
		if P496.THREAD: _lift496(boxes)
		else: _lift_lanes(boxes)
	_lift_step(get_process_delta_time())
	if L764.ON:
		if not boxes.is_empty(): _ready_pads(ships)
		elif sky208 and is_instance_valid(sky208): traffic.ship_t = maxf(traffic.ship_t, 0.5)      # no launches before the city is known
	for i in ships.size():
		var s: Dictionary = ships[i]
		var u0: float = _u.get(i, s.u)
		_u[i] = s.u
		if not (s.u < u0 - 0.5 or (s.u < 0.02 and u0 >= 1.0)): continue
		# a launch this frame
		stats.relaunch += 1
		if _pads:
			var t0 := Time.get_ticks_usec()
			var ok := _pads.launch(traffic, s, _seen.bind(500.0), R495.coming_home())
			if _log: print("[l764] launch %s %s %d us %s" % [s.kind, "home" if R495.coming_home() else "out", Time.get_ticks_usec() - t0, _pads.stats])
			if not ok: _hold(s); _u[i] = s.u; continue
		var tries := 0
		while _pads == null and _seen(s.p0, 500.0) and tries < 8:
			traffic._launch(s); tries += 1; stats.repick += 1
		if _pads == null and not boxes.is_empty():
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
	_lift_out(_lift_calc(_lift_in(boxes)))

## perf496: the lanes against the 900+ boxes took ~300 ms in one frame. The lanes are sampled here as before, the
## comparing is done on a worker thread, and the lift starts rising a few frames later.
var _lift_task := -1
var _lift_got: Array = []
func _lift496(boxes: Array) -> void:
	if _lift_task == -1:
		var job := _lift_in(boxes); var got := _lift_got
		_lift_task = WorkerThreadPool.add_task(func(): got.append(_lift_calc(job)), false, "craft452 lanes")
		return
	if not WorkerThreadPool.is_task_completed(_lift_task): return
	WorkerThreadPool.wait_for_task_completion(_lift_task); _lift_task = -1
	_lanes_done = true
	_lift_out(_lift_got[0]); _lift_got = []

func _exit_tree() -> void:
	if _setup: _setup.cancel()
	if _step: _step.cancel()
	if _lift_task != -1: WorkerThreadPool.wait_for_task_completion(_lift_task); _lift_task = -1

## [[lane, its bake interval, points every 4 m] ..., boxes], plain values only
func _lift_in(boxes: Array) -> Array:
	var lanes: Array = traffic.lanes
	var hi: Array = []
	for b in boxes:
		var bb := (b as AABB).abs()
		if bb.size.x > 1.0 and bb.size.z > 1.0 and bb.size.y > 1.0: hi.append(bb)
	var ls: Array = []
	for li in lanes.size():
		var ln: Dictionary = lanes[li]
		var cv: Curve3D = ln.curve
		var L0: float = ln.len
		var n := int(L0 / 4.0)
		if n < 8: continue
		var pts: Array = []
		for i in n: pts.append(cv.sample_baked(L0 * i / n, true))
		ls.append([li, cv.bake_interval, pts])
	return [ls, hi, lanes.size()]

static func _lift_calc(job: Array) -> Array:
	var hi: Array = job[1]
	var out: Array = []
	for l in job[0]:
		var li: int = l[0]
		var pts: Array = l[2]
		var n := pts.size()
		var need := PackedFloat32Array(); need.resize(n)
		var any := false
		for i in n:
			var p: Vector3 = pts[i]
			var want := 0.0
			for bb in hi:
				var b := bb as AABB
				if p.x < b.position.x - 6.0 or p.x > b.end.x + 6.0 or p.z < b.position.z - 6.0 or p.z > b.end.z + 6.0: continue
				if p.y < b.position.y - 4.0 or p.y > b.end.y + 4.5: continue
				want = maxf(want, b.end.y + 4.5 - p.y)
			if want > 0.0 and L764.ON:      # up there it may meet another one (a dome on the tower it clears)
				for pass_ in 3:
					var was := want
					for b: AABB in hi:
						if p.x < b.position.x - 6.0 or p.x > b.end.x + 6.0 or p.z < b.position.z - 6.0 or p.z > b.end.z + 6.0: continue
						if p.y + want >= b.position.y - 4.0 and p.y + want < b.end.y + 4.5: want = b.end.y + 4.5 - p.y
					if want == was: break
			need[i] = want
			if want > 0.0: any = true
		if not any: continue
		if L764.ON and (pts[0] as Vector3).y < 0.0:      # the low lane under the islands
			var low := _dip(pts, hi, need)
			for i in n: if low[i] > 0.0: need[i] = 0.0
			need = _lift_ease(need); low = _lift_ease(low)
			for i in n: need[i] -= low[i]
		else: need = _lift_ease(need)
		out.append({ li = li, pts = pts, need = need, bi = l[1] })
	return [out, job[2]]

static func _lift_ease(need: PackedFloat32Array) -> PackedFloat32Array:
	var n := need.size()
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
	return need

## l764: how far down each point of a lane goes to pass under what is in its way, 0 where over it is the shorter way (or the
## cloud sea is too near)
const SEA := -62.0
static func _dip(pts: Array, hi: Array, need: PackedFloat32Array) -> PackedFloat32Array:
	var low := PackedFloat32Array(); low.resize(pts.size())
	for i in pts.size():
		if need[i] <= 0.0: continue
		var p: Vector3 = pts[i]
		var y := p.y
		for pass_ in 3:      # down there it may meet another one
			var was := y
			for b: AABB in hi:
				if p.x < b.position.x - 6.0 or p.x > b.end.x + 6.0 or p.z < b.position.z - 6.0 or p.z > b.end.z + 6.0: continue
				if y > b.position.y - 4.5 and y <= b.end.y + 4.5: y = b.position.y - 4.6
			if y == was: break
		if y > SEA and p.y - y < need[i]: low[i] = p.y - y
	return low

func _lift_out(got: Array) -> void:
	_lifts = got[0]
	var lifted := _lifts.size()
	if _log: print("[craft452] lanes lifted over buildings: %d of %d (%d far-airship ghost boxes left out)" % [lifted, int(got[1]), int(stats.get("ghost_boxes", 0))])
	stats["lanes"] = lifted

var _lifts: Array = []
var _lift_k := 0.0

## the lift rises in over LIFT_S seconds (the lane rebuilt each frame till then): cars already in the air climb to
## the new lane instead of jumping up to it
const LIFT_S := 4.0
func _lift_step(dt: float) -> void:
	if S498.ON: _lift_worker(dt); return
	if _lifts.is_empty() or _lift_k >= 1.0: return
	_lift_k = minf(_lift_k + dt / LIFT_S, 1.0)
	var k := smoothstep(0.0, 1.0, _lift_k)
	var lanes: Array = traffic.lanes
	for l in _lifts:
		var ln: Dictionary = lanes[int(l.li)]
		var pts: Array = l.pts; var need: PackedFloat32Array = l.need
		var c2: Curve3D = l.get("cv") if P496.ON else null      # perf496: one curve per lane, only its lifted points moved
		if c2 == null:
			c2 = Curve3D.new(); c2.bake_interval = float(l.bi)
			for i in pts.size(): c2.add_point((pts[i] as Vector3) + Vector3(0, need[i] * k, 0))
			c2.add_point((pts[0] as Vector3) + Vector3(0, need[0] * k, 0))
			l.cv = c2
			var up := PackedInt32Array()
			for i in pts.size(): if need[i] != 0.0: up.append(i)
			l.up = up
		else:
			for i in l.up: c2.set_point_position(i, (pts[i] as Vector3) + Vector3(0, need[i] * k, 0))
			c2.set_point_position(pts.size(), (pts[0] as Vector3) + Vector3(0, need[0] * k, 0))
		if P496.CHECK:
			var c3 := Curve3D.new(); c3.bake_interval = float(l.bi)
			for i in pts.size(): c3.add_point((pts[i] as Vector3) + Vector3(0, need[i] * k, 0))
			c3.add_point((pts[0] as Vector3) + Vector3(0, need[0] * k, 0))
			P496.check("craft452 lane curve", c3.get_baked_points() == c2.get_baked_points() and c3.get_baked_up_vectors() == c2.get_baked_up_vectors())
		var L0: float = ln.len
		var L1 := c2.get_baked_length()
		for c in traffic.cars:
			if int(c.lane) == int(l.li): c.d = fposmod(float(c.d), L0) / L0 * L1
		ln.curve = c2; ln.len = L1

## spike498: the same steps, the curves built and baked on a worker thread and put in a frame later
func _lift_worker(dt: float) -> void:
	if _lifts.is_empty() or (_lift_k >= 1.0 and _step == null): return
	_lift_k = minf(_lift_k + dt / LIFT_S, 1.0)
	if _step == null: _step = S498.Step.new()
	elif _step.busy(): return
	else:
		if S498.CHECK and _step.k > 0.98:
			for i in _lifts.size():
				S498.check("lane %d" % int(_lifts[i].li), S498.Step.curve(_lifts[i], _step.k).get_baked_points() == (_step.out[i][1] as Curve3D).get_baked_points())
		_step.put(traffic.lanes, traffic.cars)
		if _step.k >= 1.0: _step = null; return
	_step.start(_lifts, smoothstep(0.0, 1.0, _lift_k))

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
	var d: Node = preload("res://scripts/level/o1051/o1051.gd").named(L, "DocksAnim")      # o1051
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
	if not P496.LOG: _far(dt); return
	var t0 := Time.get_ticks_usec(); _far(dt); P496.spent("craft452 far", t0)


func _far(dt: float) -> void:
	if not _far_done:
		var boxes := _boxes()
		if boxes.is_empty(): return
		_far_done = true
		process_physics_priority = 20      # after DocksAnim (0)
		var docks := _docks_anim(L) if not S498.ON else instance_from_id(_setup.docks_id) as Node      # spike498: found once
		if docks == null: return
		for ln in docks.get("lanes"):
			if S498.ON and not S498.CHECK: _far_boxes = _setup.far; break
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
		if S498.CHECK and S498.ON: S498.check("far boxes", _far_boxes == _setup.far)
		stats["far_boxes"] = _far_boxes.size()
		if _log: print("[craft452] far airships: %d boxes near their lanes" % _far_boxes.size())
		if F615.ON: return               # first615: the lanes a tick later
	if sky208 == null or not is_instance_valid(sky208): return
	var A = sky208.get("_A")
	var tt: float = A.t if A else 0.0
	_far_k = minf(_far_k + dt / LIFT_S, 1.0)
	var k := smoothstep(0.0, 1.0, _far_k)
	if _far_lanes.is_empty():
		# take the far lanes over from sky208 (it wrote them between ticks, half the time over this tick's spot)
		var sl: Array = sky208.get("_lanes")
		if sl.is_empty(): return
		if F615.ON and _far_paths.is_empty(): _far_smooth(sl); return      # first615: worked out this tick, taken over in the next
		_far_lanes = sl.duplicate(); sl.clear()
		O702.took(_far_lanes)
		if _far_paths.size() != _far_lanes.size(): _far_smooth(_far_lanes)
	if P496.ON:
		if not P496.CHECK: _far_step(tt, k, dt); return
		_far_old(tt, k, dt)
		var was := []
		for e in _far_lanes: was.append([e.ln.node.transform, e.ln.node.visible] if is_instance_valid(e.ln.node) else [])
		_far_step(tt, k, dt)
		for i in was.size():
			var n = _far_lanes[i].ln.node
			if is_instance_valid(n): P496.check("craft452 far", was[i][1] == n.visible and (not n.visible or was[i][0] == n.transform))
		return
	_far_old(tt, k, dt)

## perf496: _far_old's sums for each far airship, with its numbers held in a typed record, and only the boxes that can
## lift it on the 10 m of lane it is on (cpu469's rule for the whole lane, asked per leg, once)
class Far extends RefCounted:
	var ln: Dictionary
	var node: Node3D
	var pts: PackedVector3Array
	var cum: PackedFloat32Array
	var length := 0.0
	var d0 := 0.0
	var bob := 0.0
	var boxes: Array = []
	var legs: Array = []        # leg -> its boxes, or null while not asked
	var i := 1
	var turned := -1            # the leg yaw_to / up_to are for
	var v := 0.0
	var yaw_to := 0.0
	var up_to := Vector3.UP
	var yaw := 0.0
	var up := Vector3.UP
	var based := false
	var basis := Basis()
	var u := 0.0
	var yaw_c := 0.0            # (o836's check)
	var up_c := Vector3.UP
const O836 := preload("res://scripts/level/o836/o836.gd")
const G836 := preload("res://scripts/level/o836/group836.gd")
var _o836: G836
var _fars: Array[Far] = []

func _far_step(tt: float, k: float, dt: float) -> void:
	if _fars.is_empty():
		for li in _far_lanes.size():
			var e: Dictionary = _far_lanes[li]; var fp: Dictionary = _far_paths[li]
			var r := Far.new()
			r.ln = e.ln; r.node = r.ln.node if is_instance_valid(r.ln.node) else null
			r.pts = fp.pts; r.cum = fp.cum; r.length = float(fp.len); r.d0 = float(e.d0); r.bob = float(r.ln.bob)
			r.yaw = float(fp.get("yaw0", fp.yaw)); r.boxes = C469.lane_boxes(r.pts, _far_boxes, FAR_R + 0.02, 1.5); r.legs.resize(r.cum.size())
			_fars.append(r)
	var wy := FPS338.w(0.1, dt); var wu := FPS338.w(0.15, dt)
	if O836.ON: _far_rest(tt, k, dt, wy, wu); return
	for r in _fars: _far_put(r, tt, k, wy, wu)

## o836: the ones in the picture, and one of the others
func _far_rest(tt: float, k: float, dt: float, wy: float, wu: float) -> void:
	if _o836 == null:
		_o836 = G836.new()
		for r in _fars:
			if not is_instance_valid(r.node): continue
			var e := G836.rest_of(r.node, r)
			e.r = maxf(e.r / maxf(r.node.global_basis.get_scale().x, 0.01), FAR_R)      # (it may be a speck at its lane's end)
			_o836.items.append(e); r.yaw_c = r.yaw
	if O836.CHECK:
		for e in _o836.items:
			var r: Far = e.own
			G836.V.in_picture("far airship", e)
			var turn := _far_turn(r.pts, r.cum, C469.seg(r.cum, clampf(r.ln.u, 0.0, 1.0) * r.length, r.i), r.d0, float(r.ln.speed))
			r.yaw_c = lerp_angle(r.yaw_c, float(turn[0]), wy); r.up_c = r.up_c.lerp(turn[1], wu).normalized()
	_o836.tick(dt)
	for e in _o836.todo:
		var r: Far = e.own
		var gone := _o836.clock - e.last
		if gone < dt * 1.5: _far_put(r, tt, k, wy, wu)
		else:
			# a new leg of its path since: the old one's heading until it got there
			var sd := clampf(float(r.ln.u), 0.0, 1.0) * r.length
			var i := C469.seg(r.cum, sd, r.i)
			if i != r.turned and r.turned >= 0:
				var on := (floorf((sd - r.cum[i - 1]) / maxf(float(r.ln.speed) * r.length / float(r.ln.len) * dt, 1e-6)) + 1.0) * dt
				if on < gone - dt * 0.5:
					r.yaw = lerp_angle(r.yaw, r.yaw_to, FPS338.w(0.1, gone - on)); r.up = r.up.lerp(r.up_to, FPS338.w(0.15, gone - on)).normalized()
					r.based = false; gone = on
			_far_put(r, tt, k, FPS338.w(0.1, gone), FPS338.w(0.15, gone))
		_o836.put(e)
		if O836.CHECK and not e.asleep:
			var by := maxf(absf(angle_difference(r.yaw, r.yaw_c)), r.up.distance_to(r.up_c))
			G836.V.count("far airship", by < 0.01, by)

func _far_put(r: Far, tt: float, k: float, wy: float, wu: float) -> void:
	var node := r.node
	if not is_instance_valid(node): return
	var u := float(r.ln.u)
	var sd := clampf(u, 0.0, 1.0) * r.length
	var i := C469.seg(r.cum, sd, r.i); r.i = i
	var seg := maxf(r.cum[i] - r.cum[i - 1], 0.001)
	var p := r.pts[i - 1].lerp(r.pts[i], clampf((sd - r.cum[i - 1]) / seg, 0.0, 1.0))
	p.y += sin(tt * 0.4 + r.bob) * 1.5
	if r.legs[i] == null: r.legs[i] = C469.lane_boxes(PackedVector3Array([r.pts[i - 1], r.pts[i]]), r.boxes, FAR_R + 0.02, 1.51)
	var lift := 0.0
	for bb: AABB in r.legs[i]:
		if p.y < bb.position.y - FAR_R or p.y > bb.end.y + FAR_R: continue
		var dx := maxf(maxf(bb.position.x - FAR_R - p.x, p.x - bb.end.x - FAR_R), 0.0)
		var dz := maxf(maxf(bb.position.z - FAR_R - p.z, p.z - bb.end.z - FAR_R), 0.0)
		lift = maxf(lift, bb.end.y + 3.0 + FAR_R * 0.5 - p.y - Vector2(dx, dz).length() / 3.0)
	p.y += lift * k
	var v := float(r.ln.speed)
	if i != r.turned or v != r.v:
		var turn := _far_turn(r.pts, r.cum, i, r.d0, v)
		r.turned = i; r.v = v; r.yaw_to = float(turn[0]); r.up_to = turn[1]
	var yaw := lerp_angle(r.yaw, r.yaw_to, wy)
	var up := r.up.lerp(r.up_to, wu).normalized()
	if not r.based or yaw != r.yaw or up != r.up: r.based = true; r.basis = _far_basis(up, yaw)
	r.yaw = yaw; r.up = up
	var f := smoothstep(0.0, 45.0, sd) * smoothstep(0.0, 45.0, r.length - sd)
	if f < 0.02:
		node.position = p
		if node.visible: node.visible = false
	else:
		if not node.visible: node.position = p; node.visible = true; node.reset_physics_interpolation()
		node.transform = Transform3D(r.basis.scaled_local(Vector3.ONE * f), p)
	if u < r.u - 0.5: node.reset_physics_interpolation()
	r.u = u

func _far_old(tt: float, k: float, dt: float) -> void:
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
const S498 := preload("res://scripts/level/spike498/spike498.gd")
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
		_far_paths.append({ pts = pts, cum = cum, len = acc, u = 0.0, yaw = (ln.node as Node3D).rotation.y, yaw0 = (ln.node as Node3D).rotation.y, up = Vector3.UP })
