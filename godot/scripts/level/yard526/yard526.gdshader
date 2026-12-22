// yard526: a scrap fence's surface on a plain wall box (yard526.gd). The box's half extents are baked in the mesh by y_junk_retrofit.gd
// (UV = x, y; UV2.x = z), its own position and normal in CUSTOM0 / CUSTOM1. The wall runs along z.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D pit_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wood = 0.0;       // hitsurf381 reads the pair to tell metal from wood
uniform float rust = 0.6;       // how rusty the sheets are

const float SHEET = 1.25;      // metres, average sheet width
const float RIB = 0.105;       // metres between two waves of corrugated sheet

varying vec3 lpos;
varying vec3 lnrm;
varying vec3 wpos;
varying vec3 ext;

// Every colour below is written as it looks on screen (sRGB numbers). The compat renderer takes them so; the PC renderer wants linear light.
vec3 enc(vec3 c) { c = max(c, vec3(0.0)); return OUTPUT_IS_SRGB ? c : mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1137) + 0.37); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return 0.55 * vn(p) + 0.3 * vn(p * 2.07 + 3.7) + 0.15 * vn(p * 4.3 + 9.1); }

vec3 paint(float r) {
	if (r < 0.26) return vec3(0.30, 0.125, 0.06);     // rust
	if (r < 0.42) return vec3(0.075, 0.24, 0.235);    // faded teal
	if (r < 0.58) return vec3(0.52, 0.44, 0.31);      // old cream
	if (r < 0.72) return vec3(0.30, 0.31, 0.32);      // bare zinc
	if (r < 0.86) return vec3(0.42, 0.13, 0.065);     // red lead
	return vec3(0.50, 0.29, 0.07);                    // ochre
}

