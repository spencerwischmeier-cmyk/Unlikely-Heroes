extends RefCounted
## jump333: late file. Adds the jump press clock (scripts/level/jump333/jump333.gd) unless --no-jump333;
## `--jump333-probe[=out]` adds the human-timing jump press probe (scripts/level/jump333/jump333_probe.gd).
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--no-jump333"):
		var n := Node.new(); n.set_script(load("res://scripts/level/jump333/jump333.gd")); n.name = "Jump333"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jump333-probe"):
			var g := Node.new(); g.set_script(load("res://scripts/level/jump333/jump333_probe.gd")); g.name = "Jump333Probe"
			L.add_child(g)
			break
