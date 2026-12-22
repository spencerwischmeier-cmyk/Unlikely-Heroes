extends RefCounted
## img497: late file. Steadier thin pieces on the far city and the litter, PC only (level/img497/img497.gd).
## `--no-img497` = off. `--img497-scan` prints what is under a pixel, then quits.

static func build(L) -> void:
	var I := preload("res://scripts/level/img497/img497.gd")
	if I.wanted():
		var n: Node = I.new(); n.name = "Img497"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--img497-scan"):
		var p: Node = load("res://scripts/level/img497/img497_scan.gd").new(); p.name = "Img497Scan"; p.L = L; L.add_child(p)
