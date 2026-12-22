extends RefCounted
## citlook495: late file, dev only: `--citlook495-probe=<tsv>` counts look-alike citizens per view (scripts/level/citlook495/).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--citlook495-probe="):
			var n := Node.new(); n.set_script(load("res://scripts/level/citlook495/citlook495_probe.gd")); n.name = "Citlook495Probe"; L.add_child(n)
