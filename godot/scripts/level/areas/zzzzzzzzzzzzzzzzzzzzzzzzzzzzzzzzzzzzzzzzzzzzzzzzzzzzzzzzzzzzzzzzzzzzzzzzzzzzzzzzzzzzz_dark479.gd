extends RefCounted
## dark479: late file. The docks haze (env396 air) fades out at the lens, so a sprite crossing it no longer blacks out
## the frame (scripts/level/dark479/dark479.gd). `--no-dark479` = off.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-dark479"): return
	var n: Node = load("res://scripts/level/dark479/dark479.gd").new(); n.name = "Dark479"; n.set("L", L); L.add_child(n)
