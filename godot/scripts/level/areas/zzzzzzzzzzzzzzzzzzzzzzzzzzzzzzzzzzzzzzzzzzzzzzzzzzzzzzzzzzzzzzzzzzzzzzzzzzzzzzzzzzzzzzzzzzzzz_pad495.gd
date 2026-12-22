extends RefCounted
## pad495: late file. PS5 pad feel fixes (scripts/level/pad495/). `--no-pad495` = off. Dev: `--pad495-probe=<parts>`.
const P := preload("res://scripts/level/pad495/pad495.gd")
static func build(L) -> void:
	if P.ON:
		var n := P.new(); n.name = "Pad495"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad495-probe"):
			var p: Node = load("res://scripts/level/pad495/pad495_probe.gd").new(); p.name = "Pad495Probe"; L.add_child(p)
			break
