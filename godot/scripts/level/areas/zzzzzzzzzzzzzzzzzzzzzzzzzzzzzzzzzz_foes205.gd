extends RefCounted
## foes205: late file. Enemy hit and death feedback readability on level 1 bots: scripts/level/foes205/foes205.gd.
## `--no-foes205` turns it off; `--foes205-probe` (dev) prints how every hit and death read in a fight.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if "--foes205-probe" in args:
		var P: Node = load("res://scripts/level/foes205/foes205_probe.gd").new(); P.name = "Foes205Probe"; L.add_child(P)
	if "--no-foes205" in args: return
	if ResourceLoader.exists("res://scripts/level/foes205/foes205.gd"):
		var F: Node = load("res://scripts/level/foes205/foes205.gd").new(); F.name = "Foes205"; L.add_child(F)
