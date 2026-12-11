extends Node
## float177 dev probe (`--float177-probe=<outfile>`): after the level is up, lists (1) every grind rail with its tube mesh state,
## (2) FLOATING meshes (nothing solid or mesh-like within ~1 m below / around them, as clusters) and (3) THIN LINE meshes
## (strings, cables, bunting: one long axis, tiny cross-section) with the ends that touch nothing. Prints counts as
## `[float177-probe] floating=N thin_loose=M rails=R rails_without_mesh=K`. Report-only, changes nothing.
var L: Node3D
var out := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--float177-probe="): out = a.substr(17)
	if out == "": queue_free(); return
	_run()

func _wait(s: float) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, s): return

func _aabb(m: MeshInstance3D) -> AABB:
	return m.global_transform * m.get_aabb()

func _run() -> void:
	await _wait(30.0)
	var f := FileAccess.open(out, FileAccess.WRITE)
	var sp: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	# ---------------- rails
	var nr := 0; var nrm := 0
	for i in L.rails.size():
		var r: Dictionary = L.rails[i]
		var path: Path3D = r.path
		var c: Curve3D = r.curve
		var a: Vector3 = path.global_transform * c.get_point_position(0)
		var b: Vector3 = path.global_transform * c.get_point_position(c.point_count - 1)
		var tubes := 0; var vis := 0
		for t in path.get_children():
			if t is CSGShape3D:
				tubes += 1
				var ms: Array = (t as CSGShape3D).get_meshes()
				if t.is_visible_in_tree() and ms.size() > 1 and ms[1] != null: vis += 1
		nr += 1
		if vis < 2: nrm += 1
		f.store_line("RAIL %d from=%s to=%s len=%.1f locked=%s tubes=%d visible_tubes=%d path_vis=%s" % [i, str(a.snapped(Vector3.ONE * 0.1)), str(b.snapped(Vector3.ONE * 0.1)), r.length, str(r.locked), tubes, vis, str(path.is_visible_in_tree())])
	# ---------------- meshes
	var all: Array = []      # items: { m: Node3D, mesh: Mesh, xf: Transform3D (mesh space -> world), lb: AABB (mesh local), mm: bool }
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree(): continue
		if m.layers & 1 == 0: continue
		all.append({ m = m, mesh = m.mesh, xf = m.global_transform, lb = m.get_aabb(), mm = false })
	var nmm := 0
	for n in L.find_children("*", "MultiMeshInstance3D", true, false):
		var mi := n as MultiMeshInstance3D
		var mm := mi.multimesh
		if mm == null or mm.mesh == null or not mi.is_visible_in_tree() or mm.instance_count > 4000: continue
		var ab := mm.mesh.get_aabb()
		if maxf(ab.size.x, maxf(ab.size.y, ab.size.z)) < 0.45: continue   # ground litter
		for k in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
			all.append({ m = mi, mesh = mm.mesh, xf = mi.global_transform * mm.get_instance_transform(k), lb = ab, mm = true }); nmm += 1
	f.store_line("MESHES %d (multimesh instances %d)" % [all.size(), nmm])
	var nlab := 0; var ndec := 0; var nline := 0
	for n in L.find_children("*", "Label3D", true, false):
		var lb3 := n as Label3D
		if lb3.is_visible_in_tree() and absf((lb3.global_transform.basis.z.normalized()).y) > 0.7:
			nlab += 1; f.store_line("FLOORLABEL '%s' pos=%s" % [lb3.text.replace("\n", "/"), str(lb3.global_position.snapped(Vector3.ONE * 0.1))])
	for n in L.find_children("*", "Decal", true, false):
		var dc := n as Decal
		var tp: String = dc.texture_albedo.resource_path.get_file() if dc.texture_albedo else "?"
		if tp.begins_with("oil") or tp.begins_with("skid") or tp.begins_with("crack") or tp.begins_with("leaves") or tp.begins_with("manhole") or tp.begins_with("drain"): continue
		ndec += 1; f.store_line("DECAL %s pos=%s" % [tp, str(dc.global_position.snapped(Vector3.ONE * 0.1))])
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var im := n as MeshInstance3D
		if im.mesh is ImmediateMesh and im.is_visible_in_tree():
			nline += 1; f.store_line("LINEMESH %s pos=%s path=%s" % [im.name, str(im.global_position.snapped(Vector3.ONE * 0.1)), str(im.get_path())])
	f.store_line("COUNTS floorlabels=%d decals_text_arrow=%d immediate_lines=%d" % [nlab, ndec, nline])
	var boxes: Array = []
	for it in all: boxes.append((it.xf as Transform3D) * (it.lb as AABB))
	var fl: Array = []   # floating candidates (index into all)
	var thin: Array = []
	var cnt := 0
	for i in all.size():
		var it: Dictionary = all[i]
		var bb: AABB = boxes[i]
		cnt += 1
		if (cnt % 400 == 0) and not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var sz := bb.size
		var ls: Vector3 = (it.lb as AABB).size * (it.xf as Transform3D).basis.get_scale().abs()
		var sorted := [ls.x, ls.y, ls.z]; sorted.sort()
		if sorted[2] > 40.0: continue
		# thin line?
		if sorted[0] <= 0.12 and sorted[1] <= 0.12 and sorted[2] >= 1.2:
			thin.append(i)
			continue
		if bb.position.y < 0.35: continue
		if sz.length() < 0.15: continue
		# support rays down from the bottom face
		var supported := false
		var bot := bb.position.y
		var pts: Array = [bb.get_center(), bb.position + Vector3(0.05, 0, 0.05), bb.position + Vector3(sz.x - 0.05, 0, 0.05), bb.position + Vector3(0.05, 0, sz.z - 0.05), bb.position + Vector3(sz.x - 0.05, 0, sz.z - 0.05)]
		for p in pts:
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, bot + 0.1, p.z), Vector3(p.x, bot - 1.0, p.z))
			if not sp.intersect_ray(q).is_empty(): supported = true; break
		if supported: continue
		# collider touching the grown box
		var shp := BoxShape3D.new(); shp.size = sz + Vector3.ONE * 0.5
		var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = shp; sq.transform = Transform3D(Basis(), bb.get_center()); sq.margin = 0.0
		if not sp.intersect_shape(sq, 1).is_empty(): continue
		fl.append(i)
	# clusters: floating meshes touching a non-floating mesh are held up
	var isfl := {}
	for i in fl: isfl[i] = true
	var held := {}
	for i in fl:
		var g: AABB = (boxes[i] as AABB).grow(0.25)
		for j in all.size():
			if j == i or isfl.has(j): continue
			var bj: AABB = boxes[j]
			if bj.size.length() > 30.0: continue
			if g.intersects(bj): held[i] = true; break
	# propagate through floating neighbours
	var changed := true
	while changed:
		changed = false
		for i in fl:
			if held.has(i): continue
			var g: AABB = (boxes[i] as AABB).grow(0.25)
			for j in fl:
				if j != i and held.has(j) and g.intersects(boxes[j]): held[i] = true; changed = true; break
	var nf := 0
	for i in fl:
		if held.has(i): continue
		nf += 1
		var it: Dictionary = all[i]
		f.store_line("FLOAT %s size=%s pos=%s mesh=%s col=%s mm=%s path=%s" % [it.m.name, str((boxes[i] as AABB).size.snapped(Vector3.ONE * 0.01)), str((boxes[i] as AABB).get_center().snapped(Vector3.ONE * 0.1)), _mname(it), _col(it), str(it.mm), str(it.m.get_path())])
	# thin lines: ends
	var ntl := 0
	for i in thin:
		var it: Dictionary = all[i]
		var lb: AABB = it.lb
		var ax := 0
		if lb.size.y > lb.size[ax]: ax = 1
		if lb.size.z > lb.size[ax]: ax = 2
		var dir := Vector3.ZERO; dir[ax] = lb.size[ax] * 0.5
		var cen := lb.get_center()
		var e1: Vector3 = (it.xf as Transform3D) * (cen + dir)
		var e2: Vector3 = (it.xf as Transform3D) * (cen - dir)
		var ok1 := _touch(sp, e1, all, boxes, i)
		var ok2 := _touch(sp, e2, all, boxes, i)
		if ok1 and ok2: continue
		ntl += 1
		f.store_line("THIN %s len=%.1f ends=%s,%s loose=%s%s mesh=%s col=%s mm=%s path=%s" % [it.m.name, lb.size[ax] * (it.xf as Transform3D).basis.get_scale()[ax], str(e1.snapped(Vector3.ONE * 0.1)), str(e2.snapped(Vector3.ONE * 0.1)), "" if ok1 else "A", "" if ok2 else "B", _mname(it), _col(it), str(it.mm), str(it.m.get_path())])
	var PZ = load("res://scripts/level/areas/plaza.gd")
	var Sp = load("res://scripts/level/layout/spread.gd")
	var solid_small: Array = []
	for it in all:
		var b2: AABB = (it.xf as Transform3D) * (it.lb as AABB)
		var s2 := [b2.size.x, b2.size.y, b2.size.z]; s2.sort()
		if s2[2] <= 3.0 and s2[1] >= 0.1: solid_small.append(b2)
	for ci in PZ.cables.size():
		var cd: Array = PZ.cables[ci]
		var ends := []
		for k in [0, 1]:
			var pe: Vector3 = Sp.at(cd[k])
			var sph := SphereShape3D.new(); sph.radius = 0.6
			var qq := PhysicsShapeQueryParameters3D.new(); qq.shape = sph; qq.transform = Transform3D(Basis(), pe)
			var heldc := not sp.intersect_shape(qq, 1).is_empty()
			var g2 := AABB(pe - Vector3.ONE * 0.4, Vector3.ONE * 0.8)
			var held2 := false
			for bx in solid_small:
				if (bx as AABB).intersects(g2): held2 = true; break
			ends.append("%s:%s" % [str(pe.snapped(Vector3.ONE * 0.1)), "collider" if heldc else ("mesh" if held2 else "LOOSE")])
		f.store_line("PLAZACABLE %d %s %s ends %s | %s" % [ci, cd[3], str(cd[2]), ends[0], ends[1]])
	var cc: Dictionary = preload("res://scripts/level/float177/float177.gd").cable_chains(L, sp, false)
	f.store_line("CABLES chains=%d loose=%d" % [cc.chains, cc.loose])
	var line := "[float177-probe] cable_chains=%d loose_cable_chains=%d floating=%d thin_loose=%d (thin_total=%d) rails=%d rails_without_mesh=%d meshes=%d floorlabels=%d decals=%d immediate_lines=%d" % [cc.chains, cc.loose, nf, ntl, thin.size(), nr, nrm, all.size(), nlab, ndec, nline]
	f.store_line(line); f.close(); print(line)
	get_tree().quit()

