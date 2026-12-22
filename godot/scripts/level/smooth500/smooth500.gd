extends RefCounted
## smooth500 (`--no-smooth500`, PC only): the big rounded props (sky cars, airships, the fountain, tanks, pipes, the shop robot) came
## out of the decimator with a hard edge along most triangles, so curved paint and metal shone like cut glass. Their normals are joined
## ahead of time (smooth500_bake.gd, on close499's smooth499.gd): same points, triangles, colours, textures and distance levels, and no
## per-frame cost. Edges sharper than LIMIT stay sharp. The normal maps had some of the old chips baked in, so they are eased to NORMAL.
## warm() runs before the level is built, so batches and copies all start from the smooth mesh. A model that no longer matches its
## baked file is left as imported. Picked by eye, before against after; left out because they gained nothing or looked worse:
## the Crane Bot's parts, the rock islands, crew barricades, the sky tower, rope bridges, floodlights, cable spools.
## The baked files sit in models/citizens/looks because web/build.sh already leaves that folder out.
const DIR := "res://models/citizens/looks/smooth500_%s.res"
const LIMIT := 60.0
const NORMAL := 0.8
const MODELS := ["panic/skycar", "panic/shuttle", "docks/airship", "docks/freighter", "docks/barrels", "docks/bollard", "docks/dock_bot",
	"docks/forklift", "docks/pipes", "yard/smelter", "yard/robot_arm", "plaza/fountain",
	"terrace/tea_house", "chars/gizmart", "mast/relay_dish"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-smooth500") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep: Array = []      # the meshes stay loaded, or a second level load would bring the chipped ones back

static func warm(L: Node) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--smooth500-shots="): L.add_child(load("res://scripts/level/smooth500/smooth500_shots.gd").new())   # dev stills
	if not ON or not _keep.is_empty(): return
	var t0 := Time.get_ticks_usec(); var done := 0; var swap := 0
	for k: String in MODELS:
		var b := baked_path(k)
		if not ResourceLoader.exists(b): continue
		var m := mesh_of(k)
		if m == null: continue
		_keep.append(m)
		var baked := load(b)
		var t1 := Time.get_ticks_usec()
		if apply(m, baked): done += 1
		swap += Time.get_ticks_usec() - t1
	if _keep.is_empty(): _keep.append(null)
	if OS.get_cmdline_user_args().has("--smooth500-log"):
		print("[smooth500] %d of %d props smoothed: %.1f ms with loading, %.1f ms swapping" % [done, MODELS.size(), (Time.get_ticks_usec() - t0) / 1000.0, swap / 1000.0])

static func baked_path(k: String) -> String: return DIR % k.get_file()

static func mesh_of(k: String) -> ArrayMesh:
	var p := "res://models/%s.glb" % k
	if not ResourceLoader.exists(p): return null
	var n := (load(p) as PackedScene).instantiate()
	var l := n.find_children("*", "MeshInstance3D", true, false)
	var m: ArrayMesh = l[0].mesh as ArrayMesh if l.size() == 1 else null
	n.free()
	return m if m != null and m.get_surface_count() == 1 else null

## puts the baked vertex data (points as they were, joined normals) into the mesh every user of the model shares
static func apply(m: ArrayMesh, baked: Resource) -> bool:
	var s: Array = m.get("_surfaces")
	if hash(s[0].vertex_data) != int(baked.get_meta("print", 0)): return false
	s[0].vertex_data = baked.get_meta("data")
	m.set("_surfaces", s)
	var mat := m.surface_get_material(0) as BaseMaterial3D
	if mat: mat.normal_scale = NORMAL
	return true
