extends RefCounted
## snag320: Vesk never snags while running (`--no-snag320` leaves it out). Called from player.gd right after his
## move_and_slide (one line). Only on the ground, running (stick held, not dashing, sliding, riding, vaulting, in the
## wrench lunge or a slam), touching one wall or prop side:
##   glide   grazing a wall, a crate's side or a prop's corner with the stick 30 deg or more off head-on (15 deg on a
##           box's corner or a round post, which he swings round), the slide
##           keeps the speed he had along the surface instead of the cut move_and_slide makes (8.4 -> 4.5 m/s on a
##           crate corner); over the next 15 deg it blends from the plain slide to the full glide. Head-on (< 30 deg)
##           he still stops, as before. Two walls at once (an inside corner), or a wall right along the way he would
##           glide, are left as they are.
##   slots   (snag320_live.gd, once at load) the 66 gaps under his width between small solid boxes (a fight cover stack
##           0.5 m off a block, junk piles 0.1-0.7 m apart, stepped market seating) get a flat collider, so he slides
##           along one face instead of wedging in the notch. See slots() / fill().
## Logged by the snag logger (`--snag320-log`); the route runner is `--snag320-walk`, the spot probe `--snag320-probe`.
static var off := OS.get_cmdline_user_args().has("--no-snag320")
const GLIDE_A0 := 30.0
const GLIDE_A1 := 45.0
const EDGE_A0 := 15.0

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
	if off or not p.grounded or not was_grounded: return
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
	if ang < a0: return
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
	var keep := lerpf(hv.length(), hv_before.length(), k)
	if keep <= hv.length() + 0.05: return
	p.velocity.x = t.x * keep; p.velocity.z = t.z * keep
	# and the distance the cut cost this frame, along the surface (stops at anything in the way)
	p.move_and_collide(t * (keep - hv.length()) * p.get_physics_process_delta_time())

static func _low(p: CharacterBody3D, n: Vector3) -> bool:
	var from := p.global_position + Vector3(0, p.STEP_MAX + 0.1, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - n * 0.7); q.exclude = [p.get_rid()]; q.collision_mask = p.collision_mask
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## ---- narrow slots between small boxes ----
## Two small solid boxes (crates, cover stacks, prop blocks: footprint 4 m or less a side, 0.4-2.6 m tall) standing
## on the same floor side by side with a gap under Vesk's width (0.76 m capsule; gaps under 0.75 m) between them make a notch he can't pass and
## catches in (the junkyard: a cover stack 0.72 m off a Look68 block pinned him dead). Returns
## [[body a, body b, filler transform, filler size]] for each such pair: the filler fills the gap over the length the
## two faces overlap, in a's frame, as tall as the lower box.
const SLOT_GAP := 0.75

static func _boxes(root: Node) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if not (n is StaticBody3D) or n is AnimatableBody3D or ((n as StaticBody3D).collision_layer & 1) == 0: continue
		var cs: CollisionShape3D = null
		var k := 0
		for c in n.get_children():
			if c is CollisionShape3D: cs = c; k += 1
		if k != 1 or not (cs.shape is BoxShape3D) or cs.disabled: continue
		# things that break or move (crates, reactive props with a script) are left out; a fight hazard (cover) is in,
		# and its filler goes with it (see fill)
		if n.get_script() != null or n.is_in_group("targets") or n.is_in_group("crate"): continue
		if ((n as StaticBody3D).collision_layer & 4) != 0 and not n.has_meta("owner"): continue
		var sz: Vector3 = (cs.shape as BoxShape3D).size * cs.global_transform.basis.get_scale()
		if sz.x > 4.0 or sz.z > 4.0 or sz.y < 0.4 or sz.y > 2.6: continue
		var xf := cs.global_transform.orthonormalized()
		if absf(xf.basis.y.y) < 0.99: continue          # tilted: not a block standing on the floor
		out.append([n, xf, sz])
	return out

static func slots(root: Node) -> Array:
	var bx := _boxes(root)
	var grid := {}
	for i in bx.size():
		var o: Vector3 = (bx[i][1] as Transform3D).origin
		var key := Vector2i(floori(o.x / 4.0), floori(o.z / 4.0))
		if not grid.has(key): grid[key] = []
		grid[key].append(i)
	var out: Array = []
	for i in bx.size():
		var a: Array = bx[i]
		var ao: Vector3 = (a[1] as Transform3D).origin
		var key := Vector2i(floori(ao.x / 4.0), floori(ao.z / 4.0))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for j in grid.get(key + Vector2i(dx, dz), []):
					if j <= i: continue
					var f = _slot(a, bx[j])
					if f != null: out.append(f)
	return out

