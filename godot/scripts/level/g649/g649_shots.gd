extends SceneTree
## g649 stills (dev only), Dodger on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g649/g649_shots.gd -- --quality=pc --shots=<prefix> [--no-g649] [--g649-only=0,3]
## Writes <prefix>.png, a sheet of eight: front, eye, pod, back; antenna, flames, drooping lid, the player's usual distance.
const W := 640
const H := 520
const VIEWS := [      # aim, from, distance, fov, face
	[Vector3(0, 0, 0), Vector3(0.55, 0.2, 1), 1.75, 40.0, "neutral"],
	[Vector3(0, 0, 0.25), Vector3(-0.35, 0.12, 1), 0.62, 40.0, "neutral"],
	[Vector3(0.47, -0.12, 0), Vector3(0.7, 0.1, 0.8), 0.72, 40.0, "neutral"],
	[Vector3(0, 0, 0), Vector3(-0.6, 0.35, -1), 1.75, 40.0, "neutral"],
	[Vector3(0, 0.33, 0), Vector3(-0.4, 0.45, 1), 0.7, 40.0, "neutral"],
	[Vector3(0.483, -0.36, 0), Vector3(0.3, 0.05, 1), 0.55, 40.0, "happy"],
	[Vector3(0, 0, 0.25), Vector3(0.3, 0.2, 1), 0.75, 40.0, "smug"],
	[Vector3(0, 0, 0), Vector3(0.5, 0.05, 1), 4.2, 50.0, "neutral"],
]
var cam: Camera3D

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/g649"; var only: Array = range(VIEWS.size())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): pre = a.get_slice("=", 1)
		elif a.begins_with("--g649-only="): only = Array(a.get_slice("=", 1).split(",")).map(func(x): return int(x))
	seed(5)
	root.size = Vector2i(W, H)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var bm := BoxMesh.new(); bm.size = Vector3(80, 1, 80)
	var fl := MeshInstance3D.new(); fl.mesh = bm; fl.position.y = -1.6; w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); fl.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.current = true; cam.near = 0.02
	var d: Node3D = load("res://scripts/cutscene/drone_actor.gd").new(); w.add_child(d)
	d.hover = 1.0
	var sun: DirectionalLight3D = w.find_children("*", "DirectionalLight3D", true, false)[0]
	var s := sun.global_basis.z; d.rotation.y = atan2(s.x, s.z) + 0.5      # the sun over his shoulder
	var out := Image.create(W * 4, H * 2, false, Image.FORMAT_RGB8)
	for i: int in only:
		var v: Array = VIEWS[i]
		d.emote(v[4], 99.0)
		RenderingServer.render_loop_enabled = false
		for k in 40: d.t = 0.0; d._bob_t = 0.0; d._blink = 3.0; d._wander_t = 9.0; d._wander = Vector2.ZERO; await process_frame
		d.set_process(false); d.model.position = Vector3.ZERO; d.model.rotation = Vector3.ZERO
		cam.fov = v[3]; cam.global_position = d.global_transform * (v[0] + (v[1] as Vector3).normalized() * v[2]); cam.look_at(d.global_transform * (v[0] as Vector3)); cam.reset_physics_interpolation(); d.model.reset_physics_interpolation()
		RenderingServer.render_loop_enabled = true
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((i % 4) * W, (i / 4) * H))
		d.set_process(true)
	out.save_png(pre + ".png"); print("[g649] saved ", pre, ".png")
	quit()
