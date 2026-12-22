extends RefCounted
## a672: late file. The city's sound follows atmos501's outages and recovery (scripts/level/a672/a672.gd; PC only).
## `--no-a672` = off, `--a672-log`; dev probe `--a672-probe=<tsv>`.
static func build(L) -> void:
	var S := preload("res://scripts/level/a672/a672.gd")
	if not S.usable(): return
	var n := Node.new(); n.set_script(S); n.name = "A672"; n.set("L", L); L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a672-probe"):
			var p := Node.new(); p.set_script(load("res://scripts/level/a672/a672_probe.gd")); p.name = "A672Probe"; L.add_child(p)
