## g640 bench, no level: a chaos.gd fire column, the mast beam and an updraft as the PC's own renderer draws them. --cam=ex,ey,ez,tx,ty,tz[+...]
##   xvfb-run godot --path . --rendering-method forward_plus -s res://scripts/level/g640/g640_bench.gd -- --quality=pc --out=/tmp/x --fog=1 --soft=1 --glow=1 --cam=0,1.7,6,0,2,0 [--no-g640]
extends SceneTree

var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a: args[a.get_slice("=",0).substr(2)] = a.get_slice("=",1)
	_run.call_deferred()
func box(w, s, p, c):
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.position = p; w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = c; mi.material_override = gm
func _run() -> void:
	seed(3); root.size = Vector2i(800, 600)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = args.has("fog")
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	box(w, Vector3(120,1,120), Vector3(0,-0.5,0), Color(0.5,0.42,0.34)); box(w, Vector3(6,5,0.4), Vector3(-6,2.5,-1), Color(0.6,0.55,0.5))
	for i in 6: box(w, Vector3(0.6,3,0.6), Vector3(-5+i*2,1.5,-7), Color(0.2,0.5,0.6) if i%2 else Color(0.8,0.3,0.2))
	var ch: Node3D = load("res://scripts/level/layout/chaos.gd").new()
	var sz := float(args.get("size","1.2"))
	ch.column(Vector3(0, 0.1, 0), sz, 26.0)
	var hide: PackedStringArray = args.get("hide","").split(",")
	for c in ch.get_children():
		if c is OmniLight3D and false: continue
		ch.remove_child(c); w.add_child(c)
		var k := "other"
		if c is GPUParticles3D:
			c.use_fixed_seed = true; c.seed = 7
			k = ["fire","embers","smoke"][mini(2, int(c.get_meta("k", 0)))]
			var m = c.draw_pass_1.material
			if m is ShaderMaterial:
				k = "smoke" if "smoke" in m.shader.resource_path else "fire"
				if k == "smoke" and args.has("soft"): m.set_shader_parameter("soft_k", 0.5)
			else: k = "embers"
		elif c is FogVolume: k = "fogv"
		elif c is MeshInstance3D: k = "haze"
		elif c is Decal: k = "scorch"
		if k in hide: c.visible = false
		if k == "haze" and args.has("prio"): c.material_override.render_priority = -1
	if args.has("glow"):
		var B = load("res://scripts/level/beam562/beam562.gd")
		var bm := ShaderMaterial.new(); bm.shader = Shader.new(); bm.shader.code = B.beam_code(""); bm.set_shader_parameter("power", 0.6)
		var cm := CylinderMesh.new(); cm.bottom_radius = 0.5; cm.top_radius = 2.6; cm.height = 50; cm.cap_top = false; cm.cap_bottom = false; B.cone(cm)
		var b := MeshInstance3D.new(); b.mesh = cm; b.material_override = bm; b.position = Vector3(20, 14, -40); b.rotation_degrees = Vector3(0, 0, 60); w.add_child(b)
		var u := MeshInstance3D.new(); var uc := CylinderMesh.new(); uc.top_radius = 1.4; uc.bottom_radius = 1.4; uc.height = 7; uc.cap_top = false; uc.cap_bottom = false; u.mesh = uc
		u.material_override = load("res://scripts/level/terrace/tkit.gd")._column_mat(); u.position = Vector3(9, 3.5, -8); w.add_child(u)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 65; cam.current = true
	var n := 0
	for v in args.cam.split("+"):
		var f: PackedFloat64Array = v.split_floats(",")
		cam.position = Vector3(f[0],f[1],f[2]); cam.look_at(Vector3(f[3],f[4],f[5]))
		for i in (45 if n == 0 else 14): await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%d.png" % [args.out, n]); n += 1
	print("[b] saved ", RenderingServer.get_current_rendering_method()); quit()
