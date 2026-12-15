extends RefCounted
## closeup392: late file. Citizens hold up when Vesk stands right next to them (level/closeup392/closeup392.gd;
## `--no-closeup392` off). `--closeup392-probe=<file>` adds the close-up probe (closeup392_probe.gd), `--closeup392-shots=<dir>` the stills.
static func build(L) -> void:
	if preload("res://scripts/level/closeup392/closeup392.gd").ON:
		var c := Node.new(); c.name = "Closeup392"; c.set_script(load("res://scripts/level/closeup392/closeup392.gd")); L.add_child.call_deferred(c)
		var cr := Node.new(); cr.name = "Closeup392Crews"; cr.set_script(load("res://scripts/level/closeup392/closeup392_crews.gd")); L.add_child.call_deferred(cr)   # beta 56: crews out of solids
	if " ".join(OS.get_cmdline_user_args()).contains("--closeup392-probe"):
		var pr := Node.new(); pr.name = "Closeup392Probe"; pr.set_script(load("res://scripts/level/closeup392/closeup392_probe.gd")); L.add_child.call_deferred(pr)
	if " ".join(OS.get_cmdline_user_args()).contains("--closeup392-shots"):
		var sh := Node.new(); sh.name = "Closeup392Shots"; sh.set_script(load("res://scripts/level/closeup392/closeup392_shots.gd")); L.add_child.call_deferred(sh)
