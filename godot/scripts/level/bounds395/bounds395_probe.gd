extends Node
## bounds395 probe: `--bounds395-probe=<dir>` (with --no-title --no-cutscenes --no-bots --no-capture; `--no-bounds395`
## for the before). Where what the player sees disagrees with what Vesk collides with.
##  1. sight   every drawn mesh of the level (MeshInstance3D, each MultiMesh instance) goes into a second, private
##             physics space as its own triangles: rays there hit what is on screen. Particles, sprites, labels and
##             decals stay out.
##  2. floors  a 3 m grid of floors Vesk fits on (capsule test), as space386's survey.
##  3. walk    from each floor, 8 ways: chest and knee rays in both spaces, then 0.5 m steps out to 3 m with down rays
##             in both. Kinds:
##               WALL     Vesk is stopped (his own collision mask) more than 0.5 m before anything drawn
##               GUARD    the stop is a Vesk-only guard (rails31's ZONE_LAYER: late197, edge97, falls192 ...) and nothing
##                        drawn stands 0.05-1.0 m over the floor within 0.6 m of it (no railing, kerb or wall in view)
##               HOLE     a drawn floor goes on at his height but there is no floor to stand on (looks like floor, falls)
##               AIR      a floor holds him where nothing is drawn within 0.3 m below (walks on air)
##  4. run     each spot (up to CONFIRM) is tried by Vesk himself: he stands 2.5 m back and runs at it for 1.6 s
##             (forward held, camera yaw on the line); "blocked" = he stops short, "fell" = he drops 1.5 m.
## Run it under xvfb GL (xvfb-run -a godot --rendering-driver opengl3): the headless dummy renderer keeps no
## multimesh data, every instance reads back as identity.
## `--bounds395-no3d` (s664) doesn't draw while it works: 4 minutes instead of 16 for the walk, add `--draw309-pc` for PC.
## Writes <dir>/probe.log (SPOT / RUN / SUM lines) and quits.
const STEP := 3.0
const CONFIRM := 2000
const ZONE := 1 << 10
const B395 := preload("res://scripts/level/bounds395/bounds395.gd")

var dir := ""
var f: FileAccess
var st := 0.0
var phase := "wait"
var vspace := RID()
var bodies: Array[RID] = []
var shapes := {}          # mesh -> Shape3D (kept alive)
var geo: Array = []
var gi := 0
var cols: Array = []
var ci := 0
var floors: Array = []
var fi := 0
var spots := {}           # key -> spot
var order: Array = []
var ri := -1
var run_t := 0.0
var run_s: Dictionary = {}
var t0 := 0
var mask := 1
var capsule := CapsuleShape3D.new()
var n_geo := 0
var n_tris := 0
var only := ""
var dump := OS.get_cmdline_user_args().has("--bounds395-dump")
var norun := OS.get_cmdline_user_args().has("--bounds395-norun")
var shots := OS.get_cmdline_user_args().has("--bounds395-shots")   # with --from, under xvfb GL: a still per spot
var shot_i := -1
var from := ""     # --bounds395-from=<spots.json>: skip sight/survey/walk, only run Vesk at the saved spots (headless is fine)

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--bounds395-probe"): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 650
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bounds395-probe="): dir = a.substr(18)
		if a.begins_with("--bounds395-only="): only = a.substr(17)
		if a.begins_with("--bounds395-from="): from = a.substr(17)
	if OS.get_cmdline_user_args().has("--bounds395-no3d"): get_viewport().disable_3d = true   # s664: the walk needs GL for the multimesh data, not the picture
	if dir == "": dir = "user://bounds395"
	DirAccess.make_dir_recursive_absolute(dir)
	f = FileAccess.open(dir.path_join("probe.log"), FileAccess.WRITE)
	t0 = Time.get_ticks_msec()

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

func _exit_tree() -> void:
	for b in bodies: PhysicsServer3D.free_rid(b)
	if vspace.is_valid(): PhysicsServer3D.free_rid(vspace)

