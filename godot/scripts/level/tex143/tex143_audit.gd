extends Node
## tex143 audit (--tex143-audit): waits for the level to settle, then lists StandardMaterial3Ds with no albedo texture
## on visible MeshInstance3Ds, one row per material, ranked by true world triangle area (weighted down for
## pieces high above the walking routes). Prints the area-weighted centre so rows can be placed on the map. Quits.
## Use with --headless. Nothing is changed.
var _f := 0
func _process(_dt: float) -> void:
	_f += 1
	if _f < 240: return
	set_process(false)
	var rows := {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if not (n is MeshInstance3D) or n.mesh == null or not n.is_visible_in_tree(): continue
		var g := n as MeshInstance3D
		var path := str(g.get_path())
		if "Vesk" in path or "Dodger" in path or "Life43" in path or "RouteLife" in path or "Spread_" in path and "Life" in path: continue
		var gt := g.global_transform
		for i in g.mesh.get_surface_count():
			var m := g.get_surface_override_material(i)
			if m == null: m = g.material_override
			if m == null: m = g.mesh.surface_get_material(i)
			if not (m is StandardMaterial3D): continue
			var s: StandardMaterial3D = m
			if s.albedo_texture != null or s.emission_enabled or s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or s.vertex_color_use_as_albedo: continue
			if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue
			var arr := g.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var area := 0.0; var cen := Vector3.ZERO
			var tc := (idx.size() if idx.size() > 0 else v.size()) / 3
			for t in tc:
				var a: Vector3; var b: Vector3; var c: Vector3
				if idx.size() > 0: a = v[idx[t * 3]]; b = v[idx[t * 3 + 1]]; c = v[idx[t * 3 + 2]]
				else: a = v[t * 3]; b = v[t * 3 + 1]; c = v[t * 3 + 2]
				a = gt * a; b = gt * b; c = gt * c
				var ar := (b - a).cross(c - a).length() * 0.5
				area += ar; cen += (a + b + c) / 3.0 * ar
			if area <= 0.0: continue
			cen /= area
			var key := s.get_instance_id()
			var e: Dictionary = rows.get(key, {"area": 0.0, "n": 0, "cen": Vector3.ZERO, "ex": path, "s": s})
			e.cen = (e.cen * e.area + cen * area) / (e.area + area); e.area += area; e.n += 1
			rows[key] = e
	var sig := {}
	for e in rows.values():
		var s: StandardMaterial3D = e.s
		var k := "%s m%.2f r%.2f" % [s.albedo_color.to_html(false), s.metallic, s.roughness]
		var d: Dictionary = sig.get(k, {"area": 0.0, "n": 0, "ex": [], "cy": 0.0})
		d.cy += e.cen.y * e.area; d.area += e.area; d.n += e.n
		if d.ex.size() < 2: d.ex.append("%s@(%.0f,%.0f,%.0f)" % [str(e.ex).get_slice("/", 4) + "/" + str(e.ex).get_file(), e.cen.x, e.cen.y, e.cen.z])
		sig[k] = d
	var out: Array = []
	for k in sig: out.append([k, sig[k]])
	for r in out: r[1].w = r[1].area / (1.0 + maxf(0.0, r[1].cy / r[1].area) / 25.0)
	out.sort_custom(func(a, b): return a[1].w > b[1].w)
	for r in out.slice(0, 90):
		print("[tex143] %s area=%.0f n=%d %s" % [r[0], r[1].area, r[1].n, r[1].ex])
	get_tree().quit()
