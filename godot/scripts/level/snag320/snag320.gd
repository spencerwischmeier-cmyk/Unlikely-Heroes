extends RefCounted
## snag320: Vesk never snags while running (`--no-snag320` leaves it out). Called from player.gd right after his
## move_and_slide (one line). Only on the ground, running (stick held, not dashing, sliding, riding, vaulting, in the
## wrench lunge or a slam), touching one wall or prop side:
##   glide   grazing a wall, a crate's side or a prop's corner with the stick 30 deg or more off head-on (15 deg on a
##           box's corner or a round post, which he swings round), the slide
##           keeps the speed he had along the surface instead of the cut move_and_slide makes (8.4 -> 4.5 m/s on a
##           crate corner); over the next 15 deg it blends from the plain slide to the full glide. Head-on (< 30 deg)
##           he still stops, as before, but slides along at no less than the stick's share along the surface. Two walls at once (an inside corner), or a wall right along the way he would
##           glide, are left as they are.
##   slots   (snag320_live.gd, once at load) the gaps under his width between small solid boxes (a fight cover stack
##           0.5 m off a block, junk piles 0.1-0.7 m apart, stepped market seating) get a flat collider (on a layer only he collides with), so he slides
##           along one face instead of wedging in the notch; not under a roof (an awning plank) where the filler would make a
##           ledge to wedge under. See slots() / fill().
## Logged by the snag logger (`--snag320-log`); the route runner is `--snag320-walk`, the spot probe `--snag320-probe`.
static var off := OS.get_cmdline_user_args().has("--no-snag320")
const GLIDE_A0 := 30.0
const GLIDE_A1 := 45.0
const EDGE_A0 := 15.0
const SLOT_LAYER := 1 << 23   # layer 24 (outside the 0xFFFFF / 0xFFFFB sight masks): the slot fillers. Only Vesk's body collides with it (snag320_live adds it to his
                              # mask); cameras, crowds, bots, pickups and every mask-1 ray never see a filler

## the contact is on a box's vertical edge (its normal lines up with none of the box's sides) or a round post
static func _edge(c: KinematicCollision3D, h: Vector3) -> bool:
	var sh: Object = c.get_collider_shape()
	if not (sh is CollisionShape3D): return false
	var s: Shape3D = (sh as CollisionShape3D).shape
	if s is CylinderShape3D or s is CapsuleShape3D: return true
	if not (s is BoxShape3D): return false
	var b := (sh as CollisionShape3D).global_transform.basis.orthonormalized()
	return absf(h.dot(b.x)) < 0.97 and absf(h.dot(b.z)) < 0.97 and absf(h.dot(b.y)) < 0.97

static func after_slide(p: CharacterBody3D, hv_before: Vector3, wish: Vector3, was_grounded: bool) -> void:
	if off: return
	if _vault_bridge(p, hv_before, wish): return
	if not p.grounded or not was_grounded: return
	var w := Vector3(wish.x, 0, wish.z)
	if w.length() < 4.0 or hv_before.length() < 3.0: return
	if p.riding or p.swing_hook != null or p.sliding or p.low or p.dash_t > 0.0 or p.vault_dur > 0.0 or p.slam != 0 or p.melee_t > 0.0: return
	if not p.is_on_wall(): return
	var n := Vector3.ZERO
	var edge := false
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		var cn := c.get_normal()
		if cn.y > 0.5 or cn.y < -0.3: continue
		var h := Vector3(cn.x, 0, cn.z)
		if h.length() < 0.3: continue
		h = h.normalized()
		if n == Vector3.ZERO: n = h; edge = _edge(c, h)
		elif n.dot(h) < 0.9: return          # two walls: an inside corner, nothing to glide along
	if n == Vector3.ZERO: return
	var ang := rad_to_deg(w.normalized().angle_to(-n))
	# a box's corner or a round post: he swings round it from further in (15 deg) than along a flat face (30 deg)
	var a0 := EDGE_A0 if edge else GLIDE_A0
	if ang < 8.0: return                  # straight in: nothing along the surface to keep
	# a lip low enough to step up, met within the step-up's angle: the step-up right after this takes it
	if ang < 57.0 and _low(p, n): return
	var t := hv_before - n * hv_before.dot(n)
	t.y = 0.0
	if t.length() < 0.2 or t.dot(w) <= 0.0: return
	t = t.normalized()
	# the way along the surface must be clear: in an inside corner the glide off one wall would only run him into the
	# other (and back, frame after frame: running in place)
	var col := KinematicCollision3D.new()
	if p.test_move(p.global_transform, t * 0.08, col, 0.001):
		var cn2 := col.get_normal(); cn2.y = 0.0
		if cn2.length() > 0.3 and cn2.normalized().dot(t) < -0.3: return
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	var k := smoothstep(a0, a0 + (GLIDE_A1 - GLIDE_A0), ang)
	# at least the stick's own share along the surface (a 28 deg press on a long scrap wall slid at 0.4 m/s, not 3.9)
	var keep := maxf(lerpf(hv.length(), hv_before.length(), k), minf(w.dot(t), hv_before.length()))
	if keep <= hv.length() + 0.05: return
	p.velocity.x = t.x * keep; p.velocity.z = t.z * keep
	# and the distance the cut cost this frame, along the surface (stops at anything in the way)
	p.move_and_collide(t * (keep - hv.length()) * p.get_physics_process_delta_time())

