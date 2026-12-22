extends RefCounted
## o619 (PC only, `--no-o619` = off): the panic's smoke and flames (chaos.gd) pay only for the part of a card that shows.
## Smoke is lit: every pixel of every card went through noise, depth and all the lamps, also where the puff is fully see-through.
## A pixel that shows nothing now stops at once, and a puff that shows nowhere (just born, dying, or right at the lens) is not
## drawn. The rest is the same arithmetic, so the picture is the same.
## The two shader files get these lines on PC only: a phone's graphics chip is slower with `discard`.
## Bench: o619_bench.gd. Map of the level: o619_census.gd.
const Device := preload("res://scripts/device.gd")
const FAINT := "0.002"      # under half a step of an 8 bit picture even over white
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o619") and Device.tier() == "pc" and not Device.lite()

static func shader(path: String) -> Shader:
	var sh: Shader = load(path)
	if ON and not sh.has_meta("o619"):
		sh.set_meta("o619", true)
		sh.code = _smoke(sh.code) if path.contains("smoke") else _fire(sh.code)     # before its first use: compiled once
	return sh

## a card faces the camera, so all of it lies at one depth and g640's lens fade is one number for the whole card
const GONE := "\tif (pc.a <= 0.0 || (g640 && -MODELVIEW_MATRIX[3].z <= %s)) MODELVIEW_MATRIX = mat4(vec4(0.0), vec4(0.0), vec4(0.0), MODELVIEW_MATRIX[3]);\n"

static func _smoke(c: String) -> String:
	c = _put(c, "\tseed = float(INSTANCE_ID) * 3.17;\n", GONE % "0.3")
	c = _put(c, "\tvec2 q = UV - 0.5;\n", "\tif (soft_k > 0.0 && dot(q, q) >= 0.25) discard;\n")
	c = _put(c, "\tfloat a = smoothstep(1.0, 0.45, r);\n", "\tif (a <= 0.0) discard;\n")
	return _put(c, "\tALPHA = clamp(a * pc.a * soft * (0.7 + 0.6 * n), 0.0, 1.0);\n", "\tif (ALPHA < %s) discard;\n" % FAINT)

static func _fire(c: String) -> String:
	c = _put(c, "\tseed = float(INSTANCE_ID) * 7.31;\n", GONE % "0.2")
	# the noise can push the tongue's outline out by 0.225 to a side and 0.25 all round: beyond that nothing can show
	c = _put(c, "\tfloat up = 1.0 - uv.y;                       // 0 at the base, 1 at the tip\n",
		"\tvec2 far = vec2(max(abs(uv.x - 0.5) - 0.225 * up, 0.0) * 2.0 / (0.35 + 0.9 * uv.y), (uv.y - 0.68) * 1.35);\n\tif (dot(far, far) >= 1.1025) discard;\n")
	return _put(c, "\tfloat a = smoothstep(0.2, 0.55, shape);\n", "\tif (a <= 0.0) discard;\n")

static func _put(c: String, after: String, add: String) -> String:
	if not c.contains(after): push_error("o619: the shader changed, not found: " + after.strip_edges()); return c
	return c.replace(after, after + add)
