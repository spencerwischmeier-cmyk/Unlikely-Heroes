extends RefCounted
## o1050 (`--no-o1050` = off): the level floor and the painted steel cost the graphics card less, same picture (PC, Forward+).
## The floor covers more of the screen than any other surface (17% over 136 views) and the painted steel is next among the
## level's own shaders. Both worked things out that never reach the picture. Here they are left out where that is so:
##  floor (shaders/ground.gdshader and its two copies, the gate deck's and the Crane Bot arena's)
##   - the cobbles read the floor pictures once, along the view line, instead of once more before that for nothing;
##   - a flat side face reads the one side it shows, not both;
##   - the stone's grain and its relief come from two reads instead of six (the relief is baked beside the height).
##  painted steel: the fine noise, rust tint, dings and streaks are worked out only where paint is chipped, rust shows, the
##   face is upright or the speckle is wider than a pixel (spec346 already multiplied them by zero elsewhere).
## Patched in place after spec346 and img499, so the copies pop222 makes later carry it. Costs: manager/o1050/report.md.
const Device := preload("res://scripts/device.gd")
static var _args := OS.get_cmdline_user_args()
static var patched := {}      # shader instance id -> family
static var failed := {}

const T := "res://textures/ground/o1050_grain%s.res"
const GRAIN := """
// o1050: the grain's height (x) and its change a little further along p's two axes (yz), as own_grain() and pave_grain()
// give them; for stone both are baked in one picture a scale (o1050_bake.gd), two reads instead of six
uniform sampler2D o1050_g31 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D o1050_g97 : filter_linear_mipmap_anisotropic, repeat_enable;
vec3 o1050_pave(vec2 p, vec2 dx, vec2 dy) {
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	vec3 a = textureGrad(o1050_g31, p / 0.31, dx / 0.31, dy / 0.31).rgb, b = textureGrad(o1050_g97, q / 0.97, dx / 0.97, dy / 0.97).rgb;
	vec3 v = a * 0.6 + b * 0.4;
	return vec3(v.x, v.yz * (255.0 / 254.0) - 0.5);
}
vec3 o1050_own(vec2 p, float kind, vec2 dx, vec2 dy) {
	if (kind <= 1.5) return o1050_pave(p, dx, dy);
	float h = own_grain(p, kind, dx, dy);
	return vec3(h, own_grain(p + vec2(0.0025, 0.0), kind, dx, dy) - h, own_grain(p + vec2(0.0, 0.0025), kind, dx, dy) - h);
}
"""

