extends RefCounted
## phonemem344: late file. `--phonemem344-census[=secs]` adds the kept-resources census (phonemem344_census.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--phonemem344-census"):
			var g := Node.new(); g.set_script(load("res://scripts/level/phonemem344/phonemem344_census.gd")); g.name = "Phonemem344Census"
			L.add_child(g)
			break
