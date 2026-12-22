extends Node
## `--g662-scan=<dir>` (dev; xvfb + gl_compatibility, --no-title --no-bots --no-cutscenes --no-capture --quality=pc --draw309-pc): finds
## where rain would drip, against the DRAWN level: small ledges over a bare wall, and the front edges of awnings over an open floor.
## Writes <dir>/scan.txt, one line each: what, x, y, z, yaw of the wall's normal, size, size, name of the wall. g662.gd's table is
## made from it (/mnt/project-files/manager/g662/make.py).
const W := preload("res://scripts/level/water351/water351.gd")
const X := preload("res://scripts/level/wet502/wet502.gd")
const CELL := 4.0
const REACH := 5.0
var dir := ""
var _grid := {}
var _it: Array = []
var _tm := {}

func _ready() -> void: get_viewport().disable_3d = true; RenderingServer.render_loop_enabled = false; _run.call_deferred()

const SKIP := ["React", "Chaos_", "Life", "Crowd", "SkyWorld", "Rotor", "rotor", "Crate", "crate_large", "Pickup", "Sprocket", "Player", "Bot", "AnimatableBody", "Label3D", "SignBoard",
	"SideJobs", "Pinwheel", "Traffic", "Mach230", "Rail507", "Look46/", "Look64/", "Look68/", "Look52/L52_ring", "washing", "pennant", "Garland", "lantern", "Lantern"]

func _run() -> void:
	while W.inst == null or not W.inst.ready_done or X.inst == null or not X.inst.done: await get_tree().process_frame
	await get_tree().create_timer(25.0).timeout
	DirAccess.make_dir_recursive_absolute(dir)
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree(): continue
		var nm := String(g.name); var q: Node = g
		for k in 4:
			q = q.get_parent() if q else null
			if q: nm = String(q.name) + "/" + nm
		if SKIP.any(func(s): return nm.contains(s)): continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh: _put(g.mesh, g.global_transform, nm)
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			var mm: MultiMesh = g.multimesh
			for i in (mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count): _put(mm.mesh, g.global_transform * mm.get_instance_transform(i), nm)
	print("[g662-scan] ", _it.size(), " pieces, ", _grid.size(), " cells")
	var sp := (Game.level as Node3D).get_world_3d().direct_space_state
	var out: PackedStringArray = []
	var seen := {}
	var t0 := Time.get_ticks_msec()
	for xi in range(-86, 136): for zi in range(-114, 118):
		var x := xi * 1.3; var z := zi * 1.3
		if not _grid.has(Vector2i(floori(x / CELL), floori(z / CELL))): continue
		var top := 30.0
		for storey in 4:           # the floors under this spot, from the top
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, -3, z), 1))
			if h.is_empty(): break
			var f: Vector3 = h.position; top = f.y - 2.2
			if (h.normal as Vector3).y < 0.95: continue
			for k in 8:
				var an := TAU * k / 8.0 + 0.2; var d := Vector3(cos(an), 0, sin(an))
				_wall(f, d, out, seen)
	# puddles with a wall, a post or a crate beside them
	for s in W.spots:
		if s.kind != "puddle": continue
		var near := 0; var nm := ""
		for k in 32:
			var an := TAU * k / 32.0; var rim := W.at(s, cos(an) * 0.8, sin(an) * 0.8); var d: Vector3 = (rim - s.c) * Vector3(1, 0, 1)
			var h := _ray(rim + Vector3(0, 0.15, 0), d.normalized(), 0.75)
			if not h.is_empty() and absf(h.n.y) < 0.4: near += 1; nm = h.i
		if near >= 2: out.append("puddle\t%.2f\t%.2f\t%.2f\t%.3f\t%.2f\t%.2f\t%s\t%d" % [s.c.x, s.c.y, s.c.z, s.yaw, s.hx, s.hz, nm, near])
	print("[g662-scan] ", out.size(), " finds, ", Time.get_ticks_msec() - t0, " ms")
	FileAccess.open(dir + "/scan.txt", FileAccess.WRITE).store_string("\n".join(out) + "\n")
	get_tree().quit()

