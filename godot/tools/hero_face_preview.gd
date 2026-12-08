extends SceneTree
## Dome-suit pilot face check: one close-up per mood (scripts/chars/hero_face.gd).
##   xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 640x640 \
##       -s res://tools/hero_face_preview.gd -- --out=/abs/dir [--yaw=0.3] [--look=0.5,0]
const MOODS := ["neutral", "angry", "worried", "surprised", "happy", "hurt", "focused", "tired", "skeptical"]
var out := "/tmp/hero_face"
var yaw := 0.25
var lk := Vector2.ZERO
var cam: Camera3D
var hero: Node3D
var face: Node
var n := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--yaw="): yaw = float(a.substr(6))
		elif a.begins_with("--look="): var p := a.substr(7).split(","); lk = Vector2(float(p[0]), float(p[1]))
	DirAccess.make_dir_recursive_absolute(out)
	var r3 := Node3D.new(); root.add_child(r3)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.7, 0.85); env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = env; r3.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1, 0.84, 0.62); sun.light_energy = 1.6; sun.rotation = Vector3(-0.6, 0.5, 0); r3.add_child(sun)
	var m := Node3D.new(); m.scale = Vector3.ONE * 0.9; r3.add_child(m)
	hero = load("res://models/hero_dome.glb").instantiate(); m.add_child(hero)
	var ap := hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
	ap.play("idle"); ap.seek(0.0, true); ap.pause()
	cam = Camera3D.new(); cam.fov = 30; r3.add_child(cam)
	var c := Vector3(0, 1.30, 0.3)
	cam.position = c + Vector3(sin(yaw), 0.05, cos(yaw)) * 0.75; cam.look_at(c)

func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		preload("res://scripts/chars/hero_dome_fx.gd").attach(hero)
		face = preload("res://scripts/chars/hero_face.gd").attach(hero)
		face.set("look", lk); face.set("_next_blink", 99.0); face.set("_next_glance", 99.0)
		var c: Vector3 = (face as Node3D).global_transform * Vector3(0, 1.40, 0.34)
		cam.position = c + Vector3(sin(yaw), 0.04, cos(yaw)) * 0.6; cam.look_at(c)
	var i := n / 20 - 1
	if n > 2 and n % 20 == 0 and i >= 0:
		if i > 0: root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, MOODS[i - 1]])
		if i >= MOODS.size(): return true
		face.set("mood", MOODS[i])
	return false
