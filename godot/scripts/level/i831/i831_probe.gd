extends Node
## i831 dev probe (`--i831-probe`, a real renderer: headless can't read batches back; `--i831-step=<m>`, `--i831-rows=<file>`).
## Bolts from every place he could stand, in 8 directions, level and 25 degrees up: what the shot answers on walls and props
## (i830 has the floors) against the drawn triangle nearest the hit, with i831 off and on.
const HS := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
const I336 := preload("res://scripts/level/impactfx336/impactfx336.gd")
const I831 := preload("res://scripts/level/i831/i831.gd")
const I657 := preload("res://scripts/level/i657/i657.gd")
const I879 := preload("res://scripts/level/i879/i879.gd")
const I1000 := preload("res://scripts/level/i1000/i1000.gd")
const I830 := preload("res://scripts/level/i830/i830.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")

## every drawn piece, thin ones too
class Pieces extends "res://scripts/level/i657/i657_drawn.gd":
	func _batch(g: MultiMeshInstance3D) -> void:
		if g.multimesh == null or g.multimesh.mesh == null or g.multimesh.transform_format != MultiMesh.TRANSFORM_3D or not wanted(g): return
		var xs := places(g)
		for i in xs.size(): copy_in(g, i, xs[i])

	func _put(gi: Node, i: int, b: AABB) -> bool:
		if b.size.length() > 400.0: return false
		var k := ids.size()
		ids.append(gi.get_instance_id()); copy.append(i); boxes.append(b)
		var x0 := floori(b.position.x / CELL); var x1 := floori(b.end.x / CELL)
		var z0 := floori(b.position.z / CELL); var z1 := floori(b.end.z / CELL)
		if (x1 - x0 + 1) * (z1 - z0 + 1) > BIG: big.append(k); return true
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1): (grid.get_or_add(Vector2i(x, z), []) as Array).append(k)
		return true

	const FLUSH := 0.03

	## the drawn face nearest to `p` along `dir`, at most `r` away: { node, mat, mesh, kind, off } or {}
	func along(p: Vector3, dir: Vector3, r := 0.35) -> Dictionary:
		var a := p - dir * r; var b := p + dir * r; var bx := AABB(a, Vector3.ZERO).expand(b).grow(0.01); var hits := []
		var seen := {}
		for q: Vector3 in [a, b]:
			for lst in [grid.get(Vector2i(floori(q.x / CELL), floori(q.z / CELL)), []), big]:
				for k: int in lst:
					if seen.has(k) or not boxes[k].grow(0.01).intersects(bx): continue
					seen[k] = true
					var gi := instance_from_id(ids[k]) as GeometryInstance3D
					if gi == null or not gi.is_inside_tree(): continue
					var x := gi.global_transform; var mesh: Mesh
					if copy[k] < 0: mesh = (gi as MeshInstance3D).mesh
					else: mesh = (gi as MultiMeshInstance3D).multimesh.mesh; x = x * turn[k]
					if mesh == null or absf(x.basis.determinant()) < 1e-9: continue
					var tm := tris(mesh)
					if tm == null: continue
					var inv := x.affine_inverse(); var h: Dictionary = tm.intersect_segment(inv * a, inv * b)
					if not h.is_empty():
						var q2 := x * (h.position as Vector3)
						hits.append([(q2 - p).length(), k, mesh, int(h.get("face_index", 0)), (q2 - p).dot(dir)])
		hits.sort_custom(func(m, n): return m[0] < n[0])
		# i1000: layers lying on each other (a sheet on a beam, a plate on a wall): the one in front is what he sees
		if not hits.is_empty():
			var near: float = hits[0][0] + FLUSH
			var top := hits.filter(func(m): return m[0] <= near); top.sort_custom(func(m, n): return m[4] < n[4])
			hits = top + hits.filter(func(m): return m[0] > near)
		for h in hits:
			var gi := instance_from_id(ids[h[1]]) as GeometryInstance3D
			var mat := material(gi, h[2], h[3]); var kd := KIND.of(gi, h[2], mat, boxes[h[1]].size.y)
			if kd != "-" and not I1000.skin(gi, h[2], boxes[h[1]], kd): return { node = gi, mat = mat, mesh = h[2], kind = kd, off = h[0], k = h[1] }
		return {}

