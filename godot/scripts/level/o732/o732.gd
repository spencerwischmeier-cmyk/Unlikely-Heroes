extends RefCounted
## o732 (2026-12-23): the three biggest new sources of draw calls since 12-21, joined. `--no-o732` = off. PC only.
##   Far patches   dangle687 cuts the dressing under the decks into 32 m squares, lod500 cuts wide groups of props into patches. Near
##                 the camera that saves triangles, far away each square is only one more draw. Here the squares of one group that
##                 share a block of BLOCK m get one stand-in with all their pieces. It is their visibility parent, so the engine
##                 draws the stand-in while the camera is over NEAR m outside the block and the squares themselves otherwise.
##                 Same meshes, places, far versions and shadows either way.
##   Vine strands  mat500 built a mesh for every 13 cm of length and 10 cm of width, 35 meshes of 2 to 6 strands each. Eight
##                 shapes are left; the strand's own scale still gives each its length and width.
const Device := preload("res://scripts/device.gd")
const BLOCK := 96.0           # m
const NEAR := 30.0            # m
const MARGIN := 3.0           # m: no flicking to and fro at the border
const PAIRS := [5, 7, 10, 14, 19]
const NAME := "Far732"
static var ON := not OS.get_cmdline_user_args().has("--no-o732")
static var log_on := OS.get_cmdline_user_args().has("--o732-log")

static func on() -> bool: return ON and Device.tier() == "pc"

## [length, width] in metres of the strand mesh to use
static func strand(len_m: float, wid_m: float) -> Vector2:
	var best: int = PAIRS[0]
	for p: int in PAIRS: if absf(log(len_m / (p * 0.13))) < absf(log(len_m / (best * 0.13))): best = p
	return Vector2(best * 0.13, 0.2 if wid_m < 0.3 else (0.4 if wid_m < 0.5 else 0.6))

## `made`: the patches of one group, in the tree, siblings with the same mesh, material and settings and no draw distance
## `bufs`: their instances, in the same order
static func join(made: Array[MultiMeshInstance3D], bufs: Array[PackedFloat32Array]) -> void:
	if not on() or made.size() < 2 or bufs.size() != made.size() or DisplayServer.get_name() == "headless": return      # (the dummy renderer keeps no instances)
	var blocks := {}
	for i in made.size():
		var n := made[i]
		var c := n.global_transform * n.get_aabb().get_center()
		var k := Vector2i(floori(c.x / BLOCK), floori(c.z / BLOCK))
		if not blocks.has(k): blocks[k] = PackedInt32Array()
		blocks[k].append(i)
	for k: Vector2i in blocks:
		var ps: PackedInt32Array = blocks[k]
		if ps.size() < 2: continue
		var a := made[ps[0]]; var src := a.multimesh
		var buf := PackedFloat32Array(); var n := 0
		for p in ps: buf.append_array(bufs[p]); n += made[p].multimesh.instance_count
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = src.use_colors; mm.use_custom_data = src.use_custom_data
		mm.physics_interpolation_quality = src.physics_interpolation_quality
		mm.mesh = src.mesh; mm.instance_count = n; mm.buffer = buf
		var far := MultiMeshInstance3D.new(); far.name = "%s_%s_%d_%d" % [NAME, a.name.get_slice("_", 0).rstrip("-0123456789"), k.x, k.y]
		for p in ["layers", "cast_shadow", "material_override", "material_overlay", "transparency", "extra_cull_margin", "lod_bias", "gi_mode", "ignore_occlusion_culling", "sorting_offset", "sorting_use_aabb_center", "physics_interpolation_mode", "transform"]: far.set(p, a.get(p))
		for p in a.get_property_list():
			if String(p.name).begins_with("instance_shader_parameters/"): far.set(p.name, a.get(p.name))
		far.multimesh = mm
		# (a draw distance is measured to the middle of the box)
		far.visibility_range_begin = (a.global_transform * mm.get_aabb()).size.length() * 0.5 + NEAR
		far.visibility_range_begin_margin = MARGIN
		a.get_parent().add_child(far)
		for p in ps: made[p].visibility_parent = made[p].get_path_to(far)
		if log_on: print("[o732] %s: %d patches, %d pieces, one draw from %.0f m" % [a.get_parent().name + "/" + far.name, ps.size(), n, far.visibility_range_begin])
