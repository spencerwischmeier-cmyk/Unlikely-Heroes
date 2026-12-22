extends RefCounted
## pad498: late file. Swapping between pad and keyboard / mouse mid-play (scripts/level/pad498/). `--no-pad498` = off. Dev: `--pad498-probe=<parts>`.
const P := preload("res://scripts/level/pad498/pad498.gd")
static func build(L) -> void:
	if P.ON:
		var n := P.new(); n.name = "Pad498"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad498-probe"):
			var p: Node = load("res://scripts/level/pad498/pad498_probe.gd").new(); p.name = "Pad498Probe"; L.add_child(p)
