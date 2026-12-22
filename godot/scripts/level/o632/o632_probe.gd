extends Node
## o632 probe (dev only, xvfb): `--o632-probe`, with `--draw309-pc --pc126-force --pop222-force --shadow498-force` (pc126 widens the
## draw distances on a real PC: without it the list is wrong). Which groups stop drawing as a whole while one of their pieces is
## still close: a draw distance is measured to the middle of the group's box. For each piece or group with a draw distance and more than
## MIN_R m across its half: over all places Vesk can be (the story zones in 8 m squares and the ways between them), the nearest and the
## largest (px high at 1080p) of its copies while the group is out. Then the draws and triangles at every checkpoint, four ways.
const O632 := preload("res://scripts/level/o632/o632.gd")
const WAIT := 75.0          # s: after lod500, sph557, zone585, draw506
const MIN_R := 12.0
const PX := 704.0           # px a thing 1 m high gets at 1 m, 1080p and 75 degrees
const FROM := 16.0          # px: a smaller piece may go
var t := 0.0
var spots: Array[Vector3] = []

func _process(dt: float) -> void:
	t += dt; get_viewport().disable_3d = true
	var only := OS.get_cmdline_user_args().has("--o632-lanes")
	if t < (15.0 if only else WAIT): return
	set_process(false)
	if only: _places(); _lanes(); get_tree().quit(); return
	_places(); _groups(); _cost(); get_tree().quit()

func _places() -> void:
	var up := Vector3(0, 2.6, 0); var last := Vector3.INF
	for z in Game.level.zones:
		var r: Rect2 = z.rect; var y := float(z.get("y", 0.0))
		for i in int(r.size.x / 8.0) + 1: for j in int(r.size.y / 8.0) + 1: spots.append(Vector3(r.position.x + i * 8.0, y, r.position.y + j * 8.0) + up)
		var c := Vector3(r.get_center().x, y, r.get_center().y) + up
		if last != Vector3.INF: for k in int(last.distance_to(c) / 8.0): spots.append(last.move_toward(c, k * 8.0))
		last = c
	for c in Game.level.checkpoints: spots.append(c.pos + up)
	print("[o632] %d places" % spots.size())

## `--o632-lanes`: how near each lane of the flying cars comes to a place Vesk can be, by the lane's line (a car flies up to 3.9 m beside it),
## and as drawn (o632.gd aside)
func _lanes() -> void:
	var tr: Node = Game.level.find_child("Traffic", true, false)
	for i in tr.lanes.size():
		var best := INF; var at := Vector3.ZERO; var by := Vector3.ZERO; var seen := INF
		for p: Vector3 in (tr.lanes[i].curve as Curve3D).get_baked_points():
			for o in spots:
				if o.distance_to(p) < best: best = o.distance_to(p); at = p; by = o
				if o.distance_to(p) < 56.0: for k: Vector3 in [Vector3.ZERO, Vector3(3, 2.4, 0), Vector3(-3, -2.4, 0), Vector3(0, -2.4, 3), Vector3(0, -2.4, -3)]: seen = minf(seen, O632.Cars.aside(p + k, o).distance_to(o))
		print("[o632] lane %d: %.1f m at %s from %s; cars drawn no nearer than %.1f m" % [i, best, at.round(), by.round(), seen])

## its pieces: [middle and radius]
func _parts(g: GeometryInstance3D) -> PackedVector4Array:
	var out := PackedVector4Array()
	if g is MultiMeshInstance3D:
		var mm: MultiMesh = g.multimesh; var a: AABB = mm.mesh.get_aabb(); var n: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in n:
			var b: AABB = g.global_transform * mm.get_instance_transform(i) * a; var c := b.get_center()
			if b.size.length() > 0.02: out.append(Vector4(c.x, c.y, c.z, b.size.length() * 0.5))
		return out
	var cells := {}          # one joined mesh: its corners in 3 m cubes
	for s in g.mesh.get_surface_count():
		for v: Vector3 in g.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var w := g.global_transform * v; var k := Vector3i((w / 3.0).floor())
			cells[k] = (cells[k] as AABB).expand(w) if cells.has(k) else AABB(w, Vector3.ZERO)
	for k in cells: var c: Vector3 = cells[k].get_center(); out.append(Vector4(c.x, c.y, c.z, cells[k].size.length() * 0.5))
	return out

func _mesh(g: Node) -> Mesh: return g.mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null)

