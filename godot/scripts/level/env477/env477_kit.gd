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

# ------------------------------------------------------------------ cloth and fittings (review fix, d09ee5c)
static var _drapes: Array = []        # cached draped-tarp meshes, one per variant
static var _hood: CylinderMesh

## a draped canvas sheet, 1 m wide and 1 m deep, hanging from its top edge (local: x along the face -0.5..0.5, y 0 down
## to about -1, z out from the face): the top sags between three tie points, soft vertical folds that open out toward
## the hem, and a scalloped, uneven bottom edge. Two-sided material, normals generated, so the sun picks out the folds.
static func drape(variant: int) -> ArrayMesh:
	while _drapes.size() <= variant: _drapes.append(null)
	if _drapes[variant] != null: return _drapes[variant]
	var rr := RandomNumberGenerator.new(); rr.seed = 47790 + variant
	var NX := 28; var NY := 9
	var folds := rr.randf_range(4.0, 5.5); var ph := rr.randf_range(0.0, TAU)
	var hem: Array = []
	for i in NX + 1:
		var u := float(i) / NX
		hem.append(-1.0 + 0.07 * absf(sin(u * PI * 3.0)) + rr.randf_range(-0.035, 0.035))   # scallops between the ties, ragged
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in NY + 1:
		var v := float(j) / NY
		for i in NX + 1:
			var u := float(i) / NX
			var top := -0.09 * absf(sin(u * PI * 2.0))          # ties at both ends and the middle, sag between
			var y := lerpf(top, float(hem[i]), v)
			var fold := sin(u * folds * TAU + ph) * 0.5 + 0.5
			var z := 0.05 + v * (0.012 + 0.045 * fold)             # flush at the top, folds open out toward the hem
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(u - 0.5, y, z))
	for j in NY:
		for i in NX:
			var a := j * (NX + 1) + i; var b := a + 1; var c := a + NX + 1; var d := c + 1
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	st.generate_normals()
	_drapes[variant] = st.commit()
	return _drapes[variant]

## a canvas tarp on a container face: a draped sheet `ww` wide, `drop` deep, its top `b1` (wall frame), centred at `a`;
## two ratchet straps over it (orange webbing with a buckle) that wrap over the top edge, and rope ties at the corners
static func tarp(B, W, a: float, b1: float, ww: float, drop: float, col: Color, variant: int) -> void:
	var Kit := preload("res://scripts/level/env361/env361_kit.gd")
	B.add("drape477_%d_%s" % [variant, col.to_html(false)], drape(variant), Kit.cloth("drape477_" + col.to_html(false), col), Transform3D(W.basis(ww, drop, 1.0), W.p(a, b1, 0.0)))
	var web := Kit.paint("web477", Color(0.86, 0.5, 0.16), 0.85)
	var buckle := Kit.paint("buckle477", Color(0.62, 0.64, 0.66), 0.45, 0.6)
	var rope := Kit.paint("rope477", Color(0.74, 0.66, 0.48), 0.9)
	for s in [-0.3, 0.3]:
		var x: float = a + s * ww
		Kit.slab(B, W, "web477", web, x, b1 - drop * 0.5 + 0.02, 0.07, drop + 0.06, 0.012, 0.1)      # down the sheet
		B.add("web477", Kit.K.ubox(), web, Transform3D(W.basis(0.07, 0.012, 0.3), W.p(x, b1 + 0.006, -0.05)))   # over the top edge
		Kit.slab(B, W, "buckle477", buckle, x, b1 - drop * 0.62, 0.1, 0.07, 0.03, 0.1)
	for s in [-0.5, 0.5]:
		Kit.slab(B, W, "rope477", rope, a + s * ww * 0.98, b1 - 0.06, 0.05, 0.14, 0.04, 0.04)

## a rain hood (a shallow cone) for a vent stack
static func hood() -> CylinderMesh:
	if _hood == null:
		_hood = CylinderMesh.new(); _hood.top_radius = 0.04; _hood.bottom_radius = 0.5; _hood.height = 0.22; _hood.radial_segments = 12; _hood.rings = 1
	return _hood
