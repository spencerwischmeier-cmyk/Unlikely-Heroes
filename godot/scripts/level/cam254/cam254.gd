extends Node
## cam254 (`--no-cam254` = off): small scenery the camera should see past, but whose meshes are merged, so cam92 couldn't
## hide it. cam92 sorts the bodies near the boom into walls and props by size; a prop must also have meshes cam92 can
## find (its own, or its parent's / a few siblings'), or it is treated as a wall and the lens hugs it. open237 and arrive248
## found the lens 0.17-0.24 m from Vesk where those meshes are batched: the plaza's west arch pillars (level pieces, merged
## by the static batcher, systems/zzz_batcher.gd) and the Market Terrace stalls (MarketBuildUp, merged per material by the
## market look itself). Here, while the level is built (a late area file, before the static batcher runs):
##  - PIECE  a prop-sized body whose own drawing is one or a few loose meshes standing in its box: the meshes are moved
##           under the body (same place) and kept out of the static batcher, so cam92 finds and hides them like any prop.
##  - SPLIT  a prop-sized body drawn inside a bigger merged mesh: the triangles lying wholly inside its box are taken out
##           of that mesh into a mesh of their own under the body (same material, same shadow and distance settings).
##  - MULTI  a prop-sized body drawn by instances of a still multimesh (the market's stalls and goods, the terrace kit): the
##           body gets an empty-mesh handle (open237's look68 trick) that cam92 finds and hides; while it is hidden the
##           instances in its box are shrunk to nothing, and put back after (never while Vesk stands on the body).
## A body counts as prop-sized by cam92's own rules (stall / crate stack <= 3.4 m wide and 4 m high; cam98 poles <= 1.3 m
## wide and 14 m high); low ones (under 1.3 m: kerbs, rims, steps Vesk stands on) are left alone, and cam92's hide never
## takes a piece Vesk is standing on (`_process` here puts it back). PC and web only (phones batch harder).
## Flags: --no-cam254, --cam254-log (what it did), --cam254-scan (prints every candidate and why, then quits).
const P501 := preload("res://scripts/level/perf501/perf501.gd")
const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
const Device := preload("res://scripts/device.gd")
const C92 := preload("res://scripts/level/cam92/cam92.gd")
const S495 := preload("res://scripts/level/stuck495/stuck495.gd")   # stuck495: split-out triangles were lost
const O735 := preload("res://scripts/level/o735/o735.gd")
const F1037 := preload("res://scripts/level/f1037/f1037.gd")
const MAX_SPLIT_TRIS := 4000        # a body whose box takes more than this from one merged mesh is left alone (not a prop)

static var _dummy := DisplayServer.get_name() == "headless"
static var log_on := OS.get_cmdline_user_args().has("--cam254-log")
var bodies: Array = []              # { b: StaticBody3D, box: AABB, ms: [MeshInstance3D] }
var handles: Array = []             # { h: MeshInstance3D (cam92 hides it), box: AABB, inst: [[MultiMesh, i, Transform3D]], hid: bool }
var stats := {cands = 0, piece = 0, split = 0, multi = 0, none = 0, tris = 0, inst = 0}

static func _log(s: String) -> void:
	if log_on or OS.get_cmdline_user_args().has("--cam254-scan"): print("[cam254] " + s)

## the body's world box from its shapes, or an empty AABB when it is not a plain static prop
static func _box(b: StaticBody3D) -> AABB:
	var box := AABB(); var first := true; var n := 0
	if not b.is_inside_tree(): return AABB()   # flake265: taken out of the tree between two slices of the pass
	for c in b.get_children():
		if not (c is CollisionShape3D) or (c as CollisionShape3D).shape == null or (c as CollisionShape3D).disabled: continue
		n += 1
		var sh: Shape3D = (c as CollisionShape3D).shape
		var he := Vector3.ZERO
		if sh is BoxShape3D: he = (sh as BoxShape3D).size * 0.5
		elif sh is CylinderShape3D: he = Vector3((sh as CylinderShape3D).radius, (sh as CylinderShape3D).height * 0.5, (sh as CylinderShape3D).radius)
		elif sh is SphereShape3D: he = Vector3.ONE * (sh as SphereShape3D).radius
		elif sh is CapsuleShape3D: he = Vector3((sh as CapsuleShape3D).radius, (sh as CapsuleShape3D).height * 0.5, (sh as CapsuleShape3D).radius)
		else: return AABB()
		var bb: AABB = (c as Node3D).global_transform * AABB(-he, he * 2.0)
		box = bb if first else box.merge(bb); first = false
	if n == 0 or n > 6: return AABB()
	return box

