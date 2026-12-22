extends RefCounted
## round512: round things look round. PC only; `--no-round512` = off, `--round512-log` prints what it did.
## The level's poles, bollards, pipes, lamp globes, drums and pots are engine cylinders and balls, most with 8 to 16
## sides, so their outlines show corners from as near as Vesk passes them. Before the batcher (systems/zzz_batcher.gd)
## gathers the level, each one near a place Vesk can stand gets as many sides as its size needs to look round from about
## 3 m (its flats fall less than SAG short of the true circle). Sizes, places, materials and collision stay the same.
## Left alone: thin poles that already pass, shapes under 8 sides (nuts, spikes, roofs), wide 8-siders (octagons on
## purpose), puddles (wet502 draws those), the islands' rock undersides, anything far from the islands, and imported models (smooth500's).
const Device := preload("res://scripts/device.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-round512") and Device.tier() == "pc"
static var busy := false
const SAG := 0.004          # metres
const MAX_SIDES := 40
const MAX_R := 3.0
const OCT_R := 0.4          # an 8-sided shape wider than this is an octagon
const REACH := 14.0
const MM_TRIS := 60000      # one multimesh may gain this many triangles, all its copies together
const SLICE_US := 30000      # three or four slices, while the level is still behind the title or the loading screen

static func sides_for(r: float) -> int:
	if r <= SAG: return 0
	return mini(ceili(PI / acos(1.0 - SAG / r) / 4.0) * 4, MAX_SIDES)

static func run(L: Node, on: Node) -> void:
	busy = false
	if not ON or L == null: return
	busy = true
	await _run(L, on)
	busy = false

static func _run(L: Node, on: Node) -> void:
	var t0 := Time.get_ticks_msec(); var t := Time.get_ticks_usec(); var worst := 0; var slices := 1; var cpu := 0
	var rects: Array = []
	for k in L.islands: rects.append([(L.islands[k] as Rect2).grow(REACH), float(L.heights.get(k, 0.0))])
	var seen := {}      # mesh id -> true
	var log_ := OS.get_cmdline_user_args().has("--round512-log"); var rows: Array = []
	var n_mesh := 0; var added := 0
	var stack: Array = [L.get_instance_id()]      # ids: nodes may be freed between slices
	while not stack.is_empty():
		var n = instance_from_id(stack.pop_back())
		if n == null: continue
		for c in (n as Node).get_children(): stack.append(c.get_instance_id())
		if n is MeshInstance3D or n is MultiMeshInstance3D:
			var got := _one(n, rects, seen)
			if got.x > 0:
				n_mesh += 1; added += got.y
				if log_: rows.append([got.z, n.global_position, str(n.get_path()).right(60)])
		var us := Time.get_ticks_usec() - t
		if us > SLICE_US:
			worst = maxi(worst, us); slices += 1; cpu += us
			if not await F265.frame(on): return
			if not is_instance_valid(L): return
			t = Time.get_ticks_usec()
	if log_:
		print("[round512] %d meshes, %d triangles more, over %d ms: %d slices, %d ms of work, longest %.1f ms" % [n_mesh, added, Time.get_ticks_msec() - t0, slices, cpu / 1000, worst / 1000.0])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		for r in rows.slice(0, 60): print("[round512]   r %.2f m at %s  %s" % [r[0] / 1000.0, (r[1] as Vector3).snapped(Vector3.ONE * 0.1), r[2]])

## x: 1 if it changed, y: triangles added over all copies, z: radius in mm
static func _one(n: GeometryInstance3D, rects: Array, seen: Dictionary) -> Vector3i:
	var mm: MultiMesh = n.multimesh if n is MultiMeshInstance3D else null
	var mesh: Mesh = mm.mesh if mm else (n.mesh if n is MeshInstance3D else null)
	if not (mesh is CylinderMesh or mesh is SphereMesh) or seen.has(mesh.get_instance_id()): return Vector3i.ZERO
	var was: int = mesh.radial_segments
	if was < 8 or was >= MAX_SIDES: return Vector3i.ZERO
	var sc: Vector3 = n.global_basis.get_scale().abs()
	var copies := 1
	if mm:
		copies = mm.instance_count
		if copies == 0 or mm.transform_format != MultiMesh.TRANSFORM_3D: return Vector3i.ZERO
		var one := 0.0
		for i in 8: one = maxf(one, mm.get_instance_transform(i * copies / 8).basis.get_scale().abs().x)
		sc *= one
	var r: float = (maxf(mesh.top_radius, mesh.bottom_radius) if mesh is CylinderMesh else mesh.radius) * maxf(sc.x, sc.z)
	if r > MAX_R or (was == 8 and r > OCT_R and mesh is CylinderMesh): return Vector3i.ZERO
	var want := sides_for(r)
	if want <= was + 1: return Vector3i.ZERO
	if not _near(n, rects): return Vector3i.ZERO
	if _puddle(n, mesh, sc): return Vector3i.ZERO
	var tris := 0
	if mesh is CylinderMesh: tris = (want - was) * (2 * (mesh.rings + 1) + 2)
	else: tris = 2 * (want * (want / 2) - was * mesh.rings)
	if tris * copies > (MM_TRIS if mm else 1 << 30): return Vector3i.ZERO
	seen[mesh.get_instance_id()] = true
	mesh.radial_segments = want
	if mesh is SphereMesh: mesh.rings = maxi(mesh.rings, want / 4 if mesh.is_hemisphere else want / 2)
	return Vector3i(1, tris * copies, roundi(r * 1000.0))

## a flat see-through disc
static func _puddle(n: GeometryInstance3D, mesh: Mesh, sc: Vector3) -> bool:
	if not mesh is CylinderMesh or mesh.height * sc.y > 0.03: return false
	var m: Material = n.material_override if n.material_override else mesh.material
	return m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED

static func _near(n: GeometryInstance3D, rects: Array) -> bool:
	var box: AABB = n.global_transform * n.get_aabb()
	var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	for e in rects:
		if box.position.y < e[1] + 25.0 and box.end.y > e[1] - 4.0 and (e[0] as Rect2).intersects(flat): return true
	return false
