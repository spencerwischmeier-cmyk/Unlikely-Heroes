extends RefCounted
## i657: what is DRAWN at a spot. An index of the level's drawn pieces (single meshes and every copy of a batch) by their box,
## on a 4 m grid. The colliders say little (a kit body has no link to its mesh, and the look passes hide the old mesh and draw
## another), so the picture is asked. The game uses boxed(); under() goes through the real triangles, for the probe only.
const KIND := preload("res://scripts/level/i657/i657_kind.gd")
const I879 := preload("res://scripts/level/i879/i879.gd")
const I831 := preload("res://scripts/level/i831/i831.gd")
const I1000 := preload("res://scripts/level/i1000/i1000.gd")
const CELL := 4.0
const BIG := 260                 # cells: a piece that covers more is kept in a list of its own
const MAX_FACES := 40000
## i762 (`--no-i762` = off): the garden's grass blades are nothing to stand on even where sway300 gave them their own copy of the shader
## (no file name left to know them by: on the conservatory's stone pool rim the blades beside it answered, and it had grass steps);
## and where the piece on top has no kind, the piece it is built together with answers (the climbable hives: comb under a sheet roof; the pool's basin inside its stone rim)
static var MEND: bool = not OS.get_cmdline_user_args().has("--no-i762")

var grid := {}                   # Vector2i -> [index into the arrays below]
var big: Array[int] = []
var ids := PackedInt64Array()    # the GeometryInstance3D
var copy := PackedInt32Array()   # the copy in its batch, -1 = a single mesh
var boxes: Array[AABB] = []
var turn := {}                   # copy of a batch -> its place in it (i831: joined piece -> its box)
var kinds := {}                  # i831: piece -> its kind, once a shot asked
var tables := {}                 # i879: piece -> its mesh's table
var names := {}                  # i831: piece -> what weapon_feel calls it
var slim := {}                   # i831, for shots only: like grid, pieces too thin to stand on and the pieces of the joined meshes
const JOINED := -2               # i831: `copy` of a piece that went into a joined mesh
var done := false

## step through a list of nodes; true once all are in
func add(gi: Node) -> void:
	if gi is MeshInstance3D: _mesh(gi)
	elif gi is MultiMeshInstance3D: _batch(gi)

static func wanted(gi: GeometryInstance3D) -> bool:
	return gi.is_visible_in_tree() and gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and not gi.is_in_group("targets")

func _mesh(mi: MeshInstance3D) -> void:
	if mi.mesh == null or not wanted(mi) or mi.skeleton != NodePath("") and mi.skin != null: return
	_put(mi, -1, mi.global_transform * mi.mesh.get_aabb())

func _batch(g: MultiMeshInstance3D) -> void:
	var xs := standable(g)
	for i in xs.size(): copy_in(g, i, xs[i])

## the places of a batch he could stand on ([] = none of it)
static func standable(g: MultiMeshInstance3D) -> Array:
	var mm := g.multimesh
	if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D or not wanted(g): return []
	var m := g.material_override if g.material_override else (mm.mesh.surface_get_material(0) if mm.mesh.get_surface_count() > 0 else null)
	if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path.contains("grass_tuft"): return []
	if MEND and g.get_parent() and String(g.get_parent().name) == "GardenGrass": return []
	return places(g)

func copy_in(g: MultiMeshInstance3D, i: int, x: Transform3D) -> void:
	if _put(g, i, g.global_transform * x * g.multimesh.mesh.get_aabb()): turn[ids.size() - 1] = x

## where the copies of a batch stand (headless can't read a batch back: the kits keep the list as a meta)
static func places(g: MultiMeshInstance3D) -> Array:
	if DisplayServer.get_name() != "headless":
		var o := []
		for i in g.multimesh.instance_count: o.append(g.multimesh.get_instance_transform(i))
		return o
	for m in [&"xforms", &"xfs", &"use371_xfs"]: if g.has_meta(m): return g.get_meta(m)
	return []