func _groups() -> void:
	var rows := []; var n := 0
	for g: GeometryInstance3D in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D) or not g.is_visible_in_tree() or g.cast_shadow == 3 or _mesh(g) == null: continue
		var mid: Vector3 = (g.global_transform * g.get_aabb()).get_center(); var end := g.visibility_range_end; var own := (g.global_transform * g.get_aabb()).size.length() * 0.5
		if not g.visibility_parent.is_empty():
			var past := g.get_node_or_null(g.visibility_parent) as GeometryInstance3D
			if past and past.visibility_range_begin > 0.0: end = past.visibility_range_begin; mid = (past.global_transform * past.get_aabb()).get_center(); own = maxf(own, past.get_aabb().size.length() * 0.5)
		if end <= 0.0 or own < MIN_R: continue
		n += 1
		var ps := _parts(g); var near := INF; var big := 0.0; var at := Vector3.ZERO; var bad := 0; var bd := 0.0
		for o in spots:
			if o.distance_to(mid) <= end: continue
			var most := 0.0; var md := 0.0
			for v in ps:
				var d := maxf(0.5, o.distance_to(Vector3(v.x, v.y, v.z)) - v.w); var px := PX * 2.0 * v.w / (d + v.w)
				near = minf(near, d)
				if px > most: most = px; md = d
			if most > FROM: bad += 1
			if most > big: big = most; at = o; bd = md
		var m: Material = g.material_override if g.material_override else (_mesh(g).surface_get_material(0) if _mesh(g).get_surface_count() > 0 else null)
		var fade := "dither" if g.has_meta(&"pop222") else ("engine" if g.visibility_range_fade_mode != 0 else "none")
		rows.append([big, "[o632] GROUP px %4.0f at %4.0f m  nearest %4.0f  places %3d  r %5.1f end %3.0f  fade %-6s cast %d  %6d tris x%d  %s %s %s" % [big, bd, near, bad, own, end, fade, g.cast_shadow, _tris(g), ps.size(), "patch" if not g.visibility_parent.is_empty() else g.get_class().left(5), str(Game.level.get_path_to(g)).left(90), at.round()]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("[o632] %d wide groups with a draw distance, %d leave a piece of %d px or more" % [n, rows.filter(func(r): return r[0] >= FROM).size(), int(FROM)])
	for r in rows: print(r[1])

func _tris(g: Node) -> int:
	var k := 0; var m := _mesh(g)
	for i in m.get_surface_count():
		var d := RenderingServer.mesh_get_surface(m.get_rid(), i); k += int(d.index_count if int(d.get("index_count", 0)) > 0 else d.vertex_count) / 3
	return k

## what the engine would draw (its rules worked out here: a full software render takes too long)
func _cost() -> void:
	var gs := []; var info := {}
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D) or not g.is_visible_in_tree() or g.layers == 0 or _mesh(g) == null: continue
		var n := 1
		if g is MultiMeshInstance3D: n = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		if n == 0: continue
		var m := _mesh(g); var id := m.get_instance_id()
		if not info.has(id):
			var su := []
			for i in m.get_surface_count():
				var d := RenderingServer.mesh_get_surface(m.get_rid(), i); var sz := 2 if int(d.vertex_count) <= 65536 else 4; var ls := []
				for l in d.get("lods", []): ls.append([float(l.edge_length), (l.index_data as PackedByteArray).size() / sz / 3])
				su.append([int(d.index_count if int(d.get("index_count", 0)) > 0 else d.vertex_count) / 3, ls])
			info[id] = su
		var bb: AABB = g.global_transform * g.get_aabb(); var c := bb.get_center(); var end := g.visibility_range_end
		if not g.visibility_parent.is_empty():
			var past := g.get_node_or_null(g.visibility_parent) as GeometryInstance3D
			if past: c = (past.global_transform * past.get_aabb()).get_center(); end = past.visibility_range_begin
		var s := g.global_transform.basis.get_scale()
		gs.append([bb, c, end, g.visibility_range_begin, info[id], n, maxf(s.x, maxf(s.y, s.z)), g.cast_shadow])
	var cam := get_viewport().get_camera_3d(); var sum := [0, 0, 0, 0]; var nv := 0; var cps: Array = Game.level.checkpoints
	cam.top_level = true; cam.fov = 75.0
	for cp in cps:
		var o: Vector3 = cp.pos + Vector3(0, 2.6, 0); var pls := []
		for yaw in 4: cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, yaw * PI / 2, 0)), o); pls.append(cam.get_frustum())
		for e in gs:
			var d := o.distance_to(e[1])
			if (e[2] > 0.0 and d > e[2]) or (e[3] > 0.0 and d < e[3]): continue
			var bb: AABB = e[0]; var near := o.clamp(bb.position, bb.end).distance_to(o); var k := 0
			for su in e[4]:
				var q: int = su[0]
				for l in su[1]:
					if near <= 0.0 or l[0] * e[6] * PX / near > 0.5: break       # (0.5 px on a PC, pc126)
					q = l[1]
				k += q
			k *= int(e[5]); var c := bb.get_center(); var rad := bb.size.length() * 0.5; var ds: int = (e[4] as Array).size()
			if e[7] != 3:
				for pl in pls: if not pl.any(func(p: Plane): return p.distance_to(c) > rad): sum[0] += ds; sum[1] += k
			if e[7] != 0 and near < 160.0: sum[2] += ds; sum[3] += k
		nv += 1
	print("[o632] COST a view: %.0f draws, %.1f k triangles; the sun's shadow: %.0f draws, %.1f k triangles" % [sum[0] / 4.0 / nv, sum[1] / 4000.0 / nv, sum[2] / float(nv), sum[3] / 1000.0 / nv])
