extends Node
## clean140 audit (--clean140-scan): finds thin gaps between big axis-aligned pieces (floor slabs, wall panels) that
## would show the sky through a seam. Pieces must be at least 2.5 m long, face each other over 0.4 m x 0.4 m or more,
## and be 4 mm to 25 cm apart. Prints the pairs with their paths and positions, then quits. Dev tool only.
var _f := 0

func _process(_dt: float) -> void:
	_f += 1
	if _f < 150: return
	set_process(false)
	var items := []
	var st := [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D): continue
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null: continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var b := mi.global_transform.basis
		var ok := true
		for c in 3:
			var l := b[c].length()
			if l < 1e-6 or maxf(maxf(absf(b[c].x), absf(b[c].y)), absf(b[c].z)) / l < 0.9995: ok = false
		if not ok: continue
		var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
		var mx := maxf(wa.size.x, maxf(wa.size.y, wa.size.z))
		if mx > 400.0: continue
		if mx < 2.5 and (mx < 0.3 or mx > 3.0): continue
		var p := str(mi.get_path())
		if p.contains("Sign") or p.contains("Label") or p.contains("Sky") or p.contains("City") or p.contains("Far"): continue
		items.append({"mi": mi, "a": wa, "p": p})
	items.sort_custom(func(a, b): return a.a.position.x < b.a.position.x)
	var all := items
	items = items.filter(func(it): return maxf(it.a.size.x, maxf(it.a.size.y, it.a.size.z)) >= 2.5)
	print("[clean140-scan] big pieces ", items.size())
	var out := []
	if OS.get_cmdline_user_args().has("--no-gaps"): items = []
	for i in items.size():
		var A: AABB = items[i].a
		for j in range(i + 1, items.size()):
			var B: AABB = items[j].a
			if B.position.x > A.end.x + 0.26: break
			for ax: int in [0, 2]:
				var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3
				var g1 := B.position[ax] - A.end[ax]
				var g2 := A.position[ax] - B.end[ax]
				var gap := g1 if g1 > 0.0 else g2
				if gap < 0.004 or gap > 0.25: continue
				var ov1 := minf(A.end[o1], B.end[o1]) - maxf(A.position[o1], B.position[o1])
				var ov2 := minf(A.end[o2], B.end[o2]) - maxf(A.position[o2], B.position[o2])
				if ov1 < 0.4 or ov2 < 0.4: continue
				out.append([ov1 * ov2, "axis %s gap %.3f ov %.1fx%.1f at (%.1f %.1f %.1f)  %s | %s" % ["xyz"[ax], gap, ov1, ov2, (maxf(A.position.x, B.position.x) + minf(A.end.x, B.end.x)) * 0.5, (maxf(A.position.y, B.position.y) + minf(A.end.y, B.end.y)) * 0.5, (maxf(A.position.z, B.position.z) + minf(A.end.z, B.end.z)) * 0.5, items[i].p.get_slice("/", 3) + "/" + items[i].p.get_file(), items[j].p.get_slice("/", 3) + "/" + items[j].p.get_file()]])
	out.sort_custom(func(a, b): return a[0] > b[0])
	print("[clean140-scan] gaps ", out.size())
	for o in out.slice(0, 80): print("[clean140-scan] ", o[1])
	_clip(all)
	get_tree().quit()

## props (0.3 to 3 m) poking through thin tall walls: box overlaps the wall's thin side by 8 cm to most of the prop
func _clip(items: Array) -> void:
	var walls := []
	var props := []
	for it in items:
		var a: AABB = it.a
		var hx := maxf(a.size.x, a.size.z); var tn := minf(a.size.x, a.size.z)
		if a.size.y >= 2.0 and tn <= 1.6 and hx >= 3.0: walls.append(it)
		elif maxf(a.size.x, maxf(a.size.y, a.size.z)) <= 3.0: props.append(it)
	print("[clean140-scan] walls ", walls.size(), " props ", props.size())
	var out := []
	for pr in props:
		var P: AABB = pr.a
		for w in walls:
			var W: AABB = w.a
			if not W.intersects(P): continue
			var ix := minf(P.end.x, W.end.x) - maxf(P.position.x, W.position.x)
			var iz := minf(P.end.z, W.end.z) - maxf(P.position.z, W.position.z)
			var iy := minf(P.end.y, W.end.y) - maxf(P.position.y, W.position.y)
			if iy < 0.3 or ix <= 0.0 or iz <= 0.0: continue
			var thin_x := W.size.x < W.size.z
			var depth := ix if thin_x else iz
			var pdim := P.size.x if thin_x else P.size.z
			var wid := W.size.x if thin_x else W.size.z
			if depth < 0.08 or depth > pdim - 0.04: continue   # flush, or wholly inside (embedded)
			if depth >= wid - 0.02: continue
			var c := P.get_center()
			var inside := W.has_point(c)
			out.append([depth, "depth %.2f of prop %.2f in wall %.2f%s  prop (%.1f %.1f %.1f) size %s | wall %s size %s  %s | %s" % [depth, pdim, wid, " CENTER-IN" if inside else "", c.x, c.y, c.z, P.size.snapped(Vector3.ONE * 0.1), W.get_center().snapped(Vector3.ONE * 0.1), W.size.snapped(Vector3.ONE * 0.1), pr.p.get_file(), w.p.get_file()]])
	out.sort_custom(func(a, b): return a[0] > b[0])
	print("[clean140-scan] clips ", out.size())
	for o in out.slice(0, 120): print("[clean140-scan] clip ", o[1])