const SIDE := [
	["vec4 ax = texture(alb, vec3(ux, side_layer)), az = texture(alb, vec3(uz, side_layer));
		vec4 nx = texture(nrm, vec3(ux, side_layer)), nz = texture(nrm, vec3(uz, side_layer));",
	"bool o1050_one = min(wx, 1.0 - wx) < 0.002 && fwidth(wx) < 0.0005;      // o1050: a flat face, square to x or z
		vec2 o1050_u = wx > 0.5 ? ux : uz;
		vec4 ax, az, nx, nz;
		if (o1050_one) {
			ax = texture(alb, vec3(o1050_u, side_layer)); az = ax;
			nx = texture(nrm, vec3(o1050_u, side_layer)); nz = nx;
		} else {
			ax = texture(alb, vec3(ux, side_layer)); az = texture(alb, vec3(uz, side_layer));
			nx = texture(nrm, vec3(ux, side_layer)); nz = texture(nrm, vec3(uz, side_layer));
		}"],
	["vec4 adx = texture(alb, vec3(ux * 3.7, side_layer)), adz = texture(alb, vec3(uz * 3.7, side_layer));
			vec4 amx = textureLod(alb, vec3(ux * 3.7, side_layer), 6.0), amz = textureLod(alb, vec3(uz * 3.7, side_layer), 6.0);",
	"vec4 adx, adz, amx, amz, o1050_nx, o1050_nz;
			if (o1050_one) {
				adx = texture(alb, vec3(o1050_u * 3.7, side_layer)); adz = adx;
				amx = textureLod(alb, vec3(o1050_u * 3.7, side_layer), 6.0); amz = amx;
				o1050_nx = texture(nrm, vec3(o1050_u * 3.7, side_layer)); o1050_nz = o1050_nx;
			} else {
				adx = texture(alb, vec3(ux * 3.7, side_layer)); adz = texture(alb, vec3(uz * 3.7, side_layer));
				amx = textureLod(alb, vec3(ux * 3.7, side_layer), 6.0); amz = textureLod(alb, vec3(uz * 3.7, side_layer), 6.0);
				o1050_nx = texture(nrm, vec3(ux * 3.7, side_layer)); o1050_nz = texture(nrm, vec3(uz * 3.7, side_layer));
			}"],
	["tnorm(texture(nrm, vec3(ux * 3.7, side_layer)), ", "tnorm(o1050_nx, "],
	["tnorm(texture(nrm, vec3(uz * 3.7, side_layer)), ", "tnorm(o1050_nz, "],
]

const TOP := [
	["vec4 a = texture(alb, vec3(uv, layer));
		vec4 n = texture(nrm, vec3(uv, layer));",
	"vec4 a = vec4(0.0), n = vec4(0.0);
		if (g632 <= 0.0) { a = texture(alb, vec3(uv, layer)); n = texture(nrm, vec3(uv, layer)); }      // o1050: the cobbles read theirs below"],
	["float g0 = pave_grain(wpos.xz, dx, dy);
				float gx = pave_grain(wpos.xz + vec2(0.0022, 0.0), dx, dy);
				float gz = pave_grain(wpos.xz + vec2(0.0, 0.0022), dx, dy);",
	"vec3 o1050_v = o1050_pave(wpos.xz, dx, dy); float g0 = o1050_v.x;"],
	["vec2 gr = -vec2(gx - g0, gz - g0) * mix(1.7, 3.0, pj) * pd;", "vec2 gr = -o1050_v.yz * 0.88 * mix(1.7, 3.0, pj) * pd;      // (baked 2.5 mm apart, was 2.2)"],
	["float g0 = own_grain(p, g873, dx, dy);
				float gx = own_grain(p + vec2(0.0025, 0.0), g873, dx, dy);
				float gy = own_grain(p + vec2(0.0, 0.0025), g873, dx, dy);",
	"vec3 o1050_v = o1050_own(p, g873, dx, dy); float g0 = o1050_v.x;"],
	["dn = -vec2(gx - g0, g0 - gy) * k.z;", "dn = -vec2(o1050_v.y, -o1050_v.z) * k.z;"],
	["float g0 = own_grain(p, g873s, dx, dy);
				vec2 gr = -vec2(own_grain(p + vec2(0.0025, 0.0), g873s, dx, dy) - g0, g0 - own_grain(p + vec2(0.0, 0.0025), g873s, dx, dy)) * k.z;",
	"vec3 o1050_v = o1050_own(p, g873s, dx, dy); float g0 = o1050_v.x;
				vec2 gr = -vec2(o1050_v.y, -o1050_v.z) * k.z;"],
]

const STEEL := [
	["	float n3 = mix(0.5, noise(wpos * 31.0), spec346_bl(31.0, spec346_fw));\n", ""],
	["vec3 steel = vec3(0.45, 0.45, 0.47) * (0.7 + 0.4 * n3);",
	"float n3 = 0.5; float o1050_b = spec346_bl(31.0, spec346_fw);
	if (chipm > 0.0 && o1050_b > 0.0) n3 = mix(0.5, noise(wpos * 31.0), o1050_b);      // o1050: only bare steel shows it
	vec3 steel = vec3(0.45, 0.45, 0.47) * (0.7 + 0.4 * n3);"],
	["float ding = smoothstep(0.88, 0.95, noise(wpos * vec3(17.0, 4.0, 17.0) + 3.0)) * 0.85 * chip * spec346_bl(17.0, spec346_fw);",
	"float ding = 0.85 * chip * spec346_bl(17.0, spec346_fw);
	if (ding > 0.0) ding *= smoothstep(0.88, 0.95, noise(wpos * vec3(17.0, 4.0, 17.0) + 3.0));"],
	["float streak = noise(vec3(wpos.x * 7.0 + wpos.z * 7.0, wpos.y * 0.35, 0.0)) * noise(vec3(wpos.x * 2.3 - wpos.z * 1.9, wpos.y * 0.2, 5.0));",
	"float streak = 0.0;
	if (vert * streaks * spec346_bl(10.0, spec346_fw) > 0.0005) streak = noise(vec3(wpos.x * 7.0 + wpos.z * 7.0, wpos.y * 0.35, 0.0)) * noise(vec3(wpos.x * 2.3 - wpos.z * 1.9, wpos.y * 0.2, 5.0));"],
	["vec3 rust_c = mix(vec3(0.17, 0.065, 0.03), vec3(0.5, 0.21, 0.07), noise(wpos * 4.0));",
	"vec3 rust_c = vec3(0.0);
	if (rr > 0.0) rust_c = mix(vec3(0.17, 0.065, 0.03), vec3(0.5, 0.21, 0.07), noise(wpos * 4.0));"],
	["float m82g = (noise(wpos * 23.0) - 0.5) * spec346_bl(23.0, spec346_fw);",
	"float m82g = spec346_bl(23.0, spec346_fw);
	if (m82g > 0.0) m82g *= noise(wpos * 23.0) - 0.5;"],
]

## family: [signature texts], [[old, new], ...], helper put before fragment()
static func _families() -> Dictionary:
	return {
		"floor": [["float own_grain(", "side_layer"], TOP + SIDE, GRAIN],
		"floor_copy": [["uniform sampler2DArray alb", "side_layer"], SIDE, ""],
		"painted_steel": [["uniform float paint_rough", "spec346_fw", "float ding"], STEEL, ""],
	}

static func wanted() -> bool:
	if _args.has("--no-o1050"): return false
	if _args.has("--o1050-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

## the cheaper text of a shader, or "" (not ours, or its text has changed)
static func text(code: String) -> String:
	if code.contains("o1050"): return ""
	var fams := _families()
	for fam: String in fams:
		var f: Array = fams[fam]
		if not f[0].all(func(t: String) -> bool: return code.contains(t)): continue
		for r: Array in f[1]:
			if code.count(r[0]) != 1: failed[fam] = r[0].left(60); return ""
			code = code.replace(r[0], r[1])
		return code.insert(code.find("void fragment()"), f[2] + "\n")
	return ""

static func patch(sh: Shader) -> void:
	if sh == null or patched.has(sh.get_instance_id()): return
	var out := text(sh.code)
	if out == "": return
	sh.code = out; patched[sh.get_instance_id()] = sh.resource_path.get_file()
	if out.contains("o1050_g31"): for k in ["31", "97"]: sh.set_default_texture_parameter("o1050_g" + k, load(T % k))

static func patch_all() -> void:
	for p in ["shaders/ground", "shaders/painted_steel", "scripts/level/sharp182/deck_fill", "scripts/level/arenafloor/arenafloor_ground"]:
		patch(load("res://%s.gdshader" % p))
