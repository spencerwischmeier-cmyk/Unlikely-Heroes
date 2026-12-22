extends RefCounted
## dome541 (level 1, PC): the domes on the distant city towers (docks/sky.gd _towers) were smooth plain caps with a
## sixteen-sided foot, next to shafts that have windows, bands and roof lights. Same domes, places, sizes and colours:
## now with ribs that meet in a small cap at the top, panels between them that differ a little, and a collar at the foot
## in the tower's own accent colour (the same pick as skyline_look.gd). One draw as before; nothing glows.
## Lines fade out below a pixel, so they don't sparkle at range. `--no-dome541` = the plain caps.

const Device := preload("res://scripts/device.gd")
const Skyline := preload("res://scripts/level/docks/skyline_look.gd")

const CODE := """
shader_type spatial;
render_mode cull_back;

const vec3 PAL[5] = { vec3(0.18, 0.62, 0.61), vec3(0.95, 0.70, 0.24), vec3(0.72, 0.27, 0.18), vec3(0.14, 0.25, 0.37), vec3(0.49, 0.31, 0.56) };
uniform vec3 paint : source_color = vec3(0.6, 0.85, 1.0);      // sky.gd's dome paint, times each dome's own tint
varying vec3 lp;
varying flat float seed;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// a line of half width w at distance d, never thinner than a pixel but fainter instead
float line(float d, float w, float px) {
	float hw = max(w, px * 0.5);
	return (1.0 - smoothstep(hw - px * 0.5, hw + px * 0.5, d)) * min(w / hw, 1.0);
}

void vertex() {
	lp = VERTEX;
	seed = fract(sin(dot(floor(MODEL_MATRIX[3].xz), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 own = COLOR.rgb * paint;
	vec3 accent = PAL[int(floor(seed * 4.999))];
	float ring = max(length(lp.xz), 0.001);
	float ribs = seed > 0.5 ? 12.0 : 16.0;
	float a = (atan(lp.z, lp.x) / TAU + 0.5) * ribs;
	float side = abs(fract(a + 0.5) - 0.5) * TAU / ribs * ring;   // distance to the nearest rib, in dome radii
	float up = atan(lp.y, ring) / (PI * 0.5);                     // 0 at the foot, 1 at the top
	vec2 e = vec2(length(dFdx(lp)), length(dFdy(lp)));
	float px = max(max(e.x, e.y), 0.0005);
	float tier = up < 0.42 ? 0.0 : (up < 0.72 ? 1.0 : 2.0);
	float cell = hash(vec2(mod(floor(a), ribs), tier) + seed * 31.0);
	float show = clamp(1.6 - px * 14.0, 0.0, 1.0);
	vec3 alb = own * mix(1.0, 0.86 + 0.24 * cell, show);
	float seam = max(line(abs(up - 0.42), 0.012, px), line(abs(up - 0.72), 0.012, px));
	alb = mix(alb, own * 0.62, seam * 0.8);
	float rib = line(side, 0.03, px);
	alb = mix(alb, mix(own, vec3(1.0), 0.35), rib * 0.75);
	float shade = line(abs(side - 0.05), 0.016, px) * (1.0 - rib);   // the shadow line beside each rib
	alb = mix(alb, own * 0.55, shade * 0.6);
	float foot = 1.0 - smoothstep(0.1 - px, 0.1 + px, lp.y);
	alb = mix(alb, accent, foot * 0.9);
	alb = mix(alb, accent * 0.5, line(abs(lp.y - 0.115), 0.014, px));
	float cap = smoothstep(0.9 - px, 0.9 + px, up);
	alb = mix(alb, accent, cap * 0.9);
	ALBEDO = alb;
	ROUGHNESS = mix(0.3, 0.55, max(max(foot, cap), rib));
	METALLIC = 0.1;
}
"""

static func on() -> bool:
	return Device.tier() == "pc" and Skyline.on() and not OS.get_cmdline_user_args().has("--no-dome541")

static func mesh(d: SphereMesh) -> void:
	d.radial_segments = 32; d.rings = 9

static func material() -> ShaderMaterial:
	var sh := Shader.new(); sh.code = preload("res://scripts/level/g707/g707.gd").real(CODE)      # --g707: colours as written on PC
	var m := ShaderMaterial.new(); m.shader = sh
	return m
