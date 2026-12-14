extends SceneTree
const SL := preload("res://scripts/level/sitlean373/sitlean373.gd")
## sitlean373 pose stills: the four citizens side by side (side view and 3/4 view) in a clip at a few times.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-method gl_compatibility --resolution 1600x900 \
##    -s res://scripts/level/sitlean373/tools/clip_stills.gd -- <out_dir> <clip> [t,t,..] [seat_h]
var out := ""
var clip := ""
var times: Array = []
var seat_h := 0.45
var people: Array = []
var cam: Camera3D
var frame := 0
var step := 0
var views := ["sideL", "sideR", "q"]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]; clip = a[1]
	times = Array(a[2].split(",")) if a.size() > 2 else ["0.5"]
	if a.size() > 3: seat_h = float(a[3])
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); root.add_child(sun)
	var floor_ := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); floor_.mesh = pm; root.add_child(floor_)
	var i := 0
	for sp in ["goat", "bird", "frog", "mole"]:
		var m: Node3D = load("res://models/citizens/cit_%s.glb" % sp).instantiate()
		root.add_child(m)
		m.position = Vector3(i * 1.6 - 2.4, 0, 0)
		m.rotation.y = PI if a.size() > 4 and a[4] == "back" else 0.0
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		var lib: AnimationLibrary = load("res://models/citizens/sitlean_%s.res" % sp)
		ap.add_animation_library("sl", lib)
		var fit: Dictionary = lib.get_meta("fit")
		var f: Dictionary = fit.get(clip.trim_prefix("sl/"), {})
		if clip.begins_with("sl/sit"):
			# the real kit bench, two citizens to a bench (seats at +-0.4 m), placed by sitlean373's own solver
			var bx := (i / 2) * 2.6 - 1.3
			var sx := -0.4 if i % 2 == 0 else 0.4
			if i % 2 == 0:
				var bench: Node3D = load("res://models/kit/bench.glb").instantiate(); root.add_child(bench)
				bench.position = Vector3(bx, 0, 0)
			var g := { seat_y = 0.47, back_z = -0.28, front_z = 0.14, top_y = 0.96 }
			var sl := { seat_h = g.seat_y, back_d = g.front_z + 0.65 - g.back_z, depth = g.front_z - g.back_z, hb = g.top_y }
			var off: Vector2 = SL.solve_seat(f, 1.0, sl)
			var zb: float = float(sl.back_d) - off.y
			m.position = Vector3(bx + sx, off.x, g.back_z + zb)
		elif clip.begins_with("sl/lean"):
			var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.9, 1.05, 0.12); b.mesh = bm
			root.add_child(b)
			b.position = Vector3(m.position.x, 0.525, -0.42 - 0.06)
			var walls: Array = []
			var y := 0.075
			while y < 1.05: walls.append([y, 0.42]); y += 0.05
			var u: float = SL.solve_lean(f, 1.0, walls)
			m.position.z = -u if not is_nan(u) else 0.0
			if is_nan(u): print("lean: %s can't lean on a 1.05 m wall" % sp)
		people.append(ap)
		i += 1
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 40

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 3: return false
	var ti := step / views.size()
	var vi := step % views.size()
	if ti >= times.size(): quit(); return true
	if frame % 3 == 0:
		var t := float(times[ti])
		for ap in people:
			(ap as AnimationPlayer).play(clip); (ap as AnimationPlayer).seek(t, true)
		if views[vi] == "sideR": cam.look_at_from_position(Vector3(4.6, 0.8, 0.0), Vector3(1.7, 0.6, 0))
		elif views[vi] == "sideL": cam.look_at_from_position(Vector3(-4.6, 0.9, 0.0), Vector3(-1.7, 0.7, 0))
		else: cam.look_at_from_position(Vector3(3.5, 2.0, 6.5), Vector3(0, 0.7, 0))
	if frame % 3 == 2:
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%s_%s.png" % [out, clip.replace("/", "_"), times[ti], views[vi]])
		step += 1
	return false
