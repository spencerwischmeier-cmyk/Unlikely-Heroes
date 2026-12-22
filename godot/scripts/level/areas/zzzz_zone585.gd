extends RefCounted
## zone585 (wide groups with a draw distance drawn a patch at a time): see scripts/level/zone585/zone585.gd. `--no-zone585` = off.
static func build(L) -> void:
	var s: Script = load("res://scripts/level/zone585/zone585.gd")
	if s.wanted():
		var n: Node = s.new(); n.name = "Zone585"; L.add_child(n)
		for a in OS.get_cmdline_user_args(): if a.begins_with("--zone585-look="): L.add_child((load("res://scripts/level/zone585/zone585_look.gd") as Script).new())
