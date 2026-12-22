extends RefCounted
## hover565: two things ground316's probe turned up in look64's wall dressing on Dock Plaza and the docks (PC only).
##   shutters  a pair stood open on plain wall, with no window between them; they are closed now, so they read as a shuttered window
##   planters  the plants hung 7 to 14 cm above the soil; they sit in it now, flowers with them
## Same pieces, sizes and colours, no extra random draws, so the rest of the dressing lands where it did. `--no-hover565` = off.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hover565") and Device.tier() == "pc"

const SOIL := 0.63         # m, look64's soil top

## half the distance between a pair of shutters' middles, and how far each stands open (radians); a leaf is 0.5 m wide
static func half() -> float: return 0.255 if ON else 0.62
static func swing() -> float: return 0.0 if ON else 0.18

## how far to move a planter's plant of size `sz`, whose middle look64 puts at 0.85 + 0.15 sz: its foot goes 7% of sz into the soil
static func drop(sz: float) -> float: return SOIL + sz * 0.38 - (0.85 + sz * 0.15) if ON else 0.0
