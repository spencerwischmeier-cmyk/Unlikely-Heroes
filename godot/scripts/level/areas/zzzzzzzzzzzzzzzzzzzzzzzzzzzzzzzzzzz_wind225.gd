extends RefCounted
## wind225: late file. One shared wind for flags, bunting, cloth and foliage: scripts/level/wind225/wind225.gd.
## `--no-wind225` turns it off; `--wind225-scan` lists every swaying shader in the level (dev);
## `--wind225-shots=<prefix>` saves frame strips (dev).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	var W = load("res://scripts/level/wind225/wind225.gd")
	if W.on():
		var n: Node = W.new(); n.name = "Wind225"; n.L = L; L.add_child(n)
	if "--wind225-scan" in args:
		var S: Node = load("res://scripts/level/wind225/wind225_scan.gd").new(); S.name = "Wind225Scan"; L.add_child(S)
	for a in args:
		if a.begins_with("--wind225-shots="):
			var T: Node = load("res://scripts/level/wind225/wind225_shots.gd").new(); T.name = "Wind225Shots"; L.add_child(T)
