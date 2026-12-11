extends RefCounted
## perf289: late file. CPU cost after the day's layers (level/perf289/; the changes sit in clip231, mix233 and lights226).
## `--perf289-check[=secs]` adds the equivalence check.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--perf289-check" or a.begins_with("--perf289-check="):
			var n: Node = load("res://scripts/level/perf289/perf289_check.gd").new(); n.name = "Perf289Check"; L.add_child(n)
