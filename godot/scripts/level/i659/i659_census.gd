extends Node
## `--i659-census=<file>` (dev; xvfb + gl_compatibility, --draw309-pc): every plant-like thing drawn in the level, by material, and
## whether it gives way to Vesk (react495's push is in its shader). Then quits.
var out := ""
const WORDS := ["leaf", "leav", "plant", "bush", "shrub", "ivy", "vine", "hedge", "flower", "bloom", "blossom", "fern", "grass", "moss", "herb", "foliage", "tuft", "petal", "stem", "crown", "tree", "potted", "reed", "lily", "sprig", "palm", "sage"]
func _ready() -> void: get_viewport().disable_3d = true; _run.call_deferred()
func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var R := load("res://scripts/level/react495/react495.gd")
	while Time.get_ticks_msec() - t0 < 100000 and (R.inst == null or not R.inst.stats.ready): await get_tree().process_frame
	await get_tree().create_timer(5.0).timeout
	var rows := {}
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree(): continue
		var mesh: Mesh = null; var n := 1; var mm: MultiMesh = null
		if g is MeshInstance3D: mesh = g.mesh
		elif g is MultiMeshInstance3D and g.multimesh: mm = g.multimesh; mesh = mm.mesh; n = mm.instance_count
		if mesh == null: continue
		for s in mesh.get_surface_count():
			var m: Material = g.material_override
			if m == null and g is MeshInstance3D: m = g.get_active_material(s)
			if m == null: m = mesh.surface_get_material(s)
			if m == null: continue
			var sh := ""; var col := Color.BLACK; var kind := "std"
			if m is BaseMaterial3D: col = m.albedo_color
			elif m is ShaderMaterial and m.shader:
				kind = "push" if m.shader.code.contains("r495_at") else "shader"; sh = m.shader.resource_path.get_file()
				if sh == "" : sh = "#%d" % m.shader.code.length()
				var c = m.get_shader_parameter("albedo"); if c is Color: col = c
			var tag := (str(g.get_path()).get_slice("/Level/", 1) + " " + m.resource_name + " " + m.resource_path.get_file() + " " + mesh.resource_path.get_file() + " " + sh).to_lower()
			var green := col.g > col.r * 1.1 and col.g > col.b * 1.15 and col.g > 0.08
			var word := WORDS.any(func(w): return tag.contains(w))
			if not green and not word: continue
			var gp: Array = [kind, m.get_class(), m.resource_name, sh, str(col.to_html(false)), String(g.name).rstrip("0123456789"), String(g.get_parent().name).rstrip("0123456789"), mesh.get_class()]
			var key := "\t".join(gp)
			if not rows.has(key): rows[key] = [0, 0, INF, -INF, mesh.get_aabb().size, g.global_position]
			var r: Array = rows[key]; r[0] += 1; r[1] += n
			if mm and n > 0: r[5] = (g.global_transform * mm.get_instance_transform(0)).origin; r[4] = mm.get_instance_transform(0).basis.get_scale() * mesh.get_aabb().size
	var ls: PackedStringArray = []
	for k in rows: var r: Array = rows[k]; ls.append("%s\t%d nodes\t%d pieces\tsize %s\tat %s" % [k, r[0], r[1], (r[4] as Vector3).snapped(Vector3.ONE * 0.01), (r[5] as Vector3).snapped(Vector3.ONE * 0.1)])
	ls.sort(); FileAccess.open(out, FileAccess.WRITE).store_string("\n".join(ls) + "\n")
	print("[i659-census] ", ls.size(), " rows"); get_tree().quit()
