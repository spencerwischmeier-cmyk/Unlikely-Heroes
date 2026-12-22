extends RefCounted
## stuck495 (2026-12-21): places Vesk gets stuck or caught. `--no-stuck495` turns all of it off, `--stuck495-log` prints.
## knee() (player.gd, after _step_up): knee-high edges stopped him dead. The step-up climbs 0.42 m or less, and snag320's wall
##   glide leaves anything under 0.52 m to it, so the edges in between (the 0.45 m flower beds in Roof Gardens, the plaza
##   fountain's rim, slabs on the approach, the scrap line and in the junkyard) got neither. It is the same step for those:
##   running, on the ground, into an edge KNEE high or less with room to run on over it (a bench with a back or a counter
##   still stops him) and ground on it or behind it. Anything taller is a jump, as before.
## The rest is things that were solid but not drawn: body_of() and swapped() (cam254, walk154), litter_gone() (clutter151,
##   calm172) and pod() (w_routes).
const KNEE := 0.52          # = the height snag320 hands to the step-up (STEP_MAX + 0.1)
const DEEP := 0.75          # m he must have clear past the edge, along his run
const DROP := 1.6           # and ground no further down than this there (as the vault)
static var ON := not OS.get_cmdline_user_args().has("--no-stuck495")

static func knee(p: CharacterBody3D, hv: Vector3) -> void:
	if not ON or not p.is_on_wall() or p.vault_dur > 0.0 or p.riding or p.swing_hook != null: return
	var n := p.get_wall_normal(); n.y = 0.0
	hv.y = 0.0
	if n.length() < 0.3 or hv.length() < 1.0: return
	var dir := hv.normalized()
	if dir.dot(-n.normalized()) < 0.55: return
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		if c.get_normal().y < 0.5 and c.get_position().y - p.global_position.y > KNEE + 0.02: return
	var up := Vector3(0, KNEE, 0)
	var t0 := p.global_transform
	if p.test_move(t0, up): return
	var t1 := t0.translated(up)
	if p.test_move(t1, dir * 0.3): return
	var t2 := t1.translated(dir * 0.3)
	var col := KinematicCollision3D.new()
	if not p.test_move(t2, -up - Vector3(0, 0.05, 0), col) or col.get_normal().y < 0.9: return
	var rise := KNEE - col.get_travel().length()
	if rise <= p.STEP_MAX - 0.02: return                 # a step: _step_up's own business (it had a reason not to)
	# clear to run on over it (a bench's back, a wall behind it: no), and ground on or past it (never off into a drop)
	var top := t2.origin + col.get_travel()
	if p.test_move(t1, dir * DEEP): return
	var q := PhysicsRayQueryParameters3D.create(top + dir * DEEP + Vector3(0, 0.3, 0), top + dir * DEEP - Vector3(0, DROP, 0), p.collision_mask, [p.get_rid()])
	var h := p.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or (h.normal as Vector3).y < 0.8: return
	p.global_position = top
	p.velocity.x = hv.x * 0.97; p.velocity.z = hv.z * 0.97
	if p.velocity.y < 0.0: p.velocity.y = 0.0
	if not p._no_snap_smooth: p.vis_off = (p.vis_off - Vector3(0, rise, 0) - dir * 0.2).limit_length(1.6)
	p.grounded = true

# ---------------------------------------------------------------- drawing lost with its body (cam254 + walk154)
## cam254 moves a prop's drawing under its body; walk154 swaps a crate pile's plain box for a stepped body a frame or two
## later and frees the box, and the crates went with it: solid piles nobody could see. The box now names its replacement.
static func swapped(old: Node, new: Node) -> void:
	if ON: old.set_meta("stuck495_new", new.get_instance_id())

## the body to use for `b` now: itself, the one that replaced it, or null when it is gone
static func body_of(b: Variant) -> Variant:
	if not ON: return b
	if not is_instance_valid(b): return null
	if (b as Node).is_inside_tree(): return b
	var n: Variant = instance_from_id(int((b as Node).get_meta("stuck495_new", 0))) if (b as Node).has_meta("stuck495_new") else null
	return n if is_instance_valid(n) and (n as Node).is_inside_tree() else null

## walk154 puts the box back for a pile that turned out to move: its drawing goes back too
static func give_back(from: Variant, to: Node) -> void:
	if not ON or not is_instance_valid(from): return
	for c in (from as Node).get_children():
		if c is MeshInstance3D: c.reparent(to)

