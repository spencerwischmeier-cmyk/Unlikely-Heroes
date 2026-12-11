extends RefCounted
## prompt291: late file. Press-to-use prompts (SHOP at the Gizmart kiosks, SWING at hook rings) fixed in their own code
## (gizmart.gd, trav153_hook.gd call scripts/level/prompt291/prompt291.gd; `--no-prompt291` = the old rules);
## `--prompt291-probe[=tag]` adds the prompt probe (prompt291_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prompt291-probe"):
			var p: Node = load("res://scripts/level/prompt291/prompt291_probe.gd").new(); p.name = "Prompt291Probe"
			L.add_child(p)
