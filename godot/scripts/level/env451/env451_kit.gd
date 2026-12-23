extends RefCounted
## env451 kit: things that move with the wind. The fixed parts (poles, brackets) go in the area's Kit.CBatch; the moving
## part of each is ONE small MeshInstance3D (its pieces merged into one mesh, so one draw) on a pivot node that
## env451_air.gd turns while Vesk is near: E451_flag_* (a pennant), E451_anemo_* (a cup anemometer's rotor). Windsocks
## come from env422's kit (E422_sock pivots, swung the same way). No colliders, no lights, no instance uniforms.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K := preload("res://scripts/level/yard/look52_kit.gd")
const G872 := preload("res://scripts/level/g872/g872.gd")      # pennants with clean edges (PC)

static var _flag_mesh: QuadMesh
static var _flag_mats := {}
static var _rotor_mesh: ArrayMesh
static var _rotor_mat: StandardMaterial3D

## a pennant flag: a long triangle in `col` with a cream hoist band (alpha scissor, two-sided)
static func _flag_mat(col: Color) -> StandardMaterial3D:
	var k := col.to_html(false)
	if _flag_mats.has(k): return _flag_mats[k]
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 64:
			var u := x / 63.0; var v := absf(y - 15.5) / 15.5
			var inside := v < 1.0 - u * 0.92
			var c := Color(0.95, 0.92, 0.84) if u < 0.1 else col
			if absf(u - 0.55) < 0.06: c = col.darkened(0.25)
			img.set_pixel(x, y, Color(c, 1.0 if inside else 0.0))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.9
	_flag_mats[k] = m
	return m

## a pennant on a pole standing at `p` (the pole's foot), `h` tall. Returns the flag's pivot.
static func pennant(B, host: Node3D, p: Vector3, h: float, col: Color) -> Node3D:
	B.add("pn_pole", Kit.ucyl(), Kit.paint("pnpole451", Color(0.82, 0.83, 0.8), 0.5, 0.4), Transform3D(Basis().scaled(Vector3(0.07, h, 0.07)), p + Vector3(0, h * 0.5, 0)))
	B.add("pn_knob", Kit.usph(), Kit.paint("pnknob451", Color(0.85, 0.66, 0.25), 0.4, 0.5), Transform3D(Basis().scaled(Vector3(0.12, 0.12, 0.12)), p + Vector3(0, h + 0.04, 0)))
	if _flag_mesh == null:
		_flag_mesh = QuadMesh.new(); _flag_mesh.size = Vector2(1.5, 0.6); _flag_mesh.subdivide_width = 3
	var pivot := Node3D.new(); pivot.name = "E451_flag"; host.add_child(pivot, preload("res://scripts/level/f968/f968.gd").ON)     # f968: a readable name (E451_flag2 ...), or the wind finds only the first one of an area
	pivot.global_position = p + Vector3(0, h - 0.32, 0)
	var mi := MeshInstance3D.new(); mi.mesh = G872.pennant(col) if G872.ON else _flag_mesh; mi.material_override = G872.cloth() if G872.ON else _flag_mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Kit.Img.wanted("shadows") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 110.0
	mi.position = Vector3(0.77, 0, 0)     # the hoist edge at the pole, flying out along the pivot's +x
	pivot.add_child(mi)
	return pivot

