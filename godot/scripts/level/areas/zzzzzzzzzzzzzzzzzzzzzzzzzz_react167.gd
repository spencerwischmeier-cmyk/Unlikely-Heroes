extends RefCounted
## react167: late file. The world answers the player along the main route (scripts/level/react167/react167.gd).
## `--no-react167` leaves it out, `--react167-test` runs the headless check, `--react167-shots=<prefix>` saves stills and quits.
const R167 := preload("res://scripts/level/react167/react167.gd")

static func build(L) -> void:
	if not R167.on(): return
	var R: Node3D = R167.new(); R.name = "React167"
	L.add_child(R)
	R.setup(L)
	var args := OS.get_cmdline_user_args()
	if args.has("--react167-test"):
		var t: Node = load("res://scripts/level/react167/react167_test.gd").new(); t.name = "React167Test"; t.R = R
		L.add_child(t)
	for a in args:
		if a.begins_with("--react167-shots="):
			var sh: Node = load("res://scripts/level/react167/react167_shots.gd").new(); sh.name = "React167Shots"; sh.R = R; sh.prefix = a.substr(17)
			L.add_child(sh)
