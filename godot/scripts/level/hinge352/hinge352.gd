extends RefCounted
## hinge352 (`--no-hinge352` = off): things that open, shut, spin or slide look solid doing it.
## Measured with hinge352_probe.gd (cycles every scripted mover in level 1; report in manager/hinge352). Fixes:
##  - Crane Yard arena gate: each sliding door's collider sat at the gate's middle, not under its door (Kit places a
##    part's collider at the prop's own spot), so the opened gate kept a 1.3 m invisible wall inside each side of the
##    5.2 m opening (2.6 m left to walk through). fit_slide() moves each door's collider under the door it belongs to.
##    The doors also slid at a constant speed from a dead stop: ease() softens the start and end.
##  - Bank vault door (gadget lock): swung 109 deg into the bank wall, started at full speed and overshot (a "back"
##    tween), and its blockers switched off before it moved. Now it stops just short of the first thing in its way
##    (swing_to()), eases in and out, creaks as it starts, and the blockers go once it is most of the way open.
##  - Holding-pen cage doors: the "back" tween dipped them ~27 cm into the floor before they rose, the colliders went
##    before the doors moved, and they lifted in silence. Now they ease up, the colliders go as they pass head
##    height, and a roller-door sound plays at the cages.
##  - Secret cache lids and the switch lever: a "back" tween in-and-out first turned them the wrong way (lids into
##    their box); now the overshoot is at the end only.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hinge352")

static func ease_slide(x: float) -> float:
	return x if not ON else x * x * (3.0 - 2.0 * x)

## move a sliding part's own box colliders under its visible box (same height and size; along the part's x and z)
static func fit_slide(part: Node3D) -> int:
	if not ON or part == null: return 0
	var vis := AABB(); var first := true
	for m in part.find_children("*", "MeshInstance3D", true, false) + ([part] if part is MeshInstance3D else []):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var b: AABB = _rel(mi, part) * mi.get_aabb()
		if first: vis = b; first = false
		else: vis = vis.merge(b)
	if first: return 0
	var n := 0
	for sb in part.find_children("*", "StaticBody3D", true, false):
		var s3 := sb as Node3D
		var rx := _rel(s3, part)
		var c := vis.get_center()
		var want := Vector3(c.x, rx.origin.y, c.z)
		if want.distance_to(rx.origin) > 0.05:
			# new part-relative origin -> the body's own parent space
			var to_parent := _rel(s3.get_parent() as Node3D, part).affine_inverse() if s3.get_parent() != part else Transform3D.IDENTITY
			s3.position = to_parent * want
			n += 1
	return n

## transform of `n` in `anc`'s space (works before the nodes are in the tree)
static func _rel(n: Node3D, anc: Node3D) -> Transform3D:
	var x := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != anc:
		if c is Node3D: x = (c as Node3D).transform * x
		c = c.get_parent()
	return x

## the widest swing (up to `delta` radians about the leaf's own y) before its box meets anything solid
static func swing_to(leaf: Node3D, shut: float, delta: float) -> float:
	if not ON or leaf == null or not leaf.is_inside_tree(): return shut + delta
	var box := AABB(); var first := true
	for m in leaf.find_children("*", "MeshInstance3D", true, false) + ([leaf] if leaf is MeshInstance3D else []):
		var mi := m as MeshInstance3D
		var b: AABB = leaf.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		if first: box = b; first = false
		else: box = box.merge(b)
	if first: return shut + delta
	var own := []
	for c in leaf.find_children("*", "CollisionObject3D", true, false): own.append((c as CollisionObject3D).get_rid())
	var sh := BoxShape3D.new(); sh.size = (box.size - Vector3(0.06, 0.1, 0.06)).max(Vector3.ONE * 0.02)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.exclude = own
	var space := leaf.get_world_3d().direct_space_state
	var keep := leaf.rotation.y
	var parent_x: Transform3D = leaf.get_parent_node_3d().global_transform if leaf.get_parent_node_3d() else Transform3D.IDENTITY
	var best := delta
	var steps := 40
	var touching_at_rest := {}
	for k in steps + 1:
		var a := delta * float(k) / steps
		var lx := Transform3D(Basis.from_euler(Vector3(leaf.rotation.x, shut + a, leaf.rotation.z)).scaled(leaf.scale), leaf.position)
		q.transform = (parent_x * lx) * Transform3D(Basis.IDENTITY, box.get_center())
		q.transform.basis = q.transform.basis.orthonormalized()
		var hits := space.intersect_shape(q, 8)
		if k == 0:
			for h in hits: touching_at_rest[h.rid] = true      # its own frame at rest
			continue
		var new_hit := hits.any(func(h): return not touching_at_rest.has(h.rid))
		if new_hit:
			best = delta * float(k - 1) / steps
			break
	leaf.rotation.y = keep
	return shut + best

