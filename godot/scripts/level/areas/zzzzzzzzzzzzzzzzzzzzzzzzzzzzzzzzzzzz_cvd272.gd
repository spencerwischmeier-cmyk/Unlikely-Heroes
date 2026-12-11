extends RefCounted
## cvd272: late file. `--cvd272-shots=<dir>` adds the signal lineup stills (scripts/level/cvd272/cvd272_lineup.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cvd272-shots="):
			var p: Node = load("res://scripts/level/cvd272/cvd272_lineup.gd").new(); p.name = "Cvd272Lineup"
			L.add_child(p)
