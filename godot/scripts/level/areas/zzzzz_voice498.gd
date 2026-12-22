extends RefCounted
## voice498: no lines stacked on City Runs (scripts/level/voice498/voice498.gd). `--no-voice498` = off. Dev: `--voice498-probe=<mode>`.
static func build(L) -> void:
	if preload("res://scripts/level/voice498/voice498.gd").ON:
		var n := Node.new(); n.set_script(load("res://scripts/level/voice498/voice498.gd")); n.name = "Voice498"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--voice498-probe="):
			var p := Node.new(); p.set_script(load("res://scripts/level/voice498/voice498_probe.gd")); p.name = "Voice498Probe"; L.add_child(p); break