## Force-field gates (level_skyharbor.open_gate; the junkyard, causeway, yard and yard-west gates). Their colliders went the
## moment the gate began to sink, so for about 0.5 s the red field still stood across the doorway with nothing there (beta
## pass 49: a walk-through gap). Now each collider rides down with the gate (they are its children) and goes once its own
## top is below step height over the gate's resting floor (the field's when the field has sunk to the floor, each post's
## when that post has), so what you see is what stops you. The sink itself (6 m, into the ground under it: every collider
## the sinking gate passes through lies below its resting floor) is unchanged.
const GATE_STEP := 0.25
static func gate_open(L: Node, n: Node3D, tw: Tween, secs: float) -> void:
	var bodies: Array = n.find_children("*", "StaticBody3D", true, false)
	if not ON:
		for sb in bodies: sb.queue_free()
		return
	var tops := []      # [body, its shapes' top over the gate's origin]
	for sb in bodies:
		# a part that is not drawn (the Crane Yard arena gate hides its field: its sliding doors stand in) goes at once, as before
		var vp: Node = (sb as Node).get_parent()
		if vp is VisualInstance3D and not (vp as VisualInstance3D).is_visible_in_tree():
			sb.queue_free(); continue
		var top := -INF
		for cs in (sb as Node).find_children("*", "CollisionShape3D", false, false):
			var sh = (cs as CollisionShape3D).shape
			if sh == null: continue
			var ab: AABB = _rel(cs, n) * (AABB(-sh.size / 2, sh.size) if sh is BoxShape3D else (sh as Shape3D).get_debug_mesh().get_aabb())
			top = maxf(top, ab.end.y)
		tops.append([sb, top if top > -INF else 0.0])
	var y0 := n.position.y
	tw.parallel().tween_method(func(_v: float):
		if not is_instance_valid(n): return
		var dy := y0 - n.position.y
		for e in tops:
			if e[0] != null and is_instance_valid(e[0]) and float(e[1]) - dy <= GATE_STEP:
				(e[0] as Node).queue_free(); e[0] = null, 0.0, 1.0, secs)

## Boom bars beside a railing end (beta pass 50: the Relay Pylon and pallet lift gates). The arm turns on the post's
## centre line, so as it swings up its top corner at the post turns into the railing it is hinged against (6.5 cm in,
## over the top 15 cm of the rail). Once, as the level settles (before it is ever seen to move), a bar whose raised arm
## would enter the world at the post moves the arm to the side of the post (as a real boom barrier is mounted), the
## side where the arm is clear both lying across the gap and standing up. Its collider and the gap it closes are as before.
const SIDE := 0.2      # arm centre off the post line: railing half width 0.125 + arm half 0.065 + 1 cm
static func side_mount(bar: Node3D) -> void:
	if not ON: return
	var arm: Node3D = bar.get("arm")
	if arm == null or not arm.is_inside_tree(): return
	var w: float = bar.get("w")
	var space := bar.get_world_3d().direct_space_state
	var own: Array[RID] = []
	var cs: CollisionShape3D = bar.get("body")
	if cs and cs.get_parent() is CollisionObject3D: own.append((cs.get_parent() as CollisionObject3D).get_rid())
	var hit := func(z: float, a: float, from: float, to: float) -> bool:
		var sh := BoxShape3D.new(); sh.size = Vector3(to - from, 0.13, 0.13)
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1; q.exclude = own
		q.transform = bar.global_transform * Transform3D(Basis(), Vector3(arm.position.x, arm.position.y, z)) \
			* Transform3D(Basis(Vector3.BACK, -a), Vector3.ZERO) * Transform3D(Basis(), Vector3(-(from + to) * 0.5, 0, 0))
		return not space.intersect_shape(q, 1).is_empty()
	# the arm's first 0.5 m, standing up: clear on the post line = nothing to do
	if not hit.call(arm.position.z, PI * 0.5, 0.0, 0.5) and not hit.call(arm.position.z, 1.0, 0.0, 0.5): return
	for z in [SIDE, -SIDE]:
		if hit.call(z, 0.0, 0.0, w) or hit.call(z, PI * 0.5, 0.0, w) or hit.call(z, 1.0, 0.0, w): continue
		arm.position.z = z
		if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--hinge352-probe")):
			print("[hinge352] SIDEMOUNT %s arm moved %.2f m to the post's side" % [bar.name, z])
		return
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--hinge352-probe")):
		print("[hinge352] SIDEMOUNT %s no clear side, left on the post line" % bar.name)
