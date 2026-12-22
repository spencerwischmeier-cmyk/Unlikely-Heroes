extends RefCounted
## citlook496: late file, dev only: `--citlook496-probe=<tsv>` counts citizens walking in lockstep (scripts/level/citlook496/).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--citlook496-probe="):
			var n := Node.new(); n.set_script(load("res://scripts/level/citlook496/citlook496_probe.gd")); n.name = "Citlook496Probe"; L.add_child(n)
