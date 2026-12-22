extends RefCounted
## a11y498: late file. `--a11y498-shots=<dir>` adds the stills of the 12-22 cues for the colour-blind check (level/a11y498/a11y498_shots.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y498-shots="):
			var n: Node = load("res://scripts/level/a11y498/a11y498_shots.gd").new(); n.name = "A11y498Shots"
			L.add_child(n)
			break
