# Preview Vesk lip sync: godot --path . --write-movie /tmp/x.avi --fixed-fps 30 --quit-after 140 res://tools/face_preview.tscn -- intro_04 smug 34   (args: voice id, expression, view front|34|side)
extends Node
# godot --path . --write-movie /tmp/x.avi --fixed-fps 30 --quit-after N -s /tmp/face_line_test.gd -- <voice id> <expression> [view]
var actor
var t := 0.0
var started := false
func _ready():
	var root = get_tree().root
	var a := OS.get_cmdline_user_args()
	var VA = load("res://scripts/cutscene/vesk_actor.gd")
	actor = VA.new()
	add_child(actor)
	actor.expression = a[1]
	var w := Node3D.new(); add_child(w)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 19
	var view := a[2] if a.size() > 2 else "34"
	var ang: float = {"front": 0.0, "34": -0.55, "side": -1.2}[view]
	cam.position = Vector3(sin(ang), 1.44, cos(ang)).normalized() * 1.5 + Vector3(0, 1.44, 0) - Vector3(0, 1.44, 0) * 0.0
	cam.position = Vector3(sin(ang) * 1.7, 1.5, cos(ang) * 1.7)
	cam.look_at(Vector3(0, 1.43, 0.12)); cam.current = true
	var l := DirectionalLight3D.new(); w.add_child(l); l.rotation = Vector3(-0.4, -0.5 + ang * 0.5, 0); l.light_energy = 1.2
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.25, 0.3, 0.38)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.6, 0.6, 0.65); w.add_child(e)
func _process(dt):
	t += dt
	var a := OS.get_cmdline_user_args()
	if not started and t > 0.5:
		started = true
		Snd.voice(a[0], true)
	
