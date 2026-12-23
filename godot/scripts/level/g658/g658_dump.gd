extends Node
## g658, test only: `--g658-dump=<dir>` with `--g658-at=name:x,y,z[:az]` (repeat). Saves what stands within 8 m of each point (meshes, lights,
## decals, as built) to <dir>/<name>.scn and quits. The whole level does not fit in memory on Forward+ without a real GPU; one corner
## does: g658_bench.gd draws it. Run under xvfb GL with --draw309-pc --g658-force. The camera looks from the most open side unless az (degrees) is given.
const R := 8.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	var dir := ""; var at := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g658-dump="): dir = a.substr(12)
		if a.begins_with("--g658-at="):
			var s := a.substr(10).split(":"); var v := s[1].split(",")
			at.append([s[0], Vector3(float(v[0]), float(v[1]), float(v[2])), float(s[2]) if s.size() > 2 else NAN])
	DirAccess.make_dir_recursive_absolute(dir)
	var t := 0.0
	while t < 32.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	for e in at: _dump(dir, e[0], e[1], e[2])
	get_tree().quit()

func _dump(dir: String, nm: String, p: Vector3, az: float) -> void:
	var root := Node3D.new(); root.name = nm; var n := 0
	var sp: PhysicsDirectSpaceState3D = Game.level.get_world_3d().direct_space_state
	var best := -1.0; var dir_out := Vector3.BACK
	if not is_nan(az): dir_out = Vector3(sin(deg_to_rad(az)), 0, cos(deg_to_rad(az))); best = 5.0
	else:
		for k in 16:
			var d := Vector3(sin(k * TAU / 16), 0, cos(k * TAU / 16))
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + d * 7.0, 1))
			var l := 7.0 if h.is_empty() else p.distance_to(h.position)
			var e := p + d * minf(l - 0.4, 6.0)
			if sp.intersect_ray(PhysicsRayQueryParameters3D.create(e, e + Vector3.DOWN * 6.0, 1)).is_empty(): l *= 0.3      # (stand on something)
			if l > best + 0.1: best = l; dir_out = d
	root.set_meta("at", p); root.set_meta("eye", p + dir_out * minf(best - 0.4, 6.0) + Vector3(0, 0.6, 0))
	for g in Game.main.find_children("*", "VisualInstance3D", true, false):
		var v := g as VisualInstance3D
		if not v.is_visible_in_tree() or v is GPUParticles3D or v is CPUParticles3D or v is VoxelGI or v is ReflectionProbe or v is Label3D: continue
		var c: Node
		if v is Light3D:
			if v is DirectionalLight3D or v.global_position.distance_to(p) > R + 6.0: continue
		else:
			var b: AABB = v.global_transform * v.get_aabb()
			if b.size.length() > 900.0 or not b.grow(R).has_point(p): continue
		if v is MeshInstance3D:
			if (v as MeshInstance3D).mesh == null or v.skin != null: continue
			var m := MeshInstance3D.new(); m.mesh = v.mesh
			for i in v.mesh.get_surface_count(): m.set_surface_override_material(i, v.get_surface_override_material(i))
			c = m
		elif v is MultiMeshInstance3D: c = MultiMeshInstance3D.new(); c.multimesh = v.multimesh
		elif v is OmniLight3D or v is SpotLight3D or v is Decal:
			c = v.duplicate(0)
			for k in c.get_children(): c.remove_child(k); k.free()
			for k in c.get_groups(): c.remove_from_group(k)
			c.set_script(null)
			if v is Decal and v.has_meta(&"g658"): c.set_meta("g658", true)
		else: continue
		if v is GeometryInstance3D:
			c.material_override = v.material_override; c.material_overlay = v.material_overlay; c.cast_shadow = v.cast_shadow; c.transparency = v.transparency
		c.name = "n%d" % n; n += 1
		root.add_child(c); c.owner = root; c.transform = v.global_transform
	var ps := PackedScene.new()
	var e := ps.pack(root)
	if e == OK: e = ResourceSaver.save(ps, "%s/%s.scn" % [dir, nm], ResourceSaver.FLAG_COMPRESS)
	print("[g658-dump] %s: %d pieces, %s" % [nm, n, error_string(e)])
	root.free()
