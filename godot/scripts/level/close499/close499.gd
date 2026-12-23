extends RefCounted
## close499 (`--no-close499`, PC only): citizens and bots hold up at talking distance. Two causes, no new models:
## 1. The PC was drawing the phone-budget copies (chars/model54.gd): five thousand triangles a person, cut down piece by piece, so
##    dark cracks ran along the seams of faces, hats and shirts. On PC Model54 now hands out the full bodies (8,300 a person, 15,000
##    a roller), which have no cracks.
## 2. The full citizens had a hard edge along most triangles, so faces and coats shone like cut glass. Their normals are joined ahead
##    of time (close499_bake.gd, smooth499.gd) and swapped in while the level loads, before anyone is built: same points, triangles,
##    weights and distance levels, no per-frame cost. The normal maps had the old chips baked in, so they are eased to 0.6. A body
##    whose points no longer match its baked file is left as imported.
## The baked files sit in models/citizens/looks, which web/build.sh leaves out.
const DIR := "res://models/citizens/looks/smooth499_%s.res"
const KINDS := ["cit_frog", "cit_bird", "cit_mole", "cit_goat"]
const NORMAL := 0.6
static var ON: bool = not OS.get_cmdline_user_args().has("--no-close499") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep: Array = []      # the scenes stay loaded, or a second level load would bring the plain bodies back

static func warm() -> void:
	if not ON or not _keep.is_empty(): return
	var t0 := Time.get_ticks_usec(); var done := 0
	for k: String in KINDS:
		var p := "res://models/citizens/%s.glb" % k; var b := DIR % k
		if not ResourceLoader.exists(p) or not ResourceLoader.exists(b): continue
		var sc: PackedScene = load(p)
		_keep.append(sc)
		var n := sc.instantiate()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if mi.skin != null and mi.mesh is ArrayMesh and _swap(mi.mesh, load(b)):
				done += 1; preload("res://scripts/level/g644/g644.gd").finish(k, mi.mesh.surface_get_material(0))   # g644: cloth, fur, eyes
				preload("res://scripts/level/g754/g754.gd").finish(k, mi.mesh)      # g754: clean paint, round pupils
		n.free()
	if _keep.is_empty(): _keep.append(null)
	if OS.get_cmdline_user_args().has("--close499-log"): print("[close499] %d of 4 bodies smoothed in %.1f ms" % [done, (Time.get_ticks_usec() - t0) / 1000.0])

static func print_of(arr: Array) -> int: return hash((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())

static func _swap(m: ArrayMesh, baked: Resource) -> bool:
	if m.get_surface_count() != 1: return false
	var arr := m.surface_get_arrays(0)
	if int(baked.get_meta("print", 0)) != print_of(arr): return false
	arr[Mesh.ARRAY_NORMAL] = baked.get_meta("normal"); arr[Mesh.ARRAY_TANGENT] = baked.get_meta("tangent")
	preload("res://scripts/level/close499/smooth499.gd").replace(m, 0, arr)
	var mat := m.surface_get_material(0) as BaseMaterial3D
	if mat: mat.normal_scale = NORMAL
	return true