void vertex() {
	lpos = CUSTOM0.xyz;
	lnrm = CUSTOM1.xyz;
	ext = vec3(UV.x, UV.y, UV2.x);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float seed = floor(wpos.x + 0.5) * 7.0 + sign(lnrm.x) * 3.0;     // each side of each wall has its own sheets
	float a = lpos.z + ext.z;                      // along the wall
	float y = lpos.y + ext.y;                      // up from the ground
	float px = max(fwidth(a), fwidth(y));          // metres to a pixel: fine lines fade out before they shimmer
	vec2 wp = vec2(wpos.z, wpos.y);
	float n1 = fbm(wp * 1.4 + seed);
	float n2 = vn(wp * 11.0 + seed);
	vec3 c; float met; float rough; float nd = 0.5;
	float slope = 0.0;                             // tilt of the surface along the wall
	float face = step(0.7, abs(lnrm.x));
	if (face > 0.5) {
		// which sheet: borders wander, and a third of the sheets are two short ones with a lap
		float t = a / SHEET; float i = floor(t);
		float b0 = i + 0.5 * (h1(i + seed) - 0.5); float b1 = i + 1.0 + 0.5 * (h1(i + 1.0 + seed) - 0.5);
		if (t < b0) { i -= 1.0; b1 = b0; b0 = i + 0.5 * (h1(i + seed) - 0.5); }
		else if (t > b1) { i += 1.0; b0 = b1; b1 = i + 1.0 + 0.5 * (h1(i + 1.0 + seed) - 0.5); }
		float id = i * 3.7 + seed * 1.3;
		float dl = (t - b0) * SHEET; float dr = (b1 - t) * SHEET;       // metres to its left and right border
		float lap = h1(id + 5.0) < 0.36 ? 0.8 + 0.7 * h1(id + 6.0) : -1.0;
		float dlap = 9.0;
		if (lap > 0.0) { dlap = abs(y - lap); if (y < lap) id += 41.0; }
		float kind = h1(id + 1.0);
		vec3 base = paint(h1(id + 2.0)) * (0.85 + 0.35 * h1(id + 3.0));
		float shade = 1.0;
		float brd = 0.0;
		if (kind < 0.62) {            // corrugated
			float w = a / RIB * TAU;
			float keep = 1.0 - smoothstep(0.16, 0.42, px / RIB);
			slope = cos(w) * 0.85 * keep;
			shade = 1.0 - (0.5 - 0.5 * sin(w)) * 0.34 * keep - 0.17 * (1.0 - keep);
		} else if (kind < 0.86) {     // flat sheet with two pressed ribs
			float r = abs(fract((t - b0) / (b1 - b0) * 2.0) - 0.5) * (b1 - b0) * SHEET * 0.5;
			float keep = 1.0 - smoothstep(0.008, 0.03, px);
			float in_r = 1.0 - smoothstep(0.03, 0.045, r);
			slope = in_r * smoothstep(0.012, 0.03, r) * 0.7 * sign(fract((t - b0) / (b1 - b0) * 2.0) - 0.5) * keep;
			shade = 1.0 - in_r * 0.12 * keep;
		} else {                      // upright boards
			brd = 1.0;
			float bw = 0.2; float bi = floor(a / bw);
			float g = abs(fract(a / bw) - 0.5) * bw;
			float grain = vn(vec2(a * 55.0, y * 2.2) + bi * 9.0) * (1.0 - smoothstep(0.006, 0.02, px)) + 0.5 * smoothstep(0.006, 0.02, px);
			base = vec3(0.27, 0.15, 0.08) * (0.7 + 0.6 * h1(bi + seed)) * (0.75 + 0.5 * grain);
			shade = mix(1.0, 0.3, smoothstep(bw * 0.5 - 0.012 - px, bw * 0.5 - 0.004, g));
		}
		// rust: from the foot, from the borders and laps, in blooms, and running down from the screw rows
		float edge = 1.0 - smoothstep(0.0, 0.10 + 0.10 * n2, min(min(dl, dr), dlap));
		float foot = 1.0 - smoothstep(0.05, 0.35 + 0.7 * n1, y);
		float bloom = smoothstep(0.52, 0.72, fbm(wp * 1.1 + id));
		float run = smoothstep(0.55, 0.85, vn(vec2(a * 9.0, y * 0.5 + id))) * smoothstep(0.45, 0.7, n1 + 0.15);
		float rr = clamp((edge * 0.6 + foot * 0.75 + bloom * 0.7 + run * 0.55) * (rust + 0.6 * h1(id + 4.0)), 0.0, 1.0) * (1.0 - brd);
		vec3 rc = mix(vec3(0.13, 0.05, 0.025), vec3(0.42, 0.17, 0.06), vn(wp * 5.0));
		c = base * (0.82 + 0.3 * n1);
		float bare = smoothstep(0.7, 0.85, edge * 0.55 + n2 * 0.5) * (1.0 - brd);
		c = mix(c, vec3(0.42, 0.42, 0.43), bare * 0.7);
		c = mix(c, rc, rr);
		// the sheet on the left lies over this one: its shadow, and a light lip on its own border
		float fine = 1.0 - smoothstep(0.02, 0.08, px);
		shade *= 1.0 - 0.62 * (1.0 - smoothstep(0.0, 0.035 + px, dl));
		if (lap > 0.0 && y < lap) shade *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.05 + px, dlap));
		c *= shade;
		c = mix(c, c * 1.5 + 0.03, (1.0 - smoothstep(0.004, 0.012 + px, dr)) * fine * (1.0 - brd) * 0.7);
		// two rows of roofing screws with their washers
		float sy = min(abs(y - 0.45), abs(y - 1.95));
		float sz = abs(fract(a / (RIB * 3.0)) - 0.5 + 0.25) * RIB * 3.0;
		float sd = length(vec2(sy, sz));
		float kp = 1.0 - smoothstep(0.004, 0.014, px);
		c = mix(c, c * 0.45, (1.0 - smoothstep(0.016, 0.03, sd)) * kp);
		c = mix(c, vec3(0.45, 0.43, 0.4), (1.0 - smoothstep(0.009, 0.014, sd)) * kp);
		met = mix(0.35, 0.05, rr) * (1.0 - brd);
		rough = mix(0.5 + 0.12 * n1, 0.88, max(rr, brd));
		nd = 0.35 + rr * 0.8;
		// the cap rail over the top, and the shadow under it
		float cap = smoothstep(ext.y * 2.0 - 0.115 - px, ext.y * 2.0 - 0.115, y);
		c *= 1.0 - 0.55 * smoothstep(ext.y * 2.0 - 0.24, ext.y * 2.0 - 0.115, y) * (1.0 - cap);
		vec3 rail = mix(vec3(0.17, 0.165, 0.17), rc, smoothstep(0.45, 0.7, n1) * 0.8);
		c = mix(c, rail, cap); slope *= 1.0 - cap; met = mix(met, 0.5, cap); rough = mix(rough, 0.55, cap);
	} else {
		// the top, the ends and the rounded edges: worn steel channel
		float worn = smoothstep(0.4, 0.75, fbm(vec2(wpos.z + wpos.x, wpos.y + wpos.x * 2.0) * 2.0));
		c = mix(vec3(0.2, 0.19, 0.19), vec3(0.32, 0.13, 0.055), worn);
		float edge = 1.0 - max(abs(lnrm.x), max(abs(lnrm.y), abs(lnrm.z)));
		c = mix(c, vec3(0.42, 0.41, 0.4), smoothstep(0.1, 0.25, edge) * 0.6 * (1.0 - worn));
		met = 0.5 * (1.0 - worn); rough = 0.5 + 0.35 * worn;
	}
	c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.35 + 0.4 * n1, y));   // grime at the foot
	ALBEDO = enc(pow(max(c, vec3(0.0)), vec3(0.8)));      // a little lift, so the shaded sides still read
	METALLIC = met;
	ROUGHNESS = rough;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, 0.0, slope, 0.0)).xyz);
	vec3 pit = texture(pit_nrm, (abs(lnrm.y) > 0.7 ? wpos.xz : vec2(wpos.z + wpos.x, wpos.y)) * 1.1).xyz * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, pit.y * 0.35 * nd, pit.x * 0.35 * nd, 0.0)).xyz);
}