func _put(gi: Node, i: int, b: AABB) -> bool:
	var to := grid
	if b.size.x < 0.3 or b.size.z < 0.3 or b.size.length() > 400.0:      # too thin to stand on
		if not I831.usable() or b.size.length() > 400.0 or b.size.length() < 0.4: return false
		to = slim
	return _index(to, gi, i, b)

## i831: a piece that went into the joined mesh `gi`: `cube` = its box there (i831.part)
func joined(gi: MeshInstance3D, cube: Transform3D) -> void:
	var c := gi.global_transform * cube; var b := c * AABB(Vector3.ONE * -0.5, Vector3.ONE)
	if b.size.length() >= 0.4 and b.size.length() <= 400.0 and _index(slim, gi, JOINED, b): turn[ids.size() - 1] = c

func _index(to: Dictionary, gi: Node, i: int, b: AABB) -> bool:
	var k := ids.size()
	ids.append(gi.get_instance_id()); copy.append(i); boxes.append(b)
	var x0 := floori(b.position.x / CELL); var x1 := floori(b.end.x / CELL)
	var z0 := floori(b.position.z / CELL); var z1 := floori(b.end.z / CELL)
	if (x1 - x0 + 1) * (z1 - z0 + 1) > BIG:
		if to == slim: return false      # (i831: ids keeps it, no list does)
		big.append(k); return true
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			var c := Vector2i(x, z)
			if not to.has(c): to[c] = []
			(to[c] as Array).append(k)
	return true

## i831: the piece whose side is nearest a shot's hit: { node, mesh, kind, box, k, off, surf (i879: -1 = not known) } or {}
func struck(p: Vector3, n := Vector3.ZERO) -> Dictionary:
	var best := -1; var bd := INF; var bv := INF; var bm: Mesh = null; var bk := ""
	var within := -1; var iv := INF; var im: Mesh = null      # i879: deep in the box of a hollow model (a house front, a lorry's bed)
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for lst in [grid.get(c, []), slim.get(c, []), big]:
		for k: int in lst:
			var bx := boxes[k]
			if not bx.grow(I831.REACH).has_point(p): continue
			var gi := instance_from_id(ids[k]) as GeometryInstance3D
			if gi == null or not gi.is_inside_tree() or not gi.is_visible_in_tree(): continue
			var mesh: Mesh; var cube: Transform3D
			if copy[k] == JOINED: mesh = (gi as MeshInstance3D).mesh; cube = turn[k]
			elif copy[k] < 0:
				if gi.has_meta(I831.PARTS): continue      # its pieces answer
				mesh = (gi as MeshInstance3D).mesh
				if mesh != null: cube = I831.part(mesh, gi.global_transform)
			else:
				var mm := (gi as MultiMeshInstance3D).multimesh; mesh = mm.mesh
				if copy[k] >= mm.instance_count: continue
				cube = I831.part(mesh, gi.global_transform * turn[k])
			if mesh == null: continue
			var d := I831.off(cube, p, n); var v := bx.get_volume()
			if I879.on and best < 0 and d > I831.REACH and v < iv and I1000.roomy(bx) and I831.within(cube, p) and not (I1000.usable() and KIND.of(gi, mesh, material(gi, mesh, 0), bx.size.y) == "-"):
				within = k; iv = v; im = mesh
			var ring := I1000.usable() and I1000.band(gi, mesh, bx, p, n)
			if ring: d = 0.0
			elif copy[k] == -1 and I1000.usable():
				var r := I1000.round_off(gi, mesh, p)
				if r >= 0.0: d = r
			if d > I831.REACH or d > bd + I831.NEAR: continue
			if not kinds.has(k): kinds[k] = KIND.of(gi, mesh, material(gi, mesh, 0), bx.size.y)
			var kd: String = kinds[k]
			if I1000.usable():
				if I1000.skin(gi, mesh, bx, kd): continue
				if ring: kd = "metal"
			if kd == "-" or d > bd - I831.NEAR and (v >= bv if (kd == "") == (bk == "") else kd == ""): continue
			best = k; bd = minf(bd, d); bv = v; bm = mesh; bk = kd
	if best < 0 and within >= 0:
		var host := instance_from_id(ids[within]) as GeometryInstance3D
		bk = KIND.of(host, im, material(host, im, 0), boxes[within].size.y)
		if bk != "-": best = within; bm = im; bd = INF
	if best < 0: return {}
	var own := instance_from_id(ids[best]) as GeometryInstance3D; var surf := -1
	if I879.on and copy[best] != JOINED and bm.get_surface_count() > 1 and not own.material_override:
		if not tables.has(best): tables[best] = I879.table(bm)
		surf = I879.surface(bm, tables[best], own.global_transform * turn[best] if copy[best] >= 0 else own.global_transform, p, n)
		if surf < 0 and tables[best].is_empty() and I1000.usable(): surf = I1000.main(bm)
	if bd == INF and surf < 0 and bm.get_surface_count() > 1: return {}
	return { node = own, mesh = bm, kind = bk, box = boxes[best], k = best, off = bd, surf = surf }

