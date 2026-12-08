extends RefCounted
## rim124: only the still tools live here (`--rim124-shots=<prefix>` fight stills, `--rim124-lineup=<prefix>[,only=zone,...]`
## a fixed line-up per zone); the rim itself is in scripts/level/rim124/rim124.gd.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rim124-shots="):
			var s: Node = load("res://scripts/level/rim124/rim124_shots.gd").new(); s.name = "Rim124Shots"
			s.prefix = a.substr(15)
			L.add_child(s)
		elif a.begins_with("--rim124-lineup="):
			var s2: Node = load("res://scripts/level/rim124/rim124_lineup.gd").new(); s2.name = "Rim124Lineup"
			s2.spec = a.substr(16)
			L.add_child(s2)
