extends Node
## o732 census (`--o732-census=<folder>`, `--o732-wait=<game seconds>`, default 45): Vesk is put at eight fixed places in turn, and
## for each one a row is written for every GeometryInstance3D a fixed camera there would draw, or whose sun shadow is in
## reach, with its mesh, materials, draw distances and owner (<folder>/<view>.tsv); then the game quits.
## draw309_log.gd's census prints a table; this one keeps the rows, so two builds can be compared piece by piece.
## Headless keeps no MultiMesh contents (every group then sits at the origin): run it on a real renderer, as described in
## manager/o732/report.md.
const LOG := preload("res://scripts/level/draw309/draw309_log.gd")
const VIEWS := { start = [Vector3(0, 0.5, 91), PI], plaza = [Vector3(0, 0.1, 40), PI], docks = [Vector3(39, 0.1, 24), PI],
	pier_c = [Vector3(64, 6.1, -38), -PI / 2], terrace = [Vector3(-32, 0.1, 40), -PI / 2], gardens = [Vector3(-23, 8.9, -36), PI / 2],
	dish = [Vector3(17, 20.1, -31), -PI * 0.75], yard = [Vector3(0, 0.1, -62), PI] }     # (draw309's places)
const STAY := 4.0                # game seconds at each place before counting, for what goes by the player's distance
var out := ""
var wait := 45.0
var _t := 0.0
var _at := -1
var cam: Camera3D
static var _codes := {}

static func arg() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o732-census="): return a.substr(14)
	return ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 2000
	out = arg()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o732-wait="): wait = float(a.substr(12))
	cam = Camera3D.new(); cam.fov = 70.0; cam.far = 2000.0; cam.current = false; add_child(cam)

func _process(dt: float) -> void:
	_t += dt
	if _t < wait: return
	if _at < 0:                  # the shadow groups are put together over many frames: count once they are up
		for n: String in ["Draw498", "Draw506"]:
			var d := get_parent().get_node_or_null(n)
			if d != null and d._state != 3 and _t < 400.0: return
		print("[o732] counting from %.0f s" % _t)
	_t = wait - STAY
	if _at >= 0: _dump(VIEWS.keys()[_at])
	_at += 1
	if _at >= VIEWS.size(): set_process(false); get_tree().quit(); return
	var v: Array = VIEWS.values()[_at]
	var f := Vector3(sin(v[1]), 0, cos(v[1]))
	if is_instance_valid(Game.player): Game.player.global_position = v[0]; Game.player.set("velocity", Vector3.ZERO)
	cam.look_at_from_position((v[0] as Vector3) - f * 5.5 + Vector3.UP * 2.6, (v[0] as Vector3) + f * 8.0 + Vector3.UP * 1.2)

static func mesh_of(g: GeometryInstance3D) -> Mesh:
	if g is MeshInstance3D: return (g as MeshInstance3D).mesh
	if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh: return (g as MultiMeshInstance3D).multimesh.mesh
	return null

static func mat_of(g: GeometryInstance3D, s: int) -> Material:
	if g.material_override: return g.material_override
	var m: Material = (g as MeshInstance3D).get_active_material(s) if g is MeshInstance3D else null
	return m if m else mesh_of(g).surface_get_material(s)

static func _verts(m: Mesh) -> int:
	var n := 0
	if m is ArrayMesh: for i in m.get_surface_count(): n += (m as ArrayMesh).surface_get_array_len(i)
	return n

static func mat_text(m: Material) -> String:
	if m == null: return "none"
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		if sh: _codes["%d %s" % [sh.get_instance_id(), sh.resource_path.get_file()]] = sh.code
		return "%d:%s%s" % [m.get_instance_id(), (sh.resource_path.get_file() if sh and sh.resource_path != "" else "sh%d" % (sh.get_instance_id() if sh else 0)), "+np" if m.next_pass else ""]
	if m is StandardMaterial3D: return "%d:std%d%s" % [m.get_instance_id(), (m as StandardMaterial3D).transparency, "+np" if m.next_pass else ""]
	return "%d:%s" % [m.get_instance_id(), m.get_class()]

