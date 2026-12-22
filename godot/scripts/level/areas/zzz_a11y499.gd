extends RefCounted
## a11y499: late file. `--a11y499-probe=<mode>` adds the accessibility probe of the 12-22 layers (level/a11y499/a11y499_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y499-probe="):
			var n: Node = load("res://scripts/level/a11y499/a11y499_probe.gd").new(); n.name = "A11y499Probe"
			L.add_child(n)
			break
