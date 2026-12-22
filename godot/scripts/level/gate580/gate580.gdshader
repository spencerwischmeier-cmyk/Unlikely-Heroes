// gate580: worn plaster with brick under it, and corner stones (vertex colour red), worked out from the pier's own position in metres.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

varying vec3 lp;
varying vec3 ln;
varying vec3 at;

// Every colour below is written as it looks on screen (sRGB). The compat renderer takes them so; the PC renderer wants linear light.
vec3 enc(vec3 c) { c = max(c, vec3(0.0)); return OUTPUT_IS_SRGB ? c : mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1137) + 0.37); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return 0.55 * vn(p) + 0.3 * vn(p * 2.07 + 3.7) + 0.15 * vn(p * 4.3 + 9.1); }
float line(float d, float w, float px) { float k = max(w, px); return (1.0 - smoothstep(k * 0.5, k * 0.5 + px, abs(d))) * min(1.0, w / px); }

void vertex() { lp = VERTEX; ln = NORMAL; at = MODEL_MATRIX[3].xyz; }

void fragment() {
	float px = max(max(fwidth(lp.x), fwidth(lp.y)), fwidth(lp.z));
	bool side = abs(ln.x) > 0.7;
	float s = side ? lp.z : lp.x;
	float sd = (side ? (ln.x > 0.0 ? 3.0 : 11.0) : (ln.z > 0.0 ? 19.0 : 27.0)) + floor(at.z) * 1.3;
	vec2 p = vec2(s + sd, lp.y);
	float n1 = fbm(p * vec2(1.6, 1.1)); float n2 = fbm(p * 7.0 + 4.0);
	float fine = vn(p * 90.0) * (1.0 - smoothstep(0.003, 0.012, px));
	vec3 c; float rough = 0.88;
	float foot = 1.0 - smoothstep(0.8, 1.7, lp.y + 0.5 * (n1 - 0.5)); float top = smoothstep(4.3, 5.05, lp.y);
	if (COLOR.r > 0.5) {
		// a corner stone: sandstone, each its own tone, darker cut edges, pits
		c = vec3(0.80, 0.65, 0.48) * (0.84 + 0.22 * COLOR.g) * (0.86 + 0.26 * n2) * (0.95 + 0.08 * fine);
		c *= 1.0 - 0.22 * smoothstep(0.80, 0.92, vn(p * vec2(38.0, 52.0))) * (1.0 - smoothstep(0.004, 0.018, px));
		c *= 0.94 + 0.12 * vn(vec2(p.x * 3.0, p.y * 34.0 + 9.0 * COLOR.g + 2.0 * n1));                   // faint layers
		c = mix(c, c * 1.12 + 0.02, (1.0 - max(max(abs(ln.x), abs(ln.y)), abs(ln.z))) * 2.2);      // the cut edges are rubbed light
		if (ln.y < -0.4) c *= 0.75;
	} else {
		// plaster: float marks, stains, a few hair cracks
		c = vec3(0.90, 0.81, 0.66) * (0.90 + 0.16 * n1) * (0.95 + 0.09 * n2) * (0.97 + 0.05 * fine);
		float ck = abs(vn(p * vec2(2.3, 1.7) + 0.5 * vec2(n2, n1) + 31.0) - 0.5);
		c *= 1.0 - 0.32 * (1.0 - smoothstep(0.0, 0.012 + px * 1.5, ck)) * smoothstep(0.52, 0.66, vn(p * 0.9 + 7.0)) * (1.0 - smoothstep(0.008, 0.03, px));
		// where it has come off, the bricks show
		float d = 0.62 * vn(p * vec2(2.1, 1.5) + 50.0) + 0.23 * vn(p * 6.0) + 0.10 * vn(p * 17.0) + 0.10 * foot;
		float off = smoothstep(0.665, 0.665 + 0.012 + px * 0.4, d);
		float B = 0.085; float row = floor(lp.y / B); float v = fract(lp.y / B) * B;
		float L = 0.235; float x = s + 5.0 + L * 0.5 * mod(row, 2.0); float u = fract(x / L) * L;
		float joint = max(line(min(v, B - v), 0.014, px), line(min(u, L - u), 0.014, px));
		vec3 br = mix(vec3(0.62, 0.34, 0.25), vec3(0.72, 0.45, 0.32), h2(vec2(floor(x / L), row + sd))) * (0.82 + 0.3 * n2);
		br = mix(br, vec3(0.66, 0.58, 0.49), joint * 0.85);
		c = mix(c, br, off);
		// the plaster's broken edge: a lit rim on it, its shadow on the brick
		c = mix(c, vec3(0.95, 0.88, 0.76), smoothstep(0.645, 0.66, d) * (1.0 - off) * 0.6);
		c *= 1.0 - 0.4 * off * (1.0 - smoothstep(0.68, 0.71, d));
		// shade beside the corner stones
		c *= 1.0 - 0.28 * smoothstep(0.17, 0.34, abs(s)) * (1.0 - smoothstep(0.02, 0.08, px)) * 0.6;
	}
	float str = smoothstep(0.5, 0.85, vn(vec2(p.x * 9.0, p.y * 0.35)));
	c = mix(c, c * vec3(0.62, 0.58, 0.54), str * smoothstep(3.2, 5.0, lp.y) * 0.5);
	c = mix(c, c * vec3(0.60, 0.55, 0.50), foot * 0.6);
	c *= 1.0 - 0.3 * top * smoothstep(4.85, 5.02, lp.y);
	ALBEDO = enc(c);
	METALLIC = 0.0; ROUGHNESS = rough;
}
