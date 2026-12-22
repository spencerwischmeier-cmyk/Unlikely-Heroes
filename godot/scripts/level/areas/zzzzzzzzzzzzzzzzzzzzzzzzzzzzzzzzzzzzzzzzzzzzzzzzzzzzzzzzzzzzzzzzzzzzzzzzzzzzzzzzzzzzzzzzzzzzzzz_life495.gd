extends RefCounted
## life495: late file. Townsfolk doing things together (scripts/level/life495/life495.gd): stop-and-chat meetings, greetings in
## passing, vendors serving the browser at their counter. `--no-life495` = off. Dev: `--life495-log=<tsv>` (survey logger,
## life495_log.gd), `--life495-test` (headless check), `--life495-debug`.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-life495"):
		var n := Node.new(); n.set_script(load("res://scripts/level/life495/life495.gd")); n.name = "Life495"; L.add_child(n)
	for a in args:
		if a.begins_with("--life495-log="):
			var g := Node.new(); g.set_script(load("res://scripts/level/life495/life495_log.gd")); g.name = "Life495Log"; L.add_child.call_deferred(g)
	for a in args:
		if a.begins_with("--life495-cell="):
			var c := Node.new(); c.set_script(load("res://scripts/level/life495/tools/life495_cell.gd")); c.name = "Life495Cell"; L.add_child.call_deferred(c)
	if args.has("--life495-why"):
		var w := Node.new(); w.set_script(load("res://scripts/level/life495/tools/life495_why.gd")); w.name = "Life495Why"; L.add_child.call_deferred(w)
	if args.has("--life495-test"):
		var t := Node.new(); t.set_script(load("res://scripts/level/life495/life495_test.gd")); t.name = "Life495Test"; L.add_child.call_deferred(t)
