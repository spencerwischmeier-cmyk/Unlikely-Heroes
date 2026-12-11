extends RefCounted
## crowd256: citizens' feet and walk speed (scripts/level/crowd256/). Late file. `--no-crowd256` = off.
## `--crowd256-probe=out.json` runs the foot-slide probe (crowd256_probe.gd).
static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--crowd256-probe")):
		var p: Node = load("res://scripts/level/crowd256/crowd256_probe.gd").new(); p.name = "Crowd256Probe"; L.add_child(p)
	if a.has("--c256-jam"):
		var j: Node = load("res://scripts/level/crowd256/crowd256_jam.gd").new(); j.name = "Crowd256Jam"; L.add_child(j)
	for x in a:
		if String(x).begins_with("--crowd256-shots="):
			var sh: Node = load("res://scripts/level/crowd256/crowd256_shots.gd").new(); sh.name = "Crowd256Shots"; sh.prefix = String(x).substr(17); L.add_child(sh)
	if a.has("--no-crowd256") or not ResourceLoader.exists("res://scripts/level/crowd256/crowd256.gd"): return
	var n: Node = load("res://scripts/level/crowd256/crowd256.gd").new(); n.name = "Crowd256"; L.add_child(n)
