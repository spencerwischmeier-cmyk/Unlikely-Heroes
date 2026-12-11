extends RefCounted
## blob262: late file. `--blob262-dump=<file> [--b262-at=<secs>]` writes every dressing node's place to <file> and quits
## (blob262_dump.gd); diff several launches with tools in the report.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--blob262-dump="):
			var p: Node = load("res://scripts/level/blob262/blob262_dump.gd").new(); p.name = "Blob262Dump"
			p.out = a.substr(15); L.add_child(p)
		if a == "--blob262-float":
			var f: Node = load("res://scripts/level/blob262/blob262_float.gd").new(); f.name = "Blob262Float"; L.add_child(f)
