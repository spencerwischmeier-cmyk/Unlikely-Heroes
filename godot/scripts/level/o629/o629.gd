extends RefCounted
## o629 (level 1, PC): the far view costs less for the same picture. The clouds, the sky and the far rock are worked out
## from many layers of noise per pixel, and much of that ended up invisible. Each shader now stops as soon as the rest
## can't show:
##   puff    a cloud puff fills about half of its card; the other half worked out four layers of noise to draw nothing
##   high    the same for the high clouds (cloud534), four times the noise per pixel
##   sky     cloud banks are only worked out below the height where they have faded out, their light side only where there
##           is cloud, and the high streaks only in the band they are drawn in
##   rock    joints and grain of the islets and rock cones fade out with distance; faded out they are not worked out
## The numbers drawn are the same. Every edit is on exact text: a shader that has
## changed is left as it is. `--no-o629` = as before, `--o629-log` = what was edited.

const Device := preload("res://scripts/device.gd")
static var _args := OS.get_cmdline_user_args()
static var ON: bool = Device.tier() == "pc" and not _args.has("--no-o629")
static var _log: bool = _args.has("--o629-log")

## [from, to] pairs, all or nothing
static func _edit(code: String, pairs: Array, what: String) -> String:
	if not ON: return code
	for p in pairs:
		if not code.contains(p[0]):
			print("[o629] ", what, ": the shader has changed, left as it was")
			return code
	for p in pairs: code = code.replace(p[0], p[1])
	if _log: print("[o629] ", what)
	return code

# ---- docks/sky.gd PUFF. blob is 0 from o629_r + (n - 0.5) * 0.7 = 1 on, and n only grows from layer to layer
const PUFF := [["	float n = fbm(UV * 3.0 + seed * 17.0 + TIME * 0.01);", """	float o629_r = length(uv * vec2(1.0, 1.4)); float n = 0.0;
	{
		vec2 q = UV * 3.0 + seed * 17.0 + TIME * 0.01; float a = 0.5;
		for (int i = 0; i < 4; i++) { n += a * noise(q); if (o629_r + (n - 0.5) * 0.7 >= 1.0) discard; q = q * 2.1 + 1.7; a *= 0.5; }
	}"""]]

static func puff(code: String) -> String:
	return _edit(code, PUFF, "puffs")

## the puff shader as it was, for cloud534 to rewrite
static func plain(code: String) -> String:
	return code.replace(PUFF[0][1], PUFF[0][0])

# ---- cloud534's text: nothing is drawn from c534_r = 0.97 out, nor where c534_d is not above 0
const HIGH := [["	vec2 c534_p = uv * vec2(1.8, 1.0) * 1.1 + seed * 57.0;", """	float o629_r = length(vec2(uv.x, uv.y * (uv.y > 0.0 ? 1.9 : 1.15)));
	if (o629_r >= 0.97) discard;
	vec2 c534_p = uv * vec2(1.8, 1.0) * 1.1 + seed * 57.0;"""],
	["	float c534_l = fbm(", "	if ((0.8 - o629_r) * 1.2 + (n - 0.47) * 1.9 <= 0.0) discard;\n	float c534_l = fbm("]]

static func high(code: String) -> String:
	return _edit(code, HIGH, "high clouds")

# ---- shaders/sky_skyharbor.gdshader
const SKY := [["		float n = fbm(cp + vec2(3.0, 1.0));", "		if (h < 0.6) {   // o629: faded out above\n		float n = fbm(cp + vec2(3.0, 1.0));"],
	["		vec2 sdir = normalize(sun.xz + vec2(0.0001)) * 0.12;", "		if (cov > 0.0) {   // o629\n		vec2 sdir = normalize(sun.xz + vec2(0.0001)) * 0.12;"],
	["		col = mix(col, cc, cov * 0.9);", "		col = mix(col, cc, cov * 0.9);\n		} }"],
	["		if (lite < 0.5) {", "		if (lite < 0.5 && h > 0.12 && h < 1.0) {"]]

static func sky(code: String) -> String:
	return _edit(code, SKY, "sky")

# ---- islet543's rock(), also used by keel544
const ROCK := [["	crack = (1.0 - smoothstep(0.0, 0.09, j)) * smoothstep(0.42, 0.62, n3(p * 0.23 + 31.0)) * clamp(1.5 - px * 3.0, 0.0, 1.0);",
	"	crack = px < 0.5 && j < 0.09 ? (1.0 - smoothstep(0.0, 0.09, j)) * smoothstep(0.42, 0.62, n3(p * 0.23 + 31.0)) * clamp(1.5 - px * 3.0, 0.0, 1.0) : 0.0;"],
	["	float j = abs(n3(vec3(p.x * 0.42 + warp * 0.2, p.y * 0.06, p.z * 0.42)) * 2.0 - 1.0);",
	"	float j = px < 0.5 ? abs(n3(vec3(p.x * 0.42 + warp * 0.2, p.y * 0.06, p.z * 0.42)) * 2.0 - 1.0) : 1.0;"],
	["	float grain = n3(p * 2.3) * clamp(1.6 - px * 5.0, 0.0, 1.0) + 0.5 * n3(p * 5.7) * clamp(1.6 - px * 12.0, 0.0, 1.0);",
	"	float grain = px < 0.32 ? n3(p * 2.3) * clamp(1.6 - px * 5.0, 0.0, 1.0) : 0.0;\n	if (px < 0.1334) grain += 0.5 * n3(p * 5.7) * clamp(1.6 - px * 12.0, 0.0, 1.0);"]]

static func rock(code: String) -> String:
	return _edit(code, ROCK, "rock")
