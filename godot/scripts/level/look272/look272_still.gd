extends Node
## look272's still (dev): `--look272-still=<png>` puts a camera at `--look272-eye=x,y,z` (default the H268 tester's
## (90,1.7,25)) looking at `--look272-at=x,y,z` (default (110,2,30)), hides Vesk, waits `--look272-wait=<s>` (8) and 30
## frames, saves the view and quits. Run under xvfb with the GL compatibility renderer.
var path := ""
var eye := Vector3(90, 1.7, 25)
var at := Vector3(110, 2, 30)
var wait := 8.0
var _t := 0.0
var _n := 0
var _cam: Camera3D

static func v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look272-still="): path = a.substr(16)
		elif a.begins_with("--look272-eye="): eye = v3(a.substr(14))
		elif a.begins_with("--look272-at="): at = v3(a.substr(13))
		elif a.begins_with("--look272-wait="): wait = float(a.substr(15))

func _process(dt: float) -> void:
	_t += dt
	if _t < wait: return
	if _cam == null:
		_cam = Camera3D.new(); _cam.fov = 75.0; _cam.near = 0.05
		get_tree().root.add_child(_cam)
		_cam.global_position = eye; _cam.look_at(at, Vector3.UP); _cam.current = true
		if Game.player: Game.player.visible = false
	_n += 1
	if _n == 30:
		get_viewport().get_texture().get_image().save_png(path)
		print("[look272] still saved ", path, " (look272 ", "on" if preload("res://scripts/level/look272/look272.gd").ON else "off", ", hidden pieces ", preload("res://scripts/level/look272/look272.gd").stats.hidden, ")")
		get_tree().quit()