func _process(dt: float) -> void:
	if Game.level == null or Game.player == null or not is_instance_valid(Game.player): return
	st += dt
	match phase:
		"wait":
			if st < 15.0: return
			mask = (Game.player as CollisionObject3D).collision_mask
			_w("RUN bounds395=%s mask %d" % ["on" if preload("res://scripts/level/bounds395/bounds395.gd").ON else "off", mask])
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--bounds395-map="): _map(a.substr(16)); get_tree().quit(0); return
			if from != "":
				_load(from); _list()
				if shots: phase = "shots"; order = spots.keys(); return
				phase = "run"; _next_run(); return
			vspace = PhysicsServer3D.space_create()
			PhysicsServer3D.space_set_active(vspace, true)
			_gather(get_tree().root, geo)
			phase = "sight"
		"sight":
			var n := 0
			while gi < geo.size() and n < 400:
				_add(geo[gi]); gi += 1; n += 1
			if gi >= geo.size():
				_bake(); mfc.clear()
				_w("SIGHT %d drawn pieces, %d triangles, %d cell bodies" % [n_geo, n_tris, bodies.size()])
				_grid(); phase = "settle"; st = 0.0
		"settle":
			if st > 1.0:
				phase = "survey"
		"survey":
			var given := _given()
			if given.is_empty(): _survey(250)
			else: floors = given; ci = cols.size()
			if ci >= cols.size(): _w("FLOORS %d" % floors.size()); phase = "walk"
		"walk":
			var n := 0
			while fi < floors.size() and n < 40:
				_walk(floors[fi]); fi += 1; n += 1
			if fi >= floors.size():
				_list()
				if norun: order = []
				phase = "run"; _next_run()
		"run":
			_run(dt)
		"shots":
			_shots(dt)

func _physics_process(_dt: float) -> void:
	pass

# ------------------------------------------------------------------ sight space
## who-is-here lookup over every geometry piece, drawn or hidden (names for the log only)
var whob := {}      # Vector2i 8 m cell -> [[AABB, label], ...]
var whobig: Array = []
func _who_add(g: GeometryInstance3D) -> void:
	var ab: AABB = g.global_transform * g.get_aabb()
	var lab := "%s%s%s" % [_name(g), "" if g.is_visible_in_tree() else "(hidden)", " (%s)" % g.get_class().replace("Instance3D", "") if not g is MeshInstance3D else ""]
	if g is GeometryInstance3D and g.transparency >= 0.99: lab += "(transp)"
	if ab.size.x > 64.0 or ab.size.z > 64.0: whobig.append([ab, lab]); return
	for cx in range(floori(ab.position.x / 8.0), floori(ab.end.x / 8.0) + 1):
		for cz in range(floori(ab.position.z / 8.0), floori(ab.end.z / 8.0) + 1):
			var k := Vector2i(cx, cz)
			if not whob.has(k): whob[k] = []
			whob[k].append([ab, lab])

func _who(p: Vector3) -> String:
	var best := "-"; var bv := 1e12
	var lst: Array = whob.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), []) + whobig
	for e in lst:
		var ab: AABB = (e[0] as AABB).grow(0.15)
		if ab.has_point(p):
			var v := ab.get_volume()
			if v < bv: bv = v; best = e[1]
	return best

func _gather(n: Node, acc: Array) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		if not (g is GPUParticles3D or g is CPUParticles3D): _who_add(g)
		if g.is_visible_in_tree() and (g is MeshInstance3D or g is MultiMeshInstance3D or (g is CSGShape3D and (g as CSGShape3D).is_root_shape())) and not (g is GPUParticles3D or g is CPUParticles3D):
			acc.append(g)
	for c in n.get_children(): _gather(c, acc)

var vname := {}     # sight body RID -> PackedInt32Array face -> index in names
var names: Array[String] = []
var cur_name := ""
var cells := {}     # Vector2i -> [PackedVector3Array faces, PackedInt32Array face names]
const CELL := 32.0
## Every drawn piece goes into a few big per-32 m-cell bodies of world-space triangles (one body per piece would pass
## Jolt's body cap: bodies past it are silently not made, which left most of the level undrawn in sight).
func _faces(fc: PackedVector3Array, x: Transform3D, ab: AABB) -> void:
	if fc.size() < 3: return
	var c: Vector3 = (x * ab).get_center()
	var k := Vector2i(floori(c.x / CELL), floori(c.z / CELL))
	if not cells.has(k): cells[k] = [PackedVector3Array(), PackedInt32Array()]
	var e: Array = cells[k]
	var pv: PackedVector3Array = e[0]
	pv.append_array(x * fc)
	e[0] = pv     # packed arrays come out of an Array as copies: write back
	var fn := PackedInt32Array(); fn.resize(fc.size() / 3); fn.fill(names.size() - 1)
	var pf: PackedInt32Array = e[1]
	pf.append_array(fn)
	e[1] = pf
	n_tris += fc.size() / 3
	n_geo += 1

