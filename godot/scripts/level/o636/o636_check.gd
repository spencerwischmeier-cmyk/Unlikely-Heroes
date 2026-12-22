extends RefCounted
## `--o636-check`: cam187 the old way beside the new one, every frame it runs: all units, every box fresh, every ray on its own,
## and a hidden set of its own that follows cam187's rules (cap, hold, 1.2 m). Counts the frames where anything differs.
const O636 = preload("res://scripts/level/o636/o636.gd")
const P238 := preload("res://scripts/level/perf238/perf238.gd")
const C227 := preload("res://scripts/level/canopy227/canopy227.gd")
const C495U := preload("res://scripts/level/cam495/cam495_units.gd")
const P193 := preload("res://scripts/level/perf193/perf193.gd")

var seen := {}                     # this frame, from cam187: key -> covers the picture the old way (two units can share a first piece, and so a key)
var hid := {}                      # key -> { u, hold }
var n := {frames = 0, units = 0, rays = 0, reach_diff = 0, ray_diff = 0, hid_diff = 0, hides = 0, held_frames = 0, shared = 0}
var _said := 0

## the unit's box as cam187 kept it, looked at every frame, in records of its own (perf193 measures a unit anew only when its
## first piece has moved, so what it kept depends on when it looked)
var _sh := {}
func _box(u: Dictionary, key: int) -> AABB:
	if u.has("mm"): return u.box
	var k := [key, u.name]       # (two units can share a first piece)
	var e: Dictionary = _sh.get(k, {})
	if e.is_empty() or not is_same(e.ms, u.ms): e = { ms = u.ms }; _sh[k] = e
	return P193.unit_box(e)

## from cam187, before it hides anything (a hidden piece answers no rays): the same unit with every ray on its own
func look(c: Node, u: Dictionary, bx: AABB, lens: Vector3, dv: float, e: Array) -> void:
	if e[1]: _saw(e[0], true); return      # (the lens is inside it: no rays)
	var hits := 0; var top := 0
	var reach := maxf(minf(u.get("reach", c.REACH), maxf(dv - 0.3, 0.5)), u.get("rmin", 0.0))
	if C227.ON: reach = C227.reach(u, lens, reach, c.REACH)
	for di in c._dirs.size():
		n.rays += 1
		if P238.seg(bx, lens, c._dirs[di], reach) and c._ray_unit(u, lens, c._dirs[di], reach):
			hits += 1
			if c.TOP_RAYS.has(di): top += 1
	if hits != e[2] or top != e[3]:
		n.ray_diff += 1
		if n.ray_diff < 20: print("[o636-check] DIFFERENT rays at %s: %d %d, was %d %d" % [u.name, e[2], e[3], hits, top])
	var need: int = u.get("need", c.POST_N if u.has("thin") else c.COVER_N)
	var canopy: bool = c.on188() and not u.has("blk") and not u.has("thin") and top >= c.TOP_N and bx.position.y > lens.y - 0.3
	# (cam495's covers() keeps a clock of its own, so cam187's answer is taken as it is)
	_saw(e[0], hits >= need or canopy or e[4])

func _saw(key: int, covers: bool) -> void:
	if seen.has(key) and seen[key] != covers: n.shared += 1
	seen[key] = covers or seen.get(key, false)

## before cam187 looks at anything
func before(c: Node) -> void:
	for u in c._units: if u.has("c495"): u._o6b = u.box

func frame(c: Node, lens: Vector3, vc: Vector3, dv: float, dt: float) -> void:
	n.frames += 1
	var hit := {}
	var mine := {}
	for u in c._units:
		if u.has("c495"):      # (by the box cam187 went by, from before it measured anew)
			var b0: AABB = u.get("_o6b", u.box)
			if not b0.intersects_segment(lens, vc) and not b0.grow(0.6).has_point(lens): continue
		var bx := _box(u, c._key(u))
		if bx.size == Vector3.ZERO or not bx.grow(u.get("near", c.NEAR)).has_point(lens): continue
		var key: int = c._key(u)
		if not hid.has(key) and c._stands_on(bx): continue
		if mine.has(key): continue      # (a few units are listed twice)
		mine[key] = true; n.units += 1
		if not seen.has(key):
			n.reach_diff += 1
			if n.reach_diff < 20: print("[o636-check] DIFFERENT: %s is in reach, not looked at (rests %.2f, box %s, was %s)" % [u.name, float(u.get("_o6", 0.0)) - O636.way, bx, u.box])
			continue
		if seen[key]:
			hit[key] = true
			if hid.has(key): hid[key].hold = c.HOLD
			elif hid.size() < c.MAX_HID: hid[key] = { u = u, hold = c.HOLD }; n.hides += 1
	if seen.size() != mine.size():
		n.reach_diff += 1
		if n.reach_diff < 20: print("[o636-check] DIFFERENT: looked at, not in reach: %s" % str(c._units.filter(func(u): return seen.has(c._key(u)) and not mine.has(c._key(u))).map(func(u): return "%s %s %s" % [u.name, u.box, _box(u, c._key(u))])))
	seen.clear()
	for key in hid.keys():
		if hit.has(key): continue
		var h: Dictionary = hid[key]
		if (h.u.box as AABB).grow(1.2).has_point(lens): h.hold = maxf(h.hold, 0.1); continue
		h.hold -= dt
		if h.hold <= 0.0: hid.erase(key)

## after cam187's own drops
func done(c: Node) -> void:
	if not hid.is_empty(): n.held_frames += 1
	if hid.size() != c.hid.size() or not hid.has_all(c.hid.keys()):
		n.hid_diff += 1
		if n.hid_diff < 20: print("[o636-check] DIFFERENT hidden set: %s, was %s" % [c.hid.values().map(func(e): return e.u.name), hid.values().map(func(e): return e.u.name)])
	var now := Time.get_ticks_msec()
	if now - _said > 10000: _said = now; n.single = [O636.one_n, O636.one_diff]; print("[o636-check] ", n)
