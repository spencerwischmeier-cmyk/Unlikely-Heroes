extends RefCounted
## cam149: late file. `--no-cam149` = off. Lens clearing for collider-less steel frames (scripts/level/cam149/cam149.gd). Dev diag with `--cam149-diag` (scripts/level/cam149/cam149_diag.gd).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-cam149"):
		var d: Node = load("res://scripts/level/cam149/cam149.gd").new(); d.name = "Cam149"
		L.add_child(d)
	if args.has("--cam149-diag"):
		var t: Node = load("res://scripts/level/cam149/cam149_diag.gd").new(); t.name = "Cam149Diag"
		L.add_child(t)
	var want := args.has("--cam149-test") or args.has("--cam149-audit")
	for a in args: if a.begins_with("--cam149-shots="): want = true
	if want:
		var t2: Node = load("res://scripts/level/cam149/cam149_test.gd").new(); t2.name = "Cam149Test"
		L.add_child(t2)