func _bake() -> void:
	for k in cells:
		var e: Array = cells[k]
		var cs := ConcavePolygonShape3D.new(); cs.backface_collision = true; cs.set_faces(e[0])
		shapes[k] = cs
		var b := PhysicsServer3D.body_create()
		vname[b] = e[1]
		PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_add_shape(b, cs.get_rid())
		PhysicsServer3D.body_set_collision_layer(b, 1)
		PhysicsServer3D.body_set_collision_mask(b, 0)
		PhysicsServer3D.body_set_space(b, vspace)
		bodies.append(b)
	cells.clear()

func _vn(h: Dictionary) -> String:
	if h.is_empty(): return "-"
	return _who(h.position)
	var fn = vname.get(h.get("rid", RID()))
	var fi2 := int(h.get("face_index", -1))
	if fn == null or fi2 < 0 or fi2 >= (fn as PackedInt32Array).size(): return "?"
	return names[(fn as PackedInt32Array)[fi2]]

func _add(g: GeometryInstance3D) -> void:
	if not is_instance_valid(g) or not g.is_inside_tree(): return
	names.append(_name(g))
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.transparency >= 0.99 or mi.mesh == null: return
		_faces(_mfaces(mi.mesh), mi.global_transform, mi.mesh.get_aabb())
	elif g is CSGShape3D:
		var mm2: Array = (g as CSGShape3D).get_meshes()
		if mm2.size() >= 2 and mm2[1] is Mesh:
			_faces(_mfaces(mm2[1]), g.global_transform * (mm2[0] as Transform3D), (mm2[1] as Mesh).get_aabb())
	elif g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D: return
		var fc := _mfaces(mm.mesh)
		var base := (g as MultiMeshInstance3D).global_transform
		var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in cnt:
			var x := mm.get_instance_transform(i)
			if x.basis.determinant() == 0.0: continue
			_faces(fc, base * x, mm.mesh.get_aabb())

var mfc := {}
func _mfaces(m: Mesh) -> PackedVector3Array:
	if not mfc.has(m): mfc[m] = m.get_faces()
	return mfc[m]

func _vray(a: Vector3, b: Vector3) -> Dictionary:
	return PhysicsServer3D.space_get_direct_state(vspace).intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

## a fan of sight rays 0.45 m either side of the line: bars, posts and grating read as "drawn" when any ray finds them
func _vseen(o: Vector3, d: Vector3, dist: float) -> bool:
	var side := Vector3(d.z, 0, -d.x)
	for k in [0.0, -0.2, 0.2, -0.45, 0.45]:
		var a: Vector3 = o + side * k
		if not _vray(a, a + d * dist).is_empty(): return true
	return false

## anything drawn in the box 0.9 m wide, 0.08-1.35 m over the floor at p, from p out to `dist` along d
var _bq: PhysicsShapeQueryParameters3D
func _vbox(p: Vector3, d: Vector3, dist: float) -> bool:
	if _bq == null:
		_bq = PhysicsShapeQueryParameters3D.new(); _bq.shape = BoxShape3D.new(); _bq.collision_mask = 1
	var len := maxf(dist - 0.3, 0.2)
	(_bq.shape as BoxShape3D).size = Vector3(0.9, 1.27, len)
	var b := Basis(Vector3(d.z, 0, -d.x), Vector3.UP, d)
	_bq.transform = Transform3D(b, p + Vector3(0, 0.08 + 0.635, 0) + d * (0.3 + len * 0.5))
	return not PhysicsServer3D.space_get_direct_state(vspace).intersect_shape(_bq, 1).is_empty()

