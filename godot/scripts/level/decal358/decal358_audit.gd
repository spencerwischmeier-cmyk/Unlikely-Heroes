extends RefCounted
## decal358 audit helpers (shared by decal358.gd and the probe): what a decal really lies on.
## Decal nodes (ground.gd stains/skids/rings/lettering, chaos.gd scorch) and flat see-through quads (puddles, stains, cracks).
const S335 := preload("res://scripts/level/sort335/sort335.gd")

const GRID_D := 7     # Decal node samples per side
const GRID_Q := 5     # quad samples per side

static func ray(sp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = mask
	return sp.intersect_ray(q)

## is this collider a character (they must never wear a floor stain)?
static func is_char(o: Object) -> bool:
	if o is CharacterBody3D: return true
	if o is Node:
		var n := o as Node
		if n.is_in_group("bots") or n.is_in_group("player") or n.is_in_group("citizens"): return true
	return false

## Decal node: floor under the footprint. Returns { h: PackedFloat32Array (floor height per sample, NAN = none),
## ny: normals' up, floors: colliders, n, med }
## `mark` (press561): only colliders made before this one count (0: all). Object ids count up as objects are made.
static func decal_floor(sp: PhysicsDirectSpaceState3D, d: Decal, mark := 0) -> Dictionary:
	var xf := d.global_transform
	var up := xf.basis.y.normalized()
	var hs: Array = []; var nys: Array = []; var floors := {}
	var half := d.size * 0.5
	for i in GRID_D:
		for j in GRID_D:
			var lx := (float(i) / (GRID_D - 1) * 2.0 - 1.0) * half.x * 0.96
			var lz := (float(j) / (GRID_D - 1) * 2.0 - 1.0) * half.z * 0.96
			var p := xf * Vector3(lx, 0, lz)
			var h := ray(sp, p + up * 1.2, p - up * 1.2)
			if mark != 0 and not h.is_empty() and int(h.collider_id) > mark: h = _ray_before(sp, p + up * 1.2, p - up * 1.2, mark)
			if h.is_empty(): hs.append(NAN); nys.append(0.0); continue
			var hp: Vector3 = h.position
			hs.append((hp - xf.origin).dot(up)); nys.append((h.normal as Vector3).dot(up))
			if (h.normal as Vector3).dot(up) > 0.9: floors[h.collider] = true
	return { h = hs, ny = nys, floors = floors }

static func _ray_before(sp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, mark: int) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1); var ex: Array[RID] = []
	for i in 6:
		var h := sp.intersect_ray(q)
		if h.is_empty() or int(h.collider_id) <= mark: return h
		ex.append(h.rid); q.exclude = ex
	return {}

## everything the Decal's box touches that is not the floor under it: { chars: n, props: n, names: [] }
static func decal_touch(sp: PhysicsDirectSpaceState3D, d: Decal, floors: Dictionary) -> Dictionary:
	var sh := BoxShape3D.new(); sh.size = d.size
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = d.global_transform
	q.collision_mask = 0xFFFFFFFF; q.collide_with_bodies = true; q.collide_with_areas = false
	var r := sp.intersect_shape(q, 48)
	var out := { chars = 0, props = 0, names = [] }
	var seen := {}
	for e in r:
		var c: Object = e.collider
		if seen.has(c) or floors.has(c): continue
		seen[c] = true
		if is_char(c): out.chars += 1
		else: out.props += 1
		if out.names.size() < 4: out.names.append(String((c as Node).name))
	return out

