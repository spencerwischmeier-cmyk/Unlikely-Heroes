extends RefCounted
## jetfx425: Vesk's jets and suit effects match what he's doing (scripts/level/jetfx425/jetfx425.gd).
## `--no-jetfx425` turns the fixes off; `--jetfx425-probe[=<tsv>]` adds the probe (jetfx425_probe.gd).

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jetfx425-probe"):
			var pr: Node = preload("res://scripts/level/jetfx425/jetfx425_probe.gd").new(); pr.name = "Jetfx425Probe"; L.add_child(pr)
			break
