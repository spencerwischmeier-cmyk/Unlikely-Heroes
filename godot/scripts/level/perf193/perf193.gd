extends RefCounted
## perf193: PC CPU cost cuts. No visible change: per-frame work that gave the same answer every frame is cached,
## searches that walked the whole level tree a few times a second use a cached list, material writes happen only
## when the value changes, and far-away decoration stops being stepped while Vesk can't see it move.
## The hooks are one-liners in the scripts they speed up, each behind `P193.ON` (`--no-perf193` = all off).
## Profiler: scripts/level/perf193/perf193_prof.gd (`--perf193-prof`).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-perf193")

## cam187: a unit's world box (all its meshes merged), recomputed only when its first mesh has moved or its piece
## count changed (the units are rigid: the meshes of one body, or a stall's awning slats)
static func unit_box(u: Dictionary) -> AABB:
	if u.has("mm"): return u.box     # cam188 multimesh post units carry a fixed box
	var ms: Array = u.ms
	var m0: MeshInstance3D = null
	var live := 0
	for m in ms:
		if is_instance_valid(m) and m.is_inside_tree():   # quit221: not one that left the tree (level torn down)
			live += 1
			if m0 == null: m0 = m
	if m0 == null: return AABB()
	var xf := m0.global_transform
	if u.get("_p193n", -1) == live and u.get("_p193xf") == xf: return u._p193bx
	var first := true
	var box := AABB()
	for m in ms:
		if not is_instance_valid(m) or not m.is_inside_tree(): continue
		var g := m as MeshInstance3D
		var bx: AABB = g.global_transform * g.get_aabb()
		box = bx if first else box.merge(bx)
		first = false
	u._p193n = live; u._p193xf = xf; u._p193bx = box
	return box

## cam187: the units whose box (grown `reach` + 8 m) holds the lens, re-listed every 0.25 s or when the lens has moved
## 3 m (the per-frame pass then looks at ~a dozen units instead of ~430; the 8 m margin covers the lens moving 3 m and a
## knocked crate moving 5 m between re-lists)
static var _nu := {}
static func near_units(units: Array, lens: Vector3, reach: float) -> Array:
	var now := Time.get_ticks_msec()
	if _nu.is_empty() or now - int(_nu.t) > 250 or (_nu.at as Vector3).distance_to(lens) > 3.0 or int(_nu.n) != units.size() or not is_same(_nu.src, units):
		var out: Array = []
		for u in units:
			var bx := unit_box(u)
			u.box = bx
			if bx.size != Vector3.ZERO and bx.grow(reach + 8.0).has_point(lens): out.append(u)
		_nu = { t = now, at = lens, n = units.size(), src = units, out = out }
	return _nu.out

## level children named Chaos_* (the scatter / panic prop groups), cached and re-listed every 5 s instead of a
## recursive find_children over the whole level (24k nodes) four times a second
static var _chaos: Array = []
static var _chaos_t := -1.0
static func chaos_groups(L: Node) -> Array:
	if preload("res://scripts/level/spike294/spike294.gd").ON: return preload("res://scripts/level/spike294/spike294.gd").chaos_groups(L)   # spike294: kept, no 5 s search
	var now := Time.get_ticks_msec() / 1000.0
	if _chaos_t < 0.0 or now - _chaos_t > 5.0 or _chaos.any(func(n): return not is_instance_valid(n)):
		_chaos_t = now
		_chaos = L.find_children("Chaos_*", "Node3D", true, false)
	return _chaos

## the members of `list` (Node3Ds) within `r` m of `at`, re-filtered every 0.4 s or when `at` has moved 6 m
## (cam160's react props: ~hundreds of meshes, only the few near the lens can matter)
static var _near := {}
static func near(tag: String, list: Array, at: Vector3, r: float) -> Array:
	var now := Time.get_ticks_msec()
	var e: Dictionary = _near.get(tag, {})
	if e.is_empty() or now - int(e.t) > 400 or (e.at as Vector3).distance_to(at) > 6.0 or int(e.n) != list.size():
		var out: Array = []
		var r2 := r * r
		for n in list:
			if is_instance_valid(n) and (n as Node3D).global_position.distance_squared_to(at) < r2: out.append(n)
		e = { t = now, at = at, n = list.size(), out = out }
		_near[tag] = e
	return e.out

## true on the first physics step of each drawn frame (per caller key). Visual-only motion that a script steps in
## _physics_process (sway, spin, bob, blinking) only needs that one: when the frame rate is under the 120 Hz physics rate
## the other steps of the frame were overwritten before anything was drawn. At or over 120 fps every step is the first.
static var _tick := {}
static func first_step(key: int) -> bool:
	if not ON: return true
	var f := Engine.get_process_frames()
	if _tick.get(key, -1) == f: return false
	_tick[key] = f
	return true
