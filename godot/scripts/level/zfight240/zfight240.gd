extends Node
const S335 := preload("res://scripts/level/sort335/sort335.gd")
## zfight240: faces that lie on top of each other shimmer (z-fighting), and stacked see-through decals flip
## their draw order as the camera moves. Found with zfight240_probe.gd (`--zfight240-probe`, GL renderer):
##   - kit pieces flush with each other: curbs and beams overlapping end to end (junkyard, docks, yard, west
##     walkways), building blocks whose tops sit exactly on the plaza deck, the viaduct's arches whose sides lie
##     in the piers' side faces;
##   - floor decals (junkyard grime, arena cracks and rings, gallery and terrace stains) laid over each other at
##     the same height: transparent, so they don't write depth, but the renderer sorts them by distance and the
##     overlap changes colour whenever the order flips.
## Fixes, once the level is up and before the static batcher collects (it waits two frames):
##   FLUSH  every still, opaque, axis-aligned piece (mesh or multimesh instance) is reduced to its box faces;
##          two same-facing faces in one plane (within PLANE_TOL) that overlap by more than MIN_OV m2 make the
##          smaller piece grow GROW m on every side (flat ones step GROW out instead). One wins, no shimmer;
##          a few millimetres don't show. Pieces with children, scripts or bodies are left alone.
##   DECALS every flat, see-through floor/wall piece (PlaneMesh/QuadMesh) gets its own render priority on a copy
##          of its material: in the order they had (look64/68 give wet patches 2-4), then by height, then name,
##          all below 0 so smoke, glass and other see-through things still draw over floor decals.
## No new geometry. `--no-zfight240` leaves it all out; `--zfight240-log` prints what it did.

const O739 := preload("res://scripts/level/o739/o739.gd")   # o739: the engine's own sort
const V499 := preload("res://scripts/level/vfix499/vfix499.gd")   # vfix499: growth levels, decals against solid tops
var _edges := {}             # vfix499: piece index -> {flush neighbour: true}
var _tops: Array = []        # vfix499: solid tops after the growth
const PLANE_TOL := 0.0015
const MIN_OV := 0.02
const GROW := 0.004
const MIN_FACE := 0.02

var _a := OS.get_cmdline_user_args()
var log_on := _a.has("--zfight240-log")
var stats := { pieces = 0, faces = 0, pairs = 0, grown = 0, stepped = 0, decals = 0, ms = 0 }
var _decaled := {}
## the headless (dummy) renderer keeps no multimesh data: every instance reads back as identity
var _headless := DisplayServer.get_name() == "headless"

func _ready() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not is_inside_tree(): return
	var t0 := Time.get_ticks_msec()
	_flush()
	if not V499.ON: _mm_apply()
	await _decals()      # (not sliced: no wait)
	if V499.ON: _mm_apply()
	stats.ms = Time.get_ticks_msec() - t0
	if log_on: print("[zfight240] %s" % stats)
	# decals made a little later (look passes that wait a frame or two) get theirs too
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	await _late()
	if preload("res://scripts/level/mem616/mem616.gd").ON: _tops = []      # mem616: read by the passes above only

func _late() -> void:
	if is_inside_tree():
		var before: int = stats.decals
		if not await _decals(preload("res://scripts/level/load498/load498.gd").ON): return
		if V499.ON: _mm_apply()
		if log_on and stats.decals > before: print("[zfight240] %d late decals" % (stats.decals - before))

# ---------------------------------------------------------------- pieces
## [node, instance index or -1, world AABB]
func _pieces() -> Array:
	var out: Array = []
	var st: Array = [Game.level]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n == null or n == Game.player: continue
		if n is CollisionObject3D and not (n is StaticBody3D): continue
		if n is Node3D and String(n.scene_file_path).get_file().begins_with("cit_"): continue
		if n.is_in_group("bots") or n is Skeleton3D: continue
		for c in n.get_children(): st.append(c)
		if not (n is GeometryInstance3D) or not (n as GeometryInstance3D).is_visible_in_tree(): continue
		var g := n as GeometryInstance3D
		if (g.get_child_count() > 0 and not (V499.ON and V499.carries_body(g))) or g.get_script() != null: continue
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		if g is MeshInstance3D:
			var mi := g as MeshInstance3D
			if mi.mesh == null or mi.skin != null or not _opaque(g, mi.mesh): continue
			if not _aligned(mi.global_transform.basis): continue
			out.append([g, -1, mi.global_transform * mi.mesh.get_aabb()])
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and not _headless:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm.mesh == null or mm.instance_count > 4000 or not _opaque(g, mm.mesh): continue
			var lab := mm.mesh.get_aabb()
			for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
				var xf := g.global_transform * mm.get_instance_transform(i)
				if absf(xf.basis.determinant()) < 1e-9 or not _aligned(xf.basis): continue
				out.append([g, i, xf * lab])
	return out