var rows := {}
var tab := {}
var _feel: Node = null       # weapon_feel: its own rule is the last word

func _ready() -> void:
	if DisplayServer.get_name() != "headless": RenderingServer.viewport_set_disable_3d(get_viewport().get_viewport_rid(), true)
	_run.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d

## what a shot at that face should answer; "" = the look says nothing
static func want(u: Dictionary) -> String:
	const K := { concrete = "stone", tile = "stone", stone = "stone", sand = "stone", metal = "metal", wood = "wood", grass = "foliage", cloth = "cloth", sack = "cloth",
		rubber = "rubber", scrap = "scrap", gravel = "gravel", glass = "glass" }
	if u.is_empty(): return ""
	if u.node is MeshInstance3D and I1000.steel(u.node, u.kind, (u.node as MeshInstance3D).global_transform * (u.mesh as Mesh).get_aabb()): return "metal"
	if u.node is MeshInstance3D and HS.flags_of(u.node, (u.node as MeshInstance3D).global_transform * (u.mesh as Mesh).get_aabb()) & HS.GLASS: return "glass"
	if K.has(u.kind): return K[u.kind]
	return HS.class_of(u.node) if u.node is MeshInstance3D else ""

static func same(a: String, b: String) -> bool:
	if a == b: return true
	for g in [["grass", "foliage"], ["scrap", "metal"], ["gravel", "stone"], ["concrete", "stone"]]: if a in g and b in g: return true
	return false

func _shot(col: Object, p: Vector3, n: Vector3) -> String:
	var s := I336.resolve(col, p)
	return HS.surf(col, p, s if s != "" else _feel._surface(col), n)

func _run() -> void:
	for i in 900: if not await F265.frame(self): return
	var L: Node = Game.level
	while not HS.ready or not I336.ready or not I657.inst.ready_: if not await F265.frame(self): return
	print("[i831-probe] pieces ", I657.inst.drawn.ids.size(), " cells ", I657.inst.drawn.grid.size(), " thin and joined cells ", I657.inst.drawn.slim.size(), "; ready at frame ", Engine.get_process_frames(), ", memory %.1f MB" % (OS.get_static_memory_usage() / 1e6))
	_many()
	var d := Pieces.new()
	for gi in L.find_children("*", "GeometryInstance3D", true, false): d.add(gi)
	var pl = Game.player; pl.set_physics_process(false); Game.input_locked = true
	for n in get_tree().root.find_children("*", "Node", true, false): if n.get_script() and String(n.get_script().resource_path).ends_with("weapon_feel.gd"): _feel = n
	var step := float(_arg("--i831-step", "4"))
	var sp: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var dirs: Array[Vector3] = []
	for i in 8:
		var f := Vector3.FORWARD.rotated(Vector3.UP, i * PI / 4 + 0.11)
		dirs.append(f); dirs.append((f + Vector3.UP * 0.466).normalized()); dirs.append((f + Vector3.DOWN * 0.466).normalized())
	var seen := {}; var hits := 0; var us := [0, 0]; var top_us := [0, 0]
	for k: String in L.islands:
		var r := (L.islands[k] as Rect2).grow(4.0); var top := float(L.heights.get(k, 0.0)) + 14.0
		var x := snappedf(r.position.x, step) + 0.13
		while x < r.end.x:
			var z := snappedf(r.position.y, step) + 0.17
			while z < r.end.y:
				var y := top
				for storey in 8:
					var fl := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, top - 24.0, z), 1, [pl.get_rid()]))
					if fl.is_empty(): break
					y = fl.position.y - 0.3
					if (fl.normal as Vector3).y < 0.7: continue
					var from: Vector3 = fl.position + Vector3(0, 1.4, 0)
					if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(fl.position + Vector3(0, 0.1, 0), from, 1, [pl.get_rid()])).is_empty(): continue
					for dir in dirs:
						var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 40.0, 1, [pl.get_rid()]))
						if h.is_empty() or I830.floor_at(h.collider, h.position, h.normal) != "": continue
						var p: Vector3 = h.position; var c := Vector3i((p * 2.0).round())
						if seen.has(c): continue
						seen[c] = true; hits += 1
						var u := d.along(p, dir); var w := want(u)
						I1000.on = false; I657.inst.drawn.names.clear()
						var t := Time.get_ticks_usec(); var old := _shot(h.collider, p, h.normal); t = Time.get_ticks_usec() - t
						us[0] += t; top_us[0] = maxi(top_us[0], t)
						I1000.on = true; I657.inst.drawn.names.clear()
						t = Time.get_ticks_usec(); var now := _shot(h.collider, p, h.normal); t = Time.get_ticks_usec() - t
						us[1] += t; top_us[1] = maxi(top_us[1], t)
						_row(w, old, now, u, k, p, h.normal, h.collider)
				z += step
			x += step
		if not await F265.frame(self): return
	print("[i831-probe] %d hits; an answer takes %.0f us (worst %d) off, %.0f us (worst %d) on" % [hits, us[0] / float(hits), top_us[0], us[1] / float(hits), top_us[1]])
	var ks := tab.keys(); ks.sort()
	for k in ks: print("[i831-probe] %-14s hits %5d  right off %5d  right on %5d  spoilt %d" % [k, tab[k][0], tab[k][1], tab[k][2], tab[k][3]])
	ks = rows.keys(); ks.sort_custom(func(a, b): return rows[a][0] > rows[b][0])
	var f := FileAccess.open(_arg("--i831-rows", "user://i831_rows.tsv"), FileAccess.WRITE)
	for k in ks: f.store_line("%d\t%s\t%s" % [rows[k][0], k, rows[k][1]])
	f.close()
	get_tree().quit()