## a cup anemometer on a short mast at `p` (foot), `h` tall: the mast is batched, the rotor (hub, three arms, three cups)
## is one merged mesh on a pivot that spins about +y. Returns the pivot.
static func anemometer(B, host: Node3D, p: Vector3, h := 1.6) -> Node3D:
	B.add("an_mast", Kit.ucyl(), Kit.paint("anmast451", Color(0.78, 0.8, 0.8), 0.5, 0.4), Transform3D(Basis().scaled(Vector3(0.06, h, 0.06)), p + Vector3(0, h * 0.5, 0)))
	B.add("an_box", K.ubox(), Kit.paint("anbox451", Color(0.9, 0.9, 0.86), 0.6), Transform3D(Basis().scaled(Vector3(0.16, 0.12, 0.16)), p + Vector3(0, h - 0.06, 0)))
	if _rotor_mesh == null:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var hub := CylinderMesh.new(); hub.top_radius = 0.04; hub.bottom_radius = 0.05; hub.height = 0.12; hub.radial_segments = 8; hub.rings = 1
		st.append_from(hub, 0, Transform3D(Basis(), Vector3(0, 0.06, 0)))
		var arm := BoxMesh.new(); arm.size = Vector3(0.34, 0.018, 0.018)
		var cup := SphereMesh.new(); cup.radius = 0.065; cup.height = 0.13; cup.radial_segments = 8; cup.rings = 3
		for k in 3:
			var a := TAU * k / 3.0
			var dir := Vector3(cos(a), 0, -sin(a))
			var b := Basis(Vector3.UP, a)
			st.append_from(arm, 0, Transform3D(b, dir * 0.17 + Vector3(0, 0.08, 0)))
			st.append_from(cup, 0, Transform3D(b.scaled(Vector3(0.7, 1, 1)), dir * 0.34 + Vector3(0, 0.08, 0)))
		st.generate_normals()
		_rotor_mesh = st.commit()
		_rotor_mat = StandardMaterial3D.new(); _rotor_mat.albedo_color = Color(0.9, 0.36, 0.2); _rotor_mat.roughness = 0.5; _rotor_mat.metallic = 0.2
	var pivot := Node3D.new(); pivot.name = "E451_anemo"; host.add_child(pivot, preload("res://scripts/level/f968/f968.gd").ON)     # f968: a readable name (E451_flag2 ...), or the wind finds only the first one of an area
	pivot.global_position = p + Vector3(0, h, 0)
	var mi := MeshInstance3D.new(); mi.mesh = _rotor_mesh; mi.material_override = _rotor_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 90.0
	mi.scale = Vector3.ONE * 1.6
	pivot.add_child(mi)
	return pivot

## points along the free stretches of the islands' rims (env361_walls.edge_faces: nothing attached within 1.6 m out),
## `spacing` metres apart and at least `sign_gap` metres (in xz) from any Label3D (signs, hint boards) and from every
## point in `avoid`. Each: [point on the rim face's bottom (deck top - 1.15), outward normal, island name, along-vector].
static var _labels: Array = []
static func rim_spots(L, names: Array, spacing: float, max_n: int, sign_gap := 5.0, avoid: Array = [], end_gap := 1.2) -> Array:
	const Walls := preload("res://scripts/level/env361/env361_walls.gd")
	if _labels.is_empty():
		for lb in (L as Node).find_children("*", "Label3D", true, false):
			_labels.append((lb as Node3D).global_position)
		if _labels.is_empty(): _labels.append(Vector3(1e6, 0, 1e6))
	var out: Array = []
	var faces: Array = Walls.edge_faces(L, names, 3.0)
	faces.sort_custom(func(a, b): return a[2] > b[2])
	for f in faces:
		var n: Vector3 = f[1]
		var u := Vector3.UP.cross(n).normalized()
		var ln: float = f[2]
		var cnt := maxi(int((ln - 2.0 * end_gap) / spacing) + 1, 1)
		for k in cnt:
			var a: float = 0.0 if cnt == 1 else -(ln * 0.5 - end_gap) + (ln - 2.0 * end_gap) * k / (cnt - 1)
			var p: Vector3 = (f[0] as Vector3) + u * a
			var ok := true
			for q in _labels:
				if Vector2(q.x - p.x, q.z - p.z).length() < sign_gap: ok = false; break
			if ok:
				for q in avoid + out.map(func(o): return o[0]):
					if Vector2((q as Vector3).x - p.x, (q as Vector3).z - p.z).length() < spacing * 0.9: ok = false; break
			if not ok: continue
			out.append([p, n, f[3], u])
			if out.size() >= max_n: return out
	return out
