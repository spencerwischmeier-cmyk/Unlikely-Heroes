extends Node
## mem89 debug: `--mem-scan` prints, 240 frames after start, what the live level holds in meshes, collision,
## materials and textures (by area), and which meshes are duplicated. Only a measuring tool; does nothing without the flag.

func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--mem-scan"): queue_free(); return
	for i in 240:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_scan()

func _vbytes(m: Mesh) -> int:
	var b := 0
	for s in m.get_surface_count():
		b += m.surface_get_array_len(s) * 32 + m.surface_get_array_index_len(s) * 2   # ~32 B a vertex (pos, normal, uv, tangent)
	return b

func _scan() -> void:
	var meshes := {}      # Mesh -> [bytes, users]
	var by_area := {}
	var dup := {}
	var shapes := {}
	var mats := {}
	var texs := {}
	var n_mi := 0
	for n in get_tree().root.find_children("*", "Node", true, false):
		var area := _area(n)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			n_mi += 1
			var m: Mesh = (n as MeshInstance3D).mesh
			if not meshes.has(m): meshes[m] = [_vbytes(m), 0, area]
			meshes[m][1] += 1
			for s in m.get_surface_count():
				var mt := (n as MeshInstance3D).get_active_material(s)
				if mt: mats[mt] = true
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh:
			var m2: Mesh = (n as MultiMeshInstance3D).multimesh.mesh
			if not meshes.has(m2): meshes[m2] = [_vbytes(m2), 0, area]
			meshes[m2][1] += 1
		elif n is CollisionShape3D and (n as CollisionShape3D).shape:
			var sh: Shape3D = (n as CollisionShape3D).shape
			if shapes.has(sh): continue
			var b := 0
			if sh is ConcavePolygonShape3D: b = (sh as ConcavePolygonShape3D).get_faces().size() * 12
			elif sh is ConvexPolygonShape3D: b = (sh as ConvexPolygonShape3D).points.size() * 12
			shapes[sh] = [b, area, sh.get_class()]
	for m in meshes:
		var key := "%d/%d/%s" % [m.get_surface_count(), meshes[m][0], str(m.get_aabb().size.snapped(Vector3.ONE * 0.01))]
		var d: Array = dup.get_or_add(key, [0, meshes[m][0], ""])
		d[0] += 1; d[2] = m.resource_name
		var a: Array = by_area.get_or_add(meshes[m][2], [0, 0])
		a[0] += meshes[m][0]; a[1] += 1
	for mt in mats:
		for p in (mt as Material).get_property_list():
			if p.type == TYPE_OBJECT and p.hint == PROPERTY_HINT_RESOURCE_TYPE and String(p.hint_string).contains("Texture"):
				var t = mt.get(p.name)
				if t is Texture2D: texs[t] = true
	print("[scan] MeshInstance3D %d, unique meshes %d, materials %d, textures %d" % [n_mi, meshes.size(), mats.size(), texs.size()])
	var tot := 0
	for m in meshes: tot += meshes[m][0]
	print("[scan] mesh bytes (est.) %.1f MB" % (tot / 1e6))
	var arr := by_area.keys(); arr.sort_custom(func(a, b): return by_area[a][0] > by_area[b][0])
	for k in arr.slice(0, 14): print("[scan]   area %s: %.2f MB in %d meshes" % [k, by_area[k][0] / 1e6, by_area[k][1]])
	var wasted := 0
	var dl := []
	for k in dup: if dup[k][0] > 1: wasted += dup[k][1] * (dup[k][0] - 1); dl.append([dup[k][1] * (dup[k][0] - 1), k, dup[k][0]])
	dl.sort_custom(func(a, b): return a[0] > b[0])
	print("[scan] duplicate meshes (same surfaces/size/AABB, separate resources) waste ~%.1f MB" % (wasted / 1e6))
	for e in dl.slice(0, 12): print("[scan]   dup %s x%d = %.2f MB" % [e[1], e[2], e[0] / 1e6])
	var sb := 0
	var sa := {}
	for s in shapes: sb += shapes[s][0]; (sa.get_or_add(shapes[s][1] + "/" + shapes[s][2], [0, 0]) as Array)[0] += shapes[s][0]; sa[shapes[s][1] + "/" + shapes[s][2]][1] += 1
	print("[scan] collision shapes %d, %.1f MB of points/faces" % [shapes.size(), sb / 1e6])
	var sk := sa.keys(); sk.sort_custom(func(a, b): return sa[a][0] > sa[b][0])
	for k in sk.slice(0, 12): print("[scan]   shapes %s: %.2f MB in %d" % [k, sa[k][0] / 1e6, sa[k][1]])
	var tl := []
	var tb := 0
	for t in texs:
		var sz := (t as Texture2D).get_width() * (t as Texture2D).get_height() * 4
		tb += sz; tl.append([sz, t.resource_path, (t as Texture2D).get_width(), (t as Texture2D).get_height()])
	tl.sort_custom(func(a, b): return a[0] > b[0])
	print("[scan] texture pixels (RGBA8 equivalent, no mips) %.1f MB" % (tb / 1e6))
	for e in tl.slice(0, 25): print("[scan]   tex %dx%d %s" % [e[2], e[3], e[1]])

func _area(n: Node) -> String:
	var p := n
	while p.get_parent() and p.get_parent() != get_tree().root and p.get_parent().get_parent() != get_tree().root:
		p = p.get_parent()
	# the level's own children are grouped by the first two path elements under the level
	var path := str(n.get_path())
	var parts := path.split("/")
	return "/".join(parts.slice(2, mini(parts.size() - 1, 5)))
