extends Node
## `--g662-cut=<dir>` (dev; xvfb + gl_compatibility, flags as in g662_scan.gd; `--g662-pick=L3,A10,B2` = rows of LEDGE, LINE, BASE):
## the whole level is too big for a cloud machine on Forward+, so this saves what is drawn within R metres of each place as
## <dir>/<place>.scn. tools/g662_bench.tscn then shows it with the PC renderer.
const S := preload("res://scripts/level/g662/g662_spots.gd")
const X := preload("res://scripts/level/wet502/wet502.gd")
const R := 16.0
var dir := ""

func _ready() -> void: get_viewport().disable_3d = true; RenderingServer.render_loop_enabled = false; _run.call_deferred()

static func arg(k: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k): return a.substr(k.length())
	return ""

static func row(t: String) -> Array:
	var a: Array[float] = { "L": S.LEDGE, "A": S.LINE, "B": S.BASE }[t[0]]
	return a.slice(int(t.substr(1)) * 6, int(t.substr(1)) * 6 + 6)

func _run() -> void:
	while X.inst == null or not X.inst.done: await get_tree().process_frame
	await get_tree().create_timer(20.0).timeout
	DirAccess.make_dir_recursive_absolute(dir)
	var sp := (Game.level as Node3D).get_world_3d().direct_space_state
	for t in arg("--g662-pick=").split(",", false):
		var a := row(t); var c := Vector3(a[0], a[1], a[2]); var n := Vector3(sin(a[3]), 0, cos(a[3]))
		# where to look from: the most open side
		var best := Vector3.ZERO; var bd := -1.0
		if t[0] == "L": c.y -= 0.6
		for k in 16:
			var an := TAU * k / 16.0; var v := Vector3(cos(an), 0, sin(an))
			if t[0] == "L" and v.dot(n) < 0.75: continue
			var to := c + v * (3.6 if t[0] == "L" else 3.0) + Vector3(0, -0.6 if t[0] == "L" else 1.3, 0)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(c + n * (0.6 if t[0] == "L" else 0.0) + Vector3(0, 0.3, 0), to))
			var d := 99.0 if h.is_empty() else (h.position as Vector3).distance_to(c)
			if d > bd + 0.01: bd = d; best = to
		_save(t, c, best)
	get_tree().quit()

## saves what is drawn round c, to be seen from `best`
func _save(t: String, c: Vector3, best: Vector3) -> void:
	var w := Node3D.new(); w.name = "Cut"; w.set_meta("cam", best); w.set_meta("at", c)
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or not (g is MeshInstance3D or g is MultiMeshInstance3D): continue
		var b := g.global_transform * g.get_aabb()
		if b.get_center().distance_to(c) - b.size.length() * 0.5 > R or b.size.length() > 300.0: continue
		var q: GeometryInstance3D
		if g is MeshInstance3D:
			if g.mesh == null or g.skin != null: continue
			q = MeshInstance3D.new(); q.mesh = g.mesh
			for i in g.get_surface_override_material_count(): if g.get_surface_override_material(i): q.set_surface_override_material(i, g.get_surface_override_material(i))
		else:
			var m: MultiMesh = g.multimesh
			if m == null or m.mesh == null: continue
			var keep: Array = []
			for i in m.instance_count: if (g.global_transform * m.get_instance_transform(i).origin).distance_to(c) < R + 4.0: keep.append(i)
			if keep.is_empty(): continue
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = m.use_colors; mm.use_custom_data = m.use_custom_data
			mm.mesh = m.mesh; mm.instance_count = keep.size()
			for i in keep.size():
				mm.set_instance_transform(i, m.get_instance_transform(keep[i]))
				if m.use_colors: mm.set_instance_color(i, m.get_instance_color(keep[i]))
				if m.use_custom_data: mm.set_instance_custom_data(i, m.get_instance_custom_data(keep[i]))
			q = MultiMeshInstance3D.new(); q.multimesh = mm
		q.material_override = g.material_override; q.material_overlay = g.material_overlay; q.cast_shadow = g.cast_shadow
		for u in g.get_property_list(): if (u.name as String).begins_with("instance_shader_parameters/") and g.get(u.name) != null: q.set(u.name, g.get(u.name))
		q.transform = g.global_transform; w.add_child(q); q.owner = w
	var ps := PackedScene.new(); ps.pack(w)
	print("[g662-cut] ", t, " ", w.get_child_count(), " pieces, saved ", ResourceSaver.save(ps, "%s/%s.scn" % [dir, t], ResourceSaver.FLAG_COMPRESS))
	w.free()
