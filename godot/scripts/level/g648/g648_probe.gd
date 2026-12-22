extends Node
## g648 window check (dev only, changes nothing in the game): is every window that got a room (front502, front503, cab514: any
## surface drawn with front502.gdshader) still in sight? After --g648-wait seconds (default 45) each pane is sampled at 7 x 7
## points; a ray comes in from 0.9 m in front of the glass and the first drawn triangle it meets is noted.
##   --g648-probe=<tsv>   one line a pane: node, copy, place, facing, size, kind, share seen, share buried (something within 6 cm
##                        of the glass), share behind something further out, the pieces in the way
## Needs xvfb with gl_compatibility (headless reads multimeshes at the origin), `--quality=pc --draw309-pc`.
const Flake := preload("res://scripts/level/flake265/flake265.gd")
const Afk := preload("res://scripts/level/afk301/afk301.gd")
const SH := "front502.gdshader"
const FAR := 0.9
const N := 7
var file := ""
var wait := 45.0
var tri := {}            # Mesh instance id -> [[TriangleMesh, Material, surface], ...]
var geo: Array = []      # [node, transform, Mesh, world box]
var panes: Array = []    # [node, copy, transform, points, centre, normal, r, w, h, kind]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g648-probe="): file = a.substr(13)
		elif a.begins_with("--g648-wait="): wait = float(a.substr(12))
	_run.call_deferred()

func _run() -> void:
	get_viewport().disable_3d = true
	var t := 0.0
	while t < wait:
		if not await Flake.frame(self): return
		t += get_process_delta_time(); Afk.last_input = Afk.now()
	_gather()
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_line("node\tcopy\tplace\tfacing\tw\th\tkind\tseen\tburied\tfront\tin the way")
	var bad := 0
	for p in panes:
		var r := _look(p)
		if r[1] > 0.1 or r[0] < 0.5: bad += 1
		f.store_line("%s\t%d\t%s\t%s\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%s" % [p[0], p[1], p[4].snapped(Vector3.ONE * 0.01), p[5].snapped(Vector3.ONE * 0.01), p[7], p[8], p[9], r[0], r[1], r[2], r[3]])
	f.close()
	print("[g648] %d panes, %d buried or mostly hidden, written to %s" % [panes.size(), bad, file])
	get_tree().quit()

func _shader(n: GeometryInstance3D, m: Mesh, s: int) -> Material:
	if n.material_override: return n.material_override
	if n is MeshInstance3D and s < n.get_surface_override_material_count() and n.get_surface_override_material(s): return n.get_surface_override_material(s)
	return m.surface_get_material(s)

func _is(m: Material) -> bool: return m is ShaderMaterial and m.shader and m.shader.resource_path.get_file() == SH

func _gather() -> void:
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var n := g as GeometryInstance3D
		if not n.is_visible_in_tree() or n.layers == 0 or n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var m: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
		if m == null: continue
		var xfs: Array = []
		if n is MeshInstance3D: xfs.append(n.global_transform)
		else:
			var k: int = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
			for i in k: xfs.append(n.global_transform * n.multimesh.get_instance_transform(i))
		var own := {}
		for s in m.get_surface_count(): if _is(_shader(n, m, s)): own[s] = _cut(m.surface_get_arrays(s))
		for i in xfs.size():
			geo.append([n, xfs[i], m, (xfs[i] as Transform3D) * m.get_aabb()])
			for s in own: for q: Array in own[s]: _pane(n, i, xfs[i], q)

## a surface's panes: triangles that share colour, size and facing and whose UV frames meet
func _cut(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var co: PackedColorArray = a[Mesh.ARRAY_COLOR]; var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty() else PackedInt32Array(range(v.size()))
	var by := {}
	for t in range(0, ix.size(), 3):
		var i := ix[t]
		var r := Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])
		var o := v[i] - r * uv[i].x * u2[i].x - Vector3.UP * uv[i].y * u2[i].y       # the pane's lower corner (models at scale 1)
		var key := "%s %s %s" % [o.snapped(Vector3.ONE * 0.05), nr[i].snapped(Vector3.ONE * 0.1), u2[i].snapped(Vector2.ONE * 0.01)]
		if not by.has(key): by[key] = [PackedVector3Array(), nr[i], r, u2[i], co[i].r]
		for j in 3: by[key][0].append(v[ix[t + j]])
	return by.values()

