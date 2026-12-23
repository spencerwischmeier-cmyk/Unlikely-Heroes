extends SceneTree
## g749 bench (test tool, no level): the Roof Gardens' water under the game's own sky, sun and grade on Forward+, as the game draws it
## (TAA, mip bias -0.5) and beside it a picture of twice the size, shrunk (<name>_<frame>p.png).
## No MSAA: the cloud's software renderer hands shaders an empty depth picture with it, and the water then looks metres deep.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 64x64 --fixed-fps 60 \
##     -s res://scripts/level/g749/g749_bench.gd -- --quality=pc --out=<dir> [--views=pond,far] [--frames=6] [--size=1280x720] [--perfect=0]
## The camera slides 1 cm a frame, so detail finer than a pixel shows as a difference between the frames.
class Fake extends Node3D:
	var env: Environment; var sun: DirectionalLight3D; var mat_dark: Material
	var checkpoints := []; var crate_spots := []; var pickup_spots := []; var debug_spots := {}; var heights := {}; var islands := {}; var rails := []
	var start_pos := Vector3.ZERO; var start_yaw := 0.0
	func island(_n, r: Rect2, y: float, _c = null, _t = 0.0) -> void:
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(r.size.x, 0.5, r.size.y); mi.mesh = b; mi.position = Vector3(r.get_center().x, y - 0.25, r.get_center().y); add_child(mi)
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.5, 0.45, 0.38); mi.material_override = m
	func railing(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null) -> void: pass
	func prop(_n = null, _p = null, _yaw = 0.0, _s = 1.0, _c = true): return null
	func hint_sign(_t = null, _p = null, _y = 0.0) -> void: pass
	func hook(_a = null, _b = null, _c = null) -> void: pass
	func rail(_a = null, _b = null, _c = null, _d = null) -> void: pass
const VIEWS := {      # eye, target
	"channel": [Vector3(-38.5, 10.0, -6.2), Vector3(-39.3, 9.0, -7.4)],
	"along": [Vector3(-39.6, 10.7, 1.4), Vector3(-39.3, 9.2, -6.0)],
	"corner": [Vector3(-37.2, 10.6, 3.0), Vector3(-39.6, 9.2, 0.6)],
	"pond": [Vector3(-39.9, 10.3, -45.0), Vector3(-41.2, 9.1, -43.9)],
	"pondfar": [Vector3(-36.0, 11.0, -33.0), Vector3(-41.5, 9.3, -43.0)],
	"stream": [Vector3(-44.0, 10.6, -38.8), Vector3(-46.6, 9.2, -36.5)],
	"grove": [Vector3(-39.0, 12.2, -67.2), Vector3(-41.5, 10.6, -69.45)],
}
var args := OS.get_cmdline_user_args()
var out := _a("--out", "/tmp/g749")

func _a(key: String, d := "") -> String:
	for a in args: if a.begins_with(key + "="): return a.substr(key.length() + 1)
	return d

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var w := Fake.new(); w.name = "Level"; root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new(); mn._build_environment()
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	w.env = mn.env; w.sun = mn.sun; w.mat_dark = StandardMaterial3D.new()
	root.get_node("Game").main = w; root.get_node("Game").level = w
	for x in ["sdfgi_enabled", "volumetric_fog_enabled", "ssil_enabled", "ssao_enabled", "ssr_enabled"]: w.env.set(x, false)      # slow on a processor, and not in the water's own shader
	w.env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	root.disable_3d = true
	w.sun.shadow_enabled = args.has("--shadows")
	var G = load("res://scripts/level/areas/gardens.gd"); var K = load("res://scripts/level/gardens/garden_kit.gd").new(w); w.set_meta("garden_kit", K)
	var life: Node3D = load("res://scripts/level/gardens/garden_life.gd").new(); w.add_child(life)
	G._gardens(w, K, life); G._conservatory(w, K, life); G._hive_grove(w, K, life); K.flush()
	load("res://scripts/level/gardens/gardens_look.gd").build(w)
	var sz := _a("--size", "1280x720").split("x"); var size := Vector2i(int(sz[0]), int(sz[1]))
	var svs: Array[SubViewport] = []; var cams: Array[Camera3D] = []
	for big in (2 if _a("--perfect", "1") == "1" else 1):
		var sv := SubViewport.new(); sv.world_3d = root.world_3d; sv.size = size * (1 + big); sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if big: sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		else: sv.use_taa = true; sv.texture_mipmap_bias = -0.5
		root.add_child(sv); var cam := Camera3D.new(); cam.fov = 60; cam.near = 0.05; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; sv.add_child(cam); svs.append(sv); cams.append(cam)
	# --both: every view with the old water too (<name>_<frame>o.png). The surfaces are the new ones; the old code doesn't read their UV
	var now := (K.water_mat as ShaderMaterial).shader.code
	var old: String = load("res://scripts/level/i658/i658.gd").extend((load("res://shaders/water_hd.gdshader") as Shader).code)
	for i in 200: await process_frame       # the grass, the lights and the spray settle
	print("[g749] built at %d s" % (Time.get_ticks_msec() / 1000))
	for job in _a("--views", ",".join(VIEWS.keys())).split(",").size() * (2 if args.has("--both") else 1):
		var names := _a("--views", ",".join(VIEWS.keys())).split(",")
		var v := names[job % names.size()]; var was := job >= names.size()
		if job == names.size(): (K.water_mat as ShaderMaterial).shader.code = old
		var eye: Vector3 = VIEWS[v][0]; var at: Vector3 = VIEWS[v][1]
		var side := (at - eye).cross(Vector3.UP).normalized() * 0.01
		var warm := 8; var frames := int(_a("--frames", "4"))
		for f in warm + frames:
			for i in svs.size():
				cams[i].look_at_from_position(eye + side * f, at + side * f)
				svs[i].render_target_update_mode = SubViewport.UPDATE_ONCE if i == 0 or f >= warm else SubViewport.UPDATE_DISABLED
			await process_frame
			await RenderingServer.frame_post_draw
			if args.has("--times"): print("[g749] frame %d at %d ms" % [f, Time.get_ticks_msec()])
			if f < warm: continue
			for i in svs.size():
				var im := svs[i].get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
				if i: im.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
				im.save_png("%s/%s_%02d%s.png" % [out, v, f - warm, ("p" if i else "") + ("o" if was else "")])
		print("[g749] %s done at %d s" % [v + (" (old)" if was else ""), Time.get_ticks_msec() / 1000])
	quit()
