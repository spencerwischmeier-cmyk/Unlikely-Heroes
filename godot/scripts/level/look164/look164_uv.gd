extends Node
## look164 audit (--look164-uv): stretched or smeared textures. For each textured StandardMaterial3D surface (not triplanar) it
## measures per triangle how many metres one UV unit covers along U and along V (with uv1_scale) and the texel density
## (texels per metre, from the albedo size). Prints surfaces whose area-weighted anisotropy is above 1.8 (stretch) and
## the worst texel-density outliers (blurry below 40 texels/m on big surfaces). Dev tool, headless, changes nothing.
var _f := 0
func _process(_dt: float) -> void:
	_f += 1
	if _f < 200: return
	set_process(false)
	var rows := []
	var st := [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D): continue
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null: continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var p := str(mi.get_path())
		if p.contains("Sign") or p.contains("Label") or p.contains("Sky") or p.contains("City") or p.contains("Far"): continue
		var xf := mi.global_transform
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if not (mat is StandardMaterial3D): continue
			var sm := mat as StandardMaterial3D
			if sm.albedo_texture == null or sm.uv1_triplanar or sm.albedo_texture.get_height() < 4: continue
			var arr := mi.mesh.surface_get_arrays(s)
			if arr.size() <= Mesh.ARRAY_TEX_UV or arr[Mesh.ARRAY_TEX_UV] == null: continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var idx = arr[Mesh.ARRAY_INDEX]
			var cnt: int = (idx.size() if idx != null and idx.size() > 0 else vs.size())
			var sc := Vector2(sm.uv1_scale.x, sm.uv1_scale.y)
			var tex := sm.albedo_texture.get_size()
			var tot := 0.0; var wa := 0.0; var wd := 0.0; var mx := 1.0; var ctr := Vector3.ZERO
			var t := 0
			while t + 2 < cnt:
				var i0: int; var i1: int; var i2: int
				if idx != null and idx.size() > 0: i0 = idx[t]; i1 = idx[t + 1]; i2 = idx[t + 2]
				else: i0 = t; i1 = t + 1; i2 = t + 2
				t += 3
				var a := xf * vs[i0]; var b := xf * vs[i1]; var c := xf * vs[i2]
				var e1 := b - a; var e2 := c - a
				var ar := e1.cross(e2).length() * 0.5
				if ar < 1e-5: continue
				var u1 := (uvs[i1] - uvs[i0]) * sc; var u2 := (uvs[i2] - uvs[i0]) * sc
				var det := u1.x * u2.y - u1.y * u2.x
				if absf(det) < 1e-9: continue
				# world gradient of position wrt u and v
				var dpdu := (e1 * u2.y - e2 * u1.y) / det
				var dpdv := (e2 * u1.x - e1 * u2.x) / det
				var lu := dpdu.length() / tex.x; var lv := dpdv.length() / tex.y  # metres per texel
				if lu < 1e-9 or lv < 1e-9: continue
				var an := maxf(lu / lv, lv / lu)
				tot += ar; wa += ar * an; mx = maxf(mx, an)
				wd += ar * (1.0 / lu + 1.0 / lv) * 0.5
				ctr += (a + b + c) / 3.0 * ar
			if tot < 3.0: continue
			rows.append({"p": p, "s": s, "area": tot, "an": wa / tot, "mx": mx, "den": wd / tot, "c": ctr / tot,
				"tex": sm.albedo_texture.resource_path.get_file() + " " + str(tex), "col": sm.albedo_color.to_html(false)})
	var st_rows := rows.filter(func(r): return r.an > 1.8 and r.area >= 4.0)
	st_rows.sort_custom(func(a, b): return a.area * (a.an - 1.0) > b.area * (b.an - 1.0))
	print("[look164-uv] surfaces ", rows.size(), " stretched ", st_rows.size())
	for i in mini(st_rows.size(), 60):
		var r: Dictionary = st_rows[i]
		print("[look164-uv] STRETCH aniso %.1f (max %.1f) area %.0f den %.0f at (%.1f %.1f %.1f) %s s%d %s %s" % [r.an, r.mx, r.area, r.den, r.c.x, r.c.y, r.c.z, r.p, r.s, r.tex, r.col])
	var low := rows.filter(func(r): return r.area >= 25.0)
	low.sort_custom(func(a, b): return a.den < b.den)
	for i in mini(low.size(), 25):
		var r: Dictionary = low[i]
		print("[look164-uv] LOWDEN den %.0f aniso %.1f area %.0f at (%.1f %.1f %.1f) %s s%d %s" % [r.den, r.an, r.area, r.c.x, r.c.y, r.c.z, r.p, r.s, r.tex])
	get_tree().quit()