# ---------------------------------------------------------------- solid boxes left behind by removed panic litter
## clutter151 and calm172 take pieces of the panic litter away by shrinking the drawn instance; the solid box chaos.gd put
## down beside it stayed (the toppled stall on the lantern bridge, the cargo pod on the freight gangway): an invisible block in
## the walkway. When a removed piece was what filled a box and nothing else drawn there does, the box goes too.
const FILL := 0.4           # of the box's footprint
static func litter_gone(mmi: MultiMeshInstance3D, i: int) -> void:
	if not ON or mmi.multimesh == null: return
	var gone: PackedInt32Array = mmi.get_meta("stuck495_gone", PackedInt32Array())
	gone.append(i); mmi.set_meta("stuck495_gone", gone)
	var xfs: Array = mmi.get_meta("stuck495_xfs", mmi.get_meta("xfs", []))
	if i >= xfs.size(): return
	if not mmi.has_meta("stuck495_xfs"): mmi.set_meta("stuck495_xfs", xfs.duplicate())     # (calm172 writes the shrunk ones into xfs after this)
	var par := mmi.get_parent()
	for b in par.get_children():
		if not (b is StaticBody3D) or b.get_child_count() != 1 or not (b.get_child(0) is CollisionShape3D): continue
		var cs: CollisionShape3D = b.get_child(0)
		if cs.disabled or cs.has_meta("stuck495") or not (cs.shape is BoxShape3D): continue
		var to_box := cs.global_transform.affine_inverse()
		var size := (cs.shape as BoxShape3D).size
		if not _fills(mmi, xfs[i], to_box, size) or _filled(par, to_box, size): continue
		cs.set_meta("stuck495", true); cs.set_deferred("disabled", true)
		if OS.get_cmdline_user_args().has("--stuck495-log"): print("[stuck495] solid box of removed %s off at %s size %s" % [mmi.name, cs.global_position.snapped(Vector3.ONE * 0.1), size])

static func _fills(mmi: MultiMeshInstance3D, xf: Transform3D, to_box: Transform3D, size: Vector3) -> bool:
	var a: AABB = to_box * mmi.global_transform * xf * mmi.multimesh.mesh.get_aabb()
	var c := a.intersection(AABB(-size * 0.5, size))
	return c.size.y > 0.1 and c.size.x * c.size.z > size.x * size.z * FILL

static func _filled(par: Node, to_box: Transform3D, size: Vector3) -> bool:
	for k in par.get_children():
		if k is MultiMeshInstance3D and k.multimesh != null and k.multimesh.mesh != null:
			var gone: PackedInt32Array = k.get_meta("stuck495_gone", PackedInt32Array())
			var xfs: Array = k.get_meta("stuck495_xfs", k.get_meta("xfs", []))
			for j in xfs.size(): if not gone.has(j) and _fills(k, xfs[j], to_box, size): return true
		elif k is Node3D and not (k is CollisionObject3D) and (k as Node3D).visible and not (k is Light3D):
			if AABB(-size * 0.5, size).grow(0.3).has_point(to_box * (k as Node3D).global_position): return true     # a whole model standing there
	return false

# ---------------------------------------------------------------- the freight gangway's cargo pod
## the pod model is about 1 m high and was put down at its own size in a solid box of 3 x 2.4 x 6.2 m: a wall of nothing across
## half the walkway. Drawn at the size of its box now (as docks_dressing.skin_box does); the box, and so the way past it, is as it was.
static func pod(C: Node3D, at: Vector3, size: Vector3, yaw: float) -> bool:
	if not ON: return false
	preload("res://scripts/level/pod722/pod722.gd").skin(C)     # pod722: the clean container (PC)
	var am: ArrayMesh = C.mesh_of("docks/container")
	if am == null: return false
	var ab := am.get_aabb()          # long along x; the box is long along z
	var sc := Vector3(size.z / ab.size.x, size.y / ab.size.y, size.x / ab.size.z)
	var b := Basis(Vector3.UP, yaw + PI * 0.5) * Basis.from_scale(sc)
	if not C.batch.has("docks/container"): C.batch["docks/container"] = []
	C.batch["docks/container"].append(Transform3D(b, at - b * ab.get_center()))
	return true
