extends RefCounted
## t1173 (`--no-t1173`, PC only): f1157 lets the view follow late when a corner cuts the camera's pivot in towards Vesk. With a wall behind the
## lens the boom gets shorter in the same tick, by about as much: the lens hardly moved, and following late pushed it 0.3-0.5 m to the side
## and back instead (backing into a wall, landing by one). Now it only follows late what the lens itself would have jumped.
const LEAST := 0.1      # m: a lens step under this needs no easing (f1157's LATE_MIN)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-t1173") and preload("res://scripts/device.gd").tier() == "pc"

## `late` = what f1157 holds back now, `step` = the part of it from this tick, `boom` = how much the boom grew this tick, `back` = the way the
## boom points, from the pivot to the lens
static func trim(late: Vector3, step: Vector3, boom: float, back: Vector3) -> Vector3:
	if not ON or boom >= 0.0 or step.length_squared() < 1e-6: return late
	var lens := back * boom - step      # how far the lens goes with nothing held back
	if lens.length_squared() >= step.length_squared(): return late
	return late - step - (lens if lens.length() > LEAST else Vector3.ZERO)
