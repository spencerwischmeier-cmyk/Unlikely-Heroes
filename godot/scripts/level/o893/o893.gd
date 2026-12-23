extends RefCounted
## o893 (2026-12-23, PC only, `--no-o893` = off, `--o893-log`): the dock robots (11,530 triangles each, 44 of them) and the trusses under the
## docks (9,295 each, 23) were drawn in full at any distance: their texture is cut into thousands of islands, so the import finds no lighter
## versions. o893_bake.gd made two for each. They go into the model's own mesh as distance versions, so there are no new nodes and no new
## materials, and every script that holds a robot goes on as before; the near version keeps its triangles, normals and textures.
## warm() runs right after smooth500, before the level is built.
const S500 := preload("res://scripts/level/smooth500/smooth500.gd")
## model -> how far off each version may be, in the model's own units: the engine takes it once that is under a pixel.
## At 1920 wide and a field of view of 90 degrees: robots (scale 0.58 to 0.75) from 20-26 m and 33-43 m on, trusses (16 to 21) from 70-90 and 170-220 m
## g1028: the robots' versions now come at 48-62 m and 80-103 m: at 26 m the emblem and the eyes went out in one step, at 44 m half the arms
static var OFF: Dictionary = { "docks/dock_bot": [0.085, 0.14], "docks/truss": [0.0045, 0.011] } if preload("res://scripts/level/g1028/g1028.gd").on() else \
		{ "docks/dock_bot": [0.036, 0.060], "docks/truss": [0.0045, 0.011] }
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o893") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep: Array = []      # the meshes stay loaded, or a second level load would bring the plain ones back

const O954 := preload("res://scripts/level/o954/o954.gd")
static func path(k: String) -> String: return ("res://scripts/level/o954/o954_%s.res" if O954.WANT.has(k) else "res://scripts/level/o893/o893_%s.res") % k.get_file()

static func warm() -> void:
	if not ON or not _keep.is_empty(): return
	var t0 := Time.get_ticks_usec()
	var all := OFF.merged(O954.OFF) if O954.ON else OFF
	for k: String in all:
		var m := S500.mesh_of(k); var far := load(path(k)) as ArrayMesh
		if m == null or far == null: continue
		_keep.append(m)
		var ok := add(m, far, all[k], O954.OFF.has(k))
		if OS.get_cmdline_user_args().has("--o893-log"): print("[o893] %s: %s" % [k, "%d far versions" % all[k].size() if ok else "left as it is"])
	if _keep.is_empty(): _keep.append(null)
	if OS.get_cmdline_user_args().has("--o893-log"): print("[o893] %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])

## The far corners go behind the near ones, and each version draws only its own. The shadow mesh needs the same versions in the same order.
static func add(m: ArrayMesh, far: ArrayMesh, off: Array, instead := false) -> bool:
	var a := m.surface_get_arrays(0); var n: int = a[Mesh.ARRAY_VERTEX].size()
	if n != int(far.get_meta("corners", 0)) or not instead and not (RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", []) as Array).is_empty(): return false      # (another model by now)
	var lods := {}; var at := n
	for i in far.get_surface_count():
		var b := far.surface_get_arrays(i); var c: int = b[Mesh.ARRAY_VERTEX].size()
		for w in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV]: a[w].append_array(b[w])
		var ix := PackedInt32Array(range(at, at + c)); at += c
		lods[float(off[i])] = ix
	var mat := m.surface_get_material(0); var nm := m.surface_get_name(0); var flags := m.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	var box := m.custom_aabb; var sh := m.shadow_mesh
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, flags)
	m.surface_set_material(0, mat); m.surface_set_name(0, nm); m.custom_aabb = box
	if sh:
		var s := []; s.resize(Mesh.ARRAY_MAX); s[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]; s[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		sh = ArrayMesh.new(); sh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s, [], lods, flags)
	m.shadow_mesh = sh
	return true
