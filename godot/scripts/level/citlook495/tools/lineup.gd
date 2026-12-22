extends SceneTree
const C := preload("res://scripts/level/citlook495/citlook495.gd")
## citlook495 lineup still: every outfit (columns) of every kind (rows) wearing item <wear> (0 = nothing), or with
## `wear` = "frog|bird|mole|goat" the heads of that kind with each item from the front, side and back.
## xvfb-run -a -s "-screen 0 1800x1100x24" godot --path . --rendering-method gl_compatibility --resolution 1800x1100 (heads: 1800x460) \
##    -s res://scripts/level/citlook495/tools/lineup.gd -- --draw309-pc <out.png> <wear|kind> [clip] [time]
var f := 0
var a: Array = []

func _initialize() -> void:
	a = Array(OS.get_cmdline_user_args()).filter(func(s): return not String(s).begins_with("--"))
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.6, 0.66, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.75, 0.75)
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 25, 0); root.add_child(sun)
	var close: bool = not a[1].is_valid_int()
	var r := 0
	for sp in ["cit_frog", "cit_bird", "cit_mole", "cit_goat"]:
		if close and sp != "cit_" + a[1]: continue
		for k in 6:
			var h := Node3D.new(); root.add_child(h)
			var m: Node3D = load("res://models/%s/%s.glb" % ["citizens" if close else "m54", sp]).instantiate(); h.add_child(m)
			var top: float = {cit_frog = 1.42, cit_bird = 1.65, cit_mole = 1.2, cit_goat = 1.5}[sp]
			h.position = Vector3(k * 0.9 - 2.25, -top, 0) if close else Vector3(k * 1.5 - 3.75, -r * 2.1, 0)
			h.rotation.y = [0.35, 1.5, 2.8][k % 3] if close else 0.35
			C._dress(h, sp, (k + r) % 6 if close else k, k / 3 + 1 if close else int(a[1]), 0x7f7f7f7f)
			var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
			ap.play(a[2] if a.size() > 2 else "idle"); ap.seek(float(a[3]) if a.size() > 3 else 0.5, true)
		r += 1
	var cam := Camera3D.new(); root.add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.35 if close else 8.6
	var cy := -0.1 if close else -2.2
	cam.look_at_from_position(Vector3(0, cy + (1.0 if close else 0.0), 13), Vector3(0, cy, 0))

func _process(_d: float) -> bool:
	f += 1
	if f == 6: root.get_texture().get_image().save_png(a[0]); quit()
	return false
