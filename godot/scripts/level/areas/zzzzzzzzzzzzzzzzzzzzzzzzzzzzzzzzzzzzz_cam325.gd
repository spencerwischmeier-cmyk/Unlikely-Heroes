extends RefCounted
## cam325: late file. Camera blocks from beta pass 46 (scripts/level/cam325/). `--cam325-diag[=secs]` = the live diagnosis
## probe (xvfb, with --enemy-test=... --et-bot). The runtime fixes are behind `--no-cam325`.

static func build(L) -> void:
	var args := " ".join(OS.get_cmdline_user_args())
	if args.contains("--cam325-diag"):
		var d: Node = load("res://scripts/level/cam325/cam325_diag.gd").new(); d.name = "Cam325Diag"; L.add_child(d)
	if args.contains("--cam325-drop="):
		var c: Node = load("res://scripts/level/cam325/cam325_drop.gd").new(); c.name = "Cam325Drop"; L.add_child(c)
