extends RefCounted
## sky171: late file. Soft far skyline (shaders/skyline_far.gdshader reads the `soft` uniform set by sky49's rings),
## rock-look stalactite cones under the islands (scripts/level/sky171/sky171.gd). `--no-sky171` leaves it out
## (`--no-sky171-cones` / `--no-sky171-far` = one part off); `--sky171-shots=<prefix>` saves comparison stills.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--sky171-shots="):
			var sh: Node = load("res://scripts/level/sky171/sky171_shots.gd").new(); L.add_child(sh)
	if args.has("--no-sky171"): return
	var S: Node = load("res://scripts/level/sky171/sky171.gd").new(); S.name = "Sky171"; L.add_child(S)
	S.build(L)