## (probe) what he stands on, by triangles: close to his soles, else further round them (some colliders stand off their picture)
func feet(p: Vector3) -> Dictionary:
	var u := under(p)
	return u if not u.is_empty() else under(p, 0.35, 0.8)

## the same from the pieces' own boxes, turned as they stand: no triangles (asking the card for them stalls a frame). The
## piece whose top is at his soles wins (the smallest of them); else the smallest one his feet are inside of, as on a heap
func boxed(p: Vector3) -> Dictionary:
	var best := -1; var flat := false; var bv := INF; var bk := ""
	for lst in [grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []), big]:
		for k: int in lst:
			var bx := boxes[k]
			if p.y > bx.end.y + 0.3 or p.y < bx.position.y - 0.05 or p.x < bx.position.x or p.x > bx.end.x or p.z < bx.position.z or p.z > bx.end.z: continue
			var f := absf(bx.end.y - p.y) < 0.13
			if flat and not f: continue
			var v := bx.size.x * bx.size.z
			if f == flat and v >= bv: continue
			var gi := instance_from_id(ids[k]) as GeometryInstance3D
			if gi == null or not gi.is_inside_tree(): continue
			var x := gi.global_transform; var mesh: Mesh
			if copy[k] < 0: mesh = (gi as MeshInstance3D).mesh
			else:
				var mm := (gi as MultiMeshInstance3D).multimesh; mesh = mm.mesh
				if copy[k] >= mm.instance_count: continue
				x = x * turn[k]
			if mesh == null: continue
			var q := x.affine_inverse() * p; var lb := mesh.get_aabb()
			if q.x < lb.position.x or q.x > lb.end.x or q.z < lb.position.z or q.z > lb.end.z: continue
			var kd := KIND.of(gi, mesh, material(gi, mesh, 0), bx.size.y)
			if kd == "-" or kd == "" and bx.size.y < 0.06: continue
			best = k; flat = f; bv = v; bk = kd
	if best >= 0 and bk == "" and MEND: bk = _built_with(p, best)
	return {} if best < 0 else { node = instance_from_id(ids[best]), kind = bk, flat = flat, k = best }

