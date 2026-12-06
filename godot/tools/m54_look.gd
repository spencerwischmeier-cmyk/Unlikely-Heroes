extends SceneTree
## model54 look sheet: lays glb models side by side under a Skyharbor-like light and saves one still.
##   xvfb-run -a godot --path godot --rendering-method gl_compatibility --resolution 1280x720 -s res://tools/m54_look.gd -- --out=/abs/x.png --models=res://a.glb,res://b.glb [--cam=0,1.6,6,0,0.8,0] [--rot=30] [--spacing=1.8]
var out := "/tmp/m54_look.png"
var models: PackedStringArray = []
var cam_a: Array = [0.0, 1.6, 6.0, 0.0, 0.8, 0.0]
var rot := 30.0
var spacing := 1.8
var lift := PackedFloat64Array()
var n := 0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--models="): models = a.substr(9).split(",")
		elif a.begins_with("--cam="): cam_a = Array(a.substr(6).split_floats(","))
		elif a.begins_with("--rot="): rot = float(a.substr(6))
		elif a.begins_with("--spacing="): spacing = float(a.substr(10))
		elif a.begins_with("--lift="): lift = a.substr(7).split_floats(",")
	var r := Node3D.new(); root.add_child(r)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.7, 0.85); env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = env; r.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1, 0.84, 0.62); sun.light_energy = 1.6; sun.rotation = Vector3(-0.6, 0.7, 0); r.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.62, 0.58, 0.52); fl.material_override = fm; r.add_child(fl)
	var x0 := -spacing * (models.size() - 1) * 0.5
	for i in models.size():
		var m: Node3D = load(models[i]).instantiate()
		m.position = Vector3(x0 + i * spacing, lift[i] if i < lift.size() else 0.0, 0); m.rotation_degrees.y = rot
		r.add_child(m)
	var cam := Camera3D.new(); cam.fov = 40; r.add_child(cam)
	var p := Vector3(cam_a[0], cam_a[1], cam_a[2]); cam.transform = Transform3D(Basis.looking_at(Vector3(cam_a[3], cam_a[4], cam_a[5]) - p), p)
func _process(_d: float) -> bool:
	n += 1
	if n == 8:
		root.get_viewport().get_texture().get_image().save_png(out); print("saved ", out); quit()
	return false
