extends RefCounted
## ridefeel391: late file. Held rides ease in/out and tell before they leave (ridefeel391.gd, `--no-ridefeel391`);
## `--ridefeel391-probe[=out]` adds the ride feel probe (scripts/level/ridefeel391/ridefeel391_probe.gd).
static func build(L) -> void:
	preload("res://scripts/level/ridefeel391/ridefeel391.gd").build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ridefeel391-probe"):
			var g := Node.new(); g.set_script(load("res://scripts/level/ridefeel391/ridefeel391_probe.gd")); g.name = "Ridefeel391Probe"
			L.add_child(g)
			break
