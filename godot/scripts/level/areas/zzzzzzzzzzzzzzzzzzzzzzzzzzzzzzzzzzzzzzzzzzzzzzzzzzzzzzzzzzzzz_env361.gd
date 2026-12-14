extends RefCounted
## env361: late file. Environment and atmosphere pieces for Skyharbor (scripts/level/env361/env361.gd).
## `--no-env361` = off (also `--no-env361-<area>`), `--env361-shots=<prefix>` = stills from a views file (dev),
## `--env361-scan[=out.tsv]` = list big upright boxes (dev).
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	for x in a:
		if String(x).begins_with("--env361-shots="):
			var s: Node = load("res://scripts/level/env361/env361_shots.gd").new(); s.name = "Env361Shots"; L.add_child(s)
		if String(x).begins_with("--env361-scan"):
			var sc: Node = load("res://scripts/level/env361/env361_scan.gd").new(); sc.name = "Env361Scan"; L.add_child(sc)
	if a.has("--no-env361") or not ResourceLoader.exists("res://scripts/level/env361/env361.gd"): return
	var n: Node = load("res://scripts/level/env361/env361.gd").new(); n.name = "Env361"; n.set("L", L); L.add_child(n)