## cam92's prop rule (by size), minus the low ones
static func _prop_sized(b: StaticBody3D, s: Vector3) -> bool:
	if s.y < 1.3: return false
	var horiz := maxf(s.x, s.z)
	if C92.on98():
		if horiz <= 1.3 and s.y <= 14.0: return true
		if C92._named(b) and horiz <= 5.5 and s.y <= 14.0: return true
	if horiz <= 3.4 and s.y <= 4.0: return true
	if s.x <= 0.6 and s.z <= 0.6 and s.y <= 9.0: return true
	return false

## cam92 already finds meshes for it (its own, its parent's, or a few siblings')
static func _has_meshes(b: StaticBody3D) -> bool:
	for m in b.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null: return true
	var p := b.get_parent()
	if p is GeometryInstance3D and not preload("res://scripts/level/cam293/cam293.gd").empty_parent(p): return true     # cam293: a merged-away parent draws nothing
	if p is Node3D and p.get_child_count() <= 12:
		for ch in p.get_children():
			if ch == b: continue
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null and (ch as Node3D).global_position.distance_to(b.global_position) <= 4.0: return true
	return false

## Time-sliced from a frame after the build (the deferred builders have run), a few ms a frame behind the title, so the
## load to the title and to control takes no longer; the static batcher (which merges after control) waits for `done`
## and leaves the pieces handled here out (systems/zzz_batcher.gd, two lines).
const BUDGET_US := 4000
var done := false
var _fs := 0
func prepare_later(L: Node3D) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_fs = Time.get_ticks_usec()
	if is_inside_tree(): await prepare(L)
	done = true

func _over() -> bool:
	return Time.get_ticks_usec() - _fs > BUDGET_US

## the next slice; false (and the pass stops) once the node has left the tree (flake265: a reload or the level
## freed mid-pass made every later slice resume with no tree)
var _dead := false
var _nf := 0
func _next() -> bool:
	if _dead or not await preload("res://scripts/level/o870/o870.gd").frame(self): _dead = true; return false
	_fs = Time.get_ticks_usec(); _nf += 1
	return true

const CELL := 8.0

static func _cells(b: AABB) -> Array:
	var out: Array = []
	for x in range(floori(b.position.x / CELL), floori(b.end.x / CELL) + 1):
		for z in range(floori(b.position.z / CELL), floori(b.end.z / CELL) + 1): out.append(Vector2i(x, z))
	return out

