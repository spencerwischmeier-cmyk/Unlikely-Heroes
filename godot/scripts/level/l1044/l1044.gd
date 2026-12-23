extends RefCounted
## l1044 (2026-12-23, `--no-l1044` = off, PC only): in a fight each bot that came within 11 m of a talker or a stall keeper made them
## "flinch" (life77): they slid 0.8 m to the side without a step, crouched or upright, and slid back 1.6 s later, up to seven times
## in 80 s for one person. Now they duck where they are, turned away from the bot.
##   STEP    no slide
##   DUCK    those crowd123 sent to a clear spot stood upright there and looked at Vesk with a bot right beside them: they duck too,
##           and look up again once it has gone
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1044") and not Device.phone()

## life77._scan: the step away from the fight
static func step(off: Vector3) -> Vector3:
	return Vector3.ZERO if ON else off

## crowd123._drive, waiting at the clear spot: is a bot close to them just now? (c = life77's record)
static func ducks(c: Dictionary) -> bool:
	return ON and c.get("kind", "") == "flinch" and float(c.get("hold", 0.0)) > preload("res://scripts/level/f939/f939.gd").sec()