func _mname(it: Dictionary) -> String:
	var ms: Mesh = it.mesh
	return ms.resource_path.get_file() if ms.resource_path != "" else ms.get_class()

func _col(it: Dictionary) -> String:
	var mt: Material = null
	if it.m is GeometryInstance3D: mt = (it.m as GeometryInstance3D).material_override
	if mt == null and (it.mesh as Mesh).get_surface_count() > 0: mt = (it.mesh as Mesh).surface_get_material(0)
	if mt is StandardMaterial3D: return (mt as StandardMaterial3D).albedo_color.to_html(false)
	if mt is ShaderMaterial: return "sh:" + (mt as ShaderMaterial).shader.resource_path.get_file()
	return "?"

func _touch(sp: PhysicsDirectSpaceState3D, p: Vector3, all: Array, boxes: Array, self_i: int) -> bool:
	var shp := SphereShape3D.new(); shp.radius = 0.3
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = shp; sq.transform = Transform3D(Basis(), p)
	if not sp.intersect_shape(sq, 1).is_empty(): return true
	var g := AABB(p - Vector3.ONE * 0.3, Vector3.ONE * 0.6)
	for j in all.size():
		if j == self_i: continue
		var b: AABB = boxes[j]
		var s := b.size
		if s.x < 0.12 and s.z < 0.12 and s.y > 1.2: pass   # posts count
		if s.length() > 30.0: continue
		if g.intersects(b):
			var ls: Vector3 = (all[j].lb as AABB).size * (all[j].xf as Transform3D).basis.get_scale().abs()
			var so := [ls.x, ls.y, ls.z]; so.sort()
			if so[0] <= 0.12 and so[1] <= 0.12 and so[2] >= 1.2: continue   # another line is not an anchor
			return true
	return false