func _row(w: String, old: String, now: String, u: Dictionary, isle: String, p: Vector3, n: Vector3, col: Node) -> void:
	var t: Array = tab.get_or_add(("top  " if n.y >= 0.7 else "side ") + w if w != "" else ("- no picture" if u.is_empty() else "- no opinion"), [0, 0, 0, 0])
	var a := same(old, w); var b := same(now, w)
	t[0] += 1; t[1] += int(a); t[2] += int(b); t[3] += int(a and not b)
	var via := "at" if I336.at(p) != "" else ("col" if I336.surface(col) != "" else "own")
	var key := "%s\t%s\tdrawn %s\t%s -> %s\t%s\t%s\t%s" % ["-" if w == "" else ("ok" if b else "WRONG"), "was ok" if a else "was wrong", w, old, now, via,
		"-" if u.is_empty() else _nm(u.node) + " " + (I336.S204._key(u.mat) if u.mat else "none") + " '" + String((u.mesh as Mesh).resource_name) + "'", _mine(p, n)]
	if not rows.has(key): rows[key] = [0, "%s %s n%s %s" % [isle, p.snappedf(0.01), n.snappedf(0.1), _nm(col)]]
	if rows[key][0] == 0 and w != "" and not b and OS.get_cmdline_user_args().has("--i831-dump"): _dump(p, n, w, now, u, col)
	rows[key][0] += 1

