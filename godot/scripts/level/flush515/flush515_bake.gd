extends SceneTree
## Bakes flush515's list: godot --headless --path . -s res://scripts/level/flush515/flush515_bake.gd [-- --list]
## Run it again if a model changes (after hoop502's bake). `--list` only prints the faces that lie on each other.
const C := preload("res://scripts/level/flush515/flush515.gd")
const HOOP := preload("res://scripts/level/hoop502/hoop502.gd")
const DIRS := ["", "chaos", "chars", "dockskit", "docks", "gardens", "hubkit", "junkyard", "kit", "market", "mast", "mastkit", "panic",
	"plaza", "routes", "ships", "terrace", "yard", "yardkit"]
const SKIP := ["hero", "vesk", "drone"]        # Vesk and Dodger are not touched
const TOL := 0.0008
const MIN_AREA := 0.0015       # m2 in sight; smaller overlaps never show

func _initialize() -> void:
	HOOP.ON = true; HOOP.warm()
	var out := {}
	for d: String in DIRS:
		for f in ResourceLoader.list_directory("res://models/" + d):
			if not f.ends_with(".glb"): continue
			var k := (d + "/" + f if d != "" else f).trim_suffix(".glb")
			if d == "" and SKIP.any(func(x): return f.begins_with(x)): continue
			var rows := model(k)
			if not rows.is_empty(): out[k] = rows
	print("%d models" % out.size())
	if not OS.get_cmdline_user_args().has("--list"):
		var r := Resource.new(); r.set_meta("models", out)
		print(error_string(ResourceSaver.save(r, C.FILE, ResourceSaver.FLAG_COMPRESS)))
	quit()

