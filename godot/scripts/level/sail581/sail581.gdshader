// sail581: a sewn sun sail (sail581.gd). UV runs 0..1 over the sail, `size` is its size in metres.
// The two cloth colours are used exactly as the plain sail used them, on both renderers; everything here only shades them.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 one = vec3(1.0);
uniform vec3 two = vec3(1.0);
uniform vec2 size = vec2(8.0);
uniform float seed = 0.0;

varying vec3 tu;

float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1137) + 0.37); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return 0.55 * vn(p) + 0.3 * vn(p * 2.07 + 3.7) + 0.15 * vn(p * 4.3 + 9.1); }
float line(float d, float w, float px) { float k = max(w, px); return (1.0 - smoothstep(k * 0.5, k * 0.5 + px, abs(d))) * min(1.0, w / px); }
// how far the cloth stands up (metres) at p: folds that fan out of the corners, soft waves, puckers along the seams
float lift(vec2 p, float near) {
	vec2 q = min(p, size - p); float r = length(q);
	float a = atan(q.y, q.x);
	float h = sin(a * 26.0 + 2.0 * vn(p * 0.7 + seed)) * 0.030 * smoothstep(0.1, 0.7, r) * exp(-r * 0.75) * smoothstep(0.0, 0.25, a) * smoothstep(1.571, 1.32, a);
	h += 0.05 * vn(p * 0.8 + seed);
	float w = size.x / 6.0; float s = abs(fract(p.x / w + 0.5) - 0.5) * w;
	h += near * 0.003 * sin(p.y * 42.0 + 6.0 * vn(p * 1.5)) * exp(-s * 14.0) - near * 0.004 * exp(-s * 60.0);
	return h;
}

void vertex() {
	if (COLOR.a > 0.75) {
		float k = 16.0 * UV.x * (1.0 - UV.x) * UV.y * (1.0 - UV.y);
		VERTEX.y += 0.02 * k * (sin(TIME * 0.9 + seed) + 0.5 * sin(TIME * 1.7 + UV.x * 3.0 + seed));
	}
	tu = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
}

void fragment() {
	vec3 c; float shade = 1.0; float thick = 0.0; float rough = 0.85;
	if (COLOR.a > 0.75) {
		vec2 p = UV * size; float px = max(length(dFdx(p)), length(dFdy(p)));
		float near = 1.0 - smoothstep(0.01, 0.05, px);
		float w = size.x / 6.0; float band = floor(min(UV.x, 0.9999) * 6.0);
		c = mod(band, 2.0) < 0.5 ? one : two;
		// folds and waves
		vec3 n = normalize(NORMAL); vec3 t = normalize(tu - n * dot(tu, n)); vec3 b = normalize(cross(n, t));
		if (!FRONT_FACING) b = -b;
		float e = max(0.012, px); float h0 = lift(p, near);
		vec2 g = vec2(lift(p + vec2(e, 0.0), near) - h0, lift(p + vec2(0.0, e), near) - h0) / e;
		if (dot(b, (VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz) < 0.0) b = -b;
		NORMAL = normalize(n + (FRONT_FACING ? -1.0 : 1.0) * (t * g.x + b * g.y));
		// each panel is its own piece of cloth; sun and rain have been at them
		float n1 = fbm(p * 0.7 + seed); float n2 = fbm(p * 3.1 + seed);
		shade *= (0.95 + 0.07 * h2(vec2(band, seed))) * (0.90 + 0.17 * n1) * (0.96 + 0.07 * n2);
		// weave
		float wv = 1.0 - smoothstep(0.0015, 0.005, px);
		shade *= 1.0 - 0.10 * wv * (0.5 + 0.5 * sin(p.x * 900.0) * sin(p.y * 900.0));
		shade *= 0.975 + 0.05 * vn(vec2(p.x * 60.0, p.y * 3.0)) * (1.0 - smoothstep(0.006, 0.02, px));
		// seams: the panels overlap 4 cm, a row of stitches at each side
		float s = abs(fract(p.x / w + 0.5) - 0.5) * w;
		if (p.x < w * 0.5 || p.x > size.x - w * 0.5) s = 9.0;
		float lap = 1.0 - smoothstep(0.02 - px * 0.5, 0.02 + px * 0.5, s);
		thick = max(thick, lap * min(1.0, 0.04 / px));
		float dash = mix(0.6, step(0.35, fract(p.y / 0.035)), 1.0 - smoothstep(0.004, 0.012, px));
		float stitch = line(s - 0.014, 0.004, px) * dash;
		// cross seams, one per panel at its own place
		float cy = size.y * (0.3 + 0.4 * h2(vec2(band + 3.0, seed)));
		thick = max(thick, line(p.y - cy, 0.035, px));
		// hem, and a doubled piece in each corner
		vec2 q = min(p, size - p); float ed = min(q.x, q.y);
		float hem = 1.0 - smoothstep(0.09 - px * 0.5, 0.09 + px * 0.5, ed);
		float cd = q.x + q.y; float cor = 1.0 - smoothstep(0.75 - px * 0.5, 0.75 + px * 0.5, cd);
		thick = max(thick, max(hem, cor));
		stitch = max(stitch, max(line(ed - 0.08, 0.004, px), max(line(cd - 0.72, 0.005, px), line(cd - 0.66, 0.005, px))) * 0.6);
		// one or two sewn-on patches
		for (int i = 0; i < 2; i++) {
			float fi = float(i); vec2 m = size * (0.2 + 0.6 * vec2(h2(vec2(seed + fi, 1.7)), h2(vec2(seed + 5.0, fi + 2.3))));
			vec2 r = p - m; float an = 0.5 * (h2(vec2(seed, fi)) - 0.5); r = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * r;
			vec2 hs = vec2(0.16 + 0.12 * h2(vec2(fi, seed)), 0.17); float d = max(abs(r.x) - hs.x, abs(r.y) - hs.y);
			float in_ = 1.0 - smoothstep(-px * 0.5, px * 0.5, d);
			shade *= 1.0 - 0.09 * in_; thick = max(thick, in_ * 0.8);
			stitch = max(stitch, line(d + 0.018, 0.005, px) * 0.8);
		}
		shade *= 1.0 - 0.10 * thick;
		shade *= 1.0 - 0.38 * stitch;
		// water marks that ran to the low middle, dust in the hem
		float ringd = abs(vn(p * 0.55 + seed * 1.7) - 0.55);
		shade *= 1.0 - 0.09 * (1.0 - smoothstep(0.0, 0.03 + px, ringd)) * n1;
		shade *= 1.0 - 0.16 * (1.0 - smoothstep(0.0, 0.35, ed)) * n2;
	} else if (COLOR.a > 0.25) {
		c = vec3(0.60, 0.50, 0.37); float tw = UV.x * 40.0 + UV.y * 3.1; shade = 0.88 + 0.08 * sin(tw) * (1.0 - smoothstep(0.6, 2.0, fwidth(UV.x) * 40.0));      // twisted strands
	} else {
		c = vec3(0.72, 0.56, 0.28); rough = 0.45;
	}
	c *= OUTPUT_IS_SRGB ? shade : pow(max(shade, 0.0), 2.2);
	ALBEDO = c;
	ROUGHNESS = rough;
	if (COLOR.a > 0.75) BACKLIGHT = c * 0.45 * (1.0 - 0.45 * thick);
	RIM = COLOR.a > 0.75 ? 0.2 : 0.0;
}
