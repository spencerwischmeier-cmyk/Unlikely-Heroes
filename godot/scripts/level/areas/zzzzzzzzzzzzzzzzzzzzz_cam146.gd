extends RefCounted
## cam146: late file. `--no-cam146` = off. Adds the lens-clearing director (scripts/level/cam146/cam146.gd) and, with
## `--cam146-test` / `--cam146-diag`, the dev checks (scripts/level/cam146/cam146_test.gd).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-cam146"):
		var d: Node = load("res://scripts/level/cam146/cam146.gd").new(); d.name = "Cam146"
		L.add_child(d)
	var want := args.has("--cam146-test") or args.has("--cam146-diag")
	for a in args: if a.begins_with("--cam146-live") or a.begins_with("--cam146-shots="): want = true
	if want:
		var t: Node = load("res://scripts/level/cam146/cam146_test.gd").new(); t.name = "Cam146Test"
		L.add_child(t)
