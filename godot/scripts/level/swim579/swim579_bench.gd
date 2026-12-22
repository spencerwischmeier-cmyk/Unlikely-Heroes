extends SceneTree
## swim579 bench (test tool, no level): four painted blocks ride up and turn, the camera and the light ride along, so every
## picture should be the same. Prints how much the pictures differ with the shared materials and with swim579's copies.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 -s res://scripts/level/swim579/swim579_bench.gd -- --out=<dir>
const S := preload("res://scripts/systems/swim579.gd")
const L47 := preload("res://scripts/level/look47/look47_mats.gd")
const RIDE := [0.0, 0.35, 0.8, 1.7, 3.1]     # m up; and as many tenths of a radian round
var out := "/tmp/o/swim"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _mats() -> Array:
	var pit := NoiseTexture2D.new(); pit.as_normal_map = true; pit.seamless = true; pit.noise = FastNoiseLite.new()
	var r := [load("res://scripts/mats.gd").deck(), L47.steel("rusty")]
	for p in ["painted_steel", "kitbash"]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % p); m.set_shader_parameter("pit_nrm", pit); r.append(m)
	return r

func _run() -> void:
	var w := Node3D.new(); root.add_child(w)
	var ride := Node3D.new(); w.add_child(ride)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.3, 0.36, 0.44); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.75, 0.8); we.environment = e; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); ride.add_child(sun)
	var blocks: Array[MeshInstance3D] = []
	for i in 4:
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(1.8, 1.2, 1.8); mi.mesh = b
		mi.position = Vector3((i - 1.5) * 2.1, 0, 0); ride.add_child(mi); blocks.append(mi)
	var cam := Camera3D.new(); cam.fov = 60.0; cam.position = Vector3(0, 2.6, 5.4); cam.rotation_degrees = Vector3(-24, 0, 0); ride.add_child(cam); cam.current = true
	var ms := _mats()
	for fixed: bool in [false, true]:
		ride.transform = Transform3D.IDENTITY
		for i in 4:
			blocks[i].material_override = ms[i]
			if fixed: S.apply(blocks[i])
		var first: Image = null; var sum := [0.0, 0.0, 0.0, 0.0]; var cnt := [0, 0, 0, 0]
		for k in RIDE.size():
			ride.position.y = RIDE[k]; ride.rotation.y = RIDE[k] * 0.1
			for f in 12: await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.save_png("%s/%s_%d.png" % [out, "after" if fixed else "before", k])
			if first == null: first = im; continue
			for y in range(0, im.get_height(), 3):
				for x in range(0, im.get_width(), 3):
					var c := x * 4 / im.get_width()
					sum[c] += absf(im.get_pixel(x, y).get_luminance() - first.get_pixel(x, y).get_luminance()); cnt[c] += 1
		for c in 4: print("[swim579] %s %s: pictures differ by %.4f" % ["after" if fixed else "before", ["triplanar", "look47", "painted_steel", "kitbash"][c], sum[c] / cnt[c]])
	quit()