func prepare(L: Node3D) -> void:
	F1037.begin()
	var t0 := Time.get_ticks_usec()
	_log("prepare at frame %d" % Engine.get_process_frames())
	var scan := OS.get_cmdline_user_args().has("--cam254-scan")
	# 1. the prop-sized bodies cam92 has no meshes for, and an 8 m grid of where they are
	var cands: Array = []        # { b, box, g, pieces, big }
	var cg := {}
	var t_busy := 0; var fs0 := 0
	var all_b := L.find_children("*", "StaticBody3D", true, false)
	for n in all_b:
		if _over() and not await _next(): return
		if not is_instance_valid(n): continue
		var b := n as StaticBody3D
		if b.get_script() != null or not (b.collision_layer & 1): continue
		var box := _box(b)
		if box.size == Vector3.ZERO or not _prop_sized(b, box.size) or _has_meshes(b): continue
		# (the drawing overhangs the collider a little: awnings, caps, a lamp head; the floor under it is never wholly inside)
		var g := AABB(box.position - Vector3(0.45, 0.03, 0.45), box.size + Vector3(0.9, 1.3, 0.9))
		var k := cands.size()
		cands.append({b = b, box = box, g = g, pieces = [], big = []})
		for c in _cells(g):
			if not cg.has(c): cg[c] = []
			(cg[c] as Array).append(k)
	stats.cands = cands.size()
	var t1 := Time.get_ticks_usec()
	# 2. every loose mesh near one of them (not under a body or a scripted mover; the merged look batches included)
	var script_up := {}          # node id -> an ancestor below the level has a script
	if _over() and not await _next(): return
	var all_m := L.find_children("*", "MeshInstance3D", true, false)
	for m in all_m:
		if _over() and not await _next(): return
		if not is_instance_valid(m): continue
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.get_script() != null or mi.skin != null: continue
		var par := mi.get_parent()
		if par is CollisionObject3D or mi.is_in_group("sign"): continue
		var mb: AABB = mi.global_transform * mi.get_aabb()
		var hit: Array = []
		var cl := _cells(mb)
		if cl.size() > 300:
			for k in cands.size(): if (cands[k].g as AABB).intersects(mb): hit.append(k)
		else:
			for c in cl:
				for k in cg.get(c, []): if not hit.has(k) and (cands[k].g as AABB).intersects(mb): hit.append(k)
		if hit.is_empty(): continue
		if _scripted(par, L, script_up): continue
		if preload("res://scripts/level/misc493/wash493.gd").is_find(par, L): continue   # wash493: a washer's / page's own ring stays with it
		for k in hit:
			var e: Dictionary = cands[k]
			if (e.g as AABB).grow(0.1).encloses(mb): (e.pieces as Array).append(mi); break     # (one body each: two boxes can hold the same piece)
			elif mb.get_volume() > (e.box as AABB).get_volume() * 2.0: (e.big as Array).append(mi)
	var t2 := Time.get_ticks_usec()
	# 3. loose pieces go under their bodies, out of the static batcher's reach
	var per_mesh := {}           # merged mesh -> [candidate index] (split in one pass per mesh)
	for k in cands.size():
		if _over() and not await _next(): return
		var e: Dictionary = cands[k]
		e.ms = []
		e.b = S495.body_of(e.b)     # stuck495: walk154 swaps a crate pile's box for a stepped body meanwhile (its drawing went with the box)
		if not is_instance_valid(e.b): e.pieces = []; e.big = []; continue
		if not (e.pieces as Array).is_empty():
			stats.piece += 1
			if scan: continue
			for mi in e.pieces:
				if not is_instance_valid(mi): continue
				var xf := (mi as Node3D).global_transform
				F1037.took(mi)     # f1037: so that a door or a lock can have its piece back
				(mi as Node).get_parent().remove_child(mi); (e.b as Node).add_child(mi); (mi as Node3D).global_transform = xf
				(mi as Node).set_meta("cam254", true)     # (zzz_batcher leaves anything with a note on it as it is)
				(e.ms as Array).append(mi)
		else:
			for mi in e.big:
				if not per_mesh.has(mi): per_mesh[mi] = []
				(per_mesh[mi] as Array).append(k)
	var t3 := Time.get_ticks_usec()
	# 4. the pieces inside merged meshes: their triangles out into meshes of their own
	for mi in per_mesh:
		if _over() and not await _next(): return
		if is_instance_valid(mi) and not (mi as Node).has_meta("cam254"): await _split_many(mi as MeshInstance3D, per_mesh[mi], cands, scan)
		if _dead: return
	var t4 := Time.get_ticks_usec()
	# 5. the rest: multimesh instances standing in their boxes
	var left: Array = []
	var lg := {}
	for k in cands.size():
		var e: Dictionary = cands[k]
		if (e.ms as Array).is_empty() and (e.pieces as Array).is_empty() and int(e.get("tris", 0)) == 0:
			left.append(k)
			for c in _cells(e.g): lg[c] = true
	if _over() and not await _next(): return
	var grid: Dictionary = await _mm_grid(L, lg, script_up)
	if _dead: return
	var empty := ArrayMesh.new()
	for k in left:
		if _over() and not await _next(): return
		var e: Dictionary = cands[k]
		e.b = S495.body_of(e.b)
		if not is_instance_valid(e.b): continue
		var inst := _mm_in(grid, e.g)
		if inst.is_empty(): stats.none += 1; continue
		stats.multi += 1; stats.inst += inst.size()
		if scan: continue
		var h := MeshInstance3D.new(); h.mesh = empty; h.name = "Cam254Handle"
		(e.b as Node).add_child(h)
		handles.append({h = h, box = e.box, inst = inst, hid = false})
	for e in cands:
		if not is_instance_valid(e.b): continue
		if int(e.get("tris", 0)) > 0: stats.split += 1; stats.tris += int(e.tris)
		if not (e.ms as Array).is_empty(): bodies.append({b = e.b, box = e.box, ms = e.ms})
		if scan and log_on: _log("cand %s size %s at %s: %d pieces, %d merged meshes, %d tris" % [(e.b as Node).get_path(), (e.box as AABB).size.snapped(Vector3.ONE * 0.1), (e.box as AABB).get_center().snapped(Vector3.ONE * 0.1), (e.pieces as Array).size(), (e.big as Array).size(), int(e.get("tris", 0))])
	var t5 := Time.get_ticks_usec()
	if scan: get_tree().quit.call_deferred()
	_log("over %d frames (%d ms a frame at most), wall %d ms: bodies %d, meshes %d, pieces %d, splits %d, multimesh %d" % [_nf + 1, BUDGET_US / 1000, (t5 - t0) / 1000, (t1 - t0) / 1000, (t2 - t1) / 1000, (t3 - t2) / 1000, (t4 - t3) / 1000, (t5 - t4) / 1000])
	_log("%d prop-sized bodies cam92 had no meshes for: %d drawn by loose pieces (moved under them), %d split out of merged meshes (%d triangles), %d drawn by multimesh instances (%d, handles), %d left (nothing found in their box), %d ms" % [stats.cands, stats.piece, stats.split, stats.tris, stats.multi, stats.inst, stats.none, (t5 - t0) / 1000])

