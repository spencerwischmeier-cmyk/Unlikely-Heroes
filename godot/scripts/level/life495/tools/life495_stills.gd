extends SceneTree
## life495 pose stills (no level: under xvfb the freed level draws at ~1 fps). The real citizen models and clips, placed as
## life495 places them: a chat pair GAP apart facing each other, a third joining (triangle), a cargo hand-over (HAND_GAP,
## both in the carry clip, the crate where life495_cargo.gd holds it), and a greeting (a stander waving at a walker).
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility --resolution 1280x720 \
##    -s res://scripts/level/life495/tools/life495_stills.gd -- <out_dir>
const L5 := preload("res://scripts/level/life495/life495.gd")
const CG := preload("res://scripts/level/life495/life495_cargo.gd")
var out := ""
var cam: Camera3D
var frame := 0
var shots := [
	# name, camera pos, look at
	["chat_pair_side", Vector3(-3.0, 1.5, 3.2), Vector3(-3.0, 1.0, 0.0)],
	["chat_three_q", Vector3(1.2, 2.2, 3.4), Vector3(0.6, 0.9, 0.0)],
	["handover_side", Vector3(3.9, 1.3, 2.6), Vector3(3.9, 0.95, 0.0)],
	["handover_top", Vector3(3.9, 3.4, 0.6), Vector3(3.9, 0.9, 0.0)],
	["greet", Vector3(7.6, 1.6, 3.4), Vector3(7.6, 1.0, 0.0)],
]
var si := 0

func _person(sp: String, at: Vector3, face_to: Vector3, clip: String, t: float) -> Node3D:
	var m: Node3D = load("res://models/citizens/cit_%s.glb" % sp).instantiate()
	root.add_child(m)
	m.position = at
	var d := face_to - at
	m.rotation.y = atan2(d.x, d.z)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	if ap and ap.has_animation(clip):
		ap.play(clip); ap.seek(t, true); ap.pause()
	return m

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else "/tmp/life495_stills"
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); root.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; root.add_child(fl)
	# chat pair (GAP)
	var a0 := Vector3(-3.0 - L5.GAP * 0.5, 0, 0); var a1 := Vector3(-3.0 + L5.GAP * 0.5, 0, 0)
	_person("frog", a0, a1, "idle", 0.4); _person("goat", a1, a0, "idle", 1.7)
	# three (the third at the pair's middle + side * GAP * 0.9, facing the middle)
	var b0 := Vector3(0.6 - L5.GAP * 0.5, 0, 0); var b1 := Vector3(0.6 + L5.GAP * 0.5, 0, 0)
	var mid := (b0 + b1) * 0.5; var b2 := mid + Vector3(0, 0, 1) * L5.GAP * 0.9
	var cen := (b0 + b1 + b2) / 3.0
	_person("bird", b0, cen, "idle", 0.2); _person("mole", b1, cen, "idle", 1.1); _person("goat", b2, cen, "wave", 0.6)
	# hand-over: two frogs HAND_GAP apart, both carry; the crate in the giver's arms (life495_cargo._hold)
	var h0 := Vector3(3.9 - CG.HAND_GAP * 0.5, 0, 0); var h1 := Vector3(3.9 + CG.HAND_GAP * 0.5, 0, 0)
	var giver := _person("frog", h0, h1, "carry", 0.5); _person("frog", h1, h0, "carry", 0.9)
	var crate := Node3D.new(); giver.add_child(crate)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.56, 0.44, 0.44); mi.mesh = bm
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.58, 0.42, 0.26); mi.material_override = mat; crate.add_child(mi)
	crate.position = Vector3(0, 0.95, 0.42); crate.scale = Vector3.ONE * 0.92
	# a crate on the boards (life495_cargo._put)
	var c2 := MeshInstance3D.new(); c2.mesh = bm; c2.material_override = mat; root.add_child(c2); c2.position = Vector3(3.9, 0.22, -1.4)
	# greeting: a stander waves at a walker passing 2.5 m off
	_person("bird", Vector3(7.0, 0, 0), Vector3(8.4, 0, 1.4), "wave", 0.7); _person("mole", Vector3(8.4, 0, 1.4), Vector3(9.4, 0, -0.6), "run2", 0.3)
	cam = Camera3D.new(); cam.fov = 45; root.add_child(cam)

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 1 or si >= shots.size(): return si >= shots.size()
	var s: Array = shots[si]
	if frame % 6 == 2:
		cam.position = s[1]; cam.look_at(s[2])
	elif frame % 6 == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out, s[0]])
		print("[life495-stills] ", s[0])
		si += 1
	return false
