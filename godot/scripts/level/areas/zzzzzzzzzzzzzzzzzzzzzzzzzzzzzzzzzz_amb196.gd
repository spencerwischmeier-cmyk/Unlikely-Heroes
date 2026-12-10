extends RefCounted
## amb196: ambient sound continuity for level 1 (scripts/level/amb196/amb196.gd). Late, after every area and sound pass.
## `--no-amb196` turns it off; `--amb196-walk[=out.tsv]` is the dev walk that logs the ambience along the story path.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--amb196-walk"):
			L.add_child(load("res://scripts/level/amb196/amb196_walk.gd").new())
