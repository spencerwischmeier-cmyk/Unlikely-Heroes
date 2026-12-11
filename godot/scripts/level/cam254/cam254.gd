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
const Device := preload("res://scripts/device.gd")
const C92 := preload("res://scripts/level/cam92/cam92.gd")
const MAX_SPLIT_TRIS := 4000        # a body whose box takes more than this from one merged mesh is left alone (not a prop)

static var log_on := OS.get_cmdline_user_args().has("--cam254-log")
var bodies: Array = []              # { b: StaticBody3D, box: AABB, ms: [MeshInstance3D] }
var handles: Array = []             # { h: MeshInstance3D (cam92 hides it), box: AABB, inst: [[MultiMesh, i, Transform3D]], hid: bool }
var stats := {cands = 0, piece = 0, split = 0, multi = 0, none = 0, tris = 0, inst = 0}

static func _log(s: String) -> void:
	if log_on or OS.get_cmdline_user_args().has("--cam254-scan"): print("[cam254] " + s)

## the body's world box from its shapes, or an empty AABB when it is not a plain static prop
static func _box(b: StaticBody3D) -> AABB:
	var box := AABB(); var first := true; var n := 0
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
	if p is GeometryInstance3D: return true
	if p is Node3D and p.get_child_count() <= 12:
		for ch in p.get_children():
			if ch == b: continue
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null and (ch as Node3D).global_position.distance_to(b.global_position) <= 4.0: return true
	return false

## one frame on (the deferred builders have run), before the static batcher gathers its pieces (two frames on)
func prepare_later(L: Node3D) -> void:
	await get_tree().process_frame
	if is_inside_tree(): prepare(L)

func prepare(L: Node3D) -> void:
	var t0 := Time.get_ticks_msec()
	_log("prepare at frame %d" % Engine.get_process_frames())
	var scan := OS.get_cmdline_user_args().has("--cam254-scan")
	# every loose mesh in the level, once (not under a body or a scripted mover; the merged look batches included)
	var meshes: Array = []
	for m in L.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.get_script() != null or mi.skin != null: continue
		if mi.get_parent() is CollisionObject3D or mi.is_in_group("sign"): continue
		var a: Node = mi.get_parent(); var scripted := false
		while a != null and a != L:
			if a.get_script() != null: scripted = true; break
			a = a.get_parent()
		if scripted: continue
		meshes.append([mi, mi.global_transform * mi.get_aabb()])
	var grid := _mm_grid(L)
	var empty := ArrayMesh.new()
	for n in L.find_children("*", "StaticBody3D", true, false):
		var b := n as StaticBody3D
		if b.get_script() != null or not (b.collision_layer & 1): continue
		var box := _box(b)
		if box.size == Vector3.ZERO or not _prop_sized(b, box.size) or _has_meshes(b): continue
		stats.cands += 1
		# (the drawing overhangs the collider a little: awnings, caps, a lamp head; the floor under it is never wholly inside)
		var g := AABB(box.position - Vector3(0.45, 0.03, 0.45), box.size + Vector3(0.9, 1.3, 0.9))
		var pieces: Array = []; var big: Array = []
		for e in meshes:
			var mb: AABB = e[1]
			if not mb.intersects(g) or (e[0] as Node).has_meta("cam254"): continue     # (one body each: two boxes can hold the same piece)
			if g.grow(0.1).encloses(mb): pieces.append(e[0])
			elif mb.get_volume() > box.get_volume() * 2.0: big.append(e[0])
		var ms: Array = []
		for mi in pieces:
			if scan: continue
			var xf := (mi as Node3D).global_transform
			(mi as Node).get_parent().remove_child(mi); b.add_child(mi); (mi as Node3D).global_transform = xf
			(mi as Node).set_meta("cam254", true)     # (zzz_batcher leaves anything with a note on it as it is)
			ms.append(mi)
		var tris := 0
		if pieces.is_empty():
			for mi in big:
				var r := _split(mi as MeshInstance3D, g, b, scan)
				tris += r[0]
				if r[1] != null: ms.append(r[1])
		var inst: Array = []
		if pieces.is_empty() and tris == 0: inst = _mm_in(grid, g)
		if not inst.is_empty() and not scan:
			var h := MeshInstance3D.new(); h.mesh = empty; h.name = "Cam254Handle"
			b.add_child(h)
			handles.append({h = h, box = box, inst = inst, hid = false})
		if not pieces.is_empty(): stats.piece += 1
		elif tris > 0: stats.split += 1; stats.tris += tris
		elif not inst.is_empty(): stats.multi += 1; stats.inst += inst.size()
		else: stats.none += 1
		if scan and (tris > 0 or not pieces.is_empty() or not inst.is_empty() or log_on): _log("cand %s size %s at %s: %d pieces, %d merged meshes, %d tris inside, %d instances" % [b.get_path(), box.size.snapped(Vector3.ONE * 0.1), box.get_center().snapped(Vector3.ONE * 0.1), pieces.size(), big.size(), tris, inst.size()])
		if not ms.is_empty(): bodies.append({b = b, box = box, ms = ms})
	if scan: get_tree().quit.call_deferred()
	_log("%d prop-sized bodies cam92 had no meshes for: %d drawn by loose pieces (moved under them), %d split out of merged meshes (%d triangles), %d drawn by multimesh instances (%d, handles), %d left (nothing found in their box), %d ms" % [stats.cands, stats.piece, stats.split, stats.tris, stats.multi, stats.inst, stats.none, Time.get_ticks_msec() - t0])