func _dump(view: String) -> void:
	var out_ := out.path_join(view + ".tsv")
	var planes := cam.get_frustum()
	var cp := cam.global_position
	var sun := 0.0
	for l: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if l.shadow_enabled and l.is_visible_in_tree(): sun = maxf(sun, l.directional_shadow_max_distance)
	var f := FileAccess.open(out_, FileAccess.WRITE)
	f.store_line("#cam\t%s\tfwd\t%s\tfov\t%.1f\tsun\t%.0f" % [cp, -cam.global_transform.basis.z, cam.fov, sun])
	f.store_line("path\tclass\towner\tdrawn\tcaster\tdist\tsize\trb\tre\tmesh\tmkind\tsurf\tinst\tskin\tmetas\tmats\tverts\thold\tcol\tcast\tlayers\tx\ty\tz\tmname")
	var draws := 0; var shadow := 0; var nodes := 0
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or (g.layers & cam.cull_mask) == 0 or g.has_meta(&"draw498"): continue
		var ab := g.global_transform * g.get_aabb()
		var c := ab.get_center(); var e := ab.size * 0.5
		var inside := true
		for pl in planes:
			if pl.distance_to(c) > absf(pl.normal.x) * e.x + absf(pl.normal.y) * e.y + absf(pl.normal.z) * e.z: inside = false; break
		var d := c.distance_to(cp)
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin: continue
		if d < g.visibility_range_begin: continue
		# (drawn only while its visibility parent is not in range)
		var up := g.get_node_or_null(g.visibility_parent) as GeometryInstance3D if not g.visibility_parent.is_empty() else null
		if up and cp.distance_to((up.global_transform * up.get_aabb()).get_center()) >= up.visibility_range_begin: continue
		var only := g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var caster := g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d < sun + e.length()
		var drawn := inside and not only
		if not drawn and not caster: continue
		var mesh := mesh_of(g)
		if mesh == null and (g is MeshInstance3D or g is MultiMeshInstance3D): continue
		var n := maxi(1, mesh.get_surface_count()) if mesh else 1
		var mats := PackedStringArray()
		if mesh: for s in mesh.get_surface_count(): mats.append(mat_text(mat_of(g, s)))
		var inst := 1
		if g is MultiMeshInstance3D: inst = (g as MultiMeshInstance3D).multimesh.visible_instance_count if (g as MultiMeshInstance3D).multimesh.visible_instance_count >= 0 else (g as MultiMeshInstance3D).multimesh.instance_count
		var skin := g is MeshInstance3D and (g as MeshInstance3D).skin != null
		if drawn: draws += n; nodes += 1
		if caster: shadow += n
		f.store_line("\t".join(PackedStringArray([str(g.get_path()).trim_prefix("/root/Main/"), g.get_class(), LOG.owner_key(g), str(int(drawn)), str(int(caster)), "%.1f" % d, "%.2f" % (e.length() * 2.0),
			"%.0f" % g.visibility_range_begin, "%.0f" % g.visibility_range_end, str(mesh.get_instance_id() if mesh else 0), (mesh.get_class() + ":" + mesh.resource_path.get_file()) if mesh else "-", str(n), str(inst), str(int(skin)),
			",".join(PackedStringArray(g.get_meta_list())), "|".join(mats), str(_verts(mesh)), str((g as MultiMeshInstance3D).multimesh.get_reference_count() if g is MultiMeshInstance3D else 0),
			str(int(g is MultiMeshInstance3D and ((g as MultiMeshInstance3D).multimesh.use_colors or (g as MultiMeshInstance3D).multimesh.use_custom_data))), str(g.cast_shadow), str(g.layers), "%.1f" % c.x, "%.1f" % c.y, "%.1f" % c.z, mesh.resource_name if mesh else ""])))
	f.close()
	if _codes.is_empty(): return
	var h := FileAccess.open(out.path_join("shaders.txt"), FileAccess.WRITE)
	for k in _codes: h.store_line("#### %s\n%s" % [k, _codes[k]])
	h.close()
	print("[o732] CENSUS %s nodes %d draws %d shadow draws within %.0f m %d -> %s" % [view, nodes, draws, sun, shadow, out_])
