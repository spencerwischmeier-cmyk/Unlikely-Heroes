extends RefCounted
## finds495 (late file: after w_routes and w_secrets, in final coordinates): exploring pays off and hidden finds get a fair cue (scripts/level/finds495/finds495.gd; `--no-finds495` = off).
## Dev: `--finds495-probe=<out>`, `--finds495-shots=<dir>`, `--finds495-nose`.
static func build(L) -> void:
	var F := preload("res://scripts/level/finds495/finds495.gd")
	if F.ON:
		var n := F.apply(L)
		if OS.get_cmdline_user_args().has("--finds495-log"): print("[finds495] crates moved %d of %d" % [n, F.CRATES.size()])
		var f := F.new(); f.name = "Finds495"; L.add_child(f)
	for a in OS.get_cmdline_user_args():
		var s := ""
		if a.begins_with("--finds495-probe="): s = "probe"
		elif a.begins_with("--finds495-shots="): s = "shots"
		elif a == "--finds495-nose": s = "nose"
		if s != "":
			var t: Node = load("res://scripts/level/finds495/finds495_%s.gd" % s).new(); t.name = "Finds495_" + s; L.add_child(t)
