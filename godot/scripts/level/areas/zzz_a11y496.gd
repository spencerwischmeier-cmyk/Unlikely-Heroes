extends RefCounted
## a11y496: late file (scripts/level/a11y496/). Dev only: `--a11y496-sweep[=out.tsv]` checks every 2026-12-21 text's fit.
static func build(L) -> void:
	for s in OS.get_cmdline_user_args():
		if s == "--a11y496-sweep" or s.begins_with("--a11y496-sweep="):
			var n: Node = load("res://scripts/level/a11y496/a11y496_sweep.gd").new(); n.name = "A11y496Sweep"; L.add_child(n)
