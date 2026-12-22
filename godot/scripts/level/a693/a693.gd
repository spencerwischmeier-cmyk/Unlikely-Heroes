extends RefCounted
## a693 (2026-12-22): fights keep their own mix. a672 (outages) and a674 (height, open drops) shape the ambience; measured in
## fights (a693_log.gd) a674's wind still rose by half its lift wherever the fight touched an edge, and its street level moved with every
## dodge along one. While a fight is on (duck284's reading: bots close, or a fight or boss theme):
##   wind     a674's lift goes out altogether, also on the Mast's own bed; it comes back with the calm
##   street   the area beds, the hum and the far crowd hold the level they had when the fight began
##   events   a672's far machines, lamps and crackles wait for the end, and are dropped if it takes too long, as under a line
## `--no-a693` = off; `--a693-log=<tsv>` (`--a693-alt`) = the logger.
const D284 := preload("res://scripts/level/duck284/duck284.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a693")

static func fight() -> bool:
	if not ON: return false
	var d: Node = Snd.director
	return D284.fighting(Snd) or (d != null and is_instance_valid(d) and bool(d.get("combat")))
