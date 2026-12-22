extends RefCounted
## vfx498 probe (`--vfx498-log`): how much of each blast mark has floor under it. 33 spots over the disc, each with a ray
## along the mark's normal: `air` = nothing within 0.24 m under it (it hung there), `under` = the floor is more than 3 cm
## above the card (it was hidden, a straight cut). One line per mark, and the running share of marks more than 5 % off.
static var n := {}
static var bad := {}

static func mark(kind: String, node: Node3D, pos: Vector3, nm: Vector3, r: float) -> void:
	var ss := node.get_world_3d().direct_space_state
	var x := nm.cross(Vector3.FORWARD if absf(nm.z) < 0.9 else Vector3.RIGHT).normalized()
	var y := nm.cross(x)
	var air := 0; var under := 0; var all := 0
	for ring in 5:
		var rr := r * ring / 4.0 * 0.9
		for i in (1 if ring == 0 else 8):
			var p := pos + (x * cos(TAU * i / 8.0) + y * sin(TAU * i / 8.0)) * rr
			var q := PhysicsRayQueryParameters3D.create(p + nm * 0.4, p - nm * 0.24, 1)
			q.hit_from_inside = true
			var h := ss.intersect_ray(q)
			all += 1
			if h.is_empty(): air += 1
			elif ((h.position as Vector3) - p).dot(nm) > 0.03: under += 1
	n[kind] = int(n.get(kind, 0)) + 1
	if (air + under) * 20 > all: bad[kind] = int(bad.get(kind, 0)) + 1
	print("[vfx498] %s r=%.2f at %s air %d%% under %d%% | %s with more than 5%% off: %d of %d" % [kind, r, pos.snapped(Vector3.ONE * 0.1), air * 100 / all, under * 100 / all, kind, int(bad.get(kind, 0)), n[kind]])
