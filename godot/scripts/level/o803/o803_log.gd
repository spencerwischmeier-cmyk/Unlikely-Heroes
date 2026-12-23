extends Node
## o803 dev tool (`--o803-log=<file>`): the time of each of the first 180 frames, and every sound player's stream, bus and
## whether it plays, 60 frames in. Works with and without `--no-o803`.
var _f: FileAccess
var _last := 0
var _n := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o803-log="): _f = FileAccess.open(a.substr(11), FileAccess.WRITE)
	get_tree().process_frame.connect(_frame)

func _frame() -> void:
	var t := Time.get_ticks_usec()
	if _last > 0: _f.store_line("frame\t%d\t%.1f" % [_n, (t - _last) / 1000.0])
	_n += 1
	if _n == 60:
		for k in ["AudioStreamPlayer3D", "AudioStreamPlayer"]:
			for p in get_tree().root.find_children("*", k, true, false):
				_f.store_line("player\t%s\t%s\t%s\t%s" % [k, p.stream.resource_path if p.stream else "-", p.bus, p.playing])
	if _n == 180: _f.flush(); get_tree().process_frame.disconnect(_frame); get_tree().quit()
	_last = Time.get_ticks_usec()