static func _low(p: CharacterBody3D, n: Vector3) -> bool:
	var from := p.global_position + Vector3(0, p.STEP_MAX + 0.1, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - n * 0.7); q.exclude = [p.get_rid()]; q.collision_mask = p.collision_mask
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## ---- narrow slots between small boxes ----
## Two small solid boxes (crates, cover stacks, stall blocks: footprint 4 m or less a side, 0.4-3.6 m tall) standing
## on the same floor side by side with a gap under Vesk's width (0.76 m capsule; gaps under 0.82 m, which he can only thread exactly) between them make a notch he can't pass and
## catches in (the junkyard: a cover stack 0.72 m off a Look68 block pinned him dead). Returns
## [[body a, body b, a's frame, filler hull points, gap, 2D hull]] for each such pair: the filler fills the gap over
## the length the two faces overlap, out to b's face (a V-shaped pocket between turned blocks is filled as a wedge),
## as tall as the lower box.
const SLOT_GAP := 0.82

static func _boxes(root: Node) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		_box(n, out)
	return out

static func _box(n: Node, out: Array) -> void:
	if not (n is StaticBody3D) or n is AnimatableBody3D or ((n as StaticBody3D).collision_layer & 1) == 0: return
	var cs: CollisionShape3D = null
	var k := 0
	for c in n.get_children():
		if c is CollisionShape3D: cs = c; k += 1
	if k != 1 or not (cs.shape is BoxShape3D) or cs.disabled: return
	# things that break or move (crates, reactive props with a script) are left out; a fight hazard (cover) is in,
	# and its filler goes with it (see fill)
	if n.get_script() != null or n.is_in_group("targets") or n.is_in_group("crate"): return
	if ((n as StaticBody3D).collision_layer & 4) != 0 and not n.has_meta("owner"): return
	var sz: Vector3 = (cs.shape as BoxShape3D).size * cs.global_transform.basis.get_scale()
	if sz.x > 4.0 or sz.z > 4.0 or sz.y < 0.4 or sz.y > 3.6: return
	var xf := cs.global_transform.orthonormalized()
	if absf(xf.basis.y.y) < 0.99: return          # tilted: not a block standing on the floor
	out.append([n, xf, sz])

