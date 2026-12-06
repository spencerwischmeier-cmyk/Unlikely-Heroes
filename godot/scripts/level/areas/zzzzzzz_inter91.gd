extends RefCounted
## inter91: late file. The world answers Vesk a little more (scripts/level/inter91/inter91.gd). `--no-inter91` leaves it out,
## `--inter91-test` runs the headless check, `--inter91-shots=<prefix>` saves stills and quits.
const I91 := preload("res://scripts/level/inter91/inter91.gd")

static func build(L) -> void:
	if not I91.on(): return
	var R: Node3D = I91.new(); R.name = "Inter91"
	L.add_child(R)
	R.setup(L)
	var args := OS.get_cmdline_user_args()
	if args.has("--inter91-test"):
		var t: Node = load("res://scripts/level/inter91/inter91_test.gd").new(); t.name = "Inter91Test"; t.R = R
		L.add_child(t)
	for a in args:
		if a.begins_with("--inter91-shots="):
			var sh: Node = load("res://scripts/level/inter91/inter91_shots.gd").new(); sh.name = "Inter91Shots"; sh.R = R; sh.prefix = a.substr(16)
			for b in args: if b.begins_with("--inter91-only="): sh.only = Array(b.substr(15).split(","))
			L.add_child(sh)
