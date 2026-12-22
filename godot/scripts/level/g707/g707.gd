extends RefCounted
## g707 (ON on PC, `--no-g707` = off; Spencer said yes 12-22): the far city towers and the domes on them have their real
## colours. The same fault as true583 and g704: Forward+ reads colours painted on copies or written in a shader as linear light,
## so they look pale. Here all the mixing is done in the colours as written, and the result is turned into light once at the end;
## the few colours that were already right (the haze, the domes' paint) are read as written too, so nothing is converted twice.
## Glowing windows, billboards and lamps are left alone. The Compatibility renderer (website, phones) shows no difference.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g707") and Device.tier() == "pc"   # Spencer 12-22 5:25 PM ET: yes, correct them

const LINE := "	ALBEDO = alb;"
const REAL := """	vec3 g707 = alb;
	if (!OUTPUT_IS_SRGB) g707 = mix(pow((g707 + vec3(0.055)) / 1.055, vec3(2.4)), g707 / 12.92, lessThan(g707, vec3(0.04045)));
	ALBEDO = g707;"""

static func real(code: String) -> String:
	if not ON or not code.contains(LINE): return code
	return code.replace(" : source_color", "").replace(LINE, REAL)
