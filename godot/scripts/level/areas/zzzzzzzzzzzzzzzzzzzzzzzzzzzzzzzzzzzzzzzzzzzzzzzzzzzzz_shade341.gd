extends RefCounted
## shade341: late file. Characters are lit like the place they stand in (level/shade341/shade341.gd; `--no-shade341` off).
## `--shade341-probe=<dir>` adds the matched-stills probe.
static func build(L) -> void:
	var S := preload("res://scripts/level/shade341/shade341.gd")
	if S.wanted():
		var n: Node = S.new(); n.name = "Shade341"; L.add_child.call_deferred(n)
	if " ".join(OS.get_cmdline_user_args()).contains("--shade341-probe="):
		var p := Node.new(); p.name = "Shade341Probe"
		p.set_script(load("res://scripts/level/shade341/shade341_probe.gd"))
		L.add_child.call_deferred(p)
