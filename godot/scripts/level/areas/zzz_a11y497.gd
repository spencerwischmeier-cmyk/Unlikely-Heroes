extends RefCounted
## a11y497: late file (scripts/level/a11y497/). Dev only: `--a11y497-check` measures the HUD's text and panels at each size.
static func build(L) -> void:
	for s in OS.get_cmdline_user_args():
		if s == "--a11y497-check" or s.begins_with("--a11y497-check="):
			var n: Node = load("res://scripts/level/a11y497/a11y497_check.gd").new(); n.name = "A11y497Check"; L.add_child(n)
