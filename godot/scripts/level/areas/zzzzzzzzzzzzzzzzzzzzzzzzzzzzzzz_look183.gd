extends RefCounted
## look183: late file. Flat unlit cards, the Pier B breaker ring and the terrace lantern globes from the audit168 look audit
## (scripts/level/look183/look183.gd). `--no-look183` leaves the fixes out.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--look183-scan="):
			var s: Node = load("res://scripts/level/look183/look183_scan.gd").new(); L.add_child(s)
		if a.begins_with("--look183-bisect="):
			var b: Node = load("res://scripts/level/look183/look183_bisect.gd").new(); L.add_child(b)
	if args.has("--no-look183"): return
	var F: Node = load("res://scripts/level/look183/look183.gd").new(); F.name = "Look183"; F.L = L; L.add_child(F)