## highest drawn surface under q across a little cross (0.2 m): grates and slats count as floor
func _vdown(q: Vector3) -> float:
	var best := -999.0
	for off in [Vector3.ZERO, Vector3(0.2, 0, 0), Vector3(-0.2, 0, 0), Vector3(0, 0, 0.2), Vector3(0, 0, -0.2)]:
		var a: Vector3 = q + off
		var h := _vray(a + Vector3(0, 0.6, 0), a + Vector3(0, -4.0, 0))
		if not h.is_empty(): best = maxf(best, (h.position as Vector3).y)
	return best

func _cray(a: Vector3, b: Vector3, m: int = -1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask if m < 0 else m)
	q.exclude = [(Game.player as CollisionObject3D).get_rid()]
	return Game.player.get_world_3d().direct_space_state.intersect_ray(q)

# ------------------------------------------------------------------ floors
## s664: --bounds395-floors=<json [[x, y, z], ...]>: walk out from these points only (say, where monkey497 left the floor)
## instead of the 3 m grid, which steps over narrow places
func _given() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bounds395-floors="):
			return (JSON.parse_string(FileAccess.get_file_as_string(a.substr(19))) as Array).map(_v)
	return []

func _grid() -> void:
	var isl: Dictionary = Game.level.get("islands") if Game.level.get("islands") != null else {}
	var bb := Rect2(); var first := true
	for k in isl:
		var r: Rect2 = isl[k]
		bb = r if first else bb.merge(r); first = false
	bb = bb.grow(12.0)
	var x := bb.position.x
	while x <= bb.end.x:
		var z := bb.position.y
		while z <= bb.end.y: cols.append(Vector2(x, z)); z += STEP
		x += STEP

func _survey(n: int) -> void:
	var ss := Game.player.get_world_3d().direct_space_state
	for k in n:
		if ci >= cols.size(): return
		var c: Vector2 = cols[ci]; ci += 1
		var y := 90.0
		for layer in 6:
			var h := _cray(Vector3(c.x, y, c.y), Vector3(c.x, -30.0, c.y), 1)
			if h.is_empty(): break
			var p: Vector3 = h.position
			y = p.y - 0.25
			if (h.normal as Vector3).y < 0.7: continue
			capsule.radius = 0.42; capsule.height = 1.8
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = capsule; q.collision_mask = mask; q.exclude = [(Game.player as CollisionObject3D).get_rid()]
			q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
			if not ss.intersect_shape(q, 1).is_empty(): continue
			floors.append(p)

# ------------------------------------------------------------------ walk
func _name(o: Object) -> String:
	var n := o as Node
	var out := ""
	for k in 3:
		if n == null: break
		var s := String(n.name)
		if not s.begins_with("@") and s != "Main" and s != "root":
			out = s if out == "" else out + "<" + s
		n = n.get_parent()
	return out if out != "" else "-"

func _spot(kind: String, at: Vector3, from: Vector3, dirv: Vector3, why: String) -> void:
	var key := "%s %d %d %d" % [kind, roundi(at.x), roundi(at.y), roundi(at.z)]
	if spots.has(key): spots[key].n += 1; return
	if B395.marked(at, 2.0): why = "[marked by bounds395] " + why
	# one per 2 m of the same kind
	for k in spots:
		var s: Dictionary = spots[k]
		if s.kind == kind and (s.at as Vector3).distance_to(at) < 2.0: s.n += 1; return
	spots[key] = {kind = kind, at = at, from = from, dir = dirv, why = why, n = 1}
	if dump: _w("CAND %-5s %.1f %.1f %.1f dir %.0f  %s" % [kind, at.x, at.y, at.z, rad_to_deg(atan2(dirv.x, dirv.z)), why])

