extends RefCounted
## cone555 (`--no-cone555` = off; PC only): the Crane Yard floodlights' beams (yard_look.gd cone()) are soft on both sides.
## Their softness was measured against the middle of the screen instead of the line of sight, so a beam seen off to one side
## had a hard edge, and its 14 flat facets showed as stripes. Same places, tint and strength.
const Device := preload("res://scripts/device.gd")
const WAS := "smoothstep(0.0, 0.6, side)"
const NOW := "smoothstep(0.0, 0.95, abs(dot(normalize(NORMAL), VIEW)))"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cone555")

static func _pc() -> bool: return ON and Device.tier() == "pc" and not Device.lite()
static func code(c: String) -> String: return c.replace(WAS, NOW) if _pc() else c
static func segs(n: int) -> int: return 40 if _pc() else n
