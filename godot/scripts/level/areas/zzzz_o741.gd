extends RefCounted
## o741 (dust, ash and embers rest when they are too far off to see): see scripts/level/o741/. `--no-o741` = off, `--o741-probe=<file>` = census.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o741-probe="): L.add_child((load("res://scripts/level/o741/o741_probe.gd") as Script).new())
	var s: Script = load("res://scripts/level/o741/o741.gd")
	if s.ON:
		var n: Node = s.new(); n.name = "O741"; L.add_child(n)
