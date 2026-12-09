extends RefCounted
## cam160: late file. `--no-cam160` = off. Adds the lens director for arena crates and docks lens pieces
## (scripts/level/cam160/cam160.gd); `--cam160-diag` adds the lens-neighbour printer.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-cam160"):
		var d: Node = load("res://scripts/level/cam160/cam160.gd").new(); d.name = "Cam160"
		L.add_child(d)
	var want := args.has("--cam160-diag")
	for a in args: if a.begins_with("--cam160-shots="): want = true
	if want:
		var t: Node = load("res://scripts/level/cam160/cam160_diag.gd").new(); t.name = "Cam160Diag"
		L.add_child(t)
