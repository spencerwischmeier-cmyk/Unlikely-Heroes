extends RefCounted
## env477 kit: probes (the level is read at build time: rays and collider boxes, never hand-placed guesses) and the
## atmosphere emitters. Soft unshaded ALPHA quads only (nothing additive, so nothing feeds the glow), no lights.
const A4 := preload("res://scripts/level/env402/env402_air.gd")
const C444 := preload("res://scripts/level/cam444/cam444.gd")

## first hit on the ray (empty: none); level colliders only (layer 1)
static func ray(L, from: Vector3, to: Vector3) -> Dictionary:
	var sp: PhysicsDirectSpaceState3D = (L as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return sp.intersect_ray(q)

## the Label3D positions (signs, hint boards): nothing goes within `gap` metres of one (xz)
static var _labels: Array = []
static func near_sign(L, p: Vector3, gap: float) -> bool:
	if _labels.is_empty():
		for lb in (L as Node).find_children("*", "Label3D", true, false): _labels.append((lb as Node3D).global_position)
		if _labels.is_empty(): _labels.append(Vector3(1e6, 0, 1e6))
	for q in _labels:
		if Vector2(q.x - p.x, q.z - p.z).length() < gap and absf(q.y - p.y) < 4.0: return true
	return false

## world boxes of every static body (layer 1) whose box shape centre lies in `r` (xz)
static func boxes_in(L, r: Rect2) -> Array:
	var out: Array = []
	for n in (L as Node).find_children("*", "StaticBody3D", true, false):
		var sb := n as StaticBody3D
		if sb.collision_layer & 1 == 0: continue
		for ab in C444._shape_boxes(sb):
			var c: Vector3 = (ab as AABB).get_center()
			if r.has_point(Vector2(c.x, c.z)): out.append([sb, ab])
	return out

## dust hanging in the light: tiny warm motes drifting slowly through a box (`ext` half-size) round `pos`
static func motes(name_: String, pos: Vector3, ext: Vector3, i: int, amount := 36) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.name = name_
	var q := QuadMesh.new(); q.size = Vector2(0.045, 0.045); p.mesh = q
	p.material_override = A4.mat(false)
	p.local_coords = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.emitting = false
	p.position = pos; p.seed = 4770 + i
	p.amount = amount; p.lifetime = 9.0; p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = ext
	var w := A4._wind()
	p.direction = (w + Vector3(0, 0.4, 0)).normalized(); p.spread = 70.0
	p.initial_velocity_min = 0.04; p.initial_velocity_max = 0.14
	p.gravity = Vector3(0, -0.012, 0) + w * 0.01
	p.damping_min = 0.0; p.damping_max = 0.02
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.5
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	var c := Color(1.0, 0.95, 0.82)
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.55), Color(c, 0.5), Color(c, 0.0)])
	p.color_ramp = g
	p.visibility_range_end = 45.0
	return p
