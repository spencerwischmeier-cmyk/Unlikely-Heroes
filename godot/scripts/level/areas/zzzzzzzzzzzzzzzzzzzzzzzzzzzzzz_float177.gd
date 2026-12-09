extends RefCounted
## float177: late file. Level-wide cleanup of floating grey artifacts, loose strings, stray floor arrows and floor lettering
## (scripts/level/float177/float177.gd). `--no-float177` leaves the fixes out; `--float177-probe=<file>` runs the report-only probe.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--float177-probe="):
			var pr: Node = load("res://scripts/level/float177/float177_probe.gd").new(); pr.L = L; L.add_child(pr)
		if a.begins_with("--float177-shots="):
			var sh: Node = load("res://scripts/level/float177/float177_shots.gd").new(); sh.L = L; L.add_child(sh)
	if args.has("--no-float177"): return
	var F: Node = load("res://scripts/level/float177/float177.gd").new(); F.name = "Float177"; F.L = L; L.add_child(F)

## traversal cases (final coordinates): board the plaza zip rail at its LOW end by the notices board and ride it up to the
## clock gallery, board it from the high end and ride down (exit by the north gate), and board the Gardens Express at its plaza end
## (the case unlocks every rail first, as the story does after the Roof Gardens fight).
static func traversal_cases(moves: Dictionary) -> Dictionary:
	var run: Array = moves.run
	return {
		rail_zip_up = [Vector3(-9.6, 0.1, 20.3), PI / 2, run, 12.2, Rect2(12, 14, 12, 12), true, 9.0],
		rail_chute_up = [Vector3(-14.5, 0.1, 18.5), -PI / 2, run, 9.2, Rect2(-62, -12, 20, 20), true, 12.0],
	}