func _walk(p: Vector3) -> void:
	for i in 8:
		var a := float(i) * TAU / 8.0
		var d := Vector3(sin(a), 0, cos(a))
		var stopped := 9.0
		for hgt in [0.9, 1.5]:
			var o: Vector3 = p + Vector3(0, hgt, 0)
			var hc := _cray(o, o + d * 4.0)
			if hc.is_empty(): continue
			var dc: float = o.distance_to(hc.position)
			stopped = minf(stopped, dc)
			if _vseen(o, d, dc + 0.6): continue
			var col: Object = hc.collider
			var zone := col is CollisionObject3D and ((col as CollisionObject3D).collision_layer & ZONE) != 0 and ((col as CollisionObject3D).collision_layer & 1) == 0
			# anything drawn 0.05-1.0 m over the floor near the stop line (a rail, a kerb, a low wall)?
			# (a box, not rays: 10 cm rails and posts slip between rays)
			if _vbox(p, d, dc + 0.6): continue
			# what lies past the stop: a floor at his height (looks open, is a wall) or a drop (an unmarked edge)
			var past: Vector3 = p + d * (dc + 1.0)
			var pf := _cray(past + Vector3(0, 0.6, 0), past + Vector3(0, -30.0, 0), 1)
			var drop: float = p.y - (pf.position as Vector3).y if not pf.is_empty() else 99.0
			var vpf := _vray(past + Vector3(0, 0.6, 0), past + Vector3(0, -30.0, 0))
			var vdrop: float = p.y - (vpf.position as Vector3).y if not vpf.is_empty() else 99.0
			var kind := "GUARD" if zone else "WALL"
			if minf(drop, vdrop) > 1.0: kind = "EDGE" if zone else "EDGEW"
			_spot(kind, hc.position, p, d, "%s L%d h%.1f past: drop %.1f (drawn %.1f) blocker: %s" % [_name(col), (col as CollisionObject3D).collision_layer if col is CollisionObject3D else -1, hgt,
				drop, vdrop, _who(hc.position)])
		# step out at foot level
		var s := 0.5
		while s <= 3.0 and s < stopped - 0.3:
			var q: Vector3 = p + d * s
			var cf := _cray(q + Vector3(0, 0.6, 0), q + Vector3(0, -4.0, 0))
			var vf := _vray(q + Vector3(0, 0.6, 0), q + Vector3(0, -4.0, 0))
			var cy: float = (cf.position as Vector3).y if not cf.is_empty() else -999.0
			var vy: float = (vf.position as Vector3).y if not vf.is_empty() else -999.0
			if absf(cy - p.y) < 0.35 and vy < cy - 0.3: vy = maxf(vy, _vdown(q))
			var c_on := absf(cy - p.y) < 0.35
			var v_on := absf(vy - p.y) < 0.3
			if v_on and not c_on and cy < p.y - 1.0:
				# how far the drawn floor goes on with nothing under it (an overhang of a few cm is not a hole)
				var ext := _ext(p, d, s, true)
				if ext >= 1.0:
					_spot("HOLE", Vector3(q.x, p.y, q.z), p, d, ("" if _wide(p, d, s) else "[strip] ") + "drawn floor %.2f %s goes on %.1f m, none to stand on (next %.1f m down)" % [vy, _vn(vf), ext, p.y - cy if cy > -900 else 99.0])
				break
			if c_on and vy < cy - 0.3:
				var ext2 := _ext(p, d, s, false)
				if ext2 >= 0.9:
					_spot("AIR", Vector3(q.x, cy, q.z), p, d, "%s (drawn below: %s %.2f) for %.1f m here: %s" % [_name(cf.collider), _vn(vf), cy - vy if vy > -900 else 99.0, ext2, _who(cf.position + Vector3(0, -0.05, 0))])
				break
			if not c_on: break
			s += 0.5

## s664: false floor at least 1 m wide across the line too? The trim along a deck's edge isn't: walked along, it reads as metres of floor
func _wide(p: Vector3, d: Vector3, s: float) -> bool:
	var side := Vector3(d.z, 0, -d.x)
	for t in [s + 0.25, s + 0.75]:
		var n := 0
		for k in [-1.0, -0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75, 1.0]:
			var q: Vector3 = p + d * t + side * k
			var cf := _cray(q + Vector3(0, 0.6, 0), q + Vector3(0, -4.0, 0))
			var vf := _vray(q + Vector3(0, 0.6, 0), q + Vector3(0, -4.0, 0))
			if not vf.is_empty() and absf((vf.position as Vector3).y - p.y) < 0.35 and (cf.is_empty() or (cf.position as Vector3).y < p.y - 1.0): n += 1
		if n < 5: return false
	return true

