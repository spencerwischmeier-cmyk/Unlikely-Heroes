extends SceneTree
## g809 (dev only): bakes models/mast/relay_dish_g809.res from relay_dish.glb and smooth500's joined normals.
##   godot --headless --path godot -s res://scripts/level/g809/g809_bake.gd
const LINE := [Vector3(-0.03, -0.205, -0.167), Vector3(0.018, -0.316, -0.179), Vector3(0.013, -0.424, -0.2), Vector3(0.01, -0.528, -0.228), Vector3(0.012, -0.63, -0.267), Vector3(0.039, -0.724, -0.313), Vector3(0.071, -0.774, -0.331), Vector3(0.15, -0.86, -0.34)]
const COIL := AABB(Vector3(0.1, -0.96, -0.4), Vector3(0.42, 0.15, 0.4))
const STUB := AABB(Vector3(-0.075, -0.26, -0.3), Vector3(0.115, 0.11, 0.176))      # torn ends of the old cable, just off the dish
const RUN := [Vector3(0, -0.2, -0.1), Vector3(0, -0.21, -0.14), Vector3(0, -0.265, -0.152), Vector3(0, -0.36, -0.125), Vector3(0, -0.46, -0.08), Vector3(0, -0.56, -0.03), Vector3(0, -0.65, 0.0), Vector3(0, -0.73, 0.03)]

func _initialize() -> void: _run.call_deferred()

func _on_line(p: Vector3) -> bool:
	for i in LINE.size() - 1:
		if p.distance_to(Geometry3D.get_closest_point_to_segment(p, LINE[i], LINE[i + 1])) < 0.034: return true
	return false

func _run() -> void:
	var S: GDScript = load("res://scripts/level/smooth500/smooth500.gd")
	var src: ArrayMesh = S.mesh_of("mast/relay_dish")
	print("[bake] joined normals: ", S.apply(src, load(S.baked_path("mast/relay_dish"))))
	var a := src.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var mat := src.surface_get_material(0) as BaseMaterial3D
	var im := mat.albedo_texture.get_image(); if im.is_compressed(): im.decompress()
	var keep := PackedInt32Array(); var gone := 0; var pale := 0
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3):
		var p := [v[ix[t]], v[ix[t + 1]], v[ix[t + 2]]]; var c := (uv[ix[t]] + uv[ix[t + 1]] + uv[ix[t + 2]]) / 3.0
		var col := im.get_pixel(clampi(int(fposmod(c.x, 1.0) * im.get_width()), 0, im.get_width() - 1), clampi(int(fposmod(c.y, 1.0) * im.get_height()), 0, im.get_height() - 1))
		var brown := col.get_luminance() < 0.62 and col.r - col.b > 0.05
		var line := p.all(func(q: Vector3) -> bool: return _on_line(q))
		var coil := p.all(func(q: Vector3) -> bool: return COIL.has_point(q)) and brown
		var stub := p.all(func(q: Vector3) -> bool: return STUB.has_point(q))
		if (line and p[0].z < -0.14) or coil or stub:
			gone += 1
			if not brown: pale += 1
			continue
		for k in 3: keep.append(ix[t + k])
	print("[bake] %d of %d triangles off (%d of them not cable-brown)" % [gone, ix.size() / 3, pale])
	a[Mesh.ARRAY_INDEX] = keep
	var out := ImporterMesh.new(); out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mat)
	out.add_surface(Mesh.PRIMITIVE_TRIANGLES, _cable(), [], {}, _rubber())
	out.generate_lods(25.0, 60.0, [])
	var m := out.get_mesh(); m.resource_name = "relay_dish_g809"
	print("[bake] saved ", ResourceSaver.save(m, "res://models/mast/relay_dish_g809.res", ResourceSaver.FLAG_COMPRESS), " ", m.get_aabb(), " was ", src.get_aabb(), " surfaces ", m.get_surface_count())
	quit()

func _rubber() -> Material:
	var r := StandardMaterial3D.new(); r.resource_name = "g809_cable"; r.albedo_color = Color(0.09, 0.09, 0.11); r.roughness = 0.6; return r

func _cable() -> Array:
	var c := Curve3D.new(); c.bake_interval = 0.012
	for i in RUN.size():
		var tan: Vector3 = (RUN[mini(i + 1, RUN.size() - 1)] - RUN[maxi(i - 1, 0)]) / 6.0
		c.add_point(RUN[i], -tan, tan)
	var pts := c.get_baked_points(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 10
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3.RIGHT).normalized(); var y := Vector3.RIGHT - d * d.x; y = y.normalized()
		for k in N:
			var u := TAU * k / N; var n := x * cos(u) + y * sin(u)
			st.set_normal(n); st.set_uv(Vector2(float(k) / N, i * 0.1)); st.add_vertex(pts[i] + n * (0.017 if pts[i].y > -0.217 else 0.0095))      # a gland where it leaves the hub
	for i in pts.size() - 1:
		for k in N:
			var p := i * N + k; var q := i * N + (k + 1) % N
			for e: int in [p, q, p + N, q, q + N, p + N]: st.add_index(e)
	var a := st.commit_to_arrays()
	# clockwise from outside
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if (v[ix[1]] - v[ix[0]]).cross(v[ix[2]] - v[ix[0]]).dot(n[ix[0]]) > 0.0:
		for t in range(0, ix.size(), 3): var s := ix[t + 1]; ix[t + 1] = ix[t + 2]; ix[t + 2] = s
		a[Mesh.ARRAY_INDEX] = ix
	return a
