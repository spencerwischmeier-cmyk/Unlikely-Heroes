extends RefCounted
## o776: people outside the picture move their bones less often (scripts/level/o776/o776.gd), and the census that counts it.
static func build(L) -> void:
	var O := preload("res://scripts/level/o776/o776.gd")
	if O.ON: var n := O.new(); n.name = "O776"; L.add_child(n)
	var C := preload("res://scripts/level/o776/o776_census.gd")
	if C.arg() != "":
		var c: Node = C.new(); c.name = "O776Census"; L.add_child(c)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o776-check="): var k: Node = load("res://scripts/level/o776/o776_check.gd").new(); k.name = "O776Check"; L.add_child(k)
