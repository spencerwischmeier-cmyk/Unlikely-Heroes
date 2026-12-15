extends Node
## boss439 stills (`--boss439-stills=<dir>`, under xvfb with opengl3, with a boss zone run): a frame partway into the first
## tells of each Crane Bot attack, the phase change, Overtime and the fall, and one of the off-screen arrow on the crane.

const AT := { "slam": 0.8, "spray": 0.45, "sweep_wind": 0.8, "quake_wind": 0.6, "deck": 0.8, "crew": 0.5, "rip": 1.2, "overtime": 1.0, "dying": 0.6, "stunned": 0.6 }
const PER := 2
var dir := ""
var boss: Node3D
var last := ""
var t := 0.0
var pend: Array = []         # [time, name]
var got := {}
var arrow_done := false

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss439-stills="): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss439-stills="): dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(dir)

func _physics_process(dt: float) -> void:
	t += dt
	if boss == null or not is_instance_valid(boss):
		boss = get_tree().get_first_node_in_group("boss") as Node3D
		return
	var st := String(boss.get("state"))
	if st != last:
		last = st
		if AT.has(st) and int(got.get(st, 0)) < PER:
			got[st] = int(got.get(st, 0)) + 1
			pend.append([t + float(AT[st]), "%s_%d" % [st, got[st]], st])
	# the arrow: a tell up while the crane is out of the frame
	if not arrow_done and preload("res://scripts/level/boss439/boss439.gd").winding(boss):
		var cam := get_viewport().get_camera_3d()
		if cam and not cam.is_position_in_frustum(boss.global_position + Vector3(0, 1, 0)):
			arrow_done = true; pend.append([t + 0.2, "arrow_" + st, st])
	for i in range(pend.size() - 1, -1, -1):
		if t >= float(pend[i][0]):
			_shoot(String(pend[i][1]))
			pend.remove_at(i)

func _shoot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(dir.path_join(nm + ".png"))
		print("[boss439] still ", nm)
