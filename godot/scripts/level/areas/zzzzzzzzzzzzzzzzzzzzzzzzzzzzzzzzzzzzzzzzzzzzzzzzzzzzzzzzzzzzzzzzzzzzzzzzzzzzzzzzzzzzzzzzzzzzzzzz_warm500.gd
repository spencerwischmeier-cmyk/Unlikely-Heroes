extends RefCounted
## warm500: see scripts/level/warm500/. no freeze when a material is first met in mid-play (PC renderer only). `--no-warm500` = off. `--warm500-log` adds the check (test-only).
static func build(L: Node3D) -> void:
	var W = load("res://scripts/level/warm500/warm500.gd")
	var T = load("res://scripts/level/tri502/tri502.gd")     # tri502: triplanar materials read only the sides that show (before warm500 draws them)
	if T.wanted():
		var t: Node = T.new(); t.name = "Tri502"; L.add_child(t)
	if W.wanted():
		var w: Node = W.new(); w.name = "Warm500"; L.add_child(w)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--warm500-log"):
			var n: Node = load("res://scripts/level/warm500/warm500_log.gd").new()
			n.name = "Warm500Log"; L.add_child(n); break
