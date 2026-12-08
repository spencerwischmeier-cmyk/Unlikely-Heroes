extends SceneTree
## Frame strip of Vesk clips without the level: one row per clip, N poses across (side view).
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 1400x900 -s res://tools/vesk_clip_sheet.gd -- \
##       --out=/abs/sheet.png --clips=walk,run,stop [--n=6] [--lib=res://models/vesk_moves.res] [--yaw=1.57]
## Clips are looked up in vesk.glb first, then in the move library.

var out := "/tmp/vesk_sheet.png"
var clips := PackedStringArray(["idle"])
var count := 6
var lib_path: String = preload("res://scripts/hero_pick.gd").moves()
var yaw := PI * 0.5
var frame := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--clips="): clips = a.substr(8).split(",")
		elif a.begins_with("--n="): count = int(a.substr(4))
		elif a.begins_with("--lib="): lib_path = a.substr(6)
		elif a.begins_with("--yaw="): yaw = float(a.substr(6))
	var r3 := Node3D.new(); root.add_child(r3)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.7, 0.75, 0.85); env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new(); we.environment = env; r3.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_energy = 1.3; sun.rotation = Vector3(-0.7, 0.4, 0); r3.add_child(sun)
	var lib: AnimationLibrary = load(lib_path) if ResourceLoader.exists(lib_path) else null
	var gap := 1.25
	for row in clips.size():
		for k in count:
			var h: Node3D = load(preload("res://scripts/hero_pick.gd").model()).instantiate()
			r3.add_child(h)
			h.position = Vector3((k - (count - 1) * 0.5) * gap, -row * 2.0, 0)
			h.rotation.y = yaw
			var ap: AnimationPlayer = h.find_child("AnimationPlayer", true, false)
			var name := clips[row]
			if not ap.has_animation(name) and lib and lib.has_animation(name):
				ap.add_animation_library("m", lib); name = "m/" + name
			if not ap.has_animation(name): push_error("no clip " + clips[row]); continue
			var len := ap.get_animation(name).length
			ap.play(name); ap.seek(len * k / float(maxi(1, count - 1 if ap.get_animation(name).loop_mode == Animation.LOOP_NONE else count)), true)
			ap.pause()
	var cam := Camera3D.new(); r3.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(clips.size() * 2.0, count * gap * 0.62)
	cam.position = Vector3(0, 0.85 - (clips.size() - 1) * 1.0, 10)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 8:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
