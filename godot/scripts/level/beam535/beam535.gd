extends RefCounted
## beam535 (level 1, PC): see-through light beams that were cut off in a hard round edge now fade out before it: the two sky
## lighthouses' sweeping beams and the sun shafts (docks/sky.gd), the yard lamps' cones (yard/yard_look.gd) and the
## terrace's column of rising air (terrace/tkit.gd). Their shaders do fade toward the end, but a CylinderMesh gives its
## side only the upper half of the texture (UV.y 0 to 0.5; the caps have the rest), so the fade never got there.
## Only the far end changes; the rest of the beam keeps its strength. Added light can only get less.
## `--no-beam535` = the old cut ends.

static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-beam535")

## the shader text with the fade as the last line of fragment(), which must be its last function. from: how far along it starts
static func soft(code: String, from := 0.5) -> String:
	var end := code.rfind("}")
	if not ON or end < 0: return code
	return code.substr(0, end) + "	ALBEDO *= 1.0 - smoothstep(%.2f, 0.97, UV.y * 2.0);      // beam535: the side ends at UV.y 0.5\n}\n" % from
