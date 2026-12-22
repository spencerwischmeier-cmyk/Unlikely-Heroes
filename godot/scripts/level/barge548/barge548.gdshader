// barge548: the painted parts of the balloon barge's hull (barge548.gd), worked out from the model's own position (metres; bow at -z).
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base = vec3(0.165, 0.373, 0.62);   // the old paint, as it looks on screen (sRGB numbers)
uniform int part = 0;                           // 0 hull, 1 keel, 2 fins, 3 engine cowls and the belt under the deck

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
	float sd = lp.x < 0.0 ? 5.0 : 0.0;                        // the two sides wear differently
	float up = clamp(ln.y, 0.0, 1.0);
	vec3 c = base; float met = 0.12; float rough = 0.42; float seam = 0.0; float lip = 0.0; float riv = 0.0; float worn = 0.0;
	if (part == 0) {
		// plates in rows round the belly, joints staggered from row to row
		float a = atan(lp.x / 3.94, max(-(lp.y + 0.1) / 2.82, 0.0001));        // 0 at the keel, +-PI/2 at the deck
		float girth = a * 3.35; float ROW = 0.62; float LEN = 1.75;
		float row = floor(girth / ROW); float v = fract(girth / ROW) * ROW;
		float z = lp.z + LEN * (0.5 * mod(row, 2.0) + 0.2 * h2(vec2(row, 3.0))); float col = floor(z / LEN); float u = fract(z / LEN) * LEN;
		float dv = min(v, ROW - v); float du = min(u, LEN - u);
		float tone = h2(vec2(row * 1.7 + 11.0, col * 2.3 + 5.0));
		vec2 q = vec2(lp.z, girth) ;
		float n1 = fbm(q * 1.1 + sd);
		c = base * (0.92 + 0.16 * tone) * (0.93 + 0.14 * n1);
		seam = max(line(dv, 0.018, px * 0.7), line(du, 0.014, px * 0.7));
		lip = line(v - 0.02, 0.014, px) * step(0.0, girth) + line(ROW - v - 0.02, 0.014, px) * step(girth, 0.0);
		riv = max(rivets(vec2(rep(z, 0.14), dv - 0.055), 0.014, px), rivets(vec2(du - 0.05, rep(girth, 0.124)), 0.014, px));
		// a darker bottom coat below a worn line
		float low = 1.0 - smoothstep(-px - 0.01, px + 0.01, lp.y + 2.05 + 0.03 * (n1 - 0.5));
		c = mix(c, c * vec3(0.62, 0.6, 0.66), low);
		c = mix(c, vec3(0.88, 0.83, 0.72), line(lp.y + 2.03, 0.045, px) * (0.55 + 0.45 * smoothstep(0.3, 0.55, n1)));
		// under each porthole (1.8 m apart, 1.15 m down): the ring's shadow and what ran down from it
		float pz = (fract((lp.z + 3.6 + 0.9) / 1.8) - 0.5) * 1.8; float in5 = step(abs(lp.z), 4.6);
		float pr = length(vec2(pz, lp.y + 1.15));
		c *= 1.0 - 0.5 * (1.0 - smoothstep(0.21, 0.30, pr)) * in5;
		float run = (1.0 - smoothstep(0.03, 0.2, abs(pz + 0.05 * (n1 - 0.5)))) * smoothstep(-2.5, -1.35, lp.y) * step(lp.y, -1.2) * in5;
		// streaks from the deck's scuppers, chalky wear on the bow, grime where the deck shades it
		float str = smoothstep(0.58, 0.9, vn(vec2(lp.z * 5.0 + sd, lp.y * 0.35))) * smoothstep(-2.3, -0.5, lp.y);
		c = mix(c, vec3(0.30, 0.22, 0.17), clamp(run * 0.35 * (0.6 + 0.8 * n1) + str * 0.3, 0.0, 0.5));
		c *= 1.0 - 0.35 * smoothstep(-0.75, -0.35, lp.y);
		worn = smoothstep(0.62, 0.78, vn(q * 7.0 + sd) * 0.6 + 0.4 * max(1.0 - smoothstep(0.0, 0.05, dv), 1.0 - smoothstep(0.0, 0.05, du)) + 0.12 * n1);
		rough = 0.36 + 0.22 * n1 + 0.2 * low;
	} else if (part == 1) {
		float n1 = fbm(vec2(lp.z, lp.y) * 1.6 + sd);
		c = base * (0.88 + 0.24 * n1);
		seam = line(rep(lp.z + 0.6, 1.2) - 0.6, 0.016, px);
		riv = rivets(vec2(rep(lp.z, 0.15), lp.y + 2.95), 0.014, px);
		worn = smoothstep(0.55, 0.75, vn(vec2(lp.z * 5.0, lp.y * 9.0)) * 0.5 + 0.5 * (1.0 - smoothstep(-3.6, -3.35, lp.y)));
		rough = 0.5;
	} else if (part == 2) {
		// fins (z 4.9..6.3, y -1.55..-0.25): three ribs, a hinge line with the rudder behind it, a pale tip
		float n1 = fbm(vec2(lp.z, lp.y) * 2.4 + sd);
		c = base * (0.9 + 0.2 * n1);
		seam = max(line(lp.z - 5.82, 0.022, px), line(rep(lp.y + 0.25, 0.42) - 0.21, 0.014, px) * step(lp.z, 5.82));
		lip = line(rep(lp.y + 0.225, 0.42) - 0.21, 0.014, px) * step(lp.z, 5.82);
		riv = rivets(vec2(rep(lp.z, 0.12), rep(lp.y + 0.19, 0.42) - 0.21), 0.011, px);
		c = mix(c, vec3(0.93, 0.87, 0.75), (1.0 - smoothstep(-px, px, lp.y + 1.38)) * 0.9);
		worn = smoothstep(0.7, 0.85, vn(vec2(lp.z * 9.0, lp.y * 9.0)) * 0.6 + 0.4 * smoothstep(6.15, 6.3, lp.z) + 0.1 * n1);
	} else if (lp.y < -1.2) {
		// an engine cowl: a drum along z round (4.5, -1.9), 0.45 across the middle, propeller at the back
		vec2 d = vec2(abs(lp.x) - 4.5, lp.y + 1.9); float ang = atan(d.y, d.x); float r = length(d);
		float side = step(0.3, length(ln.xy)); float n1 = fbm(vec2(lp.z * 2.0, ang * 2.0) + sd);
		c = base * (0.88 + 0.16 * n1);
		seam = max(line(lp.z - 4.88, 0.016, px), max(line(lp.z - 5.62, 0.016, px), line(sin(ang * 1.5) * 0.3, 0.014, px) * step(4.88, lp.z) * step(lp.z, 5.62))) * side;
		riv = max(rivets(vec2(rep(ang * 0.45, 0.094), lp.z - 4.83), 0.012, px), rivets(vec2(rep(ang * 0.45, 0.094), lp.z - 5.67), 0.012, px)) * side;
		// louvres high on both flanks, a red band at the front, soot toward the propeller
		float lv = step(abs(abs(ang - 1.571) - 0.95), 0.33) * step(abs(lp.z - 5.25), 0.24) * side;
		c = mix(c, vec3(0.13, 0.13, 0.15), lv * line(rep(lp.z + 0.01, 0.08), 0.035, px));
		c = mix(c, vec3(0.78, 0.27, 0.23), (1.0 - smoothstep(-px, px, abs(lp.z - 4.72) - 0.05)) * side);
		c = mix(c, vec3(0.17, 0.14, 0.12), smoothstep(5.55, 6.1, lp.z + 0.25 * (n1 - 0.5)) * 0.6 * side);
		if (side < 0.5) { float g = line(rep(r, 0.09), 0.03, px); c = mix(c * 0.55, vec3(0.13, 0.13, 0.15), max(g, 1.0 - smoothstep(0.10, 0.12, r))); }
		worn = smoothstep(0.62, 0.8, vn(vec2(lp.z * 11.0, ang * 6.0)) * 0.55 + 0.45 * clamp(seam, 0.0, 1.0) + 0.1 * n1) * 0.7;
		rough = 0.4 + 0.2 * n1;
	} else {
		// the belt under the deck
		float s = abs(ln.x) > 0.6 ? lp.z : lp.x; float n1 = fbm(vec2(s * 1.5, lp.y * 3.0) + sd);
		c = base * (0.86 + 0.16 * n1);
		seam = line(rep(s, 1.4) - 0.7, 0.014, px);
		riv = max(rivets(vec2(rep(s, 0.2), lp.y + 0.45), 0.012, px), rivets(vec2(rep(s, 0.2), lp.y + 0.65), 0.012, px));
		c = mix(c, vec3(0.36, 0.26, 0.18), smoothstep(0.55, 0.85, vn(vec2(s * 6.0, lp.y))) * 0.35);
		worn = smoothstep(0.68, 0.85, vn(vec2(s * 8.0, lp.y * 14.0)) * 0.6 + 0.4 * (1.0 - smoothstep(-0.7, -0.66, lp.y)) + 0.08 * n1) * 0.7;
	}
	c = mix(c, c * 1.35 + 0.03, clamp(lip, 0.0, 1.0) * 0.5);
	c *= 1.0 - 0.55 * clamp(seam, 0.0, 1.0);
	c = mix(c, c * 1.15 + 0.02, riv);
	worn *= 0.75; c = mix(c, vec3(0.42, 0.37, 0.34), worn); met = mix(met, 0.45, worn); rough = mix(rough, 0.62, worn);
	c = mix(c, vec3(0.50, 0.45, 0.38), up * 0.2);
	ALBEDO = enc(c);
	METALLIC = met; ROUGHNESS = clamp(rough, 0.05, 1.0);
	CLEARCOAT = 0.25 * (1.0 - worn); CLEARCOAT_ROUGHNESS = 0.3;
}
