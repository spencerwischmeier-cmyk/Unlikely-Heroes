extends RefCounted
## jet436: late file. `--jet436-probe[=out.tsv]` adds the rail-exit jet puff probe (scripts/level/jet436/jet436_probe.gd).
## The fix itself lives in player._update_jets (scripts/level/jet436/jet436.gd, `--no-jet436`).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jet436-probe"):
			var n: Node = load("res://scripts/level/jet436/jet436_probe.gd").new(); n.name = "Jet436Probe"
			L.add_child(n)
			break