## the triangles of `mi` lying wholly inside `g` become a mesh of their own under `b`; returns [triangles, the new mesh]
func _split(mi: MeshInstance3D, g: AABB, b: StaticBody3D, dry: bool) -> Array:
	var am := mi.mesh as ArrayMesh
	if am == null: return [0, null]
	var to_local := mi.global_transform.affine_inverse()
	var lg := to_local * g      # (the box in the mesh's own space: an AABB that holds it; checked again in world space below)
	var xf := mi.global_transform
	var out := ArrayMesh.new()
	var keep_surfs: Array = []
	var total := 0
	for s in am.get_surface_count():
		if am.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: keep_surfs.append(null); continue
		var arr := am.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n_tri := (idx.size() if idx.size() > 0 else v.size()) / 3
		var inside := PackedByteArray(); inside.resize(n_tri)
		var cnt := 0
		for t in n_tri:
			var ok := true
			for k in 3:
				var vi := idx[t * 3 + k] if idx.size() > 0 else t * 3 + k
				var p: Vector3 = v[vi]
				if not lg.has_point(p) or not g.has_point(xf * p): ok = false; break
			if ok: inside[t] = 1; cnt += 1
		if cnt == 0 or cnt == n_tri: keep_surfs.append(null); continue     # (none of it, or the whole surface: not a merged mesh's piece)
		keep_surfs.append([arr, inside, cnt])
		total += cnt
	if total == 0 or total > MAX_SPLIT_TRIS or dry: return [total if total <= MAX_SPLIT_TRIS else 0, null]
	# rebuild: the inside triangles into `out`, the rest back into a copy of the merged mesh
	var rest := ArrayMesh.new()
	for s in am.get_surface_count():
		var arr0 := am.surface_get_arrays(s)
		var mat := am.surface_get_material(s)
		var ov := mi.get_surface_override_material(s)
		var e = keep_surfs[s]
		if e == null:
			rest.add_surface_from_arrays(am.surface_get_primitive_type(s), arr0); rest.surface_set_material(rest.get_surface_count() - 1, mat)
			if ov: mi.set_surface_override_material(rest.get_surface_count() - 1, ov)
			continue
		var a: Array = e[0]; var inside: PackedByteArray = e[1]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n_tri := inside.size()
		var ia := PackedInt32Array(); var ib := PackedInt32Array()
		for t in n_tri:
			for k in 3:
				var vi := idx[t * 3 + k] if idx.size() > 0 else t * 3 + k
				if inside[t] == 1: ia.append(vi)
				else: ib.append(vi)
		var a_in := a.duplicate(); a_in[Mesh.ARRAY_INDEX] = ia
		var a_out := a.duplicate(); a_out[Mesh.ARRAY_INDEX] = ib
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a_in); out.surface_set_material(out.get_surface_count() - 1, ov if ov else mat)
		rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a_out); rest.surface_set_material(rest.get_surface_count() - 1, mat)
		if ov: mi.set_surface_override_material(rest.get_surface_count() - 1, ov)
	mi.mesh = rest
	var nm := MeshInstance3D.new(); nm.name = "Cam254Piece"; nm.mesh = out
	nm.material_override = mi.material_override; nm.cast_shadow = mi.cast_shadow; nm.layers = mi.layers
	nm.visibility_range_end = mi.visibility_range_end; nm.visibility_range_end_margin = mi.visibility_range_end_margin
	nm.visibility_range_fade_mode = mi.visibility_range_fade_mode; nm.gi_mode = mi.gi_mode
	nm.set_meta("cam254", true)
	b.add_child(nm); nm.global_transform = xf
	return [total, nm]

# ---------------------------------------------------------------- multimesh instances
## every still multimesh instance in the level by 4 m cell: [mm, i, xf, world box]
func _mm_grid(L: Node3D) -> Dictionary:
	var grid := {}
	for n in L.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or not mmi.visible or mmi.get_script() != null: continue
		if mm.transform_format != MultiMesh.TRANSFORM_3D: continue
		var a: Node = mmi.get_parent(); var scripted := false
		while a != null and a != L:
			if a.get_script() != null and not String(a.get_script().resource_path).contains("look"): scripted = true; break
			a = a.get_parent()
		if scripted: continue
		var xs = mmi.get_meta("xforms", mmi.get_meta("xfs", null))
		var ma: AABB = mm.mesh.get_aabb()
		var gx := mmi.global_transform
		var cnt: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in cnt:
			var xf: Transform3D = (xs[i] if xs is Array and i < (xs as Array).size() else mm.get_instance_transform(i))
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

func _mirror(pl: Node3D) -> void:
	for e in handles:
		var want: bool = not (e.h as Node3D).visible
		if want and pl and _stood_on(e.box, pl.global_position): want = false
		if want == e.hid: continue
		e.hid = want
		for it in e.inst:
			(it[0] as MultiMesh).set_instance_transform(it[1], Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), (it[2] as Transform3D).origin) if want else it[2])

static func _stood_on(b: AABB, f: Vector3) -> bool:
	return f.y > b.end.y - 0.3 and f.y < b.end.y + 0.6 and f.x > b.position.x - 0.4 and f.x < b.end.x + 0.4 and f.z > b.position.z - 0.4 and f.z < b.end.z + 0.4

# ---------------------------------------------------------------- never hide what Vesk stands on
func _ready() -> void:
	process_priority = 100     # (after the player and its camera have moved and faded this frame)

var _t := 0.0
func _process(dt: float) -> void:
	_t += dt
	if log_on and _t - dt < 8.0 and _t >= 8.0: _check()
	var pl := Game.player
	if not handles.is_empty(): _mirror(pl)
	if pl == null or bodies.is_empty(): return
	var f: Vector3 = pl.global_position
	for e in bodies:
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
			for it in e.inst: (it[0] as MultiMesh).set_instance_transform(it[1], it[2])
