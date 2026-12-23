extends Node
## zfight240 probe (`--zfight240-probe`): finds visible faces that lie on top of each other (same facing, same
## plane within a small gap, overlapping area), the cause of z-fighting shimmer. Run once the level has settled
## (best with `--no-batch`, so each piece keeps its own name; the batcher merges pieces but keeps their faces).
## Every still visible mesh and multimesh piece is read (sky, clouds, particles, characters and moving bodies left
## out); triangles under MIN_AREA are skipped. Triangles are grouped by plane (normal in 1-degree steps, offset in
## GAP_FAR steps) and, inside a group, swept along one axis; candidate pairs get their exact overlap area
## (triangle clipping). Two tiers:
##   close  gap <= GAP_NEAR (2 mm): fights on every renderer (PC Forward+ too, reversed-Z or not)
##   near   gap <= GAP_FAR (2 cm): fights at range on the compat renderer (phone / web), fine up close on PC
## Pairs are summed per (piece A, piece B) and ranked by overlap area x how close it is to the player's path
## (debug spots and story zone centres: full weight within 15 m, falling off to 0.1 at 150 m).
## `--zfight240-top=<n>` (default 30) rows printed. `--zfight240-near=x,y,z` prints every pair within 6 m of a point.
## `--zfight240-pc` (vfix499) lists only what can fight on PC: Forward+ has a reversed 32-bit depth buffer, so faces
## PC_GAP or more apart are safe there; pairs that look the same and faces turned down are left out too.
## `--zfight240-nodraw` (g643) draws nothing meanwhile: the GL renderer still holds the multimeshes, and a cloud box gets there far sooner.
## `--zfight240-tris` (g643) prints a triangle of each piece of a pair.
## `--zfight240-order` (g994) lists see-through pieces over each other whose order can change with the camera.
## `--zfight240-inside` (g994) also lists two paints in one plane inside ONE piece, and (g1027) lets `-pc` list pairs that share a
## material but not the vertex colour.
## `--zfight240-thin` (g1027) also finds overlaps too narrow for the 25 cm cells.
## `--zfight240-quit` quits after the report.

const MIN_AREA := 0.01
const RES := 0.25
const GAP_NEAR := 0.002
const GAP_FAR := 0.02
const N_STEP := 0.0175          # ~1 degree
const SKIP_SHADERS := ["cloud", "sky", "grass", "lawn", "leaf", "foliage", "water_ripple"]
const SKIP_NAMES := ["grass", "leaf", "shadow", "beam", "fog", "dust", "mote", "smoke", "fx", "spark"]

var _a := OS.get_cmdline_user_args()
var t := 0.0
var done := false
var top_n := 30
var near_pt := Vector3.INF
# triangle store (parallel arrays)
var tv: PackedVector3Array = []     # 3 per triangle
var tsrc: PackedInt32Array = []     # source piece index
var tn: PackedVector3Array = []     # unit normal
var tk: PackedInt32Array = []       # g994: which look it has inside its piece (surface, paint)
var srcs: Array = []                # [name, node path, transparent, kind]
var route: PackedVector3Array = []
var stats := {}
var _tp := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _a.has("--zfight240-nodraw"): get_viewport().disable_3d = true
	for a in _a:
		if a.begins_with("--zfight240-top="): top_n = int(a.substr(16))
		if a.begins_with("--zfight240-near="):
			var f := a.substr(17).split_floats(","); near_pt = Vector3(f[0], f[1], f[2])

func _process(dt: float) -> void:
	if done: return
	t += dt
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if t < 14.0 or (b != null and "done" in b and not b.done and t < 240.0): return
	done = true
	var t0 := Time.get_ticks_msec()
	_route()
	_collect()
	var t1 := Time.get_ticks_msec()
	if _a.has("--zfight240-count"):
		print("[zfight240] count only: %d triangles in %d pieces" % [stats.raw, srcs.size()]); get_tree().quit(); return
	var pairs := _pairs()
	print("[zfight240] %d pieces, %d triangles kept, collect %d ms, pairs %d ms" % [srcs.size(), tsrc.size(), t1 - t0, Time.get_ticks_msec() - t1])
	_report(pairs)
	if _a.has("--zfight240-quit"): get_tree().quit()

func _route() -> void:
	var L = Game.level
	if L == null: return
	if "debug_spots" in L:
		for k in L.debug_spots:
			var s: Array = L.debug_spots[k]
			if not s.is_empty() and s[0] is Vector3: route.append(s[0])
	if "zones" in L:
		for z in L.zones:
			if z.has("rect"):
				var c: Vector2 = (z.rect as Rect2).get_center()
				route.append(Vector3(c.x, float(z.get("y", 0.0)), c.y))