func _opaque(g: GeometryInstance3D, mesh: Mesh) -> bool:
	if g.material_override != null and not _mat_opaque(g.material_override): return false
	for i in mesh.get_surface_count():
		var m: Material = (g as MeshInstance3D).get_surface_override_material(i) if g is MeshInstance3D else null
		if m == null: m = mesh.surface_get_material(i)
		if g.material_override == null and not _mat_opaque(m): return false
	return true

var _clear := {}             # o739: material instance id -> opaque, for one pass
func _mat_opaque(m: Material) -> bool:
	if not O739.ON or m == null: return _mat_opaque0(m)
	var id := m.get_instance_id()
	if not _clear.has(id): _clear[id] = _mat_opaque0(m)
	return _clear[id]
func _mat_opaque0(m: Material) -> bool:
	if m is BaseMaterial3D: return (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var code := (m as ShaderMaterial).shader.code
		return not (code.contains("ALPHA") and not code.contains("ALPHA_SCISSOR"))
	return true

## every local axis lies along a world axis
static func _aligned(b: Basis) -> bool:
	for c in 3:
		var v := b[c].normalized()
		if maxf(absf(v.x), maxf(absf(v.y), absf(v.z))) < 0.9999: return false
	return true

# ---------------------------------------------------------------- flush faces
func _flush() -> void:
	var t0 := Time.get_ticks_msec()
	var ps := _pieces()
	_clear.clear()
	stats.pieces = ps.size()
	if log_on: print("[zfight240] %d pieces in %d ms" % [ps.size(), Time.get_ticks_msec() - t0])
	var grow := {}     # piece index -> [face axis, side] of the first fight (flat pieces step out that way)
	if O739.ON: _faces739(ps, grow)
	else: _faces(ps, grow)
	if log_on: print("[zfight240] %d faces, pairs done in %d ms (biggest cluster %d)" % [stats.faces, Time.get_ticks_msec() - t0, _bigw])
	var lv := V499.levels(grow, _edges, ps) if V499.ON else {}
	for pi in grow:
		_grow(ps[pi], grow[pi], GROW * int(lv.get(pi, 1)))
	if V499.ON:
		for pi in grow: ps[pi].append(GROW * int(lv[pi]))
		_tops = V499.tops(ps); _edges.clear()

func _faces(ps: Array, grow: Dictionary) -> void:
	# faces: one row per box face: [axis*2+side, plane, piece, u0, u1, v0, v1]
	var rows: Array = []
	for pi in ps.size():
		var ab: AABB = ps[pi][2]
		for ax in 3:
			var u := (ax + 1) % 3; var v := (ax + 2) % 3
			var ar := ab.size[u] * ab.size[v]
			if ar < MIN_FACE: continue
			for side in 2:
				var pl: float = ab.position[ax] + (ab.size[ax] if side == 1 else 0.0)
				rows.append([ax * 2 + side, pl, pi, ab.position[u], ab.end[u], ab.position[v], ab.end[v]])
	stats.faces = rows.size()
	rows.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	# clusters: runs of rows on one facing whose planes chain within PLANE_TOL
	var i := 0
	while i < rows.size():
		var j := i + 1
		while j < rows.size() and rows[j][0] == rows[i][0] and rows[j][1] - rows[j - 1][1] <= PLANE_TOL: j += 1
		if j - i >= 2: _cluster(rows, i, j, ps, grow)
		i = j

## o739: the same clusters in the same order; a full row is only written for a face that has company in its plane
func _faces739(ps: Array, grow: Dictionary) -> void:
	var keys: Array = []
	for pi in ps.size():
		var ab: AABB = ps[pi][2]
		var at := ab.position; var sz := ab.size; var me := Rect2i(pi, 0, 0, 0)
		if sz.y * sz.z >= MIN_FACE: keys.append([0, at.x + 0.0, me]); keys.append([1, at.x + sz.x, me])
		if sz.z * sz.x >= MIN_FACE: keys.append([2, at.y + 0.0, me]); keys.append([3, at.y + sz.y, me])
		if sz.x * sz.y >= MIN_FACE: keys.append([4, at.z + 0.0, me]); keys.append([5, at.z + sz.z, me])
	stats.faces = keys.size()
	O739.faces(keys)
	var i := 0; var n := keys.size()
	while i < n:
		var j := i + 1; var f: int = keys[i][0]; var last: float = keys[i][1]
		while j < n and keys[j][0] == f:
			var pl: float = keys[j][1]
			if pl - last > PLANE_TOL: break
			last = pl; j += 1
		if j - i >= 2:
			var u := (f / 2 + 1) % 3; var v := (f / 2 + 2) % 3; var rows: Array = []
			for k in range(i, j):
				var pi := (keys[k][2] as Rect2i).position.x; var ab: AABB = ps[pi][2]
				rows.append([f, keys[k][1], pi, ab.position[u], ab.end[u], ab.position[v], ab.end[v]])
			_cluster(rows, 0, rows.size(), ps, grow)
		i = j

var _bigw := 0
const CELL := 4.0
## pairs inside one cluster through a CELL m grid: each face joins the cells its rectangle covers (at most
## 24 x 24 of them: a bigger face joins the ones round its middle, which is where a smaller piece on it sits)
func _cluster(rows: Array, i0: int, i1: int, ps: Array, grow: Dictionary) -> void:
	_bigw = maxi(_bigw, i1 - i0)
	var grid := {}
	for k in range(i0, i1):
		var r: Array = rows[k]
		var x0 := int(floor(r[3] / CELL)); var x1 := int(floor(r[4] / CELL))
		var y0 := int(floor(r[5] / CELL)); var y1 := int(floor(r[6] / CELL))
		if x1 - x0 > 23:
			var m := (x0 + x1) / 2; x0 = m - 12; x1 = m + 11
		if y1 - y0 > 23:
			var m := (y0 + y1) / 2; y0 = m - 12; y1 = m + 11
		for cx in range(x0, x1 + 1):
			for cy in range(y0, y1 + 1):
				var ck := Vector2i(cx, cy)
				if grid.has(ck): (grid[ck] as Array).append(k)
				else: grid[ck] = [k]
	var seen := {}
	for ck: Vector2i in grid:
		var cell: Array = grid[ck]
		if cell.size() < 2: continue
		for a in cell.size():
			for b in range(a + 1, cell.size()):
				var o: Array = rows[cell[a]]; var r: Array = rows[cell[b]]
				if o[2] == r[2] or absf(o[1] - r[1]) > PLANE_TOL: continue
				var ou := minf(o[4], r[4]) - maxf(o[3], r[3]); var ov := minf(o[6], r[6]) - maxf(o[5], r[5])
				if ou <= 0.0 or ov <= 0.0 or ou * ov < MIN_OV: continue
				var pk := Vector2i(mini(cell[a], cell[b]), maxi(cell[a], cell[b]))
				if seen.has(pk): continue
				seen[pk] = true
				stats.pairs += 1
				var A: Array = ps[o[2]]; var B: Array = ps[r[2]]
				var small: int = o[2] if (A[2] as AABB).get_volume() + (A[2] as AABB).get_longest_axis_size() * 1e-3 < (B[2] as AABB).get_volume() + (B[2] as AABB).get_longest_axis_size() * 1e-3 else r[2]
				if V499.ON and V499.differ(A[0], B[0]):
					_edge(o[2], r[2]); _edge(r[2], o[2])
				if not grow.has(small): grow[small] = [int(r[0]) / 2, int(r[0]) % 2]

func _edge(a: int, b: int) -> void:
	if not _edges.has(a): _edges[a] = {}
	_edges[a][b] = true

func _grow(p: Array, face: Array, by := GROW) -> void:
	var g: GeometryInstance3D = p[0]
	if g.get_child_count() > 0: V499.grow_mesh(g, by); stats.grown += 1; return
	var ab: AABB = p[2]
	var xf: Transform3D = g.global_transform if int(p[1]) < 0 else g.global_transform * (g as MultiMeshInstance3D).multimesh.get_instance_transform(p[1])
	var c := ab.get_center()
	var f := Vector3.ONE
	var step := Vector3.ZERO
	for ax in 3:
		if ab.size[ax] < 0.02:
			if ax == int(face[0]): step[ax] = by * (1.0 if int(face[1]) == 1 else -1.0)
		else: f[ax] = (ab.size[ax] + by * 2.0) / ab.size[ax]
	var s := Transform3D(Basis.from_scale(f), Vector3.ZERO)
	var nx := Transform3D(Basis(), c + step) * s * Transform3D(Basis(), -c) * xf
	if step != Vector3.ZERO: stats.stepped += 1
	else: stats.grown += 1
	if int(p[1]) < 0: g.global_transform = nx
	elif _W419.ON: _mm_late.append([g, int(p[1]), g.global_transform.affine_inverse() * nx])
	else: (g as MultiMeshInstance3D).multimesh.set_instance_transform(p[1], g.global_transform.affine_inverse() * nx)

## warn419: with physics interpolation on, a multimesh instance moved outside a physics tick is an engine WARNING
## ("MultiMesh interpolation triggered outside physics process"). The few grown multimesh instances are written at the
## next physics tick instead, and their interpolation reset there so they snap (no in-between frame).
const _W419 = preload("res://scripts/level/warn419/warn419.gd")
var _mm_late: Array = []   # [MultiMeshInstance3D, instance, local transform]
func _mm_apply() -> void:
	if _mm_late.is_empty() or not is_inside_tree(): return
	await get_tree().physics_frame
	for e in _mm_late:
		var g = e[0]
		if not is_instance_valid(g) or (g as MultiMeshInstance3D).multimesh == null: continue
		var mm := (g as MultiMeshInstance3D).multimesh
		if e[1] >= mm.instance_count: continue
		mm.set_instance_transform(e[1], e[2])
		mm.reset_instance_physics_interpolation(e[1])
	_mm_late.clear()

# ---------------------------------------------------------------- decals
## sliced (load498, the late look only): the walk goes on over several frames; the priorities are given in one go at its end
func _decals(sliced := false) -> bool:
	const L498 := preload("res://scripts/level/load498/load498.gd")
	var ts := Time.get_ticks_usec()
	var found: Array = []   # [y, name, node]
	var st: Array = [Game.level]
	while not st.is_empty():
		if sliced and L498.due(ts):
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
			ts = Time.get_ticks_usec()
		var sn = st.pop_back()
		if not is_instance_valid(sn): continue
		var n: Node = sn
		for c in n.get_children(): st.append(c)
		if not (n is GeometryInstance3D) or _decaled.has(n.get_instance_id()): continue
		if n is GPUParticles3D or n is CPUParticles3D or n is Label3D or n is Sprite3D: continue
		var g := n as GeometryInstance3D
		var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		if mesh == null or not (mesh is PlaneMesh or mesh is QuadMesh): continue
		var mats := _mats(g, mesh)
		if mats.is_empty(): continue
		var see := true
		var old_pr := 0
		for m in mats:
			if not (m is BaseMaterial3D) or (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED: see = false
			else: old_pr = maxi(old_pr, (m as BaseMaterial3D).render_priority)
		if not see: continue
		if not S335.decal(g, mats): continue      # sort335: free-standing glow cards, billboards: not decals, keep their priority
		found.append([old_pr, (g.global_transform * g.get_aabb()).get_center().y, String(g.name), g])
	if sliced: found = found.filter(func(e): return is_instance_valid(e[3]) and (e[3] as Node).is_inside_tree())
	# order: the priority they were given (look64/68 lift their wet patches with 2-4), then height, then name;
	# all below 0, so smoke, glass and other see-through things still draw over floor decals
	found.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and (a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]))))
	var base := -126 + _decaled.size()
	for k in found.size():
		var g: GeometryInstance3D = found[k][3]
		var pr := mini(-1, base + k)
		var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else (g as MultiMeshInstance3D).multimesh.mesh
		if g.material_override:
			var m := g.material_override.duplicate() as BaseMaterial3D; m.render_priority = pr; g.material_override = m
		elif g is MeshInstance3D:
			for si in mesh.get_surface_count():
				var m0: Material = (g as MeshInstance3D).get_surface_override_material(si)
				if m0 == null: m0 = mesh.surface_get_material(si)
				var m := m0.duplicate() as BaseMaterial3D; m.render_priority = pr
				(g as MeshInstance3D).set_surface_override_material(si, m)
		else:
			var m := mesh.surface_get_material(0).duplicate() as BaseMaterial3D; m.render_priority = pr; g.material_override = m
		if V499.ON: _clear_tops(g, mesh)
		_decaled[g.get_instance_id()] = true
		stats.decals += 1
	return true

