extends RefCounted
## perf495 (H310, 2026-12-21): CPU cost of the always-on level scripts, cut without changing what they do. Found with
## perf193's per-node profiler and per-section timers over 13 spots (report, logs and the table per area:
## /mnt/project-files/manager/perf495/). `--no-perf495` turns every cut off.
## `--perf495-check` works out the old answer next to the new one and prints "[perf495-check] N checks, M differences".
## Cuts (each one line or a few in the script it speeds up):
##   SPIN    loose sprockets of the docks, mast, gardens and terrace: their spin and touch test, every tick for every one
##           of them, is skipped while Vesk is well clear of all of them and none is on screen.
##   LOOP    docks/anim.gd's forklift and trolley loops: the leg lengths are kept, not measured again every tick.
##   FAR     craft452's far airships: heading and lean are worked out per path leg and while they change; placed once.
##   PUFF    traffic.gd's contrail puffs: only the numbers that change are written into the buffer.
##   GLOW    lights226's near windows and lamp bulbs: a settled glow is not written to its material again, and between the
##           0.5 s passes only the windows that are easing or about to change are looked at.
##   BLINK   docks/anim.gd's blinking lamps: looked at again when they are about to flip, not every frame.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-perf495")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--perf495-check")
static var checks := {}            # cut -> [checks, differences]
static var _hooked := false

static func count(cut: String, same: bool) -> void:
	if not _hooked:
		_hooked = true
		var tree := Engine.get_main_loop() as SceneTree
		if tree: tree.root.tree_exiting.connect(_print)
	var c: Array = checks.get(cut, [0, 0])
	c[0] += 1
	if not same: c[1] += 1
	checks[cut] = c

static func _print() -> void:
	var n := 0; var d := 0
	for k in checks: n += int(checks[k][0]); d += int(checks[k][1])
	print("[perf495-check] %d checks, %d differences %s" % [n, d, str(checks)])

# ------------------------------------------------------------------ SPIN
const CLEAR := 14.0                # m Vesk must be from the box round the sprockets (a touch is 1.3 m, grab400's pull a few)
const RELIST := 120                # calls between looks at where they are
static var _spin := {}             # owner instance id -> { n, left, box }

## true while none of `o`'s sprockets can be touched or is on screen, so this call's spin and touch test can be left out.
## `key` is the name of the node in the owner's records.
static func idle(o: Node3D, list: Array, key: String) -> bool:
	if not ON or list.is_empty(): return false
	var pl: Node3D = Game.player
	if pl == null: return false
	var id := o.get_instance_id()
	var e: Dictionary = _spin.get(id, {})
	if e.is_empty() or int(e.n) != list.size() or int(e.left) <= 0:
		e = { n = list.size(), left = RELIST, see = 0, box = _spin_box(list, key) }
		_spin[id] = e
	e.left -= 1
	var box: AABB = e.box
	var pp := pl.global_position
	if pp.distance_squared_to(pp.clamp(box.position, box.end)) < CLEAR * CLEAR: return false
	var cam := o.get_viewport().get_camera_3d()
	if cam == null or int(e.see) > 0: e.see -= 1; return false       # (on screen: asked again a few calls later)
	if not _unseen(box, cam): e.see = 8; return false
	if CHECK:
		var ok := true
		for s in list:
			if s.get("taken", false): continue
			var p: Vector3 = (s[key] as Node3D).global_position
			if p.distance_to(pp) < CLEAR - 2.0 or cam.is_position_in_frustum(p): ok = false
		count("spin", ok)
	return true

static func _spin_box(list: Array, key: String) -> AABB:
	var box := AABB()
	var first := true
	for s in list:
		if s.get("taken", false) or not is_instance_valid(s[key]) or not (s[key] as Node3D).is_inside_tree(): continue
		var p: Vector3 = (s[key] as Node3D).global_position
		if first: box = AABB(p, Vector3.ZERO); first = false
		else: box = box.expand(p)
	return box.grow(4.0)            # (their bob, a belt's ride, their glow and shadow, and the lens a tick on)

## the whole box is on the far side of one edge of the picture
static func _unseen(box: AABB, cam: Camera3D) -> bool:
	for pn: Plane in cam.get_frustum():       # (normals point out of the picture)
		if pn.is_point_over(box.get_support(-pn.normal)): return true
	return false

# ------------------------------------------------------------------ LOOP
## docks/anim.gd's _along with the lengths of the legs kept with the looper (dock180 swaps `pts` for a new array when it
## re-plans, so they are kept with a copy of the array they belong to)
static func along(l: Dictionary, d: float) -> Vector3:
	var pts: PackedVector3Array = l.pts
	var n := pts.size()
	if l.get("p495_pts") != pts:
		var ls := PackedFloat64Array()
		for i in n: ls.append(pts[i].distance_to(pts[(i + 1) % n]))
		l.p495_pts = pts.duplicate(); l.p495_ls = ls
	var ls: PackedFloat64Array = l.p495_ls
	var acc := 0.0
	for i in n:
		var s := ls[i]
		if acc + s >= d: return pts[i].lerp(pts[(i + 1) % n], (d - acc) / maxf(s, 0.001))
		acc += s
	return pts[0]

# ------------------------------------------------------------------ GLOW
## lights226: a worn lamp's bulb is given the same glow every frame between its dips: written only when it is not there
static func bulb(e: Dictionary, v: float) -> void:
	var m: StandardMaterial3D = e.bulb
	if ON and e.get("p495_v") == v and m.emission_energy_multiplier == e.p495_r: return
	m.emission_energy_multiplier = v
	e.p495_v = v; e.p495_r = m.emission_energy_multiplier      # (as the material keeps it: single precision)

## the windows that need looking at before the next 0.5 s pass, in their own order: easing to a new glow, or due for one
static func busy(mats: Array, t: float) -> Array:
	var out: Array = []
	for e in mats:
		if e.get("released", false): continue
		if t + 0.75 <= float(e.next) and t - float(e.t0) >= float(e.dur) and (not e.near or e.get("p495", false)): continue
		out.append(e)
	return out

# ------------------------------------------------------------------ BLINK
## docks/anim.gd's blinking lamps: the time until which a lamp keeps the glow it has now (a little early, so the flip
## itself is worked out as it was)
static func blink_until(t: float, bk: Dictionary, ph: float) -> float:
	return t + ((float(bk.on) if ph < float(bk.on) else 1.0) - ph) * float(bk.period) - 0.02
