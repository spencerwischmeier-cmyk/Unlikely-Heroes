extends Node
## reach418 route recorder (`--reach418-route=<tsv>`, with story-auto or a snag320 walk): where a player who plays the level
## goes and what the camera shows. Every 0.25 s while Vesk has control: Vesk's spot, the drawn camera's spot and look direction
## and its vertical fov. reach418_probe.gd reads these files to tell which finds are on screen from the route.
var out := ""
var _f: FileAccess
var _t := 0.0
var _next := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--reach418-route="): out = a.substr(17)
	if out != "": _f = FileAccess.open(out, FileAccess.WRITE)
	if _f: _f.store_line("t\tpx\tpy\tpz\tcx\tcy\tcz\tfx\tfy\tfz\tfov\tgr")

func _process(dt: float) -> void:
	_t += dt
	if _f == null or _t < _next: return
	_next = _t + 0.25
	var pl := Game.player as Node3D
	var cam := get_viewport().get_camera_3d()
	if pl == null or cam == null or Game.input_locked: return
	if cam.global_position.distance_to(pl.global_position) > 12.0: return   # a cutscene / story camera, not the play camera
	var p := pl.global_position; var c := cam.global_position; var f := -cam.global_basis.z
	_f.store_line("%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.3f\t%.3f\t%.3f\t%.1f\t%d" % [_t, p.x, p.y, p.z, c.x, c.y, c.z, f.x, f.y, f.z, cam.fov, 1 if pl.get("grounded") else 0])
	if int(_t) % 10 == 0: _f.flush()

func _exit_tree() -> void:
	if _f: _f.flush()
