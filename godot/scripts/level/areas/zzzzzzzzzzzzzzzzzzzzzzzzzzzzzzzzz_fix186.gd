extends RefCounted
## fix186: late file. Gameplay fixes from beta pass 39; `--no-fix186` leaves them all out (the hud93 tip clock and the voice176 plaza-fight
## shout carry their own flag checks). Here: the market awnings as one-way platforms (scripts/level/fix186/awning_oneway.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--fix186-test"):
		var T: Node = load("res://scripts/level/fix186/awning_test.gd").new(); T.name = "Fix186Test"; L.add_child(T)
	if OS.get_cmdline_user_args().has("--no-fix186"): return
	var A: Node = load("res://scripts/level/fix186/awning_oneway.gd").new(); A.name = "Fix186Awnings"; L.add_child(A)