func _weight(p: Vector3) -> float:
	var best := 1e9
	for r in route: best = minf(best, p.distance_to(r))
	if best <= 15.0: return 1.0
	return maxf(0.1, 15.0 / best)

# ---------------------------------------------------------------- collect
func _collect() -> void:
	var st: Array = [Game.main]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n.name == "SkyWorld" or n == Game.player: continue
		if n is Node3D and String(n.scene_file_path).get_file().begins_with("cit_"): continue
		if n.is_in_group("bots"): continue
		if n is CollisionObject3D and not (n is StaticBody3D): continue
		if n is Skeleton3D: continue
		for c in n.get_children(): st.append(c)
		if not (n is GeometryInstance3D) or not (n as GeometryInstance3D).is_visible_in_tree(): continue
		if n is GPUParticles3D or n is CPUParticles3D or n is Label3D or n is Sprite3D: continue
		var g := n as GeometryInstance3D
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mesh: Mesh = null
		var xfs: Array = []
		if g is MeshInstance3D:
			if (g as MeshInstance3D).skin != null: continue
			mesh = (g as MeshInstance3D).mesh; xfs = [g.global_transform]
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm.instance_count > 4000: continue
			mesh = mm.mesh
			var n_id := 0
			for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
				var lx := mm.get_instance_transform(i)
				if lx == Transform3D.IDENTITY: n_id += 1
				xfs.append(g.global_transform * lx)
			if n_id > 1: print("[zfight240] multimesh %s: %d of %d instances left at its origin (identity) at %s" % [_name(g), n_id, xfs.size(), g.global_position.snapped(Vector3.ONE * 0.1)])
		if mesh == null: continue
		var tr := _skip(g, mesh)
		if tr < 0: continue
		var f := mesh.get_faces()
		if f.size() < 3: continue
		stats.raw = int(stats.get("raw", 0)) + f.size() / 3 * xfs.size()
		if _a.has("--zfight240-count"): continue
		var si := srcs.size()
		srcs.append([_name(g), g, tr == 1, "mm" if g is MultiMeshInstance3D else "mesh", _prio(g, mesh)])
		var paint := _paints(g, mesh, f.size() / 3)      # g994
		var mm2: MultiMesh = (g as MultiMeshInstance3D).multimesh if g is MultiMeshInstance3D else null
		var xi := -1
		for xf: Transform3D in xfs:
			xi += 1
			var tint := (mm2.get_instance_color(xi).to_rgba32() & 0xf0f0f000) >> 8 if mm2 and mm2.use_colors else 0
			if absf(xf.basis.determinant()) < 1e-6: continue
			var w := xf * f
			var k := 0
			while k + 2 < w.size():
				var a := w[k]; var b2 := w[k + 1]; var c := w[k + 2]
				k += 3
				var cr := (b2 - a).cross(c - a)
				var ar := cr.length() * 0.5
				if ar < MIN_AREA or paint.size() and paint[k / 3 - 1] == SOFT: continue
				tv.append(a); tv.append(b2); tv.append(c)
				tk.append((paint[k / 3 - 1] if paint.size() else (CLEAR if tr == 1 else 0)) ^ tint)
				tsrc.append(si); tn.append(-cr / (ar * 2.0))   # (Godot's front faces wind clockwise)

## -1 skip, 0 opaque, 1 transparent
func _skip(g: GeometryInstance3D, mesh: Mesh) -> int:
	var mats: Array = [g.material_override]
	for i in mesh.get_surface_count():
		mats.append(mesh.surface_get_material(i))
		if g is MeshInstance3D: mats.append((g as MeshInstance3D).get_surface_override_material(i))
	var tr := 0; var left := 0
	for m in mats:
		if m != null and not _soft(m): left += 1
		elif m != null and (not inside or m == g.material_override): return -1      # g1027: a house with a vine on it is still a house
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: tr = 1
		if m is ShaderMaterial and (m as ShaderMaterial).shader and _blends((m as ShaderMaterial).shader): tr = 1      # g994
	if left == 0 and mats.any(func(m): return m != null): return -1
	var nm := String(g.name).to_lower()
	for k in SKIP_NAMES: if nm.contains(k): return -1
	return tr

static func _soft(m: Material) -> bool:
	if not m is ShaderMaterial or (m as ShaderMaterial).shader == null: return false
	var f := String((m as ShaderMaterial).shader.resource_path).get_file()
	for k in SKIP_SHADERS: if f.contains(k): return true
	return false