func model(k: String) -> Dictionary:
	var n := (load("res://models/%s.glb" % k) as PackedScene).instantiate()
	var parts := []          # one row a part: paint, corners in model space, mesh, surface, corner numbers, bulk, how far each plane sinks, widest side
	var tri := []            # [part, a, b, c, normal, offset]
	var soup := PackedVector3Array(); var bs := []; var l := n.find_children("*", "MeshInstance3D", true, false); var box := AABB()
	for mn in l.size():
		var mi: MeshInstance3D = l[mn]; var x := Transform3D.IDENTITY; var p: Node = mi
		if mi.skin != null or mi.mesh == null: n.free(); return {}
		while p is Node3D: x = (p as Node3D).transform * x; p = p.get_parent()
		bs.append(x.basis.inverse())
		for s in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s); var ma := mi.get_active_material(s); var v: PackedVector3Array = x * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if ma is BaseMaterial3D and (ma as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			var of := {}
			a[Mesh.ARRAY_VERTEX] = v
			for g: PackedInt32Array in preload("res://scripts/level/hoop502/hoop502_bake.gd").parts(a):
				var b := AABB(v[g[0]], Vector3.ZERO)
				for i in g: b = b.expand(v[i]); of[i] = parts.size()
				box = b if box.size == Vector3.ZERO else box.merge(b)
				parts.append([ma, v, mn, s, g, 0.0, {}, maxf(b.size.x * b.size.y, maxf(b.size.y * b.size.z, b.size.x * b.size.z))])
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for t in range(0, ix.size(), 3):
				var q := [v[ix[t]], v[ix[t + 1]], v[ix[t + 2]]]
				var c: Vector3 = (q[2] - q[0]).cross(q[1] - q[0])
				soup.append_array(PackedVector3Array(q))
				parts[of[ix[t]]][5] += (q[0] - v[ix[0]]).dot((q[1] - v[ix[0]]).cross(q[2] - v[ix[0]])) / 6.0
				if c.length() < 2e-5: continue
				var nn := c.normalized(); tri.append([of[ix[t]], q[0], q[1], q[2], nn, nn.dot((q[0] + q[1] + q[2]) / 3.0)])
	if parts.size() < 2 or tri.is_empty(): n.free(); return {}
	# bulk: solid volume times the widest side, so thin frames and slim posts count as trim, and walls and bodies don't
	for pt: Array in parts: pt[5] = snappedf(absf(pt[5]) * (pt[7] + 0.001), 1e-7)
	var body := TriangleMesh.new(); body.create_from_faces(soup)
	# triangles by the plane they lie in
	var by := {}
	for i in tri.size():
		var key := [Vector3i((tri[i][4] * 50.0).round()), floori(tri[i][5] / TOL)]
		if not by.has(key): by[key] = []
		by[key].append(i)
	var fights := {}          # [bigger part, smaller part, normal] -> area in sight
	for key: Array in by:
		if key[0].y < -48: continue                     # undersides
		var here: Array = by[key]; var both: Array = here + by.get([key[0], key[1] + 1], [])
		var nn: Vector3 = tri[here[0]][4]; var u := nn.cross(Vector3.RIGHT if absf(nn.x) < 0.8 else Vector3.UP).normalized(); var w := nn.cross(u)
		var flat := []; var rect := []
		for i: int in both:
			var pg := PackedVector2Array(); for j in 3: pg.append(Vector2(u.dot(tri[i][j + 1]), w.dot(tri[i][j + 1])))
			flat.append(pg); rect.append(Rect2(pg[0], Vector2.ZERO).expand(pg[1]).expand(pg[2]))
		for i in here.size():
			for j in range(i + 1, both.size()):
				var pa: int = tri[both[i]][0]; var pb: int = tri[both[j]][0]
				if pa == pb or parts[pa][0] == parts[pb][0] or not rect[i].intersects(rect[j]): continue
				for pg: PackedVector2Array in Geometry2D.intersect_polygons(flat[i], flat[j]):
					var ar := 0.0; var mid := Vector2.ZERO
					for c in pg.size(): ar += pg[c].cross(pg[(c + 1) % pg.size()]) * 0.5; mid += pg[c] / pg.size()
					if absf(ar) < 1e-5 or not sees_out(body, u * mid.x + w * mid.y + nn * (tri[both[i]][5] + 0.002), nn, u, w): continue
					if parts[pa][5] < parts[pb][5] or (parts[pa][5] == parts[pb][5] and pa < pb): var z := pa; pa = pb; pb = z
					var fk := [pa, pb, key[0]]
					if not fights.has(fk): fights[fk] = [0.0, nn, tri[both[i]][5]]
					fights[fk][0] += absf(ar)
	# smallest parts first: a part sinks one step below every smaller one it fights
	var step := 0.0025 if box.size.length() > 1.2 else 0.001; var list := []
	for fk: Array in fights:
		if fights[fk][0] >= (MIN_AREA if step > 0.001 else 0.0005): list.append([parts[fk[0]][5], fk])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var out := {}; var area := 0.0
	for r: Array in list:
		var fk: Array = r[1]; var f: Array = fights[fk]; var big: Array = parts[fk[0]]
		big[6][fk[2]] = [maxi(int(big[6].get(fk[2], [0])[0]), int(parts[fk[1]][6].get(fk[2], [0])[0]) + 1), f[1], f[2]]; area += f[0]
	for pt: Array in parts:
		for dk in pt[6]:
			var r: Array = pt[6][dk]
			for i: int in pt[4]:
				if absf((r[1] as Vector3).dot(pt[1][i]) - r[2]) > TOL * 1.5: continue
				var m: Dictionary = out.get_or_add(pt[2], {}); var row: Dictionary = m.get_or_add(pt[3], {})
				row[i] = row.get(i, Vector3.ZERO) - bs[pt[2]] * (r[1] as Vector3) * step * r[0]
	for mn: int in out:
		for s: int in out[mn]:
			var row: Dictionary = out[mn][s]
			out[mn][s] = [C.print_of(l[mn].mesh.get("_surfaces")[s]), PackedInt32Array(row.keys()), PackedVector3Array(row.values())]
	n.free()
	if not out.is_empty(): print("%-26s %8.4f m2 in %d places" % [k, area, list.size()])
	return out

## not covered by the model's own other parts
func sees_out(body: TriangleMesh, p: Vector3, n: Vector3, u: Vector3, w: Vector3) -> bool:
	for t: Vector2 in [Vector2.ZERO, Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
		if body.intersect_ray(p, (n + u * t.x + w * t.y).normalized()).is_empty(): return true
	return false
