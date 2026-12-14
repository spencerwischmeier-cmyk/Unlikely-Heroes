extends RefCounted
## env396 kit: the few pieces env361_kit.gd does not have (ground-level life that stands at a wall's base, a clerestory
## window). Same rules: added to a Kit.CBatch in world space (plain colours merge into one draw per mesh), no lights, no
## instance uniforms. Ground pieces that are big enough to stand on also get a box collider the size of what you see.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K := preload("res://scripts/level/yard/look52_kit.gd")

## one shared static body per area for the standable pieces
static func body(host: Node3D) -> StaticBody3D:
	var sb := host.get_node_or_null("Env396Solids") as StaticBody3D
	if sb == null:
		sb = StaticBody3D.new(); sb.name = "Env396Solids"; host.add_child(sb)
	return sb

static func _solid(host: Node3D, xf: Transform3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh
	cs.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	body(host).add_child(cs)

## a wooden crate standing on the floor in front of the face: centre (a, c out), size s, a little yaw; `b0` = floor height
static func crate(B, host: Node3D, W, a: float, c: float, s: float, yaw := 0.0, b0 := 0.0) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var base := Basis(W.u, Vector3.UP, W.n) * bs
	var ctr: Vector3 = W.p(a, b0 + s * 0.5, c)
	var wood := Kit.paint("crate396", Color(0.62, 0.45, 0.28), 0.85)
	var slat := Kit.paint("crate396d", Color(0.44, 0.3, 0.18), 0.85)
	B.add("crate", K.ubox(), wood, Transform3D(base.scaled_local(Vector3(s, s, s)), ctr))
	for dy in [-0.36, 0.36]:   # the two darker bands round the crate
		B.add("crate_band", K.ubox(), slat, Transform3D(base.scaled_local(Vector3(s + 0.02, s * 0.1, s + 0.02)), ctr + Vector3.UP * dy * s))
	_solid(host, Transform3D(base, ctr), Vector3(s, s, s))

## a lidded street bin: a cylinder with a darker lid and band
static func bin(B, host: Node3D, W, a: float, c: float, col := Color(0.26, 0.48, 0.44), b0 := 0.0) -> void:
	var r := 0.3; var h := 0.82
	var ctr: Vector3 = W.p(a, b0 + h * 0.5, c)
	B.add("bin", Kit.ucyl(), Kit.paint("bin396_" + col.to_html(false), col, 0.6, 0.3), Transform3D(Basis().scaled(Vector3(r * 2, h, r * 2)), ctr))
	B.add("bin_lid", Kit.ucyl(), Kit.paint("binlid396", col.darkened(0.35), 0.55, 0.3), Transform3D(Basis().scaled(Vector3(r * 2.15, 0.07, r * 2.15)), ctr + Vector3.UP * (h * 0.5 + 0.02)))
	B.add("bin_band", Kit.ucyl(), Kit.paint("binlid396", col.darkened(0.35), 0.55, 0.3), Transform3D(Basis().scaled(Vector3(r * 2.08, 0.06, r * 2.08)), ctr + Vector3.UP * 0.12))
	_solid(host, Transform3D(Basis(), ctr + Vector3.UP * 0.02), Vector3(r * 2, h + 0.06, r * 2))

## a clerestory window high on an industrial wall: dark glass, a grey frame and sill, no shutters
static func clerestory(B, W, a: float, b: float, ww: float, wh: float) -> void:
	Kit.window(B, W, a, b, ww, wh, false, false, false, Color(0, 0, 0, 0), Color(0.62, 0.66, 0.68))
	Kit.slab(B, W, "cl_mull", Kit.paint("cl_mull", Color(0.3, 0.34, 0.36), 0.6, 0.4), a, b, 0.05, wh, 0.07)