## (`--i831-dump`) every drawn piece round a wrong answer, with its distance and kind
func _dump(p: Vector3, n: Vector3, w: String, now: String, u: Dictionary, col: Node) -> void:
	print("[i831-dump] ", w, " / ", now, " ", p.snappedf(0.01), " n", n.snappedf(0.01), " col ", _nm(col), " surface(col)='", I336.surface(col), "' drawn off %.3f kind '%s'" % [u.off, u.kind], " class_of ", HS.class_of(u.node) if u.node is MeshInstance3D else "-", " drawn ", _nm(u.node), " id ", u.node.get_instance_id(), " box ", d_box(u))
	var d: RefCounted = I657.inst.drawn; var c := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)); var li := 0
	for lst in [d.grid.get(c, []), d.slim.get(c, []), d.big]:
		li += 1
		for k: int in lst:
			if not (d.boxes[k] as AABB).grow(0.35).has_point(p): continue
			var gi := instance_from_id(d.ids[k]) as GeometryInstance3D
			if gi == null or not gi.is_visible_in_tree(): continue
			var m: Mesh = gi.mesh if gi is MeshInstance3D else gi.multimesh.mesh
			if m == null: continue
			var cube: Transform3D = d.turn[k] if d.copy[k] == -2 else I831.part(m, gi.global_transform * (d.turn[k] if d.copy[k] >= 0 else Transform3D.IDENTITY))
			var mt: Material = d.material(gi, m, 0)
			print("[i831-dump]    list%d off %.3f plain %.3f kind '%s' copy %d parts %s surfs %d %s id %d %s '%s' %s box %s y %.2f" % [li, I831.off(cube, p, n), I831.off(cube, p), d.KIND.of(gi, m, mt, d.boxes[k].size.y), d.copy[k], gi.has_meta(I831.PARTS), m.get_surface_count(), _nm(gi), gi.get_instance_id(), I336.S204._key(mt) if mt else "none", m.resource_name, m.get_class(), (d.boxes[k] as AABB).size.snappedf(0.01), (d.boxes[k] as AABB).position.y])

func d_box(u: Dictionary) -> String:
	var gi: GeometryInstance3D = u.node
	return str((gi.global_transform * (u.mesh as Mesh).get_aabb()).size.snappedf(0.01)) + " parts " + str(gi.has_meta(I831.PARTS)) + " surfs " + str((u.mesh as Mesh).get_surface_count())

## the meshes whose surfaces would answer differently
func _many() -> void:
	var seen := {}; var tot := 0; var d: RefCounted = I657.inst.drawn; var n := 0
	for k in d.ids.size():
		var gi := instance_from_id(d.ids[k]) as GeometryInstance3D
		if gi == null: continue
		var m: Mesh = gi.mesh if gi is MeshInstance3D else gi.multimesh.mesh
		if m == null or m.get_surface_count() < 2 or gi.material_override: continue
		if seen.has(m): seen[m][0] += 1; continue
		var w := {}
		for s in m.get_surface_count(): w[I831.SHOT.get(d.KIND.of(gi, m, gi.get_active_material(s) if gi is MeshInstance3D else m.surface_get_material(s), d.boxes[k].size.y), "")] = true
		if w.size() < 2: seen[m] = [-1000000]; continue
		var f := 0
		if m is ArrayMesh: for s in m.get_surface_count(): f += maxi(m.surface_get_array_index_len(s), 0) / 3
		var t := Time.get_ticks_usec(); m.get_faces(); t = Time.get_ticks_usec() - t
		seen[m] = [1, _nm(gi), f, m.get_surface_count(), w.keys(), m.resource_path.get_file(), t]; tot += f; n += 1
	print("[i831-many] %d meshes, %d triangles" % [n, tot])
	var v := seen.values().filter(func(a: Array) -> bool: return a[0] > 0); v.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for a: Array in v: print("[i831-many] ", a)

## which piece i831 answered from
func _mine(p: Vector3, n: Vector3) -> String:
	var u: Dictionary = I657.inst.drawn.struck(p, n)
	if u.is_empty(): return "mine: none"
	return "mine: %s '%s' %s off %.2f copy %d %s" % [_nm(u.node), (u.mesh as Mesh).resource_name, u.kind, u.off, mini(I657.inst.drawn.copy[u.k], 0), (u.box as AABB).size.snappedf(0.5)]

func _nm(n: Node) -> String:
	var o := []
	while n != null and n != Game.level and o.size() < 4:
		var s := String(n.name)
		o.append("@" if s.begins_with("@") else s.rstrip("0123456789")); n = n.get_parent()
	return "<".join(o)
