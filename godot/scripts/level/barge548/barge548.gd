extends RefCounted
## barge548 (`--no-barge548` = off; PC only, nothing changes on phones or the web): the balloon barge's hull (models/routes/
## rt_barge_hull.glb), seen from the docks, the hooks and the mast. It was one smooth blue half egg with plain red fins and bare drums
## for engines. Its painted surfaces now show riveted plates in staggered rows, a darker bottom, rubber and run marks under the
## portholes, ribbed fins and engine cowls with bands, louvres and soot. Same place, colours and light.
## The ten portholes were set in one straight line, so the ones toward the ends hung up to 0.7 m off the curved hull: each now sits flat on it.
## Called from routes_look.gd kit() with the names the surfaces had in the model.
const Device := preload("res://scripts/device.gd")
const PARTS := { k_paint_2a5f9e = 0, k_paint_1d3f6a = 1, k_paint_c8453a = 2, k_paint_f1e3c6 = 3 }
static var ON: bool = not OS.get_cmdline_user_args().has("--no-barge548")

static func kit(path: String, am: ArrayMesh, names: Array) -> void:
	if not ON or not path.ends_with("rt_barge_hull.glb") or Device.tier() != "pc" or Device.lite(): return
	_seat(am, names)
	for i in mini(am.get_surface_count(), names.size()):
		if not PARTS.has(names[i]): continue
		var c := Color(String(names[i]).get_slice("_", 2))
		var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/barge548/barge548.gdshader")
		m.resource_name = names[i]
		m.set_shader_parameter("base", Vector3(c.r, c.g, c.b)); m.set_shader_parameter("part", PARTS[names[i]])
		am.surface_set_material(i, m)

## each porthole (a brass ring and its glowing pane, 1.8 m apart at y -1.15) moves in along x to the hull and turns to its slope
static func _seat(am: ArrayMesh, names: Array) -> void:
	var hull := names.find("k_paint_2a5f9e")
	if hull < 0 or hull >= am.get_surface_count(): return
	var h: Array = am.surface_get_arrays(hull); var v: PackedVector3Array = h[Mesh.ARRAY_VERTEX]
	var ix := PackedInt32Array()
	if h[Mesh.ARRAY_INDEX] != null: ix = h[Mesh.ARRAY_INDEX]
	if ix.is_empty(): ix = PackedInt32Array(range(v.size()))
	var to := {}                                     # side * 10 + number -> transform
	for side: float in [-1.0, 1.0]:
		for k in 5:
			var from := Vector3(side * 6.0, -1.15, -3.6 + 1.8 * k)
			var best := INF; var n := Vector3.ZERO; var at := Vector3.ZERO
			for t in range(0, ix.size(), 3):
				var hit = Geometry3D.ray_intersects_triangle(from, Vector3(-side, 0, 0), v[ix[t]], v[ix[t + 1]], v[ix[t + 2]])
				if hit != null and from.distance_to(hit) < best:
					best = from.distance_to(hit); at = hit; n = (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).normalized()
			if n == Vector3.ZERO: continue
			if n.x * side < 0.0: n = -n
			var was := Vector3(side * 3.9, from.y, from.z)
			to[int(side) * 10 + k] = Transform3D(Basis(Quaternion(Vector3(side, 0, 0), n)), at + n * 0.02) * Transform3D(Basis.IDENTITY, -was)
	var parts := []
	for i in am.get_surface_count():
		var a := am.surface_get_arrays(i)
		if i < names.size() and String(names[i]) in ["k_brass_d9a441", "k_glow_ffc070"]:
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for j in vs.size():
				var p := vs[j]
				if absf(p.x) < 3.84 or absf(p.x) > 3.98 or absf(p.y + 1.15) > 0.22 or absf(p.z) > 3.85: continue
				var key := int(signf(p.x)) * 10 + roundi((p.z + 3.6) / 1.8)
				if to.has(key): vs[j] = to[key] * p; ns[j] = (to[key] as Transform3D).basis * ns[j]
			a[Mesh.ARRAY_VERTEX] = vs; a[Mesh.ARRAY_NORMAL] = ns
		parts.append([a, am.surface_get_material(i)])
	am.clear_surfaces()
	for q in parts:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[0]); am.surface_set_material(am.get_surface_count() - 1, q[1])
