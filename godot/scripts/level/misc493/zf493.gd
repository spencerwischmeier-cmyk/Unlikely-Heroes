extends RefCounted
## zf493 (H300, health493 #8, `--no-zf493` = off): the near-tier z-fight (faces <= 2 cm apart, which fight at range on the
## compat renderer: phone / web) facing up went 1,043 -> 3,094 m2, led by the junkyard's look68 stain flats over the
## Spread_junk and Level ground (1,442 + 504 m2). ground321 brought those flats down from 5.8-7 cm to 6-25 mm (so the
## react props stand on their stains); at 6 mm a 24-bit depth buffer cannot keep them apart past ~70 m. Here (right after
## ground321, same pass) every up-facing look68 flat 0-25 mm over the floor under it goes up LIFT m, so the thinnest gap
## is 10 mm (a 24-bit depth step grows with distance squared, so the fight starts about 1.3x further out) and the order
## of stacked layers is kept. Under 3 cm, still on the floor for anything standing on it. Most flats stay inside the
## probe's 2 cm "near" tier: clearing it would float them again (ground321's finding). No new geometry; the static
## batcher's record is updated as ground321 does.
const LIFT := 0.004
const MAX_GAP := 0.025
const Ground316 := preload("res://scripts/level/ground316/ground316.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-zf493")
static var stats := { seen = 0, lifted = 0 }

static func lift(L: Node3D) -> void:
	if not ON: return
	var space := L.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new(); q.collide_with_areas = false
	# drawn tops with no collider (a ray can't see them): a flat just under one would be lifted into it
	var tops := {}     # Vector2i 4 m cell -> [AABB]
	for m in L.find_children("*", "MeshInstance3D", true, false):
		var g3 := m as MeshInstance3D
		if g3.mesh == null or not g3.is_visible_in_tree(): continue
		var bb: AABB = g3.global_transform * g3.get_aabb()
		if bb.size.y < 0.02 or bb.size.x > 40.0 or bb.size.z > 40.0: continue
		for cx in range(floori(bb.position.x / 4.0), floori(bb.end.x / 4.0) + 1):
			for cz in range(floori(bb.position.z / 4.0), floori(bb.end.z / 4.0) + 1):
				var key := Vector2i(cx, cz)
				if not tops.has(key): tops[key] = []
				(tops[key] as Array).append(bb)
	for mi in L.find_children("L68_*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
		if mm == null or not (mm.mesh is PlaneMesh): continue
		var xfs: Array = mi.get_meta("xforms", [])
		if xfs.size() != mm.instance_count: continue
		var g: Transform3D = (mi as Node3D).global_transform
		var n := 0
		for i in xfs.size():
			var xf: Transform3D = xfs[i]
			var w := g * xf
			if w.basis.y.normalized().y < 0.98: continue
			stats.seen += 1
			q.from = w.origin + Vector3(0, 0.3, 0); q.to = w.origin - Vector3(0, 0.3, 0)
			var h := space.intersect_ray(q)
			if h.is_empty() or (h.normal as Vector3).y < 0.9: continue
			var gap: float = w.origin.y - (h.position as Vector3).y
			if gap < -0.001 or gap > MAX_GAP: continue
			if _under_top(tops, w.origin): stats.kept = int(stats.get("kept", 0)) + 1; continue
			xf.origin += g.basis.inverse() * Vector3(0, LIFT, 0)
			xfs[i] = xf; mm.set_instance_transform(i, xf)
			n += 1
		if n > 0:
			stats.lifted += n
			Ground316.sync_batcher(mi)
	if OS.get_cmdline_user_args().has("--ground321-log"): print("[zf493] stain flats: %d seen, %d lifted %.0f mm, %d left under a drawn top" % [stats.seen, stats.lifted, LIFT * 1000.0, int(stats.get("kept", 0))])

## a drawn top over this flat within LIFT + 3 mm (the lift would bring it under 2 mm of that face)
static func _under_top(tops: Dictionary, p: Vector3) -> bool:
	for bb in tops.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []):
		var b: AABB = bb
		if p.x < b.position.x or p.x > b.end.x or p.z < b.position.z or p.z > b.end.z: continue
		var dy: float = b.end.y - p.y
		if dy > -0.001 and dy < LIFT + 0.003: return true
	return false
