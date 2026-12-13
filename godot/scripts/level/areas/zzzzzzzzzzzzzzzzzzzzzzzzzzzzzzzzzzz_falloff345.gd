extends RefCounted
## falloff345: enemies that fall off or get stuck never stall a fight (scripts/level/falloff345/). Late file.
## `--no-falloff345` leaves the fix out; `--falloff345-log` forces bots into bad spots in a fight and logs what happens (dev).
const F := preload("res://scripts/level/falloff345/falloff345.gd")
static func build(L) -> void:
	if F.on():
		var n: Node = F.new(); n.name = "Falloff345"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--falloff345-log"):
		var p: Node = load("res://scripts/level/falloff345/falloff345_log.gd").new(); p.name = "Falloff345Log"
		L.add_child(p)
