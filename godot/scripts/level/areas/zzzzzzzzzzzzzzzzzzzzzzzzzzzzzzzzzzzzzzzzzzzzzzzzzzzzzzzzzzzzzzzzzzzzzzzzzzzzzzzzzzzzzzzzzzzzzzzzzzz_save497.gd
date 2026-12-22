extends RefCounted
## save497: old saves with the keys added since 12-21 (the mending is in scripts/level/save497/save497.gd, `--no-save497`).
## `--save497-test[=case,case]` / `--save497-dir=<folder>` runs scripts/level/save497/save497_test.gd.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save497-test") or a.begins_with("--save497-dir"):
			var t: Node = load("res://scripts/level/save497/save497_test.gd").new(); t.name = "Save497Test"
			L.add_child(t)
			return