func _pane(n: Node, i: int, xf: Transform3D, q: Array) -> void:
	var pts := PackedVector3Array(); var c := Vector3.ZERO
	for p in q[0]: c += xf * p
	c /= q[0].size()
	var nn := (xf.basis * (q[1] as Vector3)).normalized(); var r := (xf.basis * (q[2] as Vector3)).normalized(); var up := (xf.basis * Vector3.UP).normalized()
	var lo := Vector2(INF, INF); var hi := -lo; var flat: Array = []
	for p in q[0]:
		var d: Vector3 = xf * p - c; var e := Vector2(d.dot(r), d.dot(up)); flat.append(e); lo = lo.min(e); hi = hi.max(e)
	for a in N: for b in N:
		var e := Vector2(lerpf(lo.x, hi.x, (a + 0.5) / N), lerpf(lo.y, hi.y, (b + 0.5) / N))
		for t in range(0, flat.size(), 3):
			if Geometry2D.point_is_inside_triangle(e, flat[t], flat[t + 1], flat[t + 2]): pts.append(c + r * e.x + up * e.y); break
	panes.append([str(n.get_path()).trim_prefix("/root/Main/"), i, xf, pts, c, nn, r, hi.x - lo.x, hi.y - lo.y, q[4]])

func _parts(n: GeometryInstance3D, m: Mesh) -> Array:
	var id := m.get_instance_id()
	if tri.has(id): return tri[id]
	var out: Array = []
	for s in m.get_surface_count():
		if m is ArrayMesh and m.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		if _is(_shader(n, m, s)): continue
		var a := m.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var fc := PackedVector3Array()
		if a[Mesh.ARRAY_INDEX] != null: for i: int in a[Mesh.ARRAY_INDEX]: fc.append(v[i])
		else: fc = v
		if fc.is_empty(): continue
		var tm := TriangleMesh.new()
		if tm.create_from_faces(fc): out.append([tm, s])
	tri[id] = out
	return out

func _look(p: Array) -> Array:
	var pts: PackedVector3Array = p[3]; var nn: Vector3 = p[5]
	if pts.is_empty(): return [0.0, 0.0, 0.0, "no points"]
	var box := AABB(pts[0], Vector3.ZERO)
	for q in pts: box = box.expand(q).expand(q + nn * FAR)
	var near: Array = []
	for g in geo: if (g[3] as AABB).intersects(box): near.append(g)
	var seen := 0; var bur := 0; var front := 0; var who := {}
	for q in pts:
		var best := FAR; var nm := ""
		var o := q + nn * FAR
		for g in near:
			var inv: Transform3D = (g[1] as Transform3D).affine_inverse()
			var lo := inv * o; var hi := inv * q
			for t in _parts(g[0], g[2]):
				var h: Dictionary = (t[0] as TriangleMesh).intersect_segment(lo, hi)
				if h.is_empty(): continue
				var d := o.distance_to((g[1] as Transform3D) * (h.position as Vector3))
				if d < best - 0.0005: best = d; nm = _name(g[0], g[2], t[1])
		if nm == "": seen += 1; continue
		if FAR - best < 0.06: bur += 1
		else: front += 1
		nm += " @%.2f" % snappedf(FAR - best, 0.02)
		who[nm] = who.get(nm, 0) + 1
	var ks := who.keys(); ks.sort_custom(func(a, b): return who[a] > who[b])
	var k := float(pts.size())
	return [seen / k, bur / k, front / k, " ; ".join(ks.slice(0, 5).map(func(a): return "%s x%d" % [a, who[a]]))]

func _name(n: GeometryInstance3D, m: Mesh, s: int) -> String:
	var mt := _shader(n, m, s); var c := "-"
	if mt: c = mt.resource_name if mt.resource_name != "" else ((mt as ShaderMaterial).shader.resource_path.get_file() if mt is ShaderMaterial and mt.shader else ("#" + (mt as BaseMaterial3D).albedo_color.to_html(false) if mt is BaseMaterial3D else mt.get_class()))
	return "%s[%d %s]" % [str(n.get_path()).trim_prefix("/root/Main/"), s, c]
