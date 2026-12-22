// pad549: the hopper under a small landing pad (pad549.gd), a four-sided funnel worked out from the model's own position (metres).
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base = vec3(0.133, 0.192, 0.31);   // the old paint, as it looks on screen (sRGB numbers)
uniform float top = -0.4;                       // height of the wide end, under the deck
uniform float low = -6.4;                       // height of the narrow end
uniform float wide = 3.48;                      // half widths of the two ends
uniform float narrow = 0.65;
uniform vec2 mid = vec2(0.0);                   // the hopper's middle in x and z; x is mirrored when there are two

varying vec3 lp;
varying vec3 ln;

// Every colour below is written as it looks on screen (sRGB). The compat renderer takes them so; the PC renderer wants linear light.
vec3 enc(vec3 c) { c = max(c, vec3(0.0)); return OUTPUT_IS_SRGB ? c : mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1137) + 0.37); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return 0.55 * vn(p) + 0.3 * vn(p * 2.07 + 3.7) + 0.15 * vn(p * 4.3 + 9.1); }
// a line `w` wide at distance d: never thinner than a pixel, fainter instead
float line(float d, float w, float px) { float k = max(w, px); return (1.0 - smoothstep(k * 0.5, k * 0.5 + px, abs(d))) * min(1.0, w / px); }
float rivets(vec2 d, float r, float px) { return (1.0 - smoothstep(r * 0.7, r, length(d))) * (1.0 - smoothstep(r * 0.4, r * 1.2, px)); }
float rep(float x, float s) { return (abs(fract(x / s) - 0.5)) * s; }     // distance to the middle of a cell of length s

void vertex() { lp = VERTEX; ln = NORMAL; }

void fragment() {
	float px = max(max(fwidth(lp.x), fwidth(lp.y)), fwidth(lp.z));
	vec2 fp = vec2(mid.x > 0.0 ? lp.x - sign(lp.x) * mid.x : lp.x, lp.z - mid.y);
	bool fx = abs(ln.x) > abs(ln.z);
	float s = fx ? fp.y : fp.x;                              // along the face
	float side = fx ? (ln.x > 0.0 ? 0.0 : 7.0) : (ln.z > 0.0 ? 14.0 : 21.0) + (lp.x < 0.0 ? 3.0 * sign(mid.x) : 0.0);
	float slope = length(vec2(top - low, wide - narrow)) / (top - low);
	float d = (top - lp.y) * slope;                          // down the face from the deck
	float hw = mix(wide, narrow, clamp((top - lp.y) / (top - low), 0.0, 1.0));
	float edge = hw - abs(s);                                // to the corner
	vec2 q = vec2(s, d);
	float n1 = fbm(q * 1.1 + side);
	// plates in rows, joints staggered from row to row
	float ROW = 1.3; float LEN = 2.6;
	float row = floor(d / ROW); float v = fract(d / ROW) * ROW;
	float x = s + LEN * (0.5 * mod(row, 2.0) + 0.5); float col = floor(x / LEN); float u = fract(x / LEN) * LEN;
	float dv = min(v, ROW - v); float du = min(u, LEN - u);
	float tone = h2(vec2(row * 1.7 + 11.0 + side, col * 2.3 + 5.0));
	vec3 c = base * (1.05 + 0.2 * tone) * (0.88 + 0.24 * n1);
	float seam = max(line(dv, 0.026, px * 0.7), line(du, 0.02, px * 0.7));
	float lip = line(v - 0.03, 0.02, px);
	float riv = max(rivets(vec2(rep(s, 0.19), dv - 0.075), 0.019, px), rivets(vec2(du - 0.07, rep(d, 0.19)), 0.019, px));
	// angles along the four corners, a stiffening band a third of the way down and a collar at the tip
	float third = 0.36 * (top - low) * slope; float tip = (top - low) * slope;
	float eg = min(edge - 0.16, min(abs(d - third) - 0.13, d - 0.2));
	eg = min(eg, tip - 0.4 - d);
	float frame = 1.0 - smoothstep(-px * 0.6, px * 0.6, eg);
	vec3 fc = base * 1.55 * (0.9 + 0.2 * n1) + 0.02;
	c = mix(c, fc, frame);
	seam *= 1.0 - frame; lip *= 1.0 - frame; riv *= 1.0 - frame;
	float fr = max(rivets(vec2(edge - 0.08, rep(d, 0.26)), 0.024, px), rivets(vec2(rep(s, 0.26), abs(d - third) - 0.07), 0.022, px));
	riv = max(riv, fr * frame);
	// the frame's shadow on the plates beside and below it
	c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.09 + px, eg)) * (1.0 - frame);
	// what ran down from the deck and the band, darker right under the deck
	float str = smoothstep(0.55, 0.9, vn(vec2(s * 4.5 + side, d * 0.3)));
	float run = str * (0.35 + 0.65 * (1.0 - smoothstep(0.0, 1.8, d < third ? d : d - third)));
	c = mix(c, vec3(0.20, 0.17, 0.17), run * 0.4);
	c *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.9, d));
	float worn = smoothstep(0.66, 0.82, vn(q * 7.0 + side) * 0.6 + 0.4 * max(1.0 - smoothstep(0.0, 0.05, dv), max(1.0 - smoothstep(0.0, 0.05, du), 1.0 - smoothstep(0.0, 0.05, edge))) + 0.1 * n1) * 0.3;
	c = mix(c, c * 1.4 + 0.03, clamp(lip, 0.0, 1.0) * 0.5);
	c *= 1.0 - 0.55 * clamp(seam, 0.0, 1.0);
	c = mix(c, c * 1.2 + 0.025, riv);
	c = mix(c, vec3(0.36, 0.33, 0.32), worn);
	ALBEDO = enc(c);
	METALLIC = mix(0.12, 0.45, worn); ROUGHNESS = clamp(0.5 + 0.22 * n1, 0.05, 1.0);
}
