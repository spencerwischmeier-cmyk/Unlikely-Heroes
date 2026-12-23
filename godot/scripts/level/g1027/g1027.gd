extends RefCounted
## g1027 (`--no-g1027` = off, PC only): surfaces that lay in exactly the same place and flickered as the view moved, found with
## zfight240's probe on main after PR 593 and checked in Forward+ pictures a fraction of a millimetre apart.
##  - the market's shop-houses: neighbours overlap by about 24 cm, and their cornices, sills, floors and awnings share planes.
##    Every second house stands 4 mm further out and 4 mm higher (market_look.gd). Bodies, lamps' reach and signs stay as they are.
##  - the harbor clock's north face lay in the plane of the zip line sign that stands before it: that face is 4 mm thicker (plaza.gd).
##  - the Yard Gate booth's window bars against the notice frame next to them: 4 mm deeper (yard501_booth.gd).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1027") and Device.tier() == "pc"
const STEP := Vector3(0, 0.004, 0.004)

static func house(kit: String) -> Vector3:
	return STEP if ON and kit in ["mk_house_c", "mk_house_d"] else Vector3.ZERO
