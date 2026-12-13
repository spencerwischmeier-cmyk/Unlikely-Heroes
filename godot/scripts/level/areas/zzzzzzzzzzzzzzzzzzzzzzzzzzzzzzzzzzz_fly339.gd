extends RefCounted
const F := preload("res://scripts/level/fly339/fly339.gd")
## fly339: flying enemies never pass through things (scripts/level/fly339/). Late file. `--no-fly339` leaves the fix out
## (PC only); `--fly339-log` adds the dev logger (fly339_log.gd).
static func build(L) -> void:
	if F.on():
		var n: Node = F.new(); n.name = "Fly339"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--fly339-log"):
		var g: Node = load("res://scripts/level/fly339/fly339_log.gd").new(); g.name = "Fly339Log"
		L.add_child(g)