func _v(a) -> Vector3: return Vector3(a[0], a[1], a[2])
func _save(path: String) -> void:
	var out := []
	for k in spots:
		var sp: Dictionary = spots[k]
		out.append({key = k, kind = sp.kind, at = [sp.at.x, sp.at.y, sp.at.z], from = [sp.from.x, sp.from.y, sp.from.z],
			dir = [sp.dir.x, sp.dir.y, sp.dir.z], why = sp.why, n = sp.n})
	var fw := FileAccess.open(path, FileAccess.WRITE); fw.store_string(JSON.stringify(out)); fw.close()

func _load(path: String) -> void:
	var arr = JSON.parse_string(FileAccess.get_file_as_string(path))
	for e in arr:
		spots[e.key] = {kind = e.kind, at = _v(e.at), from = _v(e.from), dir = _v(e.dir), why = e.why, n = int(e.n)}
	_w("LOADED %d spots from %s" % [spots.size(), path])

## from step s out along d: how far (in 0.25 m steps, up to 4 m) the mismatch holds: hole = drawn floor at his height and
## no collision floor; air = collision floor at his height and nothing drawn within 0.3 m under it
func _ext(p: Vector3, d: Vector3, s0: float, hole: bool) -> float:
	var t := s0
	while t < s0 + 4.0:
		var q: Vector3 = p + d * t
		var cf := _cray(q + Vector3(0, 0.6, 0), q + Vector3(0, -4.0, 0))
		var vf := _vray(q + Vector3(0, 0.6, 0), q + Vector3(0, -4.0, 0))
		var cy: float = (cf.position as Vector3).y if not cf.is_empty() else -999.0
		var vy: float = (vf.position as Vector3).y if not vf.is_empty() else -999.0
		if not hole and absf(cy - p.y) < 0.35 and vy < cy - 0.3: vy = maxf(vy, _vdown(q))
		var ok := (absf(vy - p.y) < 0.3 and cy < p.y - 1.0) if hole else (absf(cy - p.y) < 0.35 and vy < cy - 0.3)
		if not ok: break
		t += 0.25
	return t - s0

func _list() -> void:
	var by := {}
	for k in spots: by[spots[k].kind] = int(by.get(spots[k].kind, 0)) + 1
	_w("CANDIDATES %d %s" % [spots.size(), by])
	if from == "": _save(dir.path_join("spots.json"))
	order = spots.keys()
	order.sort_custom(func(a, b): return int(spots[a].n) > int(spots[b].n))
	if order.size() > CONFIRM: order = order.slice(0, CONFIRM)

# ------------------------------------------------------------------ run at it
func _hold(a: String, on: bool) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)

func _next_run() -> void:
	_hold("move_forward", false)
	ri += 1; run_t = 0.0
	if ri >= order.size(): _sum(); return
	run_s = spots[order[ri]]
	var d: Vector3 = run_s.dir
	var start: Vector3 = run_s.from
	# stand 2.5 m back from the spot along the line (or on the floor it was seen from)
	var back: Vector3 = (run_s.at as Vector3) - d * 2.5
	back.y = start.y
	var h := _cray(back + Vector3(0, 1.0, 0), back + Vector3(0, -2.0, 0), 1)
	if h.is_empty() or absf((h.position as Vector3).y - start.y) > 0.4: back = start
	Game.player.global_position = back + Vector3(0, 0.05, 0)
	(Game.player as CharacterBody3D).velocity = Vector3.ZERO
	run_s.start = back
	run_s.min_y = back.y
	run_s.far = 0.0