static func _scripted(n: Node, L: Node, memo: Dictionary) -> bool:
	if n == null or n == L: return false
	var id := n.get_instance_id()
	if memo.has(id): return memo[id]
	var r: bool = n.get_script() != null or _scripted(n.get_parent(), L, memo)
	memo[id] = r
	return r

## the triangles of `mi` lying wholly inside one of the candidates' boxes become a mesh of their own under that body
## (one pass over the merged mesh for all of them; a box that would take more than MAX_SPLIT_TRIS keeps nothing)
func _split_many(mi: MeshInstance3D, ks: Array, cands: Array, dry: bool) -> void:
	var am := mi.mesh as ArrayMesh
	if am == null: return
	var xf := mi.global_transform
	var inv := xf.affine_inverse()
	var lgs: Array = []          # each box in the mesh's own space (holds it), and in world space
	var u := AABB()
	for n in ks.size():
		var lb: AABB = inv * (cands[ks[n]].g as AABB)
		lgs.append(lb); u = lb if n == 0 else u.merge(lb)
	var nsurf := am.get_surface_count()
	var plans: Array = []        # per surface: null, or [arrays, owner per triangle (-1 none), counts]
	var tot := PackedInt32Array(); tot.resize(ks.size())
	for sidx in nsurf:
		if am.surface_get_primitive_type(sidx) != Mesh.PRIMITIVE_TRIANGLES: plans.append(null); continue
		var arr := am.surface_get_arrays(sidx)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n_tri := (idx.size() if idx.size() > 0 else v.size()) / 3
		var own := PackedInt32Array(); own.resize(n_tri); own.fill(-1)
		var any := false
		for t in n_tri:
			if (t & 1023) == 0 and _over() and not await _next(): return
			var a0 := idx[t * 3] if idx.size() > 0 else t * 3
			var p0: Vector3 = v[a0]
			if not u.has_point(p0): continue
			var p1: Vector3 = v[idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1]
			var p2: Vector3 = v[idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2]
			for n in ks.size():
				var lb: AABB = lgs[n]
				if not (lb.has_point(p0) and lb.has_point(p1) and lb.has_point(p2)): continue
				var g: AABB = cands[ks[n]].g
				if g.has_point(xf * p0) and g.has_point(xf * p1) and g.has_point(xf * p2):
					own[t] = n; tot[n] += 1; any = true
				break
		plans.append([arr, own] if any else null)
	# a box that takes too much (it is not a prop's drawing) or the whole surface keeps nothing
	for n in ks.size():
		if tot[n] > (MAX_SPLIT_TRIS * 4 if mi.has_meta(&"tall532") else MAX_SPLIT_TRIS): tot[n] = -1     # tall532: a riveted water tower is still a prop
	var take := false
	for n in ks.size(): if tot[n] > 0: take = true; cands[ks[n]].tris = int(cands[ks[n]].get("tris", 0)) + tot[n]
	if not take or dry: return
	var outs: Array = []
	for n in ks.size(): outs.append(ArrayMesh.new() if tot[n] > 0 else null)
	var rest := ArrayMesh.new()
	for sidx in nsurf:
		var mat := am.surface_get_material(sidx)
		var ov := mi.get_surface_override_material(sidx)
		var plan = plans[sidx]
		var fl := _fmt_flags(am.surface_get_format(sidx))   # flake265: keep the custom channel formats (kitbash floats)
		var arr0: Array = plan[0] if plan != null else am.surface_get_arrays(sidx)
		if plan == null:
			rest.add_surface_from_arrays(am.surface_get_primitive_type(sidx), arr0, [], {}, fl); rest.surface_set_material(rest.get_surface_count() - 1, mat)
			if ov: mi.set_surface_override_material(rest.get_surface_count() - 1, ov)
			continue
		var own: PackedInt32Array = plan[1]
		var idx: PackedInt32Array = arr0[Mesh.ARRAY_INDEX] if arr0[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var ib := PackedInt32Array()
		var ia: Array = []
		for n in ks.size(): ia.append(PackedInt32Array())
		for t in own.size():
			if (t & 2047) == 0 and _over() and not await _next(): return
			var o := own[t]
			if o >= 0 and tot[o] <= 0: o = -1
			for kk in 3:
				var vi := idx[t * 3 + kk] if idx.size() > 0 else t * 3 + kk
				if o < 0: ib.append(vi)
				elif S495.ON: ia[o].append(vi)   # stuck495: `(ia[o] as PackedInt32Array).append()` fills a copy, so every split-out triangle was lost (solid props nobody could see)
		if not ib.is_empty():
			var a_out := arr0.duplicate(); a_out[Mesh.ARRAY_INDEX] = ib
			rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a_out, [], {}, fl); rest.surface_set_material(rest.get_surface_count() - 1, mat)
			if ov: mi.set_surface_override_material(rest.get_surface_count() - 1, ov)
		for n in ks.size():
			if (ia[n] as PackedInt32Array).is_empty(): continue
			var a_in: Array = O735.part(arr0, ia[n])     # o735: only the corners it uses, not the whole merged mesh's
			var om: ArrayMesh = outs[n]
			om.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a_in, [], {}, fl); om.surface_set_material(om.get_surface_count() - 1, ov if ov else mat)
	if not is_instance_valid(mi): return
	mi.mesh = rest
	# o735: drawn by distance as before (that is measured from the middle of the box, so it stays the merged mesh's)
	if O735.ON and mi.visibility_range_end > 0.0:
		for o in outs: if o != null: (o as ArrayMesh).custom_aabb = am.get_aabb()
	for n in ks.size():
		var e: Dictionary = cands[ks[n]]
		e.b = S495.body_of(e.b)
		if outs[n] == null or (not S495.ON and not is_instance_valid(e.b)): continue
		var nm := MeshInstance3D.new(); nm.name = "Cam254Piece"; nm.mesh = outs[n]
		nm.material_override = mi.material_override; nm.cast_shadow = mi.cast_shadow; nm.layers = mi.layers
		nm.visibility_range_end = mi.visibility_range_end; nm.visibility_range_end_margin = mi.visibility_range_end_margin
		nm.visibility_range_fade_mode = mi.visibility_range_fade_mode; nm.gi_mode = mi.gi_mode
		nm.set_meta("cam254", true)
		(e.b as Node if is_instance_valid(e.b) else mi.get_parent()).add_child(nm); nm.global_transform = xf     # (stuck495: its body is gone: it stays drawn)
		(e.ms as Array).append(nm)

