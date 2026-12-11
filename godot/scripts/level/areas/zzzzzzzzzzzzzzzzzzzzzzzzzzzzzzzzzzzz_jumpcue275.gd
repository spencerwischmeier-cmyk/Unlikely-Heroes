extends RefCounted
## jumpcue275: late file. Adds the soft contact dot under Vesk while airborne (scripts/level/jumpcue275/jumpcue275.gd,
## `--no-jumpcue275` turns it off) and, with `--jumpcue275-probe`, the jump-landing readability checker.
const D := preload("res://scripts/level/jumpcue275/jumpcue275.gd")
static func build(L) -> void:
	if D.ON: L.add_child(D.new())
	if OS.get_cmdline_user_args().has("--jumpcue275-probe"):
		var p: Node = load("res://scripts/level/jumpcue275/jumpcue275_probe.gd").new(); p.name = "Jumpcue275Probe"
		L.add_child(p)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jumpcue275-still="):
			var s: Node = load("res://scripts/level/jumpcue275/jumpcue275_still.gd").new(); s.name = "Jumpcue275Still"
			s.out = a.get_slice("=", 1); L.add_child(s)
