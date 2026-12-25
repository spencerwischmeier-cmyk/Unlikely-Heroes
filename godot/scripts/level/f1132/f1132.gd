extends RefCounted
## f1132 (2026-12-25, `--no-f1132` = off, PC only): Dodger and the Hornets flew round things that were no longer there. Their map of what
## is solid in the air (fly339.gd, and f968.gd's small pieces for Dodger) is made once, in the first seconds after a load, from every mesh
## in sight. Continue a save at a fight and hit flashes, shots, flying scrap and the Work Crew's barricades went into it for good, like
## l1130's walls for the townsfolk. The same things are left out here
const Device := preload("res://scripts/device.gd")
const T1128 := preload("res://scripts/level/t1128/t1128.gd")
const L1130 := preload("res://scripts/level/l1130/l1130.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1132") and Device.tier() == "pc"

## fly339._read: leave this branch out?
static func passing(n: Node) -> bool:
	return ON and (T1128.passing(n) or (n.get_parent() == Game.main and n.name in L1130.PASSING))