## vfix499: floor paint lying exactly in a solid top's plane steps up a few mm
func _clear_tops(g: GeometryInstance3D, mesh: Mesh) -> void:
	var lab := mesh.get_aabb()
	if g is MeshInstance3D:
		var up := V499.lift(_tops, g.global_transform * lab) if _flat(g.global_transform * lab) else 0.0
		if up > 0.0: g.global_position.y += up; stats.lifted = int(stats.get("lifted", 0)) + 1
	elif not _headless:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm.instance_count > 4000: return
		for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
			var xf := g.global_transform * mm.get_instance_transform(i)
			var ab := xf * lab
			var up := V499.lift(_tops, ab) if _flat(ab) else 0.0
			if up <= 0.0: continue
			_mm_late.append([g, i, g.global_transform.affine_inverse() * Transform3D(xf.basis, xf.origin + Vector3(0, up, 0))])
			stats.lifted = int(stats.get("lifted", 0)) + 1

static func _flat(ab: AABB) -> bool:
	return ab.size.y < 0.004 and ab.size.x * ab.size.z > 0.01

func _mats(g: GeometryInstance3D, mesh: Mesh) -> Array:
	if g.material_override: return [g.material_override]
	var out: Array = []
	for i in mesh.get_surface_count():
		var m: Material = (g as MeshInstance3D).get_surface_override_material(i) if g is MeshInstance3D else null
		if m == null: m = mesh.surface_get_material(i)
		if m == null: return []
		out.append(m)
	return out
