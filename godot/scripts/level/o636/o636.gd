extends RefCounted
## o636 (2026-12-22, `--no-o636` = off): cam187 (hides the props that block the camera) for less, hiding exactly what it did.
## In calm play it took 0.9-1.3 ms a frame on the cloud box:
##   REST     every unit within 17 m of the lens (60-160) had its box worked out every frame, though only 3-11 are in reach.
##            One that is out of reach by g m is left alone until the lens and the fastest thrown crate could have covered g m
##            (`way` adds up the lens's path and SPEED m/s). The near list skips far units the same way between its picks.
##            A unit seen to jump 2 m between two looks is looked at every time, as before (contact dots change place at once).
##            cam495's props only matter between the lens and Vesk, by the box they had: they rest until the lens or he has
##            covered the way to them, or their box is measured anew.
##   RAYS     a unit's 15 rays read its pieces' places and turned them round once per ray: once per piece now, and a ray that
##            misses a piece's own box skips its triangles.
##            Units that rest a few frames more are left out of the loop itself (`awake`).
##   LIST     the new list's camera props and its two tuning passes (2 and 1.5 ms in one frame) go a slice a frame.
## `--o636-check`: beside it, every frame, the old way over all units: units in reach, ray counts and the hidden set (o636_check.gd).
static var ON := not OS.get_cmdline_user_args().has("--no-o636") and preload("res://scripts/level/perf238/perf238.gd").ON
static var CHECK := ON and OS.get_cmdline_user_args().has("--o636-check")
const SPEED := 30.0                # m/s: nothing cam187 lists moves faster
const JUMP := 2.0                  # m
const FAR := 30.0                  # m: the longest the near list leaves a unit alone (1 s with the lens still)
const EVERY187 := 1.6              # s between lists (phase500 has 1.7; the slices take a few frames more)
const TUNE := 160                  # units a frame for the tuning passes
const TOP_RAYS := [1, 2, 9, 5, 6]  # cam187's

static var way := 0.0              # m, only ever grows (units outlive a level, so it does too)
static var path := 0.0             # m, the way of the lens or Vesk alone
static var _last := Vector3.INF
static var _last_v := Vector3.INF
static var _lo := Vector3.ZERO     # the box round the line from the lens to Vesk
static var _hi := Vector3.ZERO

## once a frame, before anything is looked at
static func tick(lens: Vector3, vc: Vector3, dt: float) -> void:
	var d := maxf(_last.distance_to(lens), _last_v.distance_to(vc)) if _last.is_finite() else 1000.0
	way += SPEED * dt + d; path += d
	_last = lens; _last_v = vc
	_lo = lens.min(vc); _hi = lens.max(vc)

## the units of the near list that may be looked at within the next few frames, in its order
static var _of: Array = []         # the near list it was made from,
static var _awake: Array = []
static var _until := -1.0          # and how long it holds (in `way` and `path`)
static var _until_p := -1.0
static var _woke := false          # a resting unit was measured anew
static func awake(near: Array) -> Array:
	if not _woke and way < _until and path < _until_p and is_same(near, _of): return _awake
	_woke = false; _of = near; _until = way + 2.0; _until_p = path + 0.3
	_awake = near.filter(func(u: Dictionary) -> bool: return not (float(u.get("_o6", 0.0)) > _until or (float(u.get("_o6p", 0.0)) > _until_p and u.has("c495"))))
	return _awake

## how far (m, along the worst axis) `p` is outside `bx` grown by `r`; 0 or less: inside
static func gap(bx: AABB, r: float, p: Vector3) -> float:
	var a := bx.position; var b := bx.end
	return maxf(maxf(maxf(a.x - p.x, p.x - b.x), maxf(a.y - p.y, p.y - b.y)), maxf(a.z - p.z, p.z - b.z)) - r

## `u` was measured anew: looked at again, and one that jumps never rests
static func moved(u: Dictionary, bx: AABB, wake := false) -> void:
	var was = u.get("box")
	if was is AABB and bx != was and (was as AABB).size != Vector3.ZERO:
		if wake: _woke = true
		u._o6 = 0.0; u._o6p = 0.0
		if not (was as AABB).grow(JUMP).encloses(bx) or not bx.grow(JUMP).encloses(was): u._o6m = true