## the custom channel formats of a surface (add_surface_from_arrays reads CUSTOM0-3 as RGBA8 bytes without them)
static func _fmt_flags(f: int) -> int:
	var m := 0
	for i in 4: m |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM_BASE + i * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	return f & m

# ---------------------------------------------------------------- multimesh instances
## every still multimesh instance in the level by 4 m cell: [mm, i, xf, world box]
func _mm_grid(L: Node3D, near: Dictionary, _memo: Dictionary) -> Dictionary:
	var grid := {}
	if near.is_empty(): return grid
	for n in preload("res://scripts/level/o984/o984.gd").each(L, "MultiMeshInstance3D"):
		if _over() and not await _next(): return {}
		if not is_instance_valid(n): continue
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or not mmi.visible or mmi.get_script() != null: continue
		if mm.transform_format != MultiMesh.TRANSFORM_3D: continue
		var a: Node = mmi.get_parent(); var scripted := false
		while a != null and a != L:
			if a.get_script() != null and not String(a.get_script().resource_path).contains("look"): scripted = true; break
			a = a.get_parent()
		if scripted: continue
		# the instance transforms: the renderer's own copy where it keeps one (a later pass may have moved, re-ordered or
		# re-split instances since the builder's note); the builder's note only under the dummy renderer (headless runs)
		var xs = null
		if DisplayServer.get_name() == "headless":
			xs = mmi.get_meta("xforms") if mmi.has_meta("xforms") else (mmi.get_meta("xfs") if mmi.has_meta("xfs") else null)
			if not (xs is Array) or (xs as Array).size() != mm.instance_count: continue
		var ma: AABB = mm.mesh.get_aabb()
		var gx := mmi.global_transform
		var cnt: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in cnt:
			if (i & 511) == 0 and _over() and not await _next(): return {}
			var xf: Transform3D = (xs[i] if xs is Array and i < (xs as Array).size() else mm.get_instance_transform(i))
			var o: Vector3 = gx * xf.origin
			if not near.has(Vector2i(floori(o.x / CELL), floori(o.z / CELL))): continue     # (far from every box left: skip the box maths)
			if xf.basis.determinant() == 0.0: continue
			var wb: AABB = gx * xf * ma
			var c := wb.get_center()
			var k := Vector2i(floori(c.x / 4.0), floori(c.z / 4.0))
			if not grid.has(k): grid[k] = []
			(grid[k] as Array).append([mm, i, xf, wb])
	return grid