## o1051: slots() for `owner`, a share of the work a frame. What is added to the level meanwhile is left out, as if all of it were
## done in the first tick. null: `owner` or the level went meanwhile.
const O1051 := preload("res://scripts/level/o1051/o1051.gd")
static func slots_shared(root: Node, owner: Node) -> Variant:
	var old: Array = slots(root) if O1051.CHECK else []
	var late := {}
	var note := func(n: Node) -> void: late[n.get_instance_id()] = true
	var tree := owner.get_tree(); tree.node_added.connect(note)
	var job := O1051.new(); var bx: Array = []; var stack: Array = [root]; var here := true
	while here and not stack.is_empty():
		var n: Variant = stack.pop_back()
		if is_instance_valid(n) and not late.has((n as Node).get_instance_id()):
			stack.append_array((n as Node).get_children())
			_box(n, bx)
		here = await job.on(owner)
	tree.node_added.disconnect(note)
	if not here: return null
	var grid := _grid(bx); var out: Array = []
	for i in bx.size():
		_pairs(bx, grid, i, out)
		if not await job.on(owner): return null
	out = out.filter(func(e): return is_instance_valid(e[0]) and is_instance_valid(e[1]))
	if O1051.CHECK:
		var same := old.size() == out.size(); var turned := 0      # turned: the yard's robot arm moves, so its filler is a little different each time
		for i in mini(old.size(), out.size()):
			same = same and is_same(old[i][0], out[i][0]) and is_same(old[i][1], out[i][1])
			if old[i][3] != out[i][3]: turned += 1
		print("[o1051-check] slots: %d, before %d, %s, %d beside something that moves" % [out.size(), old.size(), "same" if same else "DIFFERENT", turned])
	return out

static func slots(root: Node) -> Array:
	var bx := _boxes(root)
	var grid := _grid(bx)
	var out: Array = []
	for i in bx.size(): _pairs(bx, grid, i, out)
	return out

static func _grid(bx: Array) -> Dictionary:
	var grid := {}
	for i in bx.size():
		var o: Vector3 = (bx[i][1] as Transform3D).origin
		var key := Vector2i(floori(o.x / 4.0), floori(o.z / 4.0))
		if not grid.has(key): grid[key] = []
		grid[key].append(i)
	return grid

## the slots between box i and the later ones around it
static func _pairs(bx: Array, grid: Dictionary, i: int, out: Array) -> void:
	var a: Array = bx[i]
	var ao: Vector3 = (a[1] as Transform3D).origin
	var key := Vector2i(floori(ao.x / 4.0), floori(ao.z / 4.0))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for j in grid.get(key + Vector2i(dx, dz), []):
				if j <= i: continue
				var f = _slot(a, bx[j])
				if f != null: out.append(f)

## the filler between a and b, or null: [a, b, a's frame, hull points (a's frame), narrowest gap, hull 2D points]
static func _slot(a: Array, b: Array) -> Variant:
	var axf: Transform3D = a[1]; var asz: Vector3 = a[2]
	var bxf: Transform3D = b[1]; var bsz: Vector3 = b[2]
	# both on the same floor (bottoms within 0.15 m)
	var abot := axf.origin.y - asz.y * 0.5; var bbot := bxf.origin.y - bsz.y * 0.5
	if absf(abot - bbot) > 0.15: return null
	# turned against each other by at most 40 deg (any multiple of 90): a V-shaped pocket is filled too
	var da := fposmod(axf.basis.get_euler().y - bxf.basis.get_euler().y, PI / 2.0)
	if da > deg_to_rad(40.0) and da < PI / 2.0 - deg_to_rad(40.0): return null
	# b's corners in a's frame
	var inv := axf.affine_inverse()
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for sx in [-0.5, 0.5]:
		for sz in [-0.5, 0.5]:
			var p := inv * (bxf * Vector3(bsz.x * sx, 0, bsz.z * sz))
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z)); hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var ha := Vector2(asz.x, asz.z) * 0.5
	var binv := bxf.affine_inverse() * axf      # a's frame -> b's frame
	var hb := Vector2(bsz.x, bsz.z) * 0.5
	# a gap across x (b beside a's +x or -x face) with the along extents overlapping, or across z with x overlapping
	for ax in [0, 1]:
		var other: int = 1 - ax
		var olo := maxf(-ha[other], lo[other]); var ohi := minf(ha[other], hi[other])
		if ohi - olo < 0.3: continue
		var sgn := 0.0
		if lo[ax] >= ha[ax]: sgn = 1.0
		elif hi[ax] <= -ha[ax]: sgn = -1.0
		else: continue
		var face := ha[ax] * sgn
		# along a's face, how far out b is (rays from a's face straight out)
		var pts2: Array[Vector2] = []
		var far2: Array[Vector2] = []
		var gmin := INF
		for k in 7:
			var t := lerpf(olo, ohi, k / 6.0)
			var o := Vector3.ZERO; var dvec := Vector3.ZERO
			o[ax * 2] = face; o[other * 2] = t; dvec[ax * 2] = sgn
			var d := _ray_rect(binv * o, binv.basis * dvec, hb, SLOT_GAP + 0.8)
			if d == INF: continue
			gmin = minf(gmin, d)
			var near2 := Vector2.ZERO; near2[ax] = face; near2[other] = t
			var f2 := near2; f2[ax] = face + sgn * (d + 0.05)
			pts2.append(near2); far2.append(f2)
		if pts2.size() < 2 or gmin <= 0.02 or gmin >= SLOT_GAP: continue
		var hull2: Array[Vector2] = pts2.duplicate()
		hull2.append_array(far2)
		var h := minf(asz.y, bsz.y)
		var y0 := abot - axf.origin.y
		var pts := PackedVector3Array()
		for q in hull2:
			pts.append(Vector3(q.x, y0, q.y)); pts.append(Vector3(q.x, y0 + h, q.y))
		return [a[0], b[0], axf, pts, gmin, hull2]
	return null

