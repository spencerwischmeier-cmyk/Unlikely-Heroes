extends RefCounted
## story152: checkpoint / Continue fixes (scripts/level/story152/) and its test. Latest file. `--no-story152` leaves the fixes out;
## `--story152-test[=quick]` runs scripts/level/story152/story152_test.gd (see its header).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	var want := false
	for a in args: if a.begins_with("--story152-test"): want = true
	if want:
		var t: Node = load("res://scripts/level/story152/story152_test.gd").new(); t.name = "Story152Test"
		L.add_child(t)
