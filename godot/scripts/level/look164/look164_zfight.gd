extends Node
## look164 audit (--look164-zfight): finds coplanar, same-facing, overlapping axis-aligned triangles from different
## surfaces (z-fighting candidates). Prints node pairs ranked by overlap area with materials. Quits. Dev tool, headless.
var _f := 0
func _process(_dt: float) -> void:
	_f += 1
	if _f < 200: return
	set_process(false)
	var buckets := {}
	var horiz := []
	var st := [get_tree().root]
	var ntri := 0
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
			var arr := mi.mesh.surface_get_arrays(s)
			if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null: continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var cnt: int = (idx.size() if idx != null and idx.size() > 0 else vs.size())
			var mat: Material = mi.get_active_material(s)
			var mname := ""
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				mname = (sm.resource_path.get_file() if sm.resource_path != "" else "") + " c=" + sm.albedo_color.to_html(false) + (" tex" if sm.albedo_texture != null else "")
			elif mat != null: mname = mat.get_class()
			var t := 0
			while t + 2 < cnt:
				var a: Vector3; var b: Vector3; var c: Vector3
				if idx != null and idx.size() > 0: a = xf * vs[idx[t]]; b = xf * vs[idx[t + 1]]; c = xf * vs[idx[t + 2]]
				else: a = xf * vs[t]; b = xf * vs[t + 1]; c = xf * vs[t + 2]
				t += 3
				var nn := (b - a).cross(c - a)
				var ar := nn.length() * 0.5
				if ar < 0.05: continue
				nn = nn.normalized()
				var ax := -1
				for k in 3:
					if absf(nn[k]) > 0.9995: ax = k
				if ax < 0: continue
				var sg := 0 if nn[ax] > 0.0 else 1  # Godot front faces are clockwise: the cross product points backwards
				var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3
				var lo := Vector2(minf(a[o1], minf(b[o1], c[o1])), minf(a[o2], minf(b[o2], c[o2])))
				var hi := Vector2(maxf(a[o1], maxf(b[o1], c[o1])), maxf(a[o2], maxf(b[o2], c[o2])))
				var plane := (a[ax] + b[ax] + c[ax]) / 3.0
				var key := ax * 2 + sg
				var qk := int(roundf(plane / 0.004))
				var bk := key * 1000000 + qk
				if ax == 1: horiz.append([plane, lo, hi])
				if not buckets.has(bk): buckets[bk] = []
				buckets[bk].append([plane, lo, hi, p, s, mname, ar, ax, sg])
				ntri += 1
	print("[look164-z] triangles ", ntri, " buckets ", buckets.size())
	var pairs := {}
	for bk in buckets:
		var lists := [buckets[bk]]
		var nb = buckets.get(bk + 1)
		var L: Array = buckets[bk]
		for i in L.size():
			var A: Array = L[i]
			var cands := L
			for j in cands.size():
				if cands == L and j <= i: continue
				_cmp(A, cands[j], pairs)
			if nb != null:
				for B in nb: _cmp(A, B, pairs)
	var rows := []
	for k in pairs:
		var r: Dictionary = pairs[k]
		if r.area >= 0.3 and not (r.ax == 1 and r.sg == 0): rows.append(r)
	for r in rows:
		r.occ = false
		if r.ax == 1:
			var cx: float = (r.bc[0].y + r.bc[1].y) * 0.5  # o2 = x for ax 1
			var cz: float = (r.bc[0].x + r.bc[1].x) * 0.5
			for h in horiz:
				if h[0] > r.plane + 0.08 and h[1].x <= cz and h[2].x >= cz and h[1].y <= cx and h[2].y >= cx:
					r.occ = true; break
	rows = rows.filter(func(r): return not r.occ)
	rows.sort_custom(func(a, b): return a.area > b.area)
	print("[look164-z] pairs ", rows.size())
	for i in mini(rows.size(), 150):
		var r: Dictionary = rows[i]
		print("[look164-z] area %.1f plane %.3f ax %d sg %d at (%.1f %.1f %.1f)  %s [%s] | %s [%s]" % [r.area, r.plane, r.ax, r.sg, r.c.x, r.c.y, r.c.z, r.pa, r.ma, r.pb, r.mb])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look164-spec="):
			var fa := FileAccess.open(a.substr(15), FileAccess.WRITE)
			for i in mini(rows.size(), 45):
				var r: Dictionary = rows[i]
				var c: Vector3 = r.c
				var up := 1.0 if r.sg == 1 else -1.0
				var from := c + (Vector3(0, 9, 7) if r.ax == 1 else Vector3(7, 3, 7) * (1.0 if r.sg == 1 else -1.0))
				fa.store_line("z%02d %.2f %.2f %.2f %.2f %.2f %.2f 60" % [i, from.x, from.y, from.z, c.x, c.y, c.z])
	if OS.get_cmdline_user_args().has("--look164-info"):
		for i in mini(rows.size(), 45):
			for pp in [rows[i].pa, rows[i].pb]:
				var nd := get_node_or_null(NodePath(pp)) as MeshInstance3D
				if nd == null: continue
				var wa: AABB = nd.global_transform * nd.mesh.get_aabb()
				var sh := ""
				var mt := nd.get_active_material(0)
				if mt is ShaderMaterial and mt.shader != null: sh = mt.shader.resource_path
				elif mt is StandardMaterial3D: sh = "tr=%d cull=%d shade=%d alpha=%.2f emis=%s nodepth=%s pri=%d" % [mt.transparency, mt.cull_mode, mt.shading_mode, mt.albedo_color.a, mt.emission_enabled, mt.no_depth_test, mt.render_priority]
				print("[look164-z] #%d %s %s aabb %s %s parent=%s meta=%s" % [i, pp.get_file(), nd.mesh.get_class(), wa, sh, nd.get_parent().name, nd.get_meta_list()])
	get_tree().quit()

func _cmp(A: Array, B: Array, pairs: Dictionary) -> void:
	if absf(A[0] - B[0]) > 0.004: return
	if A[3] == B[3] and A[4] == B[4]: return
	var lo := Vector2(maxf(A[1].x, B[1].x), maxf(A[1].y, B[1].y))
	var hi := Vector2(minf(A[2].x, B[2].x), minf(A[2].y, B[2].y))
	if hi.x - lo.x < 0.05 or hi.y - lo.y < 0.05: return
	var ar := (hi.x - lo.x) * (hi.y - lo.y)
	var pa: String = A[3]; var pb: String = B[3]
	var k := pa + "|" + str(A[4]) + "|" + pb + "|" + str(B[4])
	if pa > pb: k = pb + "|" + str(B[4]) + "|" + pa + "|" + str(A[4])
	if not pairs.has(k): pairs[k] = {"area": 0.0, "plane": A[0], "ax": A[7], "sg": A[8], "c": Vector3.ZERO, "pa": pa, "pb": pb, "ma": A[5], "mb": B[5], "n": 0, "best": 0.0}
	var r: Dictionary = pairs[k]
	r.area += ar
	r.n += 1
	var cc := Vector3.ZERO
	if ar > r.best:
		r.best = ar
		r.bc = [lo, hi]
	cc[A[7]] = A[0]; cc[(A[7] + 1) % 3] = (lo.x + hi.x) * 0.5; cc[(A[7] + 2) % 3] = (lo.y + hi.y) * 0.5
	if ar >= r.best: r.c = cc
