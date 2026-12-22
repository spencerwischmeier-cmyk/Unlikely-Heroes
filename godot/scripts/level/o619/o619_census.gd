extends Node
## o619 census (test only, an autoload from override.cfg): every see-through particle emitter in the built level and the camera's path.
## `--o619-census=<file>`: emitters at 45 s of play and again at the end, the camera twice a second. Read by manager/o619/tools/cover.py
var out := ""
var cams: Array = []
var ems := {}
var t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o619-census="): out = a.get_slice("=", 1)
	if out == "": queue_free(); return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tm := Timer.new(); tm.wait_time = 0.5; tm.autostart = true; tm.timeout.connect(_tick); add_child(tm)

func _tick() -> void:
	t += 0.5
	var c := get_viewport().get_camera_3d()
	if c == null or get_tree().current_scene == null: return
	var g := c.global_transform; var q := g.basis.get_rotation_quaternion()
	cams.append([snappedf(t, 0.5), g.origin.x, g.origin.y, g.origin.z, q.x, q.y, q.z, q.w, c.fov])
	if fmod(t, 20.0) < 0.4: _scan(); _save()

func _scan() -> void:
	for k in ["GPUParticles3D", "CPUParticles3D"]:
		for n in get_tree().root.find_children("*", k, true, false):
			var p := n as GeometryInstance3D
			if n.get_parent().name == "FX": continue
			var me: Mesh = p.draw_pass_1 if n is GPUParticles3D else p.mesh
			var m: Material = p.material_override if p.material_override else (me.surface_get_material(0) if me and me.get_surface_count() else null)
			if m == null: continue
			var kind := "base"
			if m is ShaderMaterial: kind = m.shader.resource_path.get_file() if m.shader.resource_path != "" else "code"
			elif m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			elif m.blend_mode == BaseMaterial3D.BLEND_MODE_ADD: kind = "base_add"
			var d := { path = str(n.get_path()), kind = kind, lit = m is BaseMaterial3D and m.shading_mode != 0, vis = p.is_visible_in_tree(), on = n.emitting,
				pos = p.global_position, bas = p.global_basis.get_scale().x, amount = n.amount, life = n.lifetime, end = p.visibility_range_end, size = me.get_aabb().size }
			var s = n.process_material if n is GPUParticles3D else n
			if n is GPUParticles3D and not s is ParticleProcessMaterial: continue
			d.dir = s.direction; d.spread = s.spread; d.v0 = s.initial_velocity_min; d.v1 = s.initial_velocity_max; d.grav = s.gravity
			d.s0 = s.scale_min if n is GPUParticles3D else s.scale_amount_min; d.s1 = s.scale_max if n is GPUParticles3D else s.scale_amount_max
			var cv = (s.scale_curve.curve if s.scale_curve is CurveTexture else null) if n is GPUParticles3D else s.scale_amount_curve
			d.cv = range(11).map(func(i): return cv.sample(i / 10.0) if cv else 1.0)
			var gr = (s.color_ramp.gradient if s.color_ramp is GradientTexture1D else null) if n is GPUParticles3D else s.color_ramp
			d.al = range(11).map(func(i): return gr.sample(i / 10.0).a if gr else 1.0)
			d.er = s.emission_sphere_radius if s.emission_shape in [1, 2] else 0.0
			d.box = s.emission_box_extents if s.emission_shape == 3 else Vector3.ZERO
			if m is ShaderMaterial and m.shader.resource_path != "": d.soft = m.get_shader_parameter("soft_k")
			for x in d: if d[x] is Vector3: d[x] = [d[x].x, d[x].y, d[x].z]
			ems[n.get_instance_id()] = d

func _save() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify({ cams = cams, ems = ems.values() })); f.close()
