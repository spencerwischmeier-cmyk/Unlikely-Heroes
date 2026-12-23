extends RefCounted
## The distant city skyline look (sky.gd _towers): one spatial shader for the tower shafts, setbacks and spires,
## in place of the flat white material: no new meshes, no extra draws (same MultiMeshes), compat-safe.
##   - window grids in metres (floors 3.6 m, bays 3.2-4.5 m), a share of them lit at random, warmer and more of
##     them with the `dusk` uniform
##   - colour bands every few floors and a roof cap at the top of each tier in the Skyharbor palette (teal,
##     saffron, rust, navy, plum), one accent per tower
##   - billboards on the towers nearest the islands, on the side facing them (scrolling stripes, framed)
##   - blinking red aircraft lights on the spire tips and on the roof caps of the tall towers
##   - the lower shafts fade into the cloud haze
## Phones get windows, bands and lights but no billboards.
##   --no-skyline-look   the old flat white towers
## atmos509 sets `bb_cut` to flicker and dim the billboards the same way (emission only).
## atmos508 sets `per_tower` and each tower's custom data to put some of its windows out (off by default: as before).

const Device := preload("res://scripts/device.gd")

const CODE := """
shader_type spatial;
render_mode cull_back;

uniform int kind = 0;               // 0 shafts and setbacks, 1 spires
uniform float dusk : hint_range(0.0, 1.0) = 0.35;
uniform bool billboards = true;
uniform vec4 haze : source_color = vec4(0.86, 0.9, 0.96, 1.0);
uniform bool per_tower = false;    // atmos508: INSTANCE_CUSTOM.r is this tower's share of windows out (a power cut)
uniform bool bb_cut = false;       // atmos509: INSTANCE_CUSTOM.g is how far this tower's billboards have gone out (0 lit, 0-1 flickering, 1 dim)
uniform bool bb_still = false;     // a768: reduced flashing, the billboards fade evenly instead of flickering

const vec3 PAL[5] = { vec3(0.18, 0.62, 0.61), vec3(0.95, 0.70, 0.24), vec3(0.72, 0.27, 0.18), vec3(0.14, 0.25, 0.37), vec3(0.49, 0.31, 0.56) };

varying vec3 lp;
varying vec3 wp;
varying vec4 inst;   // radius, height, seed, top of this piece (world y)
varying vec2 ctr;
varying flat float out508;
varying flat float bb509;
varying flat float seed509;   // the seed, not interpolated: one flicker for the whole billboard

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	lp = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 c = MODEL_MATRIX[3].xyz;
	float h = length(MODEL_MATRIX[1].xyz);
	inst = vec4(length(MODEL_MATRIX[0].xyz), h, fract(sin(dot(floor(c.xz), vec2(12.9898, 78.233))) * 43758.5453), c.y + h * 0.5);
	ctr = c.xz;
	out508 = per_tower ? INSTANCE_CUSTOM.r : 0.0;
	bb509 = (per_tower && bb_cut) ? INSTANCE_CUSTOM.g : 0.0;
	seed509 = inst.z;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float seed = inst.z;
	vec3 accent = PAL[int(floor(seed * 4.999))];
	vec3 alb = base;
	vec3 em = vec3(0.0);
	float rough = 0.55;
	float below_top = inst.w - wp.y;
	if (kind == 0) {
		float u = (atan(lp.z, lp.x) + PI) * inst.x;
		float fy = wp.y / 3.6;
		float fl = floor(fy);
		float cw = 3.2 + step(0.5, seed) * 1.3;
		float cl = floor(u / cw);
		vec2 f = vec2(fract(u / cw), fract(fy));
		float win = step(0.2, f.x) * step(f.x, 0.8) * step(0.26, f.y) * step(f.y, 0.8);
		float band = step(fract((fl + floor(seed * 9.0)) / 9.0), 0.2);
		float cap = step(below_top, 4.5) + step(abs(below_top - 6.2), 0.45);
		float paint = max(band, cap);
		alb = mix(base, accent, min(paint, 1.0) * 0.92);
		win *= 1.0 - min(paint, 1.0);
		float lit = step(hash(vec2(cl, fl) + seed * 17.0), 0.26 + 0.3 * dusk);
		vec3 glass = mix(base * 0.6, vec3(0.34, 0.48, 0.64), 0.6);
		alb = mix(alb, glass, win);
		vec3 warm = mix(vec3(1.0, 0.86, 0.62), vec3(1.0, 0.62, 0.32), dusk);
		em = warm * (win * lit * (1.3 + 2.2 * dusk) * (0.7 + 0.6 * hash(vec2(fl, cl + 3.0))));
		em *= 1.0 - step(0.0001, out508) * step(hash(vec2(cl + 11.0, fl * 1.37) + seed * 5.0), out508);   // atmos508
		rough = mix(0.6, 0.12, win);
		// aircraft lights round the roof cap of the tall towers
		if (inst.w > 40.0 && below_top < 0.9) {
			float dot_ = step(0.8, fract(u / 9.0));
			float blink = step(0.8, fract(TIME * 0.6 + seed * 5.0));
			em += vec3(1.0, 0.15, 0.08) * dot_ * blink * 6.0;
		}
		// billboards on the nearer towers, on the side facing the islands
		if (billboards && seed > 0.3 && length(ctr) < 340.0 && below_top > 7.0 && below_top < 24.0) {
			float face = dot(normalize(lp.xz), normalize(-ctr));
			if (face > 0.8) {
				vec3 c1 = PAL[int(floor(fract(seed * 7.0) * 4.999))];
				float stripe = step(0.55, fract(wp.y * 0.09 - TIME * 0.12 + seed));
				vec3 bb = mix(c1, vec3(1.0, 0.95, 0.84), stripe * 0.45);
				float frame = 1.0 - step(0.83, face) * step(7.6, below_top) * step(below_top, 23.4);
				bb = mix(bb, vec3(0.1, 0.12, 0.16), frame);
				alb = bb;
				em = bb * (1.0 - frame) * (0.9 + 0.8 * dusk);
				if (bb509 > 0.0) {   // atmos509: flickers while it goes out or comes back, dim between
					float on = step(bb509, hash(vec2(floor(TIME * 11.0), seed509 * 31.0)));
					em *= bb509 > 0.999 ? 0.12 : mix(0.12, 1.0, bb_still ? 1.0 - bb509 : on);
				}
				rough = 0.4;
			}
		}
	} else {
		// spires: accent bands, a blinking aircraft light on the tip
		alb = mix(base, accent, step(0.5, fract(lp.y * 3.0 + 0.25)) * 0.7);
		float tip = step(0.4, lp.y);
		float blink = step(0.75, fract(TIME * 0.5 + seed * 3.0));
		alb = mix(alb, vec3(1.0, 0.25, 0.15), tip);
		em = vec3(1.0, 0.15, 0.08) * tip * (0.4 + blink * 7.0);
	}
	// the lower shafts melt into the cloud haze
	float low = clamp((-wp.y - 10.0) / 140.0, 0.0, 1.0);
	alb = mix(alb, haze.rgb, low * 0.7);
	em *= 1.0 - low * 0.85;
	ALBEDO = alb;
	EMISSION = em;
	ROUGHNESS = rough;
	METALLIC = 0.08;
}
"""

static var _sh: Shader

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-skyline-look")

static func material(kind: int) -> ShaderMaterial:
	if _sh == null:
		_sh = Shader.new(); _sh.code = preload("res://scripts/level/g751/g751.gd").spire(preload("res://scripts/level/g707/g707.gd").real(CODE))      # --g707: colours as written on PC
	var m := ShaderMaterial.new(); m.shader = _sh
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("billboards", not Device.phone())
	return m
