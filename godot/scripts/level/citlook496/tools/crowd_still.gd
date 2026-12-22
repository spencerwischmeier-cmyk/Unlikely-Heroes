extends SceneTree
const C495 := preload("res://scripts/level/citlook495/citlook495.gd")
const C496 := preload("res://scripts/level/citlook496/citlook496.gd")
## citlook496 crowd still, on a plain floor. Kinds: panic (running), evac (luggage, on the move), kids (children with grown-ups).
## Add --no-citlook496 for the before picture.
## xvfb-run -a -s "-screen 0 1800x900x24" godot --path . --rendering-method gl_compatibility --resolution 1800x900 \
##    -s res://scripts/level/citlook496/tools/crowd_still.gd -- --draw309-pc <out.png> <panic|evac|kids>
const KINDS := ["cit_frog", "cit_bird", "cit_mole", "cit_goat"]
var f := 0
var a: Array = []

func _initialize() -> void:
	a = Array(OS.get_cmdline_user_args()).filter(func(s): return not String(s).begins_with("--"))
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.6, 0.66, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.75, 0.75)
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 25, 0); sun.shadow_enabled = true; root.add_child(sun)
	var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); (fl.mesh as PlaneMesh).size = Vector2(200, 200)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.55, 0.52, 0.48); fl.material_override = fm; root.add_child(fl)
	var kids: bool = a[1] == "kids"
	var clip: String = {panic = "run", evac = "carry", kids = "run2"}[a[1]]
	var n := 0
	for row in 2:
		for k in (6 if kids else 7):
			var sp: String = KINDS[(n + row) % 4]
			var kid: bool = kids and k % 2 == 1
			if kid: sp = ["cit_mole", "cit_frog"][(k / 2) % 2]
			var h := Node3D.new(); root.add_child(h)
			var m: Node3D = load("res://models/m54/%s.glb" % sp).instantiate(); h.add_child(m)
			h.scale = Vector3.ONE * (0.62 if kid else 1.0)
			h.position = Vector3((k - (2.5 if kids else 3.0)) * 1.35 + row * 0.65, 0, row * -1.7)
			h.rotation.y = 0.75
			C495._dress(h, sp, (n * 5 + row) % 6, [0, 1, 0, 2][n % 4], 0x7f7f7f7f)
			var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
			var p := {node = h, species = sp, ap = ap}
			if kid: C496.kid(h, sp)
			else: C496.crowd(p, n)
			var c := "run" if kid else C496.clip(p, clip)
			ap.play(c); ap.seek(fposmod(n * 0.618034, 1.0) * ap.current_animation_length, true); ap.pause()
			if p.has("g496"): m.position.y = float(p.g496.of.get(c, 0.0))
			elif C496.ON == false: m.position.y = float(preload("res://scripts/level/crowd256/crowd256.gd").OFFSET[sp].get(c, 0.0)) if not kid else 0.0
			if clip == "carry":
				var b := MeshInstance3D.new(); b.mesh = BoxMesh.new(); (b.mesh as BoxMesh).size = Vector3(0.62, 0.42, 0.26)
				var bm := StandardMaterial3D.new(); bm.albedo_color = [Color(0.62, 0.3, 0.2), Color(0.2, 0.42, 0.6), Color(0.75, 0.6, 0.25)][n % 3]
				b.material_override = bm; h.add_child(b); b.position = Vector3(0, 0.95, 0.42)
				C496.bag(p, b)
			n += 1
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 24.0
	cam.look_at_from_position(Vector3(0, 2.6, 10.5 if kids else 11.5), Vector3(0.0, 0.65, -0.6))

func _process(_d: float) -> bool:
	f += 1
	if f == 8: root.get_texture().get_image().save_png(a[0]); quit()
	return false
