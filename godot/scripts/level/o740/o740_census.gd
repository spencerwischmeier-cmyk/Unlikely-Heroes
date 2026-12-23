extends Node
## o740 census (dev only, xvfb): `--o740-census`. Every MultiMesh drawn over more than 100 m once the level has settled: triangles in full, far
## versions, draw distance, whether its copies move, and why lod500 / zone585 left it whole. Then the triangles a view of it from every
## checkpoint in four directions: as the engine draws the group, and if each copy were culled and picked on its own.
const WAIT := 95.0            # s: after lod500, sph557, zone585, draw506, o641 and o740
const SPAN := 100.0           # m, the longest side of the group's box
const L500 := preload("res://scripts/level/lod500/lod500.gd")
var t := 0.0
var _t2 := 0.0
var _hash := {}
var _su := {}

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
func _process(dt: float) -> void:
	t += dt; get_viewport().disable_3d = true
	var own: Node = Game.level.get_node_or_null("O740") if Game.level else null
	if t < WAIT or (own and not own.done and t < 400.0): _t2 = t; return
	var all := _groups()
	if _hash.is_empty():
		for g in all: _hash[g.get_instance_id()] = hash([g.global_transform, g.multimesh.buffer])
		return
	if t < _t2 + 3.0: return
	set_process(false); _run(all); get_tree().quit()

func _groups() -> Array:
	return get_tree().root.find_children("*", "MultiMeshInstance3D", true, false).filter(func(g): return g.is_visible_in_tree() and g.multimesh != null and g.multimesh.mesh != null and _n(g) > 0)

static func _n(g: MultiMeshInstance3D) -> int: return g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count

## per surface [triangles, [[edge length, triangles]..]]
func _surf(m: Mesh) -> Array:
	var id := m.get_instance_id()
	if _su.has(id): return _su[id]
	var out := []
	for i in m.get_surface_count():
		var d := RenderingServer.mesh_get_surface(m.get_rid(), i); var vc := int(d.get("vertex_count", 0))
		var n := int(d.get("index_count", 0)); if n == 0: n = vc
		var ls := []
		for l in d.get("lods", []): ls.append([float(l.edge_length), (l.index_data as PackedByteArray).size() / (2 if vc <= 65536 else 4) / 3])
		out.append([n / 3, ls])
	_su[id] = out
	return out

const MULT := 2.0 * 0.767327 * 16.0 / 9.0
func _pick(su: Array, near: float, s: float) -> int:
	var k := 0
	for e in su:
		var n: int = e[0]
		for l in e[1]:
			if near <= 0.0 or l[0] * s / (near * MULT) > 1.0 / 1920.0: break
			n = l[1]
		k += n
	return k

func _why(g: MultiMeshInstance3D) -> String:
	var mm := g.multimesh; var w := PackedStringArray()
	if g.get_script() != null: w.append("script")
	if g.visibility_range_end > 0.0: w.append("range")
	if not g.visibility_parent.is_empty(): w.append("parent")
	if g.custom_aabb.has_volume() or mm.custom_aabb.has_volume(): w.append("ownbox")
	if mm.visible_instance_count >= 0: w.append("count")
	if mm.instance_count < 8: w.append("few")
	if mm.get_reference_count() > 2: w.append("held%d" % (mm.get_reference_count() - 2))
	if _hash.get(g.get_instance_id(), 0) != hash([g.global_transform, mm.buffer]): w.append("MOVES")
	if g.cast_shadow == 3: w.append("shadowonly")
	for i in mm.mesh.get_surface_count():
		for m: Material in [g.material_override, mm.mesh.surface_get_material(i)]:
			if m is ShaderMaterial and m.shader and m.shader.code.contains("INSTANCE_ID"): w.append("INSTANCE_ID")
	return ",".join(w)

