extends RefCounted
## way495 (knowing where to go): see scripts/level/way495/. Late file. `--way495-view[=tsv]` = visibility probe, `--way495-test` (dev).
static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--way495-view")):
		var p := Node.new(); p.name = "Way495View"; p.set_script(load("res://scripts/level/way495/way495_view.gd"))
		L.add_child(p)
	if OS.get_cmdline_user_args().has("--way495-test"):
		var q := Node.new(); q.name = "Way495Test"; q.set_script(load("res://scripts/level/way495/way495_test.gd"))
		L.add_child(q)