## the kind of the mesh piece k hangs on, else of the smallest named piece round `p` that shares its solid body; "" = it stands
## alone, or none has a kind
func _built_with(p: Vector3, k: int) -> String:
	var body := (instance_from_id(ids[k]) as Node).get_parent()
	if body is MeshInstance3D and (body as MeshInstance3D).mesh != null and wanted(body):
		var pm := body as MeshInstance3D; var pb := pm.global_transform * pm.mesh.get_aabb()
		if not pb.grow(0.05).has_point(p): return ""
		var pk := KIND.of(pm, pm.mesh, material(pm, pm.mesh, 0), pb.size.y)
		return pk if pk != "-" else ""
	if not body is CollisionObject3D: return ""
	var bk := ""; var bv := INF
	for o: int in grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []):
		var bx := boxes[o]; var v := bx.size.x * bx.size.z
		if o == k or copy[o] >= 0 or v >= bv or not bx.grow(0.05).has_point(p): continue
		var mi := instance_from_id(ids[o]) as MeshInstance3D
		if mi == null or mi.mesh == null or mi.get_parent() != body: continue
		var kd := KIND.of(mi, mi.mesh, material(mi, mi.mesh, 0), bx.size.y)
		if kd != "" and kd != "-": bk = kd; bv = v
	return bk

## the topmost drawn ground between p + up and p - down, past the stains lying on it: { node, mat, mesh, y, kind } or {}
func under(p: Vector3, up := 0.12, down := 0.3) -> Dictionary:
	var a := p + Vector3(0, up, 0); var b := p - Vector3(0, down, 0)
	var hits := []
	for lst in [grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []), big]:
		for k: int in lst:
			var bx := boxes[k]
			if p.x < bx.position.x or p.x > bx.end.x or p.z < bx.position.z or p.z > bx.end.z or bx.end.y < b.y or bx.position.y > a.y: continue
			var gi := instance_from_id(ids[k]) as GeometryInstance3D
			if gi == null or not gi.is_inside_tree(): continue
			var mesh: Mesh; var x := gi.global_transform
			if copy[k] < 0: mesh = (gi as MeshInstance3D).mesh
			else:
				var mm := (gi as MultiMeshInstance3D).multimesh; mesh = mm.mesh
				if copy[k] >= mm.instance_count: continue
				if DisplayServer.get_name() != "headless": x = x * mm.get_instance_transform(copy[k])
				else: x = x * (places(gi as MultiMeshInstance3D)[copy[k]] as Transform3D)
			if absf(x.basis.determinant()) < 1e-9: continue
			var tm := tris(mesh)
			if tm == null: continue
			var inv := x.affine_inverse()
			var h: Dictionary = tm.intersect_segment(inv * a, inv * b)
			if h.is_empty(): continue
			hits.append([(x * (h.position as Vector3)).y, k, mesh, int(h.get("face_index", 0))])
	hits.sort_custom(func(m, n): return m[0] > n[0])
	for h in hits:
		var gi := instance_from_id(ids[h[1]]) as GeometryInstance3D
		var mat := material(gi, h[2], h[3])
		var kd := KIND.of(gi, h[2], mat, boxes[h[1]].size.y)
		if kd != "-": return { node = gi, mesh = h[2], mat = mat, y = h[0], kind = kd }
	return {}

## a mesh's triangles, kept by the engine with the mesh once they are asked for
static var worst := [0, ""]
static func tris(m: Mesh) -> TriangleMesh:
	var t0 := Time.get_ticks_usec()
	var t := m.generate_triangle_mesh()
	t0 = Time.get_ticks_usec() - t0
	if t0 > int(worst[0]): worst = [t0, "%s %s" % [m.resource_name, m.resource_path.get_file()]]
	return t

## the material of that face
static func material(gi: GeometryInstance3D, m: Mesh, face: int) -> Material:
	if gi.material_override: return gi.material_override
	var s := 0
	if m is ArrayMesh:
		var left := face
		for i in m.get_surface_count():
			if (m as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: continue
			var n := (m as ArrayMesh).surface_get_array_index_len(i)
			if n <= 0: n = (m as ArrayMesh).surface_get_array_len(i)
			n /= 3
			s = i
			if left < n: break
			left -= n
	if gi is MeshInstance3D and s < (gi as MeshInstance3D).get_surface_override_material_count() and (gi as MeshInstance3D).get_surface_override_material(s):
		return (gi as MeshInstance3D).get_surface_override_material(s)
	return m.surface_get_material(s) if s < m.get_surface_count() else null
