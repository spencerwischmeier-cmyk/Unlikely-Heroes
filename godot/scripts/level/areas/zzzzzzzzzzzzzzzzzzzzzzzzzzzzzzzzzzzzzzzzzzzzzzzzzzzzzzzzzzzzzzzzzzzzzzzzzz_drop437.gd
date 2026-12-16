extends RefCounted
## drop437: late file. Stranded repair cells / ammo set down where Vesk can reach them (scripts/level/drop437/drop437.gd,
## `--no-drop437`). `--drop437-probe=<tsv>` (with reach418's drop sweep) logs what each drop lands on.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-drop437") and not args.has("--no-reach418"):
		var n: Node = load("res://scripts/level/drop437/drop437.gd").new(); n.name = "Drop437"; L.add_child(n)
	for a in args:
		if a.begins_with("--drop437-probe="):
			var pr: Node = load("res://scripts/level/drop437/drop437_probe.gd").new(); pr.name = "Drop437Probe"; L.add_child(pr)
