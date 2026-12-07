extends RefCounted
## inter101: late file. Startling flock gulls and creaking crates (scripts/level/inter101/inter101.gd).
## `--no-inter101` leaves it out, `--inter101-test` runs the headless check, `--inter101-shots=<prefix>` saves stills and quits.
const I101 := preload("res://scripts/level/inter101/inter101.gd")

static func build(L) -> void:
	if not I101.on(): return
	var R: Node3D = I101.new(); R.name = "Inter101"
	L.add_child(R)
	R.setup(L)
	var args := OS.get_cmdline_user_args()
	if args.has("--inter101-test"):
		var t: Node = load("res://scripts/level/inter101/inter101_test.gd").new(); t.name = "Inter101Test"; t.R = R
		L.add_child(t)
	for a in args:
		if a.begins_with("--inter101-shots="):
			var sh: Node = load("res://scripts/level/inter101/inter101_shots.gd").new(); sh.name = "Inter101Shots"; sh.R = R; sh.prefix = a.substr(17)
			L.add_child(sh)
