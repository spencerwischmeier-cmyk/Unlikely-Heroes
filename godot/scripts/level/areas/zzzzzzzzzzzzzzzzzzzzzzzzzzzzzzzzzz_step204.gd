extends RefCounted
## step204: late file. Footsteps that match the floor, and step timing (scripts/level/step204/step204.gd; `--no-step204`). `--step204-audit` prints which
## footstep set each look of floor gets, then quits.
static func build(L) -> void:
	var S: Node = load("res://scripts/level/step204/step204.gd").new(); S.name = "Step204"; L.add_child(S)
	if OS.get_cmdline_user_args().has("--step204-audit"):
		var A: Node = load("res://scripts/level/step204/step204_audit.gd").new(); A.name = "Step204Audit"; L.add_child(A)
