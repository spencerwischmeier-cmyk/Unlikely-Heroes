extends RefCounted
## seam501 (`--no-seam501`, PC only): the rollers' and the work crew's bodies up close. Their balls had a saw-tooth ring or an open slit
## round the middle, and torn scraps of the ball's old shell hung from the head and stood still while the ball rolled. The four meshes are
## mended ahead of time (seam501_bake.gd says how) and swapped into the shipped models before anyone is built: same size, paint, eyes,
## parts and hitboxes, about the same triangles, no per-frame cost. A model that no longer matches its baked file is left as imported.
## The baked files sit in models/citizens/looks because web/build.sh already leaves that folder out.
const DIR := "res://models/citizens/looks/seam501_%s_%s.res"
## r: the ball's radius in the model; cut: how far below the middle the clean cut goes (radians); flat: how much of what stands proud stays
const KINDS := { "roller": { r = 0.55, cut = 0.066, flat = 0.5 }, "crew_roller": { r = 0.5, cut = 0.05, flat = 1.0 } }
static var ON: bool = not OS.get_cmdline_user_args().has("--no-seam501") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep: Array = []      # the meshes stay loaded, or a second level load would bring the old ones back

static func warm() -> void:
	if not ON or not _keep.is_empty(): return
	var t0 := Time.get_ticks_usec(); var done := 0
	for k: String in KINDS:
		var src := meshes_of(k)
		for part: String in src:
			_keep.append(src[part])
			if ResourceLoader.exists(path_of(k, part)) and apply(src[part], load(path_of(k, part))): done += 1
	if _keep.is_empty(): _keep.append(null)
	if OS.get_cmdline_user_args().has("--seam501-log"): print("[seam501] %d of 4 meshes mended in %.1f ms" % [done, (Time.get_ticks_usec() - t0) / 1000.0])

static func path_of(k: String, part: String) -> String: return DIR % [k, part]

static func meshes_of(k: String) -> Dictionary:
	var p := "res://models/%s.glb" % k; var out := {}
	if not ResourceLoader.exists(p): return out
	var n := (load(p) as PackedScene).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() == 1: out["ball" if String(mi.name).ends_with("ball") else "cap"] = mi.mesh
	n.free()
	return out

static func print_of(m: ArrayMesh) -> int: return hash(m.get("_surfaces")[0].vertex_data)

static func apply(m: ArrayMesh, baked: ArrayMesh) -> bool:
	if print_of(m) != int(baked.get_meta("print", 0)): return false
	var mat := m.surface_get_material(0); var nm := m.surface_get_name(0)
	m.shadow_mesh = null
	m.set("_surfaces", baked.get("_surfaces"))
	m.surface_set_material(0, mat); m.surface_set_name(0, nm)
	return true
