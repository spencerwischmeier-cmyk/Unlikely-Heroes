extends RefCounted
## a11y500: late file. `--a11y500-probe` adds the citizen caption probe (level/a11y500/a11y500_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y500-probe"):
			var n: Node = load("res://scripts/level/a11y500/a11y500_probe.gd").new(); n.name = "A11y500Probe"
			L.add_child(n)
			break
