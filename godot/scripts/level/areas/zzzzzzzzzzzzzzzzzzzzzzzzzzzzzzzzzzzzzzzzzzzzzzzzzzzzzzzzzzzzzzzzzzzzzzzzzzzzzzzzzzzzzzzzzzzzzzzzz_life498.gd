extends RefCounted
## life498: late file. Moves react44 / react71 props off life43's citizens before they are built
## (scripts/level/life498/life498.gd). `--no-life498` = off, `--life498-log` prints what moved.
## Dev: `--life498-at=x,z` prints the citizens and react props by a point every 10 s (tools/life498_at.gd).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-life498"):
		var n := Node.new(); n.set_script(load("res://scripts/level/life498/life498.gd")); n.name = "Life498"; L.add_child(n)
	for a in args:
		if a.begins_with("--life498-at="):
			var d := Node.new(); d.set_script(load("res://scripts/level/life498/tools/life498_at.gd")); d.name = "Life498At"; L.add_child.call_deferred(d)