func _run(dt: float) -> void:
	var pl := Game.player as CharacterBody3D
	run_t += dt
	var d: Vector3 = run_s.dir
	if run_t < 0.4:
		pl.velocity = Vector3.ZERO; pl.global_position = run_s.start + Vector3(0, 0.05, 0)
		Game.cam.yaw = atan2(d.x, d.z)
		return
	Game.cam.yaw = atan2(d.x, d.z)
	_hold("move_forward", true)
	var gp := pl.global_position
	run_s.min_y = minf(run_s.min_y, gp.y)
	run_s.far = maxf(run_s.far, (gp - (run_s.start as Vector3)).dot(d))
	var past_it: bool = run_s.far > ((run_s.at as Vector3) - (run_s.start as Vector3)).dot(d) + 1.0 and run_s.kind != "HOLE"
	if run_t > 2.0 or past_it or gp.y < (run_s.start as Vector3).y - 1.5:
		_hold("move_forward", false)
		var reach: float = ((run_s.at as Vector3) - (run_s.start as Vector3)).dot(d)
		var res := "passed"
		if gp.y < (run_s.start as Vector3).y - 1.5: res = "fell"
		elif run_s.far < reach - 0.2: res = "blocked"
		run_s.res = res
		var at: Vector3 = run_s.at
		_w("SPOT %s %-5s %-7s at %.1f %.1f %.1f  dir %.0f deg  seen %d  ran %.1f of %.1f m  %s  %s" % ["+" if _conf(run_s) else "-", run_s.kind, res, at.x, at.y, at.z,
			rad_to_deg(atan2(d.x, d.z)), run_s.n, run_s.far, reach, _island(at), run_s.why])
		if _conf(run_s): _w("CONF %-5s %.1f %.1f %.1f dir %.0f  %s  %s" % [run_s.kind, at.x, at.y, at.z, rad_to_deg(atan2(d.x, d.z)), _island(at), run_s.why])
		_next_run()

## a still per spot: Vesk 2.5 m back from it on its line (as the run), camera looking down the line
var shot_t := 0.0
var scam: Camera3D
func _shots(dt: float) -> void:
	get_viewport().disable_3d = false   # s664: --bounds395-no3d is for the wait
	shot_t += maxf(dt, 0.25)     # s664: software GL draws a frame in seconds: 4 frames a still are enough
	if shot_i >= 0 and shot_t < 1.0:
		var sp: Dictionary = spots[order[shot_i]]
		(Game.player as CharacterBody3D).velocity = Vector3.ZERO
		Game.player.global_position = sp.start + Vector3(0, 0.05, 0)
		Game.cam.yaw = atan2(sp.dir.x, sp.dir.z)
		if scam == null:
			scam = Camera3D.new(); scam.fov = 70.0; get_tree().root.add_child(scam)
		var d0: Vector3 = sp.dir
		var at0: Vector3 = sp.at
		var eye: Vector3 = (sp.start as Vector3) - d0 * 2.6 + Vector3(0, 2.3, 0)
		var hh := _cray(sp.start + Vector3(0, 1.6, 0), eye, 1)
		if not hh.is_empty(): eye = (hh.position as Vector3) + d0 * 0.3
		scam.global_position = eye
		scam.look_at(Vector3(at0.x, (sp.from as Vector3).y + 0.5, at0.z) + d0 * 0.5)
		scam.make_current()
		return
	if shot_i >= 0:
		var img := get_viewport().get_texture().get_image()
		var sp: Dictionary = spots[order[shot_i]]
		var nm := "%02d_%s_%d_%d_%d.jpg" % [shot_i, sp.kind, roundi(sp.at.x), roundi(sp.at.y), roundi(sp.at.z)]
		img.save_jpg(dir.path_join(nm), 0.85)
		_w("SHOT %s  %s" % [nm, sp.why])
	shot_i += 1; shot_t = 0.0
	if shot_i >= order.size(): print("[bounds395] shots done"); get_tree().quit(0); return
	var s2: Dictionary = spots[order[shot_i]]
	var d: Vector3 = s2.dir
	var back: Vector3 = (s2.at as Vector3) - d * 2.5
	back.y = (s2.from as Vector3).y
	var h := _cray(back + Vector3(0, 1.0, 0), back + Vector3(0, -2.0, 0), 1)
	if h.is_empty() or absf((h.position as Vector3).y - back.y) > 0.4: back = s2.from
	s2.start = back

