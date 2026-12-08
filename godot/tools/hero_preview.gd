extends SceneTree
## Masked dome-suit hero look check, without the level:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 960x720 \
##       -s res://tools/hero_preview.gd -- --out=/abs/dir [--clip=idle] [--t=0.5] [--hero-vesk]
## Saves front, three-quarter, side, back and a face close-up.
const HeroPick := preload("res://scripts/hero_pick.gd")
var out := "/tmp/hero_preview"
var clip := "idle"
var at := 0.5
var cam: Camera3D
var model: Node3D
var n := 0
var hero: Node3D
var shots := [["front", 0.0, 3.2, 0.9], ["three_q", 0.6, 3.2, 0.9], ["side", 1.5708, 3.2, 0.9], ["back", PI, 3.2, 0.9], ["face", 0.25, 1.1, 1.25]]

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--clip="): clip = a.substr(7)
		elif a.begins_with("--t="): at = float(a.substr(4))
	DirAccess.make_dir_recursive_absolute(out)
	var r3 := Node3D.new(); root.add_child(r3)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.7, 0.85); env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = env; r3.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1, 0.84, 0.62); sun.light_energy = 1.6; sun.shadow_enabled = true
	sun.rotation = Vector3(-0.7, 0.6, 0); r3.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.light_color = Color(0.6, 0.75, 1); fill.light_energy = 0.5; fill.rotation = Vector3(-0.3, -2.4, 0); r3.add_child(fill)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm; r3.add_child(fl)
	model = Node3D.new(); r3.add_child(model); model.scale = Vector3.ONE * 0.9
	var h: Node3D = load(HeroPick.model()).instantiate(); model.add_child(h)
	hero = h
	var ap := h.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation(clip):
		ap.play(clip); ap.seek(at, true); ap.pause()
	else:
		var lib: AnimationLibrary = load(HeroPick.moves()) if ResourceLoader.exists(HeroPick.moves()) else null
		if ap and lib and lib.has_animation(clip):
			ap.add_animation_library("m", lib); ap.play("m/" + clip); ap.seek(at, true); ap.pause()
	cam = Camera3D.new(); cam.fov = 35; r3.add_child(cam)

func _process(_d: float) -> bool:
	n += 1
	if n == 2 and HeroPick.dome(): preload("res://scripts/chars/hero_dome_fx.gd").attach(hero)
	var i := n / 6 - 1
	if n % 6 == 0 and i >= 0 and i <= shots.size():
		if i > 0:
			var s: Array = shots[i - 1]
			root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		if i < shots.size():
			var s: Array = shots[i]
			var yaw: float = s[1]; var d: float = s[2]; var hy: float = s[3]
			cam.position = Vector3(sin(yaw) * d, hy + 0.1, cos(yaw) * d)
			cam.look_at(Vector3(0, hy, 0))
		else:
			return true
	return false