## g994: a shader that draws see-through (sorted, no depth written), not one that only cuts holes
static var _bl := {}
static func _blends(sh: Shader) -> bool:
	var id := sh.get_instance_id()
	if not _bl.has(id):
		var c := sh.code
		_bl[id] = RegEx.create_from_string("\\bALPHA\\s*[*]?=").search(c) != null and not c.contains("ALPHA_SCISSOR") and not c.contains("ALPHA_HASH") and not c.contains("depth_prepass_alpha")
	return _bl[id]

static func _prio(g: GeometryInstance3D, mesh: Mesh) -> int:
	var m: Material = g.material_override
	if m == null and g is MeshInstance3D and mesh.get_surface_count() > 0: m = (g as MeshInstance3D).get_surface_override_material(0)
	if m == null and mesh.get_surface_count() > 0: m = mesh.surface_get_material(0)
	return m.render_priority if m else 0

func _name(n: Node) -> String:
	var parts := PackedStringArray()
	var p := n
	for i in 3:
		if p == null or p == Game.main: break
		var s := String(p.name).get_slice("@", 0)
		if s != "": parts.insert(0, s)
		p = p.get_parent()
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).mesh.resource_name != "": parts.append((n as MeshInstance3D).mesh.resource_name)
	var out := "/".join(parts)
	if _a.has("--zfight240-detail") and n is GeometryInstance3D:
		var m: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else ((n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh else null)
		var mat: Material = (n as GeometryInstance3D).material_override
		if mat == null and m and m.get_surface_count() > 0:
			mat = (n as MeshInstance3D).get_surface_override_material(0) if n is MeshInstance3D else null
			if mat == null: mat = m.surface_get_material(0)
		var md := ""
		if mat is BaseMaterial3D: md = "col %s" % (mat as BaseMaterial3D).albedo_color.to_html(false)
		elif mat is ShaderMaterial and (mat as ShaderMaterial).shader: md = String((mat as ShaderMaterial).shader.resource_path).get_file()
		out += " {%s %s %s %s}" % [m.get_class() if m else "-", (m.get_aabb().size.snapped(Vector3.ONE * 0.01)) if m else "", md, n.get_script().resource_path.get_file() if n.get_script() else ""]
		var pp := n.get_parent()
		if pp and pp.get_script(): out += " parent-script " + String(pp.get_script().resource_path).get_file()
	return out

# ---------------------------------------------------------------- pairs
func _pairs() -> Dictionary:
	# group by quantised normal + plane offset bucket (GAP_FAR wide); each triangle also joins the next bucket up
	# so a pair straddling a boundary still meets. Packed as one int64 per entry (normal 21 bits, offset 19 bits,
	# triangle 22 bits) and sorted in C++: a Dictionary of millions of entries ran out of memory.
	var keys := PackedInt64Array()
	keys.resize(tsrc.size() * 2)
	for i in tsrc.size():
		var n := tn[i]
		var d := n.dot(tv[i * 3])
		var nk := ((roundi(n.x / N_STEP) + 60) * 121 + (roundi(n.y / N_STEP) + 60)) * 121 + (roundi(n.z / N_STEP) + 60)
		var db := clampi(int(floor(d / GAP_FAR)) + 200000, 0, 524286)
		keys[i * 2] = ((nk << 19 | db) << 22) | i
		keys[i * 2 + 1] = ((nk << 19 | (db + 1)) << 22) | i
	keys.sort()
	var groups: Array = []
	var gbucket := PackedInt32Array()
	var start := 0
	var mask := (1 << 22) - 1
	for k in range(1, keys.size() + 1):
		if k < keys.size() and (keys[k] >> 22) == (keys[start] >> 22): continue
		if k - start >= 2:
			var arr := PackedInt32Array()
			for q in range(start, k): arr.append(keys[q] & mask)
			groups.append(arr); gbucket.append(((keys[start] >> 22) & ((1 << 19) - 1)) - 200000)
		start = k
	keys = PackedInt64Array()
	stats.groups = groups.size()
	print("[zfight240] %d triangles kept, %d plane groups" % [tsrc.size(), groups.size()])
	var out := {}    # "srcA|srcB" -> {close, near, w, at, gap, n, nrm}
	_tp = Time.get_ticks_msec()
	var tdb := PackedInt32Array(); tdb.resize(tsrc.size())
	for i in tsrc.size(): tdb[i] = int(floor(tn[i].dot(tv[i * 3]) / GAP_FAR))
	var n_checked := 0
	for gi in groups.size():
		var arr: PackedInt32Array = groups[gi]
		var bucket: int = gbucket[gi]     # holds triangles of offset step `bucket` and `bucket - 1`
		var n := tn[arr[0]]
		if gi % 20000 == 0: print("[zfight240] ... group %d of %d, %d ms" % [gi, groups.size(), Time.get_ticks_msec() - _tp])
		# pieces against other pieces only (faces doubled inside one mesh are rare and every quad's halves meet)
		var s0 := tsrc[arr[0]]; var one := true
		for i in arr:
			if tsrc[i] != s0: one = false; break
		if one and not inside: continue
		# 2D axes in the plane; each triangle is rasterised into RES-sized cells (cell centres inside it, or its
		# centroid's cell when it is smaller than a cell). A cell that a triangle of another piece already holds
		# is an overlap of RES^2 m^2 between the two pieces (counted in one plane bucket only).
		var ax := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
		var u := n.cross(ax).normalized(); var v := n.cross(u)
		var cells := {}     # Vector2i -> triangle index holding it
		for i in arr:
			var a0 := Vector2(tv[i * 3].dot(u), tv[i * 3].dot(v)) / RES
			var a1 := Vector2(tv[i * 3 + 1].dot(u), tv[i * 3 + 1].dot(v)) / RES
			var a2 := Vector2(tv[i * 3 + 2].dot(u), tv[i * 3 + 2].dot(v)) / RES
			var x0 := int(floor(minf(a0.x, minf(a1.x, a2.x)))); var x1 := int(floor(maxf(a0.x, maxf(a1.x, a2.x))))
			var y0 := int(floor(minf(a0.y, minf(a1.y, a2.y)))); var y1 := int(floor(maxf(a0.y, maxf(a1.y, a2.y))))
			var e1 := a1 - a0; var e2 := a2 - a0
			var den := e1.cross(e2)
			var hit := false
			if absf(den) > 1e-9 and (x1 - x0 + 1) * (y1 - y0 + 1) <= 40000:
				for cx in range(x0, x1 + 1):
					for cy in range(y0, y1 + 1):
						var pp := Vector2(cx + 0.5, cy + 0.5) - a0
						var bu := pp.cross(e2) / den; var bv := e1.cross(pp) / den
						if bu < 0.0 or bv < 0.0 or bu + bv > 1.0: continue
						hit = true
						n_checked += _cell(cells, Vector2i(cx, cy), i, bucket, tdb, out)
			if not hit:
				var c := (a0 + a1 + a2) / 3.0
				n_checked += _cell(cells, Vector2i(int(floor(c.x)), int(floor(c.y))), i, bucket, tdb, out)
		if thin and not one: _strips(arr, u, v, bucket, tdb, out)
	stats.checked = n_checked
	if thin: print("[zfight240] thin: %d pairs of triangles looked at, %d groups too large" % [thin_n, thin_skip])
	return out

## g1027 (`--zfight240-thin`): the cells above are 25 cm wide and miss strips between their centres (a cornice, a window frame).
## Here every triangle under 25 cm across is held against all the others in its plane whose box it touches.
var thin := _a.has("--zfight240-thin")
var thin_n := 0
var thin_skip := 0
func _strips(arr: PackedInt32Array, u: Vector3, v: Vector3, bucket: int, tdb: PackedInt32Array, out: Dictionary) -> void:
	if arr.size() > 30000: thin_skip += 1; return
	var ks := PackedInt64Array(); var bx := []; var slim := PackedByteArray()
	for q in arr.size():
		var i := arr[q]
		var a := Vector2(tv[i * 3].dot(u), tv[i * 3].dot(v)); var b := Vector2(tv[i * 3 + 1].dot(u), tv[i * 3 + 1].dot(v)); var c := Vector2(tv[i * 3 + 2].dot(u), tv[i * 3 + 2].dot(v))
		var r := Rect2(a, Vector2.ZERO).expand(b).expand(c); bx.append(r)
		slim.append(1 if absf((b - a).cross(c - a)) / maxf(sqrt(maxf((b - a).length_squared(), maxf((c - a).length_squared(), (c - b).length_squared()))), 1e-6) < RES else 0)
		ks.append((int((r.position.x + 4000.0) * 1000.0) << 24) | q)
	ks.sort()
	var live := PackedInt32Array()
	for k in ks:
		var q := int(k & 0xffffff); var i := arr[q]; var r: Rect2 = bx[q]; var keep := PackedInt32Array()
		for o in live:
			var w: Rect2 = bx[o]
			if w.end.x <= r.position.x + 0.001: continue
			keep.append(o); var j := arr[o]
			if tsrc[i] == tsrc[j] or not (slim[q] or slim[o]) or tk[i] < 0 or tk[j] < 0: continue
			if minf(w.end.y, r.end.y) - maxf(w.position.y, r.position.y) < 0.001: continue
			thin_n += 1
			if absf(tn[i].dot(tv[i * 3]) - tn[i].dot(tv[j * 3])) <= PC_GAP: _meet(i, j, bucket, tdb, out)
		keep.append(q); live = keep

func _cell(cells: Dictionary, k: Vector2i, i: int, bucket: int, tdb: PackedInt32Array, out: Dictionary) -> int:
	var j: int = cells.get(k, -1)
	if j < 0: cells[k] = i; return 0
	var sa: int = tsrc[i]; var sb: int = tsrc[j]
	if inside and maxi(tdb[i], tdb[j]) == bucket:
		if sa == sb and tk[i] != tk[j] and not srcs[sa][2]: _own_pair(i, j)
		elif sa != sb and not cells.has(Vector3i(k.x, k.y, 1)): cells[Vector3i(k.x, k.y, 1)] = i      # the second piece there: a third one meets it too
		var j2: int = cells.get(Vector3i(k.x, k.y, 1), -1)
		if j2 >= 0 and j2 != i and tsrc[j2] == sa and tk[j2] != tk[i] and not srcs[sa][2]: _own_pair(i, j2)
		elif j2 >= 0 and j2 != i and tsrc[j2] != sa: _meet(i, j2, bucket, tdb, out)
	return _meet(i, j, bucket, tdb, out)

func _meet(i: int, j: int, bucket: int, tdb: PackedInt32Array, out: Dictionary) -> int:
	var sa: int = tsrc[i]; var sb: int = tsrc[j]
	if sa == sb or maxi(tdb[i], tdb[j]) != bucket: return 0
	if srcs[sa][2] and srcs[sb][2] and srcs[sa][4] != srcs[sb][4] and (not inside or tk[i] < 0 and tk[j] < 0): return 0    # see-through pair in a fixed order
	if tn[i].dot(tn[j]) < 0.9995: return 0
	var gap := absf(tn[i].dot(tv[i * 3]) - tn[i].dot(tv[j * 3]))
	if gap > GAP_FAR: return 0
	var ck := "%d|%d" % [mini(sa, sb), maxi(sa, sb)]
	var e: Dictionary = out.get(ck, {})
	if e.is_empty():
		var at := (tv[i * 3] + tv[i * 3 + 1] + tv[i * 3 + 2]) / 3.0
		e = { close = 0.0, near = 0.0, w = _weight(at), at = at, gap = gap, n = 0, nrm = tn[i], ti = i, tj = j }
		out[ck] = e
	if srcs[sa][2] and srcs[sb][2]: e.srt = float(e.get("srt", 0.0)) + RES * RES      # g994: same order number, see _report_order
	if gap <= GAP_NEAR: e.close += RES * RES
	else: e.near += RES * RES
	e.gap = minf(e.gap, gap); e.n += 1
	if pc and gap <= PC_GAP and tn[i].y >= -0.7:      # vfix499: the cells also count faces that only meet at an edge, so measure the pair exactly
		var pk := (mini(i, j) << 24) | maxi(i, j)
		if not pc_seen.has(pk):
			pc_seen[pk] = true
			var n := tn[i]
			var ax := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
			var u := n.cross(ax).normalized(); var v := n.cross(u)
			var p := []; var q := []
			for c in 3:
				p.append(Vector2(tv[i * 3 + c].dot(u), tv[i * 3 + c].dot(v))); q.append(Vector2(tv[j * 3 + c].dot(u), tv[j * 3 + c].dot(v)))
			var ov := _overlap(p, q)
			e.pc = float(e.get("pc", 0.0)) + ov
			if tk[i] != tk[j]: e.paint = float(e.get("paint", 0.0)) + ov      # g1027: another look or another vertex colour
			if ov > float(e.get("pmax", 0.0)): e.pmax = ov; e.pi = i; e.pj = j; e.at = (tv[i * 3] + tv[i * 3 + 1] + tv[i * 3 + 2]) / 3.0; e.nrm = tn[i]
	return 1

## g994 (`--zfight240-inside`): two paints (surface, vertex or instance colour) in one plane inside ONE piece
var inside := _a.has("--zfight240-inside")
var own := {}      # piece -> { m2, at, max, i, j }
func _own_pair(i: int, j: int) -> void:
	if tn[i].dot(tn[j]) < 0.9995 or absf(tn[i].dot(tv[i * 3]) - tn[i].dot(tv[j * 3])) > PC_GAP: return
	var pk := (mini(i, j) << 24) | maxi(i, j)
	if pc_seen.has(pk): return
	pc_seen[pk] = true
	var n := tn[i]
	var ax := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	var u := n.cross(ax).normalized(); var v := n.cross(u)
	var p := []; var q := []
	for c in 3:
		p.append(Vector2(tv[i * 3 + c].dot(u), tv[i * 3 + c].dot(v))); q.append(Vector2(tv[j * 3 + c].dot(u), tv[j * 3 + c].dot(v)))
	var ov := _overlap(p, q)
	if ov < 0.002 or n.y < -0.7: return
	var e: Dictionary = own.get(tsrc[i], { m2 = 0.0, max = 0.0, n = 0 })
	e.m2 += ov; e.n += 1
	if ov > e.max: e.max = ov; e.i = i; e.j = j
	own[tsrc[i]] = e

func _report_own() -> void:
	var ks := own.keys(); ks.sort_custom(func(a, b): return own[a].m2 > own[b].m2)
	var m2 := 0.0
	for k in ks: m2 += own[k].m2
	print("[zfight240] inside: %d pieces, %.1f m2" % [ks.size(), m2])
	for k in ks.slice(0, top_n):
		var e: Dictionary = own[k]; var i: int = e.i
		print("[zfight240] inside %.3f at %s largest %.3f in %d places n %s paints %06x %06x | %s %s" % [e.m2, ((tv[i * 3] + tv[i * 3 + 1] + tv[i * 3 + 2]) / 3.0).snapped(Vector3.ONE * 0.01), e.max, e.n, tn[i].snapped(Vector3.ONE * 0.01), tk[i] & 0xffffff, tk[e.j] & 0xffffff, srcs[k][0], (srcs[k][1] as Node).get_path()])

## one number per triangle of the mesh (get_faces() order): its surface and the paint of its corners. Empty = all the same
func _paints(g: GeometryInstance3D, mesh: Mesh, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not inside or not (mesh is ArrayMesh): return out
	var looks := {}
	for s in mesh.get_surface_count():
		if (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return PackedInt32Array()
		var m: Material = g.material_override
		if m == null and g is MeshInstance3D: m = (g as MeshInstance3D).get_surface_override_material(s)
		if m == null: m = mesh.surface_get_material(s)
		if not looks.has(m): looks[m] = _mat_look(m).hash() & 0x7f      # g1027: one number for the whole level, so that pieces compare
		var base: int = int(looks[m]) << 24
		if _clear(m): base |= CLEAR
		var ar := mesh.surface_get_arrays(s)
		var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var col: PackedColorArray = ar[Mesh.ARRAY_COLOR] if ar[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var cnt := (ix.size() if ix.size() else (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		for t2 in cnt:
			var c := 0
			if col.size(): c = (col[ix[t2 * 3] if ix.size() else t2 * 3].to_rgba32() & 0xf0f0f000) >> 8
			out.append(SOFT if _soft(m) else base | c)
	return out if out.size() == n else PackedInt32Array()

## area of the overlap of two 2D triangles (Sutherland-Hodgman)
func _overlap(a: Array, b: Array) -> float:
	var poly: Array = a.duplicate()
	# make b counter-clockwise
	var bb: Array = b.duplicate()
	if (bb[1] - bb[0]).cross(bb[2] - bb[0]) < 0.0: bb.reverse()
	for e in 3:
		var c0: Vector2 = bb[e]; var c1: Vector2 = bb[(e + 1) % 3]
		var inp := poly; poly = []
		if inp.is_empty(): return 0.0
		for k in inp.size():
			var p: Vector2 = inp[k]; var q: Vector2 = inp[(k + 1) % inp.size()]
			var pin := (c1 - c0).cross(p - c0) >= 0.0
			var qin := (c1 - c0).cross(q - c0) >= 0.0
			if pin: poly.append(p)
			if pin != qin:
				var dp := (c1 - c0).cross(p - c0); var dq := (c1 - c0).cross(q - c0)
				poly.append(p + (q - p) * (dp / (dp - dq)))
	if poly.size() < 3: return 0.0
	var ar := 0.0
	for k in poly.size(): ar += (poly[k] as Vector2).cross(poly[(k + 1) % poly.size()])
	return absf(ar) * 0.5

# ---------------------------------------------------------------- report
func _report(pairs: Dictionary) -> void:
	var tot_close := 0.0; var tot_near := 0.0; var n_close := 0; var n_near := 0
	var score := {}
	for k in pairs:
		var e: Dictionary = pairs[k]
		if e.close > 0.0: n_close += 1
		elif e.near > 0.0: n_near += 1
		tot_close += e.close; tot_near += e.near
		# faces turned down (bottoms on the ground, undersides) are hardly ever seen: a tenth of the weight
		if (e.nrm as Vector3).y < -0.7: e.w *= 0.1
		score[k] = (e.close * 3.0 + e.near) * e.w
	print("[zfight240] piece pairs: close (<= 2 mm) %d covering %.1f m2, near (<= 2 cm) %d covering %.1f m2" % [n_close, tot_close, n_near, tot_near])
	var w_close := 0.0; var w_near := 0.0
	for k in pairs:
		w_close += pairs[k].close * pairs[k].w; w_near += pairs[k].near * pairs[k].w
	print("[zfight240] weighted by the player's path: close %.1f m2, near %.1f m2" % [w_close, w_near])
	var vis := {}   # facing up / side / down -> [pairs close, m2 close, pairs near, m2 near]
	for k in pairs:
		var e: Dictionary = pairs[k]
		var f := "up" if (e.nrm as Vector3).y > 0.7 else ("down" if (e.nrm as Vector3).y < -0.7 else "side")
		var row: Array = vis.get(f, [0, 0.0, 0, 0.0])
		if e.close > 0.0: row[0] += 1; row[1] += e.close
		elif e.near > 0.0: row[2] += 1; row[3] += e.near
		vis[f] = row
	for f in ["up", "side", "down"]:
		var row: Array = vis.get(f, [0, 0.0, 0, 0.0])
		print("[zfight240] facing %s: close %d pairs %.1f m2, near %d pairs %.1f m2" % [f, row[0], row[1], row[2], row[3]])
	var ks := score.keys()
	ks.sort_custom(func(a, b): return score[a] > score[b])
	# by kind of pair (names without numbers)
	var kinds := {}
	for k in pairs:
		var ab: PackedStringArray = String(k).split("|")
		var na := _kind(srcs[int(ab[0])][0]); var nb := _kind(srcs[int(ab[1])][0])
		var kk := ("%s + %s" % [na, nb]) if na < nb else ("%s + %s" % [nb, na])
		kinds[kk] = float(kinds.get(kk, 0.0)) + score[k]
	var kk2 := kinds.keys(); kk2.sort_custom(func(a, b): return kinds[a] > kinds[b])
	for k in kk2.slice(0, 20): print("[zfight240] kind %.2f  %s" % [kinds[k], k])
	for k in ks.slice(0, top_n):
		var e: Dictionary = pairs[k]
		var ab: PackedStringArray = String(k).split("|")
		var A: Array = srcs[int(ab[0])]; var B: Array = srcs[int(ab[1])]
		print("[zfight240] top %.2f at %s gap %.1f mm close %.2f near %.2f m2 w %.2f n %s | %s%s | %s%s" % [score[k], (e.at as Vector3).snapped(Vector3.ONE * 0.1), e.gap * 1000.0, e.close, e.near, e.w, (e.nrm as Vector3).snapped(Vector3.ONE * 0.01), A[0], " (T)" if A[2] else "", B[0], " (T)" if B[2] else ""])
	for k in ks.slice(0, 3):
		var e: Dictionary = pairs[k]
		var i: int = e.ti; var j: int = e.tj
		print("[zfight240] tri sample %s %s %s / %s %s %s" % [tv[i * 3], tv[i * 3 + 1], tv[i * 3 + 2], tv[j * 3], tv[j * 3 + 1], tv[j * 3 + 2]])
	if near_pt != Vector3.INF:
		for k in pairs:
			if (pairs[k].at as Vector3).distance_to(near_pt) < 6.0:
				var ab: PackedStringArray = String(k).split("|")
				print("[zfight240] near-pt %s gap %.1f mm %.2f/%.2f m2 | %s | %s" % [(pairs[k].at as Vector3).snapped(Vector3.ONE * 0.1), pairs[k].gap * 1000.0, pairs[k].close, pairs[k].near, srcs[int(ab[0])][0], srcs[int(ab[1])][0]])

	if _a.has("--zfight240-pc"): _report_pc(pairs)
	if _a.has("--zfight240-order"): _report_order(pairs)
	if inside: _report_own()

## g994 (`--zfight240-order`): see-through pieces over each other with the same order number. They are drawn by how
## far their middles are, so the upper one can change as the camera moves.
func _report_order(pairs: Dictionary) -> void:
	var rows: Array = []
	var m2 := 0.0
	for k in pairs:
		var e: Dictionary = pairs[k]
		if float(e.get("srt", 0.0)) < 0.1 or (e.nrm as Vector3).y < -0.7: continue
		var ab: PackedStringArray = String(k).split("|")
		var A: Array = srcs[int(ab[0])]; var B: Array = srcs[int(ab[1])]
		m2 += e.srt
		rows.append([e.srt * e.w, e, A, B])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("[zfight240] order: %d pairs, %.1f m2" % [rows.size(), m2])
	for q in rows.slice(0, top_n):
		var e: Dictionary = q[1]
		print("[zfight240] order %.2f at %s gap %.2f mm %.2f m2 prio %d | %s %s | %s %s" % [q[0], (e.at as Vector3).snapped(Vector3.ONE * 0.1), e.gap * 1000.0, e.srt, q[2][4], q[2][0], (q[2][1] as Node).get_path(), q[3][0], (q[3][1] as Node).get_path()])

const PC_GAP := 0.0005
var pc := _a.has("--zfight240-pc")
var pc_seen := {}
func _report_pc(pairs: Dictionary) -> void:
	var rows: Array = []
	var m2 := 0.0
	for k in pairs:
		var e: Dictionary = pairs[k]
		if float(e.get("pc", 0.0)) < 0.004: continue      # g1027: faces turned down are left out one by one in _meet; one of them used to drop the whole pair
		var ab: PackedStringArray = String(k).split("|")
		var A: Array = srcs[int(ab[0])]; var B: Array = srcs[int(ab[1])]
		if _look(A[1]) == _look(B[1]):      # g1027: two houses of one kit share a material, but one's wall is cream and the other's red
			if not inside or float(e.get("paint", 0.0)) < 0.004: continue
			e.pc = e.paint
		m2 += e.pc
		rows.append([e.pc * e.w, e, A, B])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("[zfight240] pc: %d pairs, %.1f m2" % [rows.size(), m2])
	for q in rows.slice(0, top_n):
		var e: Dictionary = q[1]
		print("[zfight240] pc %.2f at %s gap %.2f mm %.3f m2 w %.2f n %s | %s%s %s | %s%s %s" % [q[0], (e.at as Vector3).snapped(Vector3.ONE * 0.1), e.gap * 1000.0, e.pc, e.w,
			(e.nrm as Vector3).snapped(Vector3.ONE * 0.01), q[2][0], " (T)" if q[2][2] else "", (q[2][1] as Node).get_path(), q[3][0], " (T)" if q[3][2] else "", (q[3][1] as Node).get_path()])
		if _a.has("--zfight240-tris"):      # g643: one triangle of each, to find what they belong to in a merged mesh
			for i: int in [e.pi, e.pj]: print("[zfight240]     %s: %s %s %s" % [srcs[tsrc[i]][0].left(60), tv[i * 3].snapped(Vector3.ONE * 0.001), tv[i * 3 + 1].snapped(Vector3.ONE * 0.001), tv[i * 3 + 2].snapped(Vector3.ONE * 0.001)])

## what the piece looks like: same material, or same shader / colour / picture
func _look(g: GeometryInstance3D) -> String:
	var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else (g as MultiMeshInstance3D).multimesh.mesh
	var out := PackedStringArray()
	for i in mesh.get_surface_count():
		var m: Material = g.material_override
		if m == null and g is MeshInstance3D: m = (g as MeshInstance3D).get_surface_override_material(i)
		if m == null: m = mesh.surface_get_material(i)
		out.append(_mat_look(m))
	return "/".join(out)

const SOFT := 0x7ffffffe      # g1027: in tk: a leaf or the like, left out
const CLEAR := -0x80000000      # g1027: in tk: this triangle is see-through (a house with one glass pane is not see-through as a whole)
func _clear(m: Material) -> bool:
	if m is BaseMaterial3D: return (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and _blends((m as ShaderMaterial).shader)

func _mat_look(m: Material) -> String:
	if not m is BaseMaterial3D: return str(m)
	var b := m as BaseMaterial3D
	return "%s %s %s" % [b.albedo_color.to_html(), b.albedo_texture, b.emission.to_html() if b.emission_enabled else ""]

static func _kind(s: String) -> String:
	var r := RegEx.create_from_string("[0-9]+")
	return r.sub(s, "#", true)
