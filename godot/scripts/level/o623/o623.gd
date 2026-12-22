extends RefCounted
## o623 (2026-12-22; `--no-o623` = off, PC only like the layers it serves): the far city and sky (atmos496, 499, 500, 501) for
## less script time, and without their bursts (everything a layer owns used to be written in one frame, 4 to 10 times a second).
##   Trails   atmos499's contrails: they all drift downwind at one speed, so the node drifts (every 0.045 s, in smaller steps than
##            before) and a segment is rewritten only for its slow widening and fading: 10 times a second in its first 3 s,
##            then twice a second, a few at a time.
##   Windows  atmos496's facade windows: only those due to switch, easing, or touched by atmos501 are looked at.
##   Ships    atmos500's climbing ships: the hull's turn is worked out once a climb (it never changes on the way up)
##            and each is moved every other frame (0.27 m, 500 m and more away).
## atmos501 passes on only the windows whose outage changed, and once the power is out it steps only the flickering ones.
## Same seeds, same draws, same pictures. Check: `--o623-check` (o623_check.gd) compares old and new values in one process.
const BEAT := 0.045          # s between two handfuls: many tiny ones cost more than a few small ones
static var ON := not OS.get_cmdline_user_args().has("--no-o623")

# ------------------------------------------------------------------ atmos499
class Seg:
	var i := 0
	var t0 := 0.0
	var at := Vector3.ZERO      # in the drifting node
	var bx := Vector3.ZERO      # along the trail
	var ac := Vector3.ZERO      # across it, 1 m
	var life := 0.0
	var f := 0.0
	var tr: Dictionary
	var s: Dictionary

class Trails:
	const DRIFT := 1.4          # m/s downwind
	const YOUNG := 3.0          # s: a new segment fades in over 2.5
	const SLOW := 0.5           # s between two looks at an older one
	var a                       # atmos499
	var mm: MultiMesh
	var wind: Vector3
	var young: Array[Seg] = []
	var old: Array[Seg] = []
	var cur := 0
	var owed := 0.0
	var ty := 0.0
	var box := AABB()
	var tb := 0.0
	var wait := 0.0

	func _init(atmos) -> void: a = atmos; mm = a._mm; wind = a._wind; box = a._mi.custom_aabb

	func add(tr: Dictionary, s: Dictionary) -> void:
		tr.live = int(tr.get("live", 0)) + 1
		var g := Seg.new(); g.tr = tr; g.s = s; g.i = s.i; g.t0 = s.t0; g.life = tr.life; g.f = tr.f
		var d: Vector3 = tr.dir
		g.at = (s.c as Vector3) - wind * (DRIFT * g.t0); g.bx = d * (a.SEG * 1.02); g.ac = d.cross(Vector3.UP)
		(young if a._t - g.t0 < YOUNG else old).append(g)
		_write(g, a._t)

	func clear() -> void:
		young.clear(); old.clear(); cur = 0

	func step(d: float) -> void:
		wait += d
		if wait < BEAT: return
		var dt := wait; wait = 0.0
		var t: float = a._t
		var off := wind * (DRIFT * t)
		a._mi.position = off
		tb -= dt
		if tb <= 0.0: tb = 10.0; a._mi.custom_aabb = AABB(box.position - off, box.size)     # stays over the islands while the node drifts on
		ty -= dt
		if ty <= 0.0:
			ty = 0.1
			for k in range(young.size() - 1, -1, -1):
				var g := young[k]
				_write(g, t)
				if t - g.t0 >= YOUNG: old.append(g); young.remove_at(k)
		owed = minf(owed + old.size() * dt / SLOW, old.size())
		while owed >= 1.0 and not old.is_empty():
			owed -= 1.0
			if cur >= old.size(): cur = 0
			var g := old[cur]
			if t - g.t0 >= g.life: _drop(g); old[cur] = old[-1]; old.pop_back()
			else: _write(g, t); cur += 1
		a.stats.trails = a._trails.size(); a.stats.segs_live = young.size() + old.size()

	func _drop(g: Seg) -> void:
		mm.set_instance_transform(g.i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5000, 0)))
		mm.set_instance_color(g.i, Color(1, 1, 1, 0))
		a._free.append(g.i); g.s.i = -1
		g.tr.live = int(g.tr.live) - 1
		if int(g.tr.live) <= 0 and g.tr.done: a._trails.erase(g.tr)

	## how wide and how faint: atmos499's own sums
	func _write(g: Seg, t: float) -> void:
		var age := t - g.t0
		var w := 1.8 + 11.0 * (1.0 - exp(-age / 35.0))
		mm.set_instance_transform(g.i, Transform3D(Basis(g.bx, Vector3.UP, g.ac * w), g.at))
		mm.set_instance_color(g.i, Color(1, 1, 1, g.f * 0.62 * smoothstep(0.0, 2.5, age) * (1.0 - smoothstep(g.life * 0.45, g.life, age)) * (1.0 - 0.35 * smoothstep(0.0, 40.0, age))))

# ------------------------------------------------------------------ atmos496
class Windows:
	var a                       # atmos496
	var clock := 0.0            # runs with the windows' own clocks (not under reduced flashing)
	var due := PackedFloat64Array()     # when each one switches next, by that clock
	var easing := PackedInt32Array()
	var touched := PackedInt32Array()   # windows whose outage atmos501 changed

	func _init(atmos) -> void: a = atmos

	## every window's state was set from outside (atmos497's snap): start again from it
	func reset() -> void: due.clear()

	func touch(i: int) -> void:
		if touched.size() < due.size(): touched.append(i)
		else: a.outage_dirty = true        # (atmos496 is resting, too far off: everything once it is back)

	func _read() -> void:
		due.resize(a._win.size()); easing.clear()
		for i in due.size():
			var w: Dictionary = a._win[i]
			due[i] = clock + float(w.next)
			if not is_equal_approx(float(w.k), 1.0 if w.on else 0.0): easing.append(i)

	func step(dt: float, calm: bool) -> void:
		if due.size() != a._win.size(): _read()
		if not calm:
			clock += dt
			for i in due.size():
				if due[i] > clock: continue
				var w: Dictionary = a._win[i]
				w.on = not bool(w.on)
				w.next = a.win_wait(w.on)
				due[i] = clock + float(w.next)
				if not easing.has(i): easing.append(i)
		if a.outage_dirty:
			a.outage_dirty = false; touched.clear()
			for i in due.size(): if not easing.has(i): a._wmm.set_instance_color(i, a.win_col(i, a._win[i]))
		var n := 0
		for i in easing:
			var w: Dictionary = a._win[i]
			var goal := 1.0 if w.on else 0.0
			w.k = move_toward(float(w.k), goal, dt / 2.5)
			a._wmm.set_instance_color(i, a.win_col(i, w))
			if not is_equal_approx(float(w.k), goal): easing[n] = i; n += 1
		easing.resize(n)
		for i in touched: a._wmm.set_instance_color(i, a.win_col(i, a._win[i]))
		touched.clear()
