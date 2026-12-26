extends RefCounted
## vfix499: what zfight240 left flickering on PC. PC's depth buffer is precise enough that only faces in exactly the
## same plane fight, and the probe (`--zfight240-probe --zfight240-pc`) still found 187 such pairs. Three causes:
##   levels   zfight240 grows the smaller of two flush pieces by 4 mm. A piece in the middle (smaller than one
##            neighbour, bigger than another) grew by the same 4 mm as its small neighbour, so those two stayed flush:
##            pillar caps on the docks, the ends of nearly every deck curb, belts in the Crane Yard. Now every piece
##            gets a level its neighbours don't have, and grows 4 mm times that.
##   bodies   decks, curbs, pillars and walls carry their collision body as a child, and zfight240 left every piece
##            with children alone. They take part now; their box mesh grows, the node and its body stay as they are.
##   decals   see-through floor paint was never compared with solid tops at the same height (curbs, thresholds,
##            hazard strips, the arena's floor lines). It steps up 3 mm where it meets one.
## No new geometry, once per load, nothing per frame. `--no-vfix499` = zfight240 as it was.

const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
const MAX_LEVEL := 4         # clearing every neighbour goes this far (16 mm) ...
const LAST_LEVEL := 6        # ... and just being different from them this far (24 mm)
const DECAL_STEP := 0.003
const DECAL_TOL := 0.0008
static var ON := not OS.get_cmdline_user_args().has("--no-vfix499")
static var LOG := OS.get_cmdline_user_args().has("--zfight240-log")

## edges: small piece index -> its flush neighbours (both ways). vol: piece index -> volume.
## Biggest first: each piece that has to grow takes the lowest level above every clearly bigger neighbour's that no
## neighbour has yet. Returns piece index -> level (1..)
static func levels(grow: Dictionary, edges: Dictionary, ps: Array) -> Dictionary:
	var order := grow.keys()
	order.sort_custom(func(a, b):
		var va := (ps[a][2] as AABB).get_volume(); var vb := (ps[b][2] as AABB).get_volume()
		return va > vb or (va == vb and a < b))
	var lv := {}
	var over := 0
	for pi in order:
		var used := {}
		for q in edges.get(pi, {}): used[int(lv.get(q, 0))] = true
		var l := 1
		while used.has(l) and l < LAST_LEVEL: l += 1
		# a small piece on top of a grown one has to clear it too, or it sinks into it
		var top := 0
		for q in edges.get(pi, {}):
			if lv.has(q): top = maxi(top, int(lv[q]))
		if top + 1 <= MAX_LEVEL: l = top + 1
		if l > MAX_LEVEL: over += 1
		lv[pi] = l
	if LOG:
		var hist := {}
		for pi in lv: hist[lv[pi]] = int(hist.get(lv[pi], 0)) + 1
		print("[vfix499] levels %s (over %d: %d)" % [hist, MAX_LEVEL, over])
	return lv

## a box mesh whose only children are its collision bodies
static func carries_body(g: Node) -> bool:
	if not (g is MeshInstance3D) or not ((g as MeshInstance3D).mesh is BoxMesh): return false
	for c in g.get_children():
		if not (c is StaticBody3D) or c.get_script() != null: return false
		for d in c.get_children():
			if not (d is CollisionShape3D): return false
	return true

## the same box, `by` m bigger on every side (its own copy of the mesh: the body and the node's transform stay)
static func grow_mesh(g: GeometryInstance3D, by: float) -> void:
	var mi := g as MeshInstance3D
	var m := (mi.mesh as BoxMesh).duplicate() as BoxMesh
	var sc := mi.global_transform.basis.get_scale().abs()
	m.size += Vector3(by * 2.0 / maxf(sc.x, 1e-4), by * 2.0 / maxf(sc.y, 1e-4), by * 2.0 / maxf(sc.z, 1e-4))
	mi.mesh = m

## two pieces with the very same material can't flicker (they show the same colour either way)
static func differ(a: GeometryInstance3D, b: GeometryInstance3D) -> bool:
	var ma := _mat(a)
	return ma == null or ma != _mat(b)

static func _mat(g: GeometryInstance3D) -> Material:
	if g.material_override: return g.material_override
	var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else (g as MultiMeshInstance3D).multimesh.mesh
	var m: Material = (g as MeshInstance3D).get_surface_override_material(0) if g is MeshInstance3D and (g as MeshInstance3D).get_surface_override_material_count() > 0 else null
	return m if m else (mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null)

## solid tops as [plane, x0, x1, z0, z1], sorted by plane
static func tops(ps: Array) -> Array:
	var out: Array = []
	for p in ps:
		var g: GeometryInstance3D = F1167.here(p[0])
		if not is_instance_valid(g): continue
		var ab: AABB = p[2]
		if p.size() > 3: ab = ab.grow(p[3]) if ab.size.y >= 0.02 else AABB(ab.position + Vector3(0, p[3], 0), ab.size)
		if ab.size.x * ab.size.z < 0.01: continue
		out.append([ab.end.y, ab.position.x, ab.end.x, ab.position.z, ab.end.z])
	const O739 := preload("res://scripts/level/o739/o739.gd")
	if O739.ON: return O739.by_first(out)   # o739: the engine's own sort, same order
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out

## how far a flat, see-through floor piece has to step up to be clear of every solid top under it (0 = clear)
static func lift(tp: Array, ab: AABB) -> float:
	var up := 0.0
	for k in 5:
		var y := ab.end.y + up
		var lo := tp.bsearch_custom(y - DECAL_TOL, func(a, b): return (a[0] if a is Array else a) < (b[0] if b is Array else b))
		var hit := false
		while lo < tp.size() and tp[lo][0] <= y + DECAL_TOL:
			var r: Array = tp[lo]
			if minf(ab.end.x, r[2]) - maxf(ab.position.x, r[1]) > 0.02 and minf(ab.end.z, r[4]) - maxf(ab.position.z, r[3]) > 0.02:
				hit = true; break
			lo += 1
		if not hit: return up
		up += DECAL_STEP
	return up

