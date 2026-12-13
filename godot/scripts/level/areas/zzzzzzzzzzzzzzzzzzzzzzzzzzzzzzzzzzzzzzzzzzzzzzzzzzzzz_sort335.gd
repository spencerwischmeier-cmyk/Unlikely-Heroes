extends RefCounted
## sort335: late file. See-through draw order (scripts/level/sort335/). `--sort335-census[=file]` = the material census (test-only).
## The runtime fixes are behind `--no-sort335`.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sort335-census"):
			var d: Node = load("res://scripts/level/sort335/sort335_census.gd").new(); d.name = "Sort335Census"; L.add_child(d)
			break
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sort335-view="):
			var v: Node = load("res://scripts/level/sort335/sort335_view.gd").new(); v.name = "Sort335View"; L.add_child(v)
			break
