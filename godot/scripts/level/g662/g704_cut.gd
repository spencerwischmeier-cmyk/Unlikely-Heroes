extends "res://scripts/level/g662/g662_cut.gd"
# dev, not for main: --g704-cut=<dir>: the busiest spot of each corrected material, saved like g662_cut
const L46 := preload("res://scripts/level/look46/look46.gd")
const LI := preload("res://scripts/level/lily582/lily582.gd")
const TL := preload("res://scripts/level/terrace/terrace_look.gd")
func _run() -> void:
	while X.inst == null or not X.inst.done: await get_tree().process_frame
	await get_tree().create_timer(16.0).timeout
	DirAccess.make_dir_recursive_absolute(dir)
	var mats := { tint = L46._mats.get("tint"), gloss = L46._mats.get("gloss"), glaze = TL._mats.get("glaze"), petals = TL._mats.get("petals"), canopy = TL._mats.get("canopy") }
	var at := {}; var cols := {}
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var k := ""
		for q in mats: if mats[q] != null and g.material_override == mats[q]: k = q
		var m0 := g.material_override as StandardMaterial3D
		if k == "" and g is MeshInstance3D and m0 != null and m0.vertex_color_is_srgb and g.mesh:
			var z: Vector3 = g.mesh.get_aabb().size
			if g.mesh == LI._small: k = "pond"
			elif m0.albedo_color.is_equal_approx(Color(0.72, 0.55, 0.36)): k = "stump"
			elif z.x > 3.0 and z.x < 3.3 and z.y < 0.7: k = "bigpad"
		if OS.get_cmdline_user_args().has("--lily") and not k in ["pond", "stump", "bigpad"]: continue
		if k == "": continue
		g.material_override.resource_name = "g704"
		if not at.has(k): at[k] = []
		if g is MultiMeshInstance3D and g.multimesh:
			for i in g.multimesh.instance_count: at[k].append([g.global_transform * g.multimesh.get_instance_transform(i).origin, g.multimesh.get_instance_color(i) if g.multimesh.use_colors else Color.WHITE])
		else: at[k].append([(g.global_transform * g.get_aabb()).get_center(), Color.WHITE])
	var sp := (Game.level as Node3D).get_world_3d().direct_space_state
	for k in at:
		var best := Vector3.ZERO; var bn := -1.0
		var l: Array = at[k]
		for i in range(0, l.size(), maxi(1, l.size() / 300)):
			var n := 0.0
			for q in l: if (q[0] as Vector3).distance_to(l[i][0]) < 2.0: n += 0.1 + (q[1] as Color).s
			if n > bn: bn = n; best = l[i][0]
		print("[g704-cut] ", k, " ", l.size(), " places, busiest ", best)
		var cam := Vector3.ZERO; var bd := -1.0
		for i in 16:
			var an := TAU * i / 16.0; var to := best + Vector3(cos(an) * 3.6, 1.3, sin(an) * 3.6)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(to, best + (to - best).normalized() * 0.5))
			var d := 99.0 if h.is_empty() else 3.6 - (h.position as Vector3).distance_to(to)
			var room := sp.intersect_ray(PhysicsRayQueryParameters3D.create(to, to + Vector3(cos(an), 0, sin(an)) * 3.0))
			if h.is_empty() and room.is_empty(): d += 1.0
			if d > bd: bd = d; cam = to
		_save(k, best, cam)
	get_tree().quit()