## --bounds395-map=x,y,z,r[;...]: a 0.5 m character map of the collision floor round each point ('#' floor within 0.35 m of
## y, '+' higher, '-' up to 2 m lower, ' ' nothing near), with the bodies met (debug aid for picking fixes)
func _map(arg: String) -> void:
	for one in arg.split(";"):
		var v := one.split(",")
		var c := Vector3(float(v[0]), float(v[1]), float(v[2])); var r := float(v[3])
		var names := {}
		_w("MAP %s r %.0f (rows +z downward, cols +x rightward)" % [c, r])
		var z := c.z - r
		while z <= c.z + r:
			var row := ""
			var x := c.x - r
			while x <= c.x + r:
				var h := _cray(Vector3(x, c.y + 2.5, z), Vector3(x, c.y - 6.0, z), mask)
				var ch := " "
				if not h.is_empty():
					var dy: float = (h.position as Vector3).y - c.y
					ch = "#" if absf(dy) < 0.35 else ("+" if dy > 0 else ("-" if dy > -2.0 else "."))
					var nm := _name(h.collider)
					if not names.has(nm): names[nm] = "%s L%d" % [h.position.snapped(Vector3.ONE * 0.1), (h.collider as CollisionObject3D).collision_layer if h.collider is CollisionObject3D else -1]
				if absf(x - c.x) < 0.26 and absf(z - c.z) < 0.26: ch = "@"
				row += ch
				x += 0.5
			_w("  " + row)
			z += 0.5
		for k in names: _w("  body %s first at %s" % [k, names[k]])
		# every geometry piece whose box comes within 1.5 m of the point
		for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			var gi3 := g as GeometryInstance3D
			var ab: AABB = gi3.global_transform * gi3.get_aabb()
			if ab.size.length() < 60.0 and ab.grow(1.5).has_point(c + Vector3(0, 0.6, 0)):
				var mm := ""
				if gi3 is MeshInstance3D: mm = (gi3 as MeshInstance3D).mesh.get_class() if (gi3 as MeshInstance3D).mesh else "null"
				elif gi3 is MultiMeshInstance3D and (gi3 as MultiMeshInstance3D).multimesh: mm = "MM fmt %d n %d" % [(gi3 as MultiMeshInstance3D).multimesh.transform_format, (gi3 as MultiMeshInstance3D).multimesh.instance_count]
				_w("  geo %s %s vis %s transp %.2f %s ab %s" % [gi3.get_class(), _name(gi3), gi3.is_visible_in_tree(), gi3.transparency, mm, ab.size.snapped(Vector3.ONE * 0.1)])

func _island(p: Vector3) -> String:
	var isl: Dictionary = Game.level.get("islands") if Game.level.get("islands") != null else {}
	var hts: Dictionary = Game.level.get("heights") if Game.level.get("heights") != null else {}
	var best := "-"; var bd := 1e9
	for k in isl:
		var r: Rect2 = isl[k]
		var dd := 0.0 if r.has_point(Vector2(p.x, p.z)) else r.get_center().distance_to(Vector2(p.x, p.z)) * 3.0
		dd += absf(float(hts.get(k, 0.0)) - p.y)
		if dd < bd: bd = dd; best = String(k)
	return best

## the run did what the sight disagreement says: a stop blocked him, a hole dropped him, air held him up at its height
func _conf(s: Dictionary) -> bool:
	match String(s.kind):
		"WALL", "EDGEW", "GUARD", "EDGE": return s.res == "blocked"
		"HOLE": return s.res == "fell"
		"AIR": return s.res == "passed" and float(s.get("min_y", -99.0)) > (s.at as Vector3).y - 0.3
	return false

func _sum() -> void:
	var by := {}
	for k in order:
		var s: Dictionary = spots[k]
		var key: String = s.kind + "/" + String(s.get("res", "-"))
		by[key] = int(by.get(key, 0)) + 1
	_w("SUM tried %d of %d candidates: %s" % [order.size(), spots.size(), by])
	# confirmed = the run did what the sight disagreement says: WALL/GUARD blocked, HOLE fell, AIR passed (held up)
	var conf := {}
	for k in order:
		var s: Dictionary = spots[k]
		var ok := _conf(s)
		if ok: conf[s.kind] = int(conf.get(s.kind, 0)) + 1
	_w("SUM confirmed %s" % conf)
	_w("SUM wall %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("[bounds395] probe done")
	get_tree().quit(0)
