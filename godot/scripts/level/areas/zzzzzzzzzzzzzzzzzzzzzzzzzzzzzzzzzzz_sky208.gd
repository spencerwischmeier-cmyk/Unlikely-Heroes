extends RefCounted
## sky208: late file. Calmer sky traffic: airships, sky cars, blimp and gull flocks no longer pop in or out of view,
## fade through their lane ends instead of snapping back, and are re-routed round buildings (scripts/level/sky208/).
## `--no-sky208` leaves it all out. `--sky208-scan` prints what the traffic crosses (dev helper).
const S208 := preload("res://scripts/level/sky208/sky208.gd")

static func build(L) -> void:
	if S208.on():
		var R: Node = S208.new(); R.name = "Sky208"; R.L = L; L.add_child(R)
	var args := OS.get_cmdline_user_args()
	if args.has("--sky208-scan"):
		var s: Node = load("res://scripts/level/sky208/sky208_scan.gd").new(); s.name = "Sky208Scan"; L.add_child(s)
	for a in args:
		if a.begins_with("--sky208-shots="):
			var sh: Node = load("res://scripts/level/sky208/sky208_shots.gd").new(); sh.name = "Sky208Shots"; sh.L = L; sh.prefix = a.substr(15)
			L.add_child(sh)