# ------------------------------------------------------------------ flat see-through quads
## [node] every visible flat see-through quad (PlaneMesh / QuadMesh) that lies on a surface and is not a sign piece
static func quads(L: Node) -> Array:
	var out: Array = []
	var st: Array = [L]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D): continue
		var g := n as MeshInstance3D
		if g.mesh == null or not (g.mesh is PlaneMesh or g.mesh is QuadMesh) or not g.visible: continue
		if g.get_child_count() > 0: continue
		if S335._sign(g): continue
		var mats: Array = []
		if g.material_override: mats = [g.material_override]
		else:
			for i in g.mesh.get_surface_count():
				var m: Material = g.get_surface_override_material(i)
				if m == null: m = g.mesh.surface_get_material(i)
				if m != null: mats.append(m)
		if mats.is_empty(): continue
		var see := true
		for m in mats:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				var sh := (m as ShaderMaterial).shader
				var code := sh.code
				var fn := sh.resource_path.get_file()
				if not code.contains("ALPHA") or code.contains("blend_add") or code.contains("sky") or code.contains("SCREEN_TEXTURE") or fn.contains("haze") or fn.contains("lawn") or fn.contains("grass"): see = false
			elif not (m is BaseMaterial3D) or (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED: see = false
			elif (m as BaseMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED: see = false
		if not see: continue
		if g.get_parent() != null and String(g.get_parent().name) in ["SignDress", "WayfindCues", "SkyWorld", "Look47"]: continue
		if g.get_parent() is Label3D: continue
		if not S335._decal(g, mats): continue
		if (g.global_transform * g.mesh.get_aabb()).get_center().y < -1.5: continue
		out.append(g)
	return out

## plane normal (world), half-extents along plane axes (a, b) and the two axes
static func quad_frame(g: MeshInstance3D) -> Dictionary:
	var xf := g.global_transform
	var sz := Vector2.ZERO; var ax: Vector3; var bx: Vector3; var nn: Vector3
	if g.mesh is PlaneMesh:
		var pm := g.mesh as PlaneMesh; sz = pm.size
		match pm.orientation:
			PlaneMesh.FACE_Y: ax = xf.basis.x; bx = xf.basis.z; nn = xf.basis.y
			PlaneMesh.FACE_X: ax = xf.basis.y; bx = xf.basis.z; nn = xf.basis.x
			_: ax = xf.basis.x; bx = xf.basis.y; nn = xf.basis.z
	else:
		sz = (g.mesh as QuadMesh).size; ax = xf.basis.x; bx = xf.basis.y; nn = xf.basis.z
	var c := xf * (g.mesh.get_aabb().get_center())
	return { c = c, n = nn.normalized(), a = ax * sz.x * 0.5, b = bx * sz.y * 0.5, sz = sz }

## quad: samples a GRID_Q x GRID_Q grid; along -n (floor decals: straight down; wall decals: into the wall)
## returns { gap: median gap, miss: n samples with no surface within 0.3 m, float: n gap > 2 cm, sink: n gap < -3 mm,
## cover: n samples with something above/in front within 0.35 m, edge: n samples whose surface height differs from the median by > 0.1 m, n }
static func quad_audit(sp: PhysicsDirectSpaceState3D, g: MeshInstance3D) -> Dictionary:
	var f := quad_frame(g)
	var n: Vector3 = f.n
	var gaps: Array = []
	var miss := 0; var cover := 0; var fl := 0; var sink := 0
	for i in GRID_Q:
		for j in GRID_Q:
			var p: Vector3 = f.c + (f.a as Vector3) * ((float(i) / (GRID_Q - 1) * 2.0 - 1.0) * 0.97) + (f.b as Vector3) * ((float(j) / (GRID_Q - 1) * 2.0 - 1.0) * 0.97)
			var h := ray(sp, p + n * 0.12, p - n * 0.3)
			if h.is_empty(): miss += 1
			else:
				var gap := (p - (h.position as Vector3)).dot(n)
				gaps.append(gap)
				if gap > 0.02: fl += 1
				if gap < -0.003: sink += 1
			var u := ray(sp, p + n * 0.015, p + n * 0.35)
			if not u.is_empty(): cover += 1
	gaps.sort()
	var med: float = gaps[gaps.size() / 2] if not gaps.is_empty() else NAN
	var edge := 0
	for v in gaps:
		if absf(v - med) > 0.1: edge += 1
	return { gap = med, miss = miss, float = fl, sink = sink, cover = cover, edge = edge, n = GRID_Q * GRID_Q, c = f.c, sz = f.sz }

## the floor level a decal is meant for: the biggest cluster of up-facing samples within 0.3 m of `ref` (0 for a floor decal, 0.5 for a scorch
## whose box centre sits 0.5 m under the fire); none that near: the sample closest to ref. NAN when nothing faces up.
static func floor_level(hs: Array, nys: Array, ref: float) -> float:
	var valid: Array = []
	for i in hs.size():
		if not is_nan(hs[i]) and nys[i] > 0.9: valid.append(hs[i])
	if valid.is_empty(): return NAN
	if preload("res://scripts/level/press561/press561.gd").ON and float(valid.max()) - float(valid.min()) < 0.06:      # press561: one flat floor, every sample is in one cluster: the one closest to ref
		var b1: float = valid[0]
		for v in valid: if absf(v - ref) < absf(b1 - ref): b1 = v
		if preload("res://scripts/level/press561/press561.gd").CHECK and b1 != _level_all(valid, ref): print("[press561] floor level differs: ", b1, " ", _level_all(valid, ref))
		return b1
	return _level_all(valid, ref)

static func _level_all(valid: Array, ref: float) -> float:
	var best := NAN; var bc := 0; var bd := INF
	for v in valid:
		if absf(v - ref) > 0.3: continue
		var c := 0
		for w in valid:
			if absf(w - v) < 0.06: c += 1
		if c > bc or (c == bc and absf(v - ref) < bd): best = v; bc = c; bd = absf(v - ref)
	if is_nan(best):
		bd = INF
		for v in valid:
			if absf(v - ref) < bd: best = v; bd = absf(v - ref)
	return best