## distance along d (a unit direction in b's frame) from o to b's footprint rectangle (half sizes hb), or INF past max_d
static func _ray_rect(o: Vector3, d: Vector3, hb: Vector2, max_d: float) -> float:
	var t0 := 0.0; var t1 := max_d
	for i in [0, 2]:
		var h: float = hb.x if i == 0 else hb.y
		if absf(d[i]) < 1e-6:
			if absf(o[i]) > h: return INF
			continue
		var ta := (-h - o[i]) / d[i]; var tb := (h - o[i]) / d[i]
		t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
		if t0 > t1: return INF
	return t0

## the filler bodies (fill() keeps them) for the vault bridge
static var bodies: Array = []
static var centres := PackedVector3Array()   # each filler's middle, for the 3.5 m "one is near" test

## Vesk's own vault check looks with mask-1 rays, which never see a filler (SLOT_LAYER), so dashing into a filler that
## closes the slot beside a waist-high crate, or a crate whose far side lands in a filled slot, found nothing to vault (or
## no room to land) and he stopped dead (traversal vault_crate). When he dashes or slides into a wall within 3.5 m of a
## filler, the vault check runs here once with the fillers also on layer 1, and they go
## straight back before anything else runs: the player's own check after this one then finds a vault already started.
static func _vault_bridge(p: CharacterBody3D, hv_before: Vector3, wish: Vector3) -> bool:
	if bodies.is_empty() or p.vault_dur > 0.0 or not p.is_on_wall() or hv_before.length() <= 2.0: return false
	if p.get("_no_vault") or not (p.dash_t > 0.0 or p.sliding or p.since_dash < 0.2): return false
	var near := false
	var at := p.global_position
	for c in centres:
		if Vector2(c.x - at.x, c.z - at.z).length_squared() < 12.25 and absf(c.y - at.y) < 2.5: near = true; break
	if not near: return false
	var was: Array[int] = []
	for b in bodies:
		if not is_instance_valid(b): was.append(0); continue
		var sb := b as StaticBody3D
		was.append(sb.collision_layer)
		if sb.collision_layer != 0: sb.collision_layer |= 1
	var ok: bool = p.call("_try_vault", hv_before, wish)
	for i in bodies.size():
		if is_instance_valid(bodies[i]): (bodies[i] as StaticBody3D).collision_layer = was[i]
	return ok

