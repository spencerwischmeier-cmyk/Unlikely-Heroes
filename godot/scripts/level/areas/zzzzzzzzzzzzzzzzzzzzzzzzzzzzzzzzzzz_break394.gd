extends RefCounted
## break394: things that look breakable break, and break believably (scripts/level/break394/). Late file.
## `--no-break394` leaves it out; `--break394-probe` runs the census (dev), `--break394-log` prints counts.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if not a.has("--no-break394") or a.has("--break394-log"):     # (off + log: the node only counts)
		var n: Node = load("res://scripts/level/break394/break394.gd").new(); n.name = "Break394"
		L.add_child(n)
	if a.has("--break394-probe"):
		var p: Node = load("res://scripts/level/break394/break394_probe.gd").new(); p.name = "Break394Probe"
		L.add_child(p)