## the instances standing in `g` (centre inside, not much bigger than it)
func _mm_in(grid: Dictionary, g: AABB) -> Array:
	var out: Array = []
	var gg := g.grow(0.6)
	for x in range(floori(g.position.x / 4.0), floori(g.end.x / 4.0) + 1):
		for z in range(floori(g.position.z / 4.0), floori(g.end.z / 4.0) + 1):
			var cell: Array = grid.get(Vector2i(x, z), [])
			for j in range(cell.size() - 1, -1, -1):
				var e: Array = cell[j]
				var wb: AABB = e[3]
				if g.has_point(wb.get_center()) and gg.encloses(wb): out.append([e[0], e[1], e[2]]); cell.remove_at(j)     # (one body each)
	return out

## perf501: the handles whose copies may have to change: shown or hidden since the last frame, hidden near Vesk (he may step
## on or off them), and a few of the rest in turn
var _dirty := {}               # index in handles
var _hn := 0
var _hr := 0
var _under: Array = []; var _bn := -1; var _bat := Vector3.ZERO
func _look_at(pl: Node3D) -> Array:
	while _hn < handles.size():
		var h = handles[_hn].h
		if is_instance_valid(h): (h as Node3D).visibility_changed.connect(_touched.bind(_hn))
		_dirty[_hn] = true; _hn += 1
	var n := handles.size()
	for k in mini(8, n): _hr = (_hr + 1) % n; _dirty[_hr] = true
	var out: Array = []
	for i in _dirty.keys():
		var e: Dictionary = handles[i]
		out.append(e)
		# one that is hidden stays on the list: standing on it or not decides it each frame
		if not is_instance_valid(e.h) or (e.h as Node3D).visible: _dirty.erase(i)
	if P501.CHECK:
		for i in n:
			var e: Dictionary = handles[i]
			if is_instance_valid(e.h):
				var want: bool = not (e.h as Node3D).visible
				if want and pl and _stood_on(e.box, pl.global_position): want = false
				if want != e.hid: P501.count("handles", out.any(func(o): return is_same(o, e)))
	return out

