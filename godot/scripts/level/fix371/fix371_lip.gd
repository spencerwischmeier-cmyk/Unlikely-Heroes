extends RefCounted
## fix371 (`--no-fix371` = off), part 2: the boss arena's floating "triangle".
## Beta pass 49 item 5 (boss fight frame 670, "a flat yellow triangle at eye level, probably the sweep telegraph seen edge-on"). It is
## not a telegraph. Probe (fix371_probe.gd, `--fix371-log --fix371-p2 --fix371-ray=...` on xvfb recordings, 3 of 3 recordings show it,
## always in the low phase 2 sweeps when the lens drops to about 1 m): the four arena cover blocks are level_skyharbor.gd block()s, a
## 2.4 x 1.6 x 2.4 box plus a 2.43 x 0.05 x 2.43 glowing lip (glow_warm, emissive orange) on top. arena_look._cover_bales hides the
## box and stacks scrap bales in its place, but the lip stays. When the lens comes near a stack, cam187 hides the bale stack (a
## cam220 / cam325 multimesh unit; fix343 gave stacks a 9 m reach) and the lip is left hanging at 1.57 m: a flat, evenly glowing
## orange plate seen from just under its plane, which reads as a sharp triangle at eye level.
## Fix (camera code only): cam187._refresh calls tune(); each glowing lip that sits on a hidden cover block joins the camera unit of
## the bale stack under it, so the lip hides and shows with its stack (same counted lens_hide). Nothing changes when no stack is hidden.
## The boss's attacks, telegraphs and timings are untouched.
const S498 := preload("res://scripts/level/spike498/spike498.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix371")
static var _lips: Array = []        # [MeshInstance3D, AABB]
static var _found := false
static var _t := 0
static var early := false           # press561 made the list while the title was up
static var _lvl := 0                # the level the lips were found in (a reload builds a new level)

## the lips of the current level (found once per level)
static func ensure(now := false) -> bool:
	var L: Node = Game.level
	if L == null or not is_instance_valid(L): return false
	if L.get_instance_id() != _lvl:
		_lvl = L.get_instance_id(); _lips.clear(); _found = false; early = false
	if _found and Time.get_ticks_msec() - _t > 5000:
		_t = Time.get_ticks_msec()
		for e in _lips:
			if not is_instance_valid(e[0]):
				if early: _lips = _lips.filter(func(x): return is_instance_valid(x[0])); break
				_lips.clear(); _found = false; break     # (freed by a rebuild: look again, at most every 5 s)
		early = false     # (press561's list: pieces merged away since the title are dropped once, no second search in play)
	if not _found:
		if S498.ON and not now: _begin(L); return true      # spike498: a slice a frame (more()); at the title at once
		_find(L); _t = Time.get_ticks_msec(); _walk = null; _all = []
	return true

## press561: the search while the title is up
static func title() -> void:
	if _found and _lvl == Game.level.get_instance_id(): return
	ensure(true); early = true

## spike498: _find a slice a frame (it took 50-85 ms, twice after a load). cam187 calls more() every frame; the lips are
## there a second later, and they matter only in the boss arena.
static var _walk: S498.Walk = null
static var _all: Array = []
static var _i := 0
static var _blocks := {}
static func _begin(L: Node) -> void:
	if _walk != null or not _all.is_empty(): return
	_walk = S498.Walk.new(L, "MeshInstance3D"); _i = 0; _blocks = {}

static func more() -> void:
	if _walk == null and _all.is_empty(): return
	var L: Node = Game.level
	if L == null or not is_instance_valid(L) or L.get_instance_id() != _lvl: _walk = null; _all = []; return      # another level: tune() starts again
	if _walk != null:
		if not _walk.step(): return
		_all = _walk.out; _walk = null
		if _all.is_empty(): _found = true
		return
	var until := Time.get_ticks_usec() + S498.SLICE_US
	var n := _all.size()
	while _i < n * 2:      # once for the hidden blocks, once for the lips
		var e = _all[_i % n]
		if is_instance_valid(e) and (e as Node).is_inside_tree():
			if _i < n: _block(e, _blocks)
			elif _blocks.is_empty(): _i = n * 2; break
			else: _lip(e, _blocks)
		_i += 1
		if Time.get_ticks_usec() >= until: return
	_all = []; _found = true; _t = Time.get_ticks_msec()
	if S498.CHECK:
		var mine := _lips.duplicate(); _lips.clear(); _find(L)
		# (a moving platform's lip can leave its block between the two passes; no bale stack stands on one)
		var still := func(e: Array) -> bool: return not (e[0].get_parent() is AnimatableBody3D)
		S498.check("boss lips", mine.filter(still) == _lips.filter(still))
		_lips = mine

static func _find(L: Node) -> void:
	_found = true
	var all := L.find_children("*", "MeshInstance3D", true, false)
	# the hidden blocks (arena_look._cover_bales sets visible = false), by their top centre
	var blocks := {}
	for n in all: _block(n, blocks)
	if blocks.is_empty(): return
	for n in all: _lip(n, blocks)

static func _block(g: MeshInstance3D, blocks: Dictionary) -> void:
	if g.visible or not (g.mesh is BoxMesh): return
	var gb: AABB = g.global_transform * g.get_aabb()
	blocks[_k(Vector3(gb.get_center().x, gb.end.y, gb.get_center().z))] = (g.mesh as BoxMesh).size

static func _lip(m: MeshInstance3D, blocks: Dictionary) -> void:
	if not m.visible or not (m.mesh is BoxMesh): return
	var s: Vector3 = (m.mesh as BoxMesh).size
	if absf(s.y - 0.05) > 0.005 or s.x < 1.0 or s.z < 1.0: return
	# a block() lip: its block is the box just under it (tops level, same centre), its footprint 3 cm smaller
	var bx: AABB = m.global_transform * m.get_aabb()
	var k := _k(Vector3(bx.get_center().x, bx.end.y, bx.get_center().z))
	if not blocks.has(k): return
	var bs: Vector3 = blocks[k]
	if absf(bs.x + 0.03 - s.x) < 0.01 and absf(bs.z + 0.03 - s.z) < 0.01: _lips.append([m, bx])

static func _k(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0))

## cam187._refresh (units rebuilt every 2 s; `hid` = cam187's hidden units by key)
static func tune(units: Array, hid: Dictionary) -> void:
	if not ON: return
	if not ensure() or _lips.is_empty(): return
	for u in units:
		if not u.has("mm") or not u.has("ms"): continue
		var b: AABB = u.get("box", AABB())
		if b.size == Vector3.ZERO: continue
		if u.has("key") and hid.has(u.key): continue     # (never add a piece to a unit that is hidden now: its show would unhide a lip it never hid)
		for e in _lips:
			if not is_instance_valid(e[0]): continue
			var lip: MeshInstance3D = e[0]
			if (u.ms as Array).has(lip): continue
			var lb: AABB = e[1]
			var c := lb.get_center()
			if b.grow(0.3).has_point(Vector3(c.x, b.get_center().y, c.z)) and absf(c.y - b.end.y) < 0.35:
				(u.ms as Array).append(lip)