func _wall(f: Vector3, d: Vector3, out: PackedStringArray, seen: Dictionary) -> void:
	var h := _ray(f + Vector3(0, 1.5, 0), d, REACH)
	if h.is_empty() or absf(h.n.y) > 0.05: return
	var n: Vector3 = Vector3(h.n.x, 0, h.n.z).normalized(); var p: Vector3 = h.p
	var key := Vector3i((p * Vector3(0.7, 0.3, 0.7)).round())
	if seen.has(key): return
	seen[key] = true
	var u := n.cross(Vector3.UP)
	# up the wall: the first thing sticking out of it
	var up := _ray(p + n * 0.05, Vector3.UP, 5.5)
	if up.is_empty() or up.p.y - f.y < 1.7: return
	var ly: float = up.p.y
	# how far it sticks out
	var out_d := 0.0
	for s in 40:
		var a := 0.08 + s * 0.1
		var r := _ray(Vector3(p.x, ly - 0.25, p.z) + n * a, Vector3.UP, 0.7)
		if r.is_empty(): out_d = a; break
	if out_d == 0.0: return
	var edge := Vector3(p.x, ly - 0.2, p.z) + n * (out_d + 0.12)
	if not _ray(edge, Vector3.UP, 14.0).is_empty(): return          # roofed over: stays dry
	var yaw := atan2(n.x, n.z)
	if out_d < 0.6:
		# a ledge: a bare, flat wall under it
		var L := 0.0
		for s in range(1, 9):
			var y := ly - 0.18 * s
			if y < f.y + 0.2: break
			var ok := true
			for w in [-0.22, 0.0, 0.22]:
				var r := _ray(Vector3(p.x, y, p.z) + n * (out_d + 0.3) + u * w, -n, out_d + 0.6)
				if r.is_empty() or absf((r.p - p).dot(n)) > 0.02 or r.n.dot(n) < 0.97: ok = false; break
			if not ok: break
			L = ly - y
		if L < 0.5: return
		out.append("ledge\t%.2f\t%.2f\t%.2f\t%.3f\t%.2f\t%.2f\t%s\t%s" % [p.x, ly, p.z, yaw, L, out_d, h.i, up.i])
	elif ly - f.y < 5.0:
		# an awning: open flat floor under its front edge
		for w in [-0.6, 0.0, 0.6]:
			var r := _ray(edge + u * w, Vector3.DOWN, 6.0)
			if r.is_empty() or absf(r.p.y - f.y) > 0.06: return
		out.append("awning\t%.2f\t%.2f\t%.2f\t%.3f\t%.2f\t%.2f\t%s\t%s" % [edge.x, f.y, edge.z, yaw, ly - f.y, out_d, h.i, up.i])

func _put(m: Mesh, xf: Transform3D, nm: String) -> void:
	var b := xf * m.get_aabb()
	if b.size.x > 400.0 or b.position.y > 34.0 or b.end.y < -2.0 or b.size.length() < 0.15: return
	var i := _it.size(); _it.append([m, xf.affine_inverse(), xf, nm, b])
	for x in range(floori(b.position.x / CELL), floori(b.end.x / CELL) + 1):
		for z in range(floori(b.position.z / CELL), floori(b.end.z / CELL) + 1):
			var k := Vector2i(x, z)
			if not _grid.has(k): _grid[k] = []
			_grid[k].append(i)

## the first drawn thing along a ray (at most 14 m): { p, n (towards the ray), i (its name) }
func _ray(a: Vector3, d: Vector3, far: float) -> Dictionary:
	var best := {}; var bd := far; var done := {}
	var seg := AABB(a, Vector3.ZERO).expand(a + d * far).grow(0.01)
	for x in range(floori(seg.position.x / CELL), floori(seg.end.x / CELL) + 1):
		for z in range(floori(seg.position.z / CELL), floori(seg.end.z / CELL) + 1):
			for i: int in _grid.get(Vector2i(x, z), []):
				if done.has(i): continue
				done[i] = true
				var e: Array = _it[i]
				if not (e[4] as AABB).intersects(seg): continue
				var id: int = (e[0] as Mesh).get_instance_id()
				if not _tm.has(id): _tm[id] = (e[0] as Mesh).generate_triangle_mesh()
				if _tm[id] == null: continue
				var h: Dictionary = (_tm[id] as TriangleMesh).intersect_ray((e[1] as Transform3D) * a, ((e[1] as Transform3D).basis * d).normalized())
				if h.is_empty(): continue
				var p: Vector3 = (e[2] as Transform3D) * (h.position as Vector3)
				var l := (p - a).dot(d)
				if l < 0.0 or l >= bd: continue
				bd = l
				var n: Vector3 = ((e[1] as Transform3D).basis.transposed() * (h.normal as Vector3)).normalized()
				best = { p = p, n = n if n.dot(d) < 0.0 else -n, i = e[3] }
	return best
