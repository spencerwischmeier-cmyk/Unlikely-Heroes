extends RefCounted
## stick270: right-stick look on a pad (PS5 DualSense first). `--no-stick270` turns it off. PC tier only.
## Measured with stick270_probe.gd (`--stick270-probe`: synthetic joypad motion at `--fixed-fps 60/144/240`).
## Before, the look stick went through two dead zones in a row and a per-axis curve:
##  - the InputMap's per-axis dead zone (0.15, scaled), then camera_rig's radial one (0.18, scaled) on top of it, so
##    nothing moved below about 0.33 of a push, and half a push turned only 26 deg/s (stiff, then a rush to full);
##  - the curve was applied to each axis on its own, so a full diagonal turned 118 deg/s against 224 straight
##    (each axis shrank to 0.64 and then to 0.49 by the curve).
## Now (`look`): one radial dead zone on the raw stick (inner 0.13: a worn stick's 0.08-0.12 drift stays still;
## outer 0.95: a DualSense corner or rim counts as a full push), scaled so speed starts from zero at the edge, and the
## same gentle 1.6 curve applied to the push length (so a diagonal keeps its direction and full speed). Full push
## speed, the full-tilt ramp (+20 % after holding a full push) and the settings' sensitivity are as before.
## Left stick (movement) already uses Input.get_vector's radial scaled 0.2 dead zone and a linear speed: unchanged.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-stick270") and Device.tier() == "pc"
const INNER := 0.13
const OUTER := 0.95
const CURVE := 1.6
static var _full := 0.0

## camera_rig.update: the look stick, already curved (x = yaw, y = pitch, each -1..1) and z = the full-tilt ramp
static func look(dt: float) -> Vector3:
	var v := Vector2(Input.get_action_raw_strength("look_right") - Input.get_action_raw_strength("look_left"),
		Input.get_action_raw_strength("look_down") - Input.get_action_raw_strength("look_up"))
	var m := v.length()
	var inner: float = preload("res://scripts/level/pad495/pad495.gd").inner(INNER)   # pad495: the STICK DEAD ZONE setting
	var q := clampf((m - inner) / (OUTER - inner), 0.0, 1.0)
	_full = _full + dt if q > 0.92 else maxf(0.0, _full - dt * 3.0)
	if q <= 0.0: return Vector3(0, 0, 1.0 + 0.2 * smoothstep(0.25, 0.8, _full))
	var w := v / m * pow(q, CURVE)
	return Vector3(w.x, w.y, 1.0 + 0.2 * smoothstep(0.25, 0.8, _full))
