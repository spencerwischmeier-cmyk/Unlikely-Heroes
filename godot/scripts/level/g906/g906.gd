extends RefCounted
## g906 (`--no-g906` = off; PC only): the updraft fans' column of rising air (terrace/tkit.gd) is an open cylinder with an even
## haze on it, so its two sides stood in the sky as faint upright lines. The haze and streaks now thin out toward the sides.
## Only takes light away, and only near the sides; the middle, the ends and the motion stay.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g906") and preload("res://scripts/device.gd").tier() == "pc"

## the shader text with the fade as the last line of fragment(), which must be its last function
static func sides(code: String) -> String:
	var end := code.rfind("}")
	if not ON or end < 0: return code
	return code.substr(0, end) + """	// g906: measured level, so looking up or down the column doesn't thin all of it
	vec3 g_up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 g_v = VIEW - g_up * dot(VIEW, g_up);
	ALBEDO *= smoothstep(0.0, 0.65, abs(dot(normalize(NORMAL), g_v)) / max(length(g_v), 0.001));
}
"""
