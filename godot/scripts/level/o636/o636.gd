extends RefCounted
## o636 (2026-12-22, `--no-o636` = off): cam187 (hides the props that block the camera) for less, hiding exactly what it did.
## In calm play it took 0.9-1.3 ms a frame on the cloud box:
##   REST     every unit within 17 m of the lens (60-160) had its box worked out every frame, though only 3-11 are in reach.
##            One that is out of reach by g m is left alone until the lens and the fastest thrown crate could have covered g m
##            (`way` adds up the lens's path and SPEED m/s). The near list skips far units the same way between its picks.
##            A unit seen to jump 2 m between two looks is looked at every time, as before (contact dots change place at once).
##            cam495's props only matter between the lens and Vesk, by the box they had: they rest until the lens or he has
##            covered the way to them, or their box is measured anew.
##   RAYS     a unit's 15 rays read its pieces' places and turned them round once per ray: each piece
##            keeps them until it moves, and one away from the rays, or a ray that misses its box, is skipped.
##            Units that rest a few frames more are left out of the loop itself (`awake`).
##   LIST     the new list's camera props and its two tuning passes (2 and 1.5 ms in one frame) go a slice a frame.
## `--o636-check`: beside it, every frame, the old way over all units: units in reach, ray counts and the hidden set (o636_check.gd).
static var ON := not OS.get_cmdline_user_args().has("--no-o636") and preload("res://scripts/level/perf238/perf238.gd").ON
static var CHECK := ON and OS.get_cmdline_user_args().has("--o636-check")
const F713 := preload("res://scripts/level/f713/f713.gd")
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
	_awake = []
	for u in near:
		if float(u.get("_o6", 0.0)) > _until or (u.has("_o6p") and u._o6p > _until_p): continue
		_awake.append(u)
	return _awake

## how far (m, along the worst axis) `p` is outside `bx` grown by `r`; 0 or less: inside
static func gap(bx: AABB, r: float, p: Vector3) -> float:
	var a := bx.position; var b := bx.end
	return maxf(maxf(maxf(a.x - p.x, p.x - b.x), maxf(a.y - p.y, p.y - b.y)), maxf(a.z - p.z, p.z - b.z)) - r

## `u` was measured anew. A step or a sway is within SPEED; cam495's rest is shortened by it. One that jumps never rests
static func moved(u: Dictionary, bx: AABB) -> void:
	var was = u.get("box")
	if not (was is AABB) or bx == was or (was as AABB).size == Vector3.ZERO: return
	var a := (bx.position - (was as AABB).position).abs(); var b := (bx.end - (was as AABB).end).abs()
	var d := maxf(a[a.max_axis_index()], b[b.max_axis_index()])
	if d > JUMP: u._o6m = true; u._o6 = 0.0; u._o6p = 0.0; _woke = true
	elif u.has("_o6p"):
		u._o6p -= d
		if u._o6p <= _until_p: _woke = true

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

## one piece of a unit as the rays need it, kept until it moves or gets another mesh
class Piece:
	var xf: Transform3D
	var mesh: Mesh
	var tris: TriangleMesh
	var inv: Transform3D           # `xf` turned round
	var box: AABB                  # its own box, a little wider,
	var round: AABB                # and that box in the level
	func _init(c: Node, m: Mesh, at: Transform3D) -> void:
		xf = at; mesh = m; tris = c._tri(m); inv = at.affine_inverse()
		if m == null: return                # (f667: the batcher took this piece's drawing; no tris, so no ray hits it)
		box = m.get_aabb(); box = box.grow(maxf(0.02, box.get_longest_axis_size() * 0.01))
		round = (at * box).grow(0.01)

## cam187's picture rays against one unit: x = rays that hit it within `reach`, y = those of the upper picture
static func rays(c: Node, u: Dictionary, bx: AABB, lens: Vector3, dirs: Array[Vector3], reach: float) -> Vector2i:
	var g := bx.grow(0.02)
	var todo := PackedInt32Array()
	var fan := AABB()                # round the parts of the rays inside the unit's box
	for i in dirs.size():
		var far := lens + dirs[i] * reach
		var p = g.intersects_segment(lens, far)
		if p == null: continue
		var q = g.intersects_segment(far, lens)
		if todo.is_empty(): fan = AABB(p, Vector3.ZERO)
		else: fan = fan.expand(p)
		fan = fan.expand(q if q != null else far)
		if g.has_point(lens): fan = fan.expand(lens)
		if g.has_point(far): fan = fan.expand(far)
		todo.append(i)
	if todo.is_empty(): return Vector2i.ZERO
	fan = fan.grow(0.02)
	var n := Vector2i.ZERO
	if u.has("mm"):
		for e in u.mm:
			if not is_instance_valid(e.n): continue
			var mesh: Mesh = (e.n as MultiMeshInstance3D).multimesh.mesh
			var k: Piece = e.get("_o6c")
			if k == null or k.mesh != mesh or k.xf != e.g: k = Piece.new(c, mesh, e.g); e._o6c = k
			if u.mm.size() > 1 and not fan.intersects(k.round): continue
			n += _piece(k, lens, dirs, reach, todo, u.mm.size() > 1)
			if todo.is_empty(): break
		return n
	var ms: Array = u.ms
	var many := ms.size() > 1
	var held: bool = c.hid.has(hash(ms[0]))
	var keyed: bool = F713.keyed(c, u)
	var kept = u.get("_o6c")
	if kept == null or (kept as Array).size() != ms.size(): kept = []; (kept as Array).resize(ms.size()); u._o6c = kept
	for at in ms.size():
		if not is_instance_valid(ms[at]): continue
		var m := ms[at] as MeshInstance3D
		var k: Piece = kept[at]
		var xf := m.global_transform
		if k == null or k.xf != xf or k.mesh != m.mesh: k = Piece.new(c, m.mesh, xf); kept[at] = k
		if many and not fan.intersects(k.round): continue
		if m.layers == 0 and not F713.answers(m, held, keyed): continue
		n += _piece(k, lens, dirs, reach, todo, many)
		if todo.is_empty(): break
	return n

## one ray on its own (cam495: is Vesk behind the unit?)
static func ray(c: Node, u: Dictionary, bx: AABB, lens: Vector3, d: Vector3, reach: float) -> bool:
	var one: Array[Vector3] = [d]
	var hit := rays(c, u, bx, lens, one, reach).x > 0
	if CHECK: one_n += 1; if hit != c._ray_unit(u, lens, d, reach): one_diff += 1; print("[o636-check] DIFFERENT single ray at ", u.name)
	return hit
static var one_n := 0
static var one_diff := 0

## the rays in `todo` against one piece; those that hit leave `todo`
static func _piece(e: Piece, lens: Vector3, dirs: Array[Vector3], reach: float, todo: PackedInt32Array, by_box: bool) -> Vector2i:
	var n := Vector2i.ZERO
	if e.tris == null: return n
	var lo := e.inv * lens
	for k in range(todo.size() - 1, -1, -1):
		var i := todo[k]
		var ld := e.inv.basis * dirs[i]
		if by_box and e.box.intersects_segment(lo, lo + ld * reach) == null: continue
		var h := e.tris.intersect_ray(lo, ld)
		if h.is_empty() or (e.xf * (h.position as Vector3)).distance_to(lens) > reach: continue
		n.x += 1
		if TOP_RAYS.has(i): n.y += 1
		todo.remove_at(k)
	return n