## the filler between a and b, or null
static func _slot(a: Array, b: Array) -> Variant:
	var axf: Transform3D = a[1]; var asz: Vector3 = a[2]
	var bxf: Transform3D = b[1]; var bsz: Vector3 = b[2]
	# both on the same floor (bottoms within 0.15 m)
	var abot := axf.origin.y - asz.y * 0.5; var bbot := bxf.origin.y - bsz.y * 0.5
	if absf(abot - bbot) > 0.15: return null
	# near parallel (within 15 deg, any multiple of 90)
	var da := fposmod(axf.basis.get_euler().y - bxf.basis.get_euler().y, PI / 2.0)
	if da > deg_to_rad(15.0) and da < PI / 2.0 - deg_to_rad(15.0): return null
	# b's corners in a's frame
	var inv := axf.affine_inverse()
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for sx in [-0.5, 0.5]:
		for sz in [-0.5, 0.5]:
			var p := inv * (bxf * Vector3(bsz.x * sx, 0, bsz.z * sz))
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z)); hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var ha := Vector2(asz.x, asz.z) * 0.5
	# a gap across x (b beside a's +x or -x face) with the z extents overlapping, or across z with x overlapping
	for ax in [0, 1]:
		var other: int = 1 - ax
		var olo := maxf(-ha[other], lo[other]); var ohi := minf(ha[other], hi[other])
		if ohi - olo < 0.3: continue
		var g0 := 0.0; var g1 := 0.0
		if lo[ax] >= ha[ax]: g0 = ha[ax]; g1 = lo[ax]
		elif hi[ax] <= -ha[ax]: g0 = hi[ax]; g1 = -ha[ax]
		else: continue
		var gap := g1 - g0
		if gap <= 0.02 or gap >= SLOT_GAP: continue
		# the filler: a box over [g0, g1 + a little] across, [olo, ohi] along, as tall as the lower box
		var h := minf(asz.y, bsz.y)
		# (b turned a little against a: the gap widens along the faces; the filler reaches b's far corner, inside b)
		var dt := minf(da, PI / 2.0 - da)
		var extra: float = tan(dt) * (ohi - olo)
		var c := Vector2.ZERO; var s := Vector2.ZERO
		var sgn := 1.0 if g1 > 0.0 and g0 >= 0.0 else -1.0
		c[ax] = (g0 + g1) * 0.5 + sgn * extra * 0.5; s[ax] = gap + 0.1 + extra
		c[other] = (olo + ohi) * 0.5; s[other] = ohi - olo
		var local := Vector3(c.x, abot - axf.origin.y + h * 0.5, c.y)
		var fx := Transform3D(axf.basis, axf * local)
		return [a[0], b[0], fx, Vector3(s.x, h, s.y), gap]
	return null

## add the fillers (once, after the fight hazards are placed): each is a box CollisionShape3D on layer 1, on the
## hazard's own body when one side is a fight cover (it goes and comes back with it), else on one static body under
## the level. Hazard-to-hazard pairs are left (either may break). Returns the count.
static func fill(L: Node, root: Node) -> int:
	var n := 0
	var host: StaticBody3D = null
	for e in slots(root):
		var a: Node = e[0]; var b: Node = e[1]
		var ha := a.has_meta("owner"); var hb := b.has_meta("owner")
		if ha and hb: continue
		var on: StaticBody3D
		if ha: on = a
		elif hb: on = b
		else:
			if host == null:
				host = StaticBody3D.new(); host.name = "Snag320Fill"; host.collision_layer = 1; host.collision_mask = 0
				L.add_child(host)
			on = host
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = e[3]
		cs.shape = bs; cs.name = "Snag320Slot"
		on.add_child(cs)
		cs.global_transform = e[2]
		n += 1
		if OS.get_cmdline_user_args().has("--snag320-slots"): print("[snag320] fill %s size %s gap %.2f on %s" % [(e[2] as Transform3D).origin.snapped(Vector3.ONE * 0.01), (e[3] as Vector3).snapped(Vector3.ONE * 0.01), e[4], on.get_path()])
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