func _run(all: Array) -> void:
	var spots: Array = [Game.player.global_position]
	for c in Game.level.checkpoints: spots.append(c.pos)
	var frus := []
	var cam := Camera3D.new(); add_child(cam); cam.fov = 75.0; cam.far = 4000.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # (else its frustum stays where it was)
	for s: Vector3 in spots:
		for yaw in [0.0, 90.0, 180.0, 270.0]:
			cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, deg_to_rad(yaw), 0)), s + Vector3(0, 2.6, 0)); frus.append([s + Vector3(0, 2.6, 0), cam.get_frustum()])
	var rows := []; var tot := [0.0, 0.0]; var total_all := 0
	for g: MultiMeshInstance3D in all:
		var bb: AABB = g.global_transform * g.get_aabb(); var mm := g.multimesh
		if bb.get_longest_axis_size() < SPAN: continue
		var n := _n(g); var su := _surf(mm.mesh); var full := 0; var lods := false
		for e in su: full += e[0]; lods = lods or not (e[1] as Array).is_empty()
		total_all += 1
		var a := mm.mesh.get_aabb(); var own := PackedVector4Array(); var big := 0.0
		for i in n:
			var x: Transform3D = g.global_transform * mm.get_instance_transform(i); var q := x.basis.get_scale(); var s := maxf(q.x, maxf(q.y, q.z))
			var o := x * a.get_center(); big = maxf(big, s)
			if s > 0.001: own.append(Vector4(o.x, o.y, o.z, s))
		var ns := g.global_transform.basis.get_scale(); var nsc := maxf(ns.x, maxf(ns.y, ns.z)) * g.lod_bias      # (the engine leaves the copies' own scale out)
		var half := a.size.length() * 0.5; var end := g.visibility_range_end; var now := 0; var one := 0; var seen := 0; var near := INF
		for f in frus:
			var o: Vector3 = f[0]
			if end > 0.0 and o.distance_to(bb.get_center()) > end: continue
			if _out(f[1], bb.get_center(), bb.size.length() * 0.5): continue
			seen += 1
			now += _pick(su, o.clamp(bb.position, bb.end).distance_to(o), nsc) * n
			for v in own:
				var p := Vector3(v.x, v.y, v.z)
				if not _out(f[1], p, half * v.w): var d := maxf(0.0, o.distance_to(p) - half * v.w); near = minf(near, d); one += _pick(su, d, v.w)
		var k := 1000.0 * frus.size()
		if g.cast_shadow != 3: tot[0] += now / k; tot[1] += one / k
		rows.append([now / k, "[o740] %7.1f k a view (own %7.1f) box %4.0f m  %5d x %6d tris %s  scale %.2f size %.2f end %3.0f seen %3d/%d near %3.0f  cast %d  [%s]  %s (%s)" % [now / k, one / k, bb.get_longest_axis_size(), n, full, "LODS" if lods else "NONE", big, half * 2.0, end, seen, frus.size(), near, g.cast_shadow, _why(g), String(g.get_path()).trim_prefix(String(Game.level.get_path())), mm.mesh.resource_name if mm.mesh.resource_name != "" else mm.mesh.get_class()] + _table(su, big)])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	for r in rows: print(r[1])
	_scales(all, frus)
	print("[o740] %d groups over %d m; drawn %.0f k triangles a view, copy by copy %.0f k" % [total_all, int(SPAN), tot[0], tot[1]])

## its far versions: from how many metres, for its largest copy
func _table(su: Array, big: float) -> String:
	var o := ""
	for e in su: for l in e[1]: o += " %.0fm:%d" % [l[0] * big * 1920.0 / MULT, l[1]]
	return " far" + o if o != "" else ""

## every group of the level: triangles a view as picked now, and with the copies' own scale counted
func _scales(all: Array, frus: Array) -> void:
	var rows := []; var sum := [0.0, 0.0]
	for g: MultiMeshInstance3D in all:
		var su := _surf(g.multimesh.mesh)
		if not su.any(func(e): return not (e[1] as Array).is_empty()): continue
		var ns := g.global_transform.basis.get_scale(); var nsc := maxf(ns.x, maxf(ns.y, ns.z)) * g.lod_bias; var big := 0.0; var n := _n(g)
		for i in n: var q := g.multimesh.get_instance_transform(i).basis.get_scale(); big = maxf(big, maxf(q.x, maxf(q.y, q.z)))
		var bb: AABB = g.global_transform * g.get_aabb(); var end := g.visibility_range_end; var a := 0; var b := 0
		for f in frus:
			var o: Vector3 = f[0]
			if end > 0.0 and o.distance_to(bb.get_center()) > end or _out(f[1], bb.get_center(), bb.size.length() * 0.5): continue
			var d := o.clamp(bb.position, bb.end).distance_to(o)
			a += _pick(su, d, nsc) * n; b += _pick(su, d, nsc * big) * n
		var k := 1000.0 * frus.size()
		if g.cast_shadow != 3: sum[0] += a / k; sum[1] += b / k
		rows.append([b / k - a / k, "[o740] SCALE %6.2f k -> %6.2f k  scale %.2f  x%d  %s%s" % [a / k, b / k, big, n, String(g.get_path()).trim_prefix(String(Game.level.get_path())), _table(su, big)]])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	for r in rows.slice(0, 40) + rows.slice(-25): print(r[1])
	print("[o740] SCALE all %d groups with far versions: %.0f k -> %.0f k a view" % [rows.size(), sum[0], sum[1]])

static func _out(pl: Array, c: Vector3, r: float) -> bool:
	for p: Plane in pl: if p.distance_to(c) > r: return true
	return false
