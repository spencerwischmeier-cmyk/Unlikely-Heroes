extends RefCounted
## a674: late file. Height and openness in the ambience (scripts/level/a674/a674.gd; PC only).
## `--no-a674` = off, `--a674-log`; dev probe `--a674-probe=<dir>` (works with the pass off too).
static func build(L) -> void:
	var S := preload("res://scripts/level/a674/a674.gd")
	if S.usable():
		var n := Node.new(); n.set_script(S); n.name = "A674"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a674-probe"):
			var p := Node.new(); p.set_script(load("res://scripts/level/a674/a674_probe.gd")); p.name = "A674Probe"; L.add_child(p)
