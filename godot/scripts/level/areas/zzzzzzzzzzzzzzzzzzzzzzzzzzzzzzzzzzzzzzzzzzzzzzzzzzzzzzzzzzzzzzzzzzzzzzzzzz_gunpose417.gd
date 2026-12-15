extends RefCounted
## gunpose417: Vesk's gun and hands look right in every pose (scripts/level/gunpose417/gunpose417.gd).
## `--no-gunpose417` turns the fixes off; `--gunpose417-probe[=<tsv>]` adds the pose probe (gunpose417_probe.gd).

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gunpose417-probe"):
			var pr: Node = preload("res://scripts/level/gunpose417/gunpose417_probe.gd").new(); pr.name = "Gunpose417Probe"; L.add_child(pr)
			break