## add the fillers (once, after the fight hazards are placed): each is a convex CollisionShape3D on SLOT_LAYER only, so
## nothing but Vesk's own body meets it. Box-to-box slots share one static body under the level; a slot beside a fight
## cover gets a body of its own, returned in `follow` as [filler, cover] so snag320_live keeps it up only while the
## cover is solid. Hazard-to-hazard pairs are left (either may break). Returns the count.
static func fill(L: Node, root: Node, follow: Array = [], found: Variant = null) -> int:      # found: slots(root), when the caller has them (o1051)
	var n := 0
	bodies.clear(); centres.clear()
	var host: StaticBody3D = null
	var space := (L as Node3D).get_world_3d().direct_space_state
	for e in (found if found != null else slots(root)):
		var a: Node = e[0]; var b: Node = e[1]
		if _roofed(space, e[2], e[5], (e[3] as PackedVector3Array)): continue
		var ha := a.has_meta("owner"); var hb := b.has_meta("owner")
		if ha and hb: continue
		var on: StaticBody3D
		if ha or hb:
			on = StaticBody3D.new(); on.name = "Snag320Cover"; on.set_meta("snag320", true); on.collision_layer = SLOT_LAYER; on.collision_mask = 0
			L.add_child(on)
			follow.append([on, a if ha else b]); bodies.append(on)
		else:
			if host == null:
				host = StaticBody3D.new(); host.name = "Snag320Fill"; host.set_meta("snag320", true); host.collision_layer = SLOT_LAYER; host.collision_mask = 0
				L.add_child(host); bodies.append(host)
			on = host
		var cs := CollisionShape3D.new(); var cv := ConvexPolygonShape3D.new(); cv.points = e[3]
		cs.shape = cv; cs.name = "Snag320Slot"
		on.add_child(cs)
		cs.global_transform = e[2]
		var mid := Vector3.ZERO
		for q in (e[3] as PackedVector3Array): mid += q
		centres.append((e[2] as Transform3D) * (mid / maxf((e[3] as PackedVector3Array).size(), 1)))
		n += 1
		if OS.get_cmdline_user_args().has("--snag320-slots"): print("[snag320] fill at %s gap %.2f, %d points, on %s" % [((e[2] as Transform3D) * (e[3] as PackedVector3Array)[0]).snapped(Vector3.ONE * 0.01), e[4], (e[3] as PackedVector3Array).size(), on.get_path()])
	return n

## where stopping is right, not a snag: running into a wall within 30 deg of head-on, or into an inside corner (two
## walls, the stick pressing into both)
static func blocked(p: CharacterBody3D, w: Vector3) -> bool:
	w.y = 0.0
	if w.length() < 0.1: return false
	w = w.normalized()
	var ns: Array[Vector3] = []
	for i in p.get_slide_collision_count():
		var cn := p.get_slide_collision(i).get_normal()
		var h := Vector3(cn.x, 0, cn.z)
		if cn.y >= 0.5 or h.length() < 0.5: continue
		h = h.normalized()
		if w.angle_to(-h) < deg_to_rad(30.0): return true
		if w.dot(-h) > 0.05: ns.append(h)
	for i in ns.size():
		for j in range(i + 1, ns.size()):
			if ns[i].dot(ns[j]) < 0.9: return true
	return false

## something within 2 m over the filler's top (a stall's awning plank, a shelf): filled, the gap would become a ledge he
## climbs onto and wedges under (a plaza stall: counter, 0.65 m gap, back wall, plank overhead), so it is left open
static func _roofed(space: PhysicsDirectSpaceState3D, xf: Transform3D, hull2: Array, pts: PackedVector3Array) -> bool:
	var c := Vector2.ZERO
	for q in hull2: c += q
	c /= maxf(hull2.size(), 1)
	var top := -INF
	for p in pts: top = maxf(top, p.y)
	var probes: Array = [c]
	for q in hull2: probes.append((q as Vector2).lerp(c, 0.3))
	for q in probes:
		var at := xf * Vector3(q.x, top + 0.05, q.y)
		var r := PhysicsRayQueryParameters3D.create(at, at + Vector3(0, 2.0, 0)); r.collision_mask = 1
		if not space.intersect_ray(r).is_empty(): return true
	return false
