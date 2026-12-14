extends Node
## flinch403 stills (`--flinch403-shots=<dir>`, under xvfb with --draw309-pc, best with --et-close=<kind>): on the first
## SHOTS hits whose bot is in view, saves the frame 2 and 8 render frames after the hit (<dir>/<n>_<kind>_<tier>_f2.jpg).
const SHOTS := 8
var dir := ""
var n := 0
var pend: Array = []     # [frames left, name]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flinch403-shots="): dir = a.substr(18)
	DirAccess.make_dir_recursive_absolute(dir)
	Game.bot_hit.connect(_on_hit)

func _on_hit(b: Node, amount: float) -> void:
	if n >= SHOTS or not is_instance_valid(b) or b.is_in_group("boss"): return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_position_in_frustum((b as Node3D).global_position): return
	n += 1
	var tr := preload("res://scripts/level/flinch403/flinch403.gd").tier(amount)
	var nm := "%02d_%s_t%d" % [n, preload("res://scripts/level/tell259/tell259_log.gd").kind_of(b), tr]
	pend.append([2, nm + "_f2"]); pend.append([8, nm + "_f8"])

func _process(_dt: float) -> void:
	var keep: Array = []
	for p in pend:
		p[0] -= 1
		if p[0] <= 0:
			var img := get_viewport().get_texture().get_image()
			if img: img.save_jpg("%s/%s.jpg" % [dir, p[1]], 0.85)
		else: keep.append(p)
	pend = keep