func _touched(i: int) -> void: _dirty[i] = true

func _mirror(pl: Node3D) -> void:
	for e in (_look_at(pl) if P501.ON else handles):
		if not is_instance_valid(e.h): continue      # (use371: liberation's tidy-up frees some handles; was ~60 errors a second at the freed docks)
		var want: bool = not (e.h as Node3D).visible
		if want and pl and _stood_on(e.box, pl.global_position): want = false
		if want == e.hid: continue
		e.hid = want
		for it in e.inst:
			var mm := it[0] as MultiMesh
			if want and not _dummy: it[2] = mm.get_instance_transform(it[1])     # (as it is now: put back exactly that)
			D506.put(mm, it[1], Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), (it[2] as Transform3D).origin) if want else it[2])

static func _stood_on(b: AABB, f: Vector3) -> bool:
	return f.y > b.end.y - 0.3 and f.y < b.end.y + 0.6 and f.x > b.position.x - 0.4 and f.x < b.end.x + 0.4 and f.z > b.position.z - 0.4 and f.z < b.end.z + 0.4

# ---------------------------------------------------------------- never hide what Vesk stands on
func _ready() -> void:
	process_priority = 100     # (after the player and its camera have moved and faded this frame)

var _t := 0.0
func _process(dt: float) -> void:
	_t += dt
	if done: F1037.watch()
	if log_on and _t - dt < 8.0 and _t >= 8.0: _check()
	var pl := Game.player
	if not handles.is_empty(): _mirror(pl)
	if pl == null or bodies.is_empty(): return
	var f: Vector3 = pl.global_position
	if P501.ON and (_bn != bodies.size() or f.distance_squared_to(_bat) > 4.0):       # perf501: the ones he could step onto before the next look round
		_bn = bodies.size(); _bat = f
		_under = bodies.filter(func(e): return (e.box as AABB).grow(3.5).has_point(f))
	if P501.CHECK:
		for e in bodies: if _stood_on(e.box, f): P501.count("stood", _under.any(func(o): return is_same(o, e)))
	for e in (_under if P501.ON else bodies):
		if not _stood_on(e.box, f): continue
		for m in e.ms: if is_instance_valid(m) and not (m as Node3D).visible: (m as Node3D).visible = true

## (log) the pieces are still there after the static batcher has run
func _check() -> void:
	var ok := 0; var gone := 0
	for e in bodies:
		for m in e.ms:
			if is_instance_valid(m) and is_instance_valid(e.b) and (m as Node).is_inside_tree() and (m as MeshInstance3D).mesh != null and (m as Node).get_parent() == e.b: ok += 1
			else:
				gone += 1
				if gone <= 6: _log("  gone: under %s at %s (%s)" % [e.b.name if is_instance_valid(e.b) else "(freed body)", (e.box as AABB).get_center().snapped(Vector3.ONE * 0.1), "freed" if not is_instance_valid(m) else ("no mesh" if (m as MeshInstance3D).mesh == null else "moved to " + str((m as Node).get_parent().get_path()) if (m as Node).get_parent() else "out of tree")])
	_log("after the batcher: %d meshes in place under their bodies, %d gone" % [ok, gone])
	# what cam92 now makes of them (it found no meshes for any of these before: all walls)
	var c92 = Game.cam.get("_c92") if Game.cam else null
	if c92 == null: return
	var props := 0; var walls := 0
	for e in bodies + handles:
		var bo = e.b if e.has("b") else e.h
		if not is_instance_valid(bo): continue
		var b: Node = bo if e.has("b") else (bo as Node).get_parent()
		if b == null: continue
		c92._budget = 999
		if c92.is_prop((b as CollisionObject3D).get_rid(), b): props += 1
		else: walls += 1
	_log("cam92 now counts %d of them as props (hidden when in the way), %d as walls" % [props, walls])

func _exit_tree() -> void:
	for e in handles:     # (instances back as they were)
		if e.hid:
			for it in e.inst: D506.put(it[0], it[1], it[2])
