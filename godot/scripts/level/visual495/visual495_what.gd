extends Node
## visual495 dev: `--visual495-what=<out file>` (headless, --no-bots) writes a line a drawn mesh of the finished level: path,
## class, world box centre and size, visibility range, colour, and the script that owns it. Used to name what the pop probe and the stills show.
func _ready() -> void: _go.call_deferred()
func _go() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--visual495-what="): out = a.substr(17)
	for i in 1500:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var f := FileAccess.open(out, FileAccess.WRITE)
	for g in Game.level.find_children("*", "GeometryInstance3D", true, false):
		var n := g as GeometryInstance3D
		var b: AABB = n.global_transform * n.get_aabb()
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D and n.mesh and n.mesh.get_surface_count() > 0: m = n.get_active_material(0)
		if m == null and n is CSGPrimitive3D: m = n.get("material")
		var col := ""
		if m is BaseMaterial3D: col = "%s%s%s" % [m.albedo_color.to_html(false), " emis" if m.emission_enabled else "", " tex:" + m.albedo_texture.resource_path.get_file() if m.albedo_texture else ""]
		elif m is ShaderMaterial and m.shader: col = "shader " + m.shader.resource_path.get_file()
		var own := ""
		var p: Node = n
		while p and p != Game.level:
			if p.get_script(): own = p.get_script().resource_path.get_file(); break
			p = p.get_parent()
		f.store_line("%s\t%s\t%s\t%s\t%d-%d fade%d\tvis%s\t%s\t%s" % [Game.level.get_path_to(n), n.get_class(), b.get_center().snapped(Vector3.ONE * 0.1), b.size.snapped(Vector3.ONE * 0.1), n.visibility_range_begin, n.visibility_range_end, n.visibility_range_fade_mode, n.is_visible_in_tree(), col, own])
	f.close(); print("[visual495] what done"); get_tree().quit()