## a unit out of cam187's reach: not looked at again before it could be in it
static func rest(u: Dictionary, bx: AABB, r: float, lens: Vector3) -> void:
	if u.has("_o6m"): return
	var g := gap(bx, r, lens) - 0.01
	if g > 0.0: u._o6 = way + g

## one of cam495's, neither at the lens nor on the line to Vesk
static func rest495(u: Dictionary, bx: AABB) -> void:
	var a := bx.position; var b := bx.end
	var g := maxf(maxf(maxf(a.x - _hi.x, _lo.x - b.x), maxf(a.y - _hi.y, _lo.y - b.y)), maxf(a.z - _hi.z, _lo.z - b.z)) - 0.61
	if g > 0.0: u._o6p = path + g

## cam187's picture rays against one unit: x = rays that hit it within `reach`, y = those of the upper picture
static func rays(c: Node, u: Dictionary, bx: AABB, lens: Vector3, dirs: Array[Vector3], reach: float) -> Vector2i:
	var g := bx.grow(0.02)
	var todo := PackedInt32Array()
	for i in dirs.size():
		if g.intersects_segment(lens, lens + dirs[i] * reach) != null: todo.append(i)
	if todo.is_empty(): return Vector2i.ZERO
	var n := Vector2i.ZERO
	if u.has("mm"):
		for e in u.mm:
			if not is_instance_valid(e.n): continue
			var mesh: Mesh = (e.n as MultiMeshInstance3D).multimesh.mesh
			n += _piece(_turned(c, e, mesh, e.g), lens, dirs, reach, todo, u.mm.size() > 1)
			if todo.is_empty(): break
		return n
	var held: bool = c.hid.has(hash(u.ms[0]))
	if not u.has("_o6c") or (u._o6c as Array).size() != u.ms.size():
		var kept: Array = []
		for mo in u.ms: kept.append({})
		u._o6c = kept
	var at := -1
	for mo in u.ms:
		at += 1
		if not is_instance_valid(mo): continue
		var m := mo as MeshInstance3D
		if m.layers == 0 and not held: continue
		n += _piece(_turned(c, u._o6c[at], m.mesh, m.global_transform), lens, dirs, reach, todo, u.ms.size() > 1)
		if todo.is_empty(): break
	return n

## a piece's triangles, its place turned round and its box a little wider, kept until it moves or gets another mesh
static func _turned(c: Node, e: Dictionary, mesh: Mesh, xf: Transform3D) -> Dictionary:
	if e.get("o6xf") == xf and is_same(e.o6m, mesh): return e
	var box := mesh.get_aabb()
	e.o6xf = xf; e.o6m = mesh; e.o6t = c._tri(mesh); e.o6i = xf.affine_inverse()
	e.o6b = box.grow(maxf(0.02, box.get_longest_axis_size() * 0.01))
	return e

## the rays in `todo` against one piece; those that hit leave `todo`
static func _piece(e: Dictionary, lens: Vector3, dirs: Array[Vector3], reach: float, todo: PackedInt32Array, by_box: bool) -> Vector2i:
	var n := Vector2i.ZERO
	var tm: TriangleMesh = e.o6t
	if tm == null: return n
	var xf: Transform3D = e.o6xf
	var inv: Transform3D = e.o6i
	var box: AABB = e.o6b
	var lo := inv * lens
	for k in range(todo.size() - 1, -1, -1):
		var i := todo[k]
		var ld := inv.basis * dirs[i]
		if by_box and box.intersects_segment(lo, lo + ld * reach) == null: continue
		var h := tm.intersect_ray(lo, ld)
		if h.is_empty() or (xf * (h.position as Vector3)).distance_to(lens) > reach: continue
		n.x += 1
		if TOP_RAYS.has(i): n.y += 1
		todo.remove_at(k)
	return n
