extends Node
## g639: the last props standing on a floor without a shadow, and the last mats that cast one (PC, Forward+; phones and browsers
## unchanged). `--no-g639` turns it off, `--g639-log` prints what changed, `--g639-force` runs it on gl_compatibility.
## A count of every piece against the shadow drawn for it (g639_probe.gd) found the newer reshaped pieces clean: no shadow of an
## older shape, none without its piece. What it did find:
##   UP    shadow498 looks one frame after the build, before some passes have put their things down, and shadow253 stops at 0.8 m:
##         cones, buckets and pots that can be kicked about, market crates, jars and stools, the hub's signposts, barriers, market poles
##   FLAT  shadow253 takes the shadow off slabs lying on a floor but reads single boxes only: rugs in batches and stepping stones
##         still cast slivers of their own edges
## Only the cast flag changes, once, before pop222 makes its fading copies and shadows-only twins (it waits 5 s; whatever it has done by then is left alone).
const Device := preload("res://scripts/device.gd")
const ROOTS := ["React44", "React71", "React73", "PlazaHub", "MarketBuildUp", "YardLook", "Look46", "Look52", "RoutesLook", "TerraceLook", "Spread_docks", "SkyTurbineRun0", "SkyTurbineRun1", "SkyTurbineRun2",
	"Spread_west/MarketTerrace", "Spread_west/RoofGardens", "Event78"]
const SKIP := ["petal", "flower", "pennant", "poster_art", "sign_face", "GardenGrass", "LeafClumps", "leaf502", "glow", "E361_", "DocksAnim"]
const HIGH := 0.4
const WIDE := 0.09
const BIG := 8.0                 # backdrops (the arena's great gear) stay as they are
const GAP := 0.4
const FLAT := 0.035
const RAYS := 12
const AT := 3.5
const ON := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
static var _a := OS.get_cmdline_user_args()
var stats := { up = 0, up_pieces = 0, flat = 0, flat_pieces = 0, tris = 0, us = 0, most_us = 0 }
var changed: Array = []          # [node, cast flag it has now], for the A/B stills
var _t := 0.0
var _at := 0
var _root: Node
var _todo: Array[int] = []
var _q := PhysicsRayQueryParameters3D.new()

static func wanted() -> bool:
	if _a.has("--no-g639"): return false
	if _a.has("--g639-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

## one root a frame, and 2 ms of its pieces at a time
func _process(dt: float) -> void:
	_t += dt
	if _t < AT: return
	var t0 := Time.get_ticks_usec()
	if _todo.is_empty():
		if _at >= ROOTS.size():
			set_process(false)
			if _a.has("--g639-log"): print("[g639] %s" % stats)
			return
		_root = get_parent().get_node_or_null(ROOTS[_at]); _at += 1
		if _root == null: return
		_q.collision_mask = 1
		for g in _root.find_children("*", "GeometryInstance3D", true, false):
			if (g is MeshInstance3D or g is MultiMeshInstance3D) and (g.cast_shadow == ON or g.cast_shadow == OFF): _todo.append(g.get_instance_id())
	while not _todo.is_empty() and Time.get_ticks_usec() - t0 < 2000:
		var g := instance_from_id(_todo.pop_back()) as GeometryInstance3D
		if g != null and is_instance_valid(_root): _look(g, _root)
	var us := Time.get_ticks_usec() - t0
	stats.us += us; stats.most_us = maxi(stats.most_us, us)

func _look(g: GeometryInstance3D, root: Node) -> void:
	if not (g.cast_shadow == ON or g.cast_shadow == OFF) or not g.is_visible_in_tree() or g.has_meta(&"pop222"): return
	var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if (g as MultiMeshInstance3D).multimesh else null)
	if mesh == null: return
	for k in g.get_children(): if k is GeometryInstance3D and (k as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	var path := String(root.get_path_to(g)) + mesh.resource_name
	for s: String in SKIP: if path.containsn(s): return
	var up: bool = g.cast_shadow == OFF
	var ab := mesh.get_aabb(); var n := 1; var step := 1
	if g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh; n = mm.instance_count; step = maxi(1, n / RAYS)
		if n == 0 or mm.transform_format != MultiMesh.TRANSFORM_3D: return
	# a cheap no first: nothing in the batch can be tall enough / flat enough
	if g is MeshInstance3D and not _size(g.global_transform * ab, up): return
	if not _solid(g, mesh): return
	var seen := 0; var ok := 0
	if g is MultiMeshInstance3D and not up:       # every piece of the batch has to lie flat, not just the ones looked at
		for i in n: if not _size(g.global_transform * (g as MultiMeshInstance3D).multimesh.get_instance_transform(i) * ab, false): return
	for i in range(0, n, step):
		seen += 1
		var w: AABB = (g.global_transform * (g as MultiMeshInstance3D).multimesh.get_instance_transform(i) if g is MultiMeshInstance3D else g.global_transform) * ab
		if _size(w, up) and _floor(w, GAP if up else 0.08): ok += 1
	if ok == 0 or (ok * 4 < seen if up else ok < seen): return      # (a batch of poles may stand on roofs and rails too)
	g.cast_shadow = ON if up else OFF
	changed.append([g, g.cast_shadow])
	stats["up" if up else "flat"] += 1; stats["up_pieces" if up else "flat_pieces"] += n
	if up: for i in mesh.get_surface_count(): stats.tris += n * (mesh.surface_get_array_index_len(i) if mesh is ArrayMesh and mesh.surface_get_array_index_len(i) > 0 else 36) / 3
	if _a.has("--g639-log"): print("[g639]   %s %s x%d %s" % ["OFF -> ON" if up else "ON -> OFF (flat)", get_parent().get_path_to(g), n, ab.size.snapped(Vector3.ONE * 0.01)])

static func _size(w: AABB, up: bool) -> bool:
	if not up: return w.size.y <= FLAT and minf(w.size.x, w.size.z) >= 0.1
	var s := [w.size.x, w.size.y, w.size.z]; s.sort()
	return w.size.y >= HIGH and s[1] >= WIDE and s[2] <= BIG

func _floor(w: AABB, gap: float) -> bool:
	var c := w.get_center(); _q.hit_from_inside = gap < 0.1
	_q.from = Vector3(c.x, w.position.y + (0.02 if gap < 0.1 else 0.3), c.z); _q.to = Vector3(c.x, w.position.y - gap, c.z)
	return not (get_parent() as Node3D).get_world_3d().direct_space_state.intersect_ray(_q).is_empty()

## opaque and lit, every surface
static func _solid(g: GeometryInstance3D, mesh: Mesh) -> bool:
	for i in mesh.get_surface_count():
		var m: Material = g.material_override
		if m == null and g is MeshInstance3D: m = (g as MeshInstance3D).get_surface_override_material(i)
		if m == null: m = mesh.surface_get_material(i)
		if m is BaseMaterial3D:
			if not m.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR] or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: return false
		elif m is ShaderMaterial and m.shader:
			var c: String = m.shader.code
			if c.contains("unshaded") or (c.contains("ALPHA") and not c.contains("ALPHA_SCISSOR")): return false
		else: return false
	return mesh.get_surface_count() > 0
