extends RefCounted
const G := preload("res://scripts/level/eground328/eground328.gd")
## eground328: enemies sit right on the ground (scripts/level/eground328/). Late file. `--no-eground328` leaves the fix out;
## `--eground328-log` measures ground bots and hornets against the floor in a fight (eground328_log.gd, dev).
static func build(L) -> void:
	if G.on():
		var n: Node = G.new(); n.name = "Eground328"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--eground328-log"):
		var p: Node = load("res://scripts/level/eground328/eground328_log.gd").new(); p.name = "Eground328Log"
		L.add_child(p)
