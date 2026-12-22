// office584: the station office's plated ground floor and boarded upper floor (office584.gd), worked out from the model's own
// position (metres; front at z 0, back at z -4.7, sides at x +-4.5; ground floor 0..3.35, upper floor 3.65..6.65).
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base = vec3(0.184, 0.62, 0.608);   // the old paint, as it looks on screen (sRGB numbers)

varying vec3 lp;
varying vec3 ln;
varying vec3 up_v;                              // the model's up, in view space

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
float dots(vec2 d, float r, float px) { return (1.0 - smoothstep(r * 0.7, r, length(d))) * (1.0 - smoothstep(r * 0.4, r * 1.2, px)); }
float rep(float x, float s) { return (abs(fract(x / s) - 0.5)) * s; }     // distance to the middle of a cell of length s
float box(vec2 p, vec2 h) { vec2 q = abs(p) - h; return max(q.x, q.y); }


void vertex() { lp = VERTEX; ln = NORMAL; up_v = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }

void fragment() {
	float px = max(max(fwidth(lp.x), fwidth(lp.y)), fwidth(lp.z));
	bool side = abs(ln.x) > 0.7; float s = side ? lp.z + 2.4 : lp.x;
	float sd = side ? (ln.x > 0.0 ? 5.0 : 11.0) : (ln.z < 0.0 ? 17.0 : 0.0);
	bool wall = abs(ln.y) < 0.3 && (side ? abs(abs(lp.x) - 4.5) < 0.02 : (abs(lp.z + 4.7) < 0.02 || abs(lp.z + 0.1) < 0.02));
	bool low = lp.y < 3.36;
	float n1 = fbm(vec2(s * 0.9 + sd, lp.y * 0.8)); float n2 = fbm(vec2(s * 4.0 + sd, lp.y * 4.0));
	vec3 c = base * (0.92 + 0.16 * n1); float met = 0.0; float rough = 0.7; float tilt = 0.0;
	vec3 bare = low ? vec3(0.42, 0.33, 0.27) : vec3(0.56, 0.47, 0.37);      // rust under the plates' paint, wood under the boards'
	float edge = 0.0; float far = 1.0 - smoothstep(0.03, 0.12, px);
	if (wall && low) {
		// plates 1.13 m wide in two rows, joints staggered, rivets along every joint
		float row = step(1.72, lp.y); float W = side ? 1.125 : 1.27; float x = s + 9.0 * W + 0.5 * W * row;
		float col = floor(x / W); float u = fract(x / W) * W; float du = min(u, W - u); float dv = min(abs(lp.y - 1.72), min(lp.y - 0.05, 3.35 - lp.y));
		c *= 0.95 + 0.10 * h2(vec2(col + sd, row * 3.0 + 2.0));
		float d = min(du, dv);
		c *= 1.0 - 0.55 * line(d, 0.014, px * 0.7) * mix(0.5, 1.0, far);
		c = mix(c, c * 1.2 + 0.02, line(d - 0.016, 0.010, px) * 0.5 * far);
		vec2 a = vec2(du - 0.05, rep(lp.y, 0.16) - 0.0); vec2 b = vec2(rep(s, 0.16), dv - 0.05);
		vec2 r = abs(a.x) < abs(b.y) ? vec2(a.x, 0.08 - a.y) : vec2(0.08 - b.x, b.y);
		float rv = dots(r, 0.017, px); float rs = dots(r + vec2(0.0, 0.010), 0.022, px);
		c *= 1.0 - 0.45 * rs * (1.0 - rv); c = mix(c, c * 1.22 + 0.02, rv);
		edge = 1.0 - smoothstep(0.0, 0.09, d);
	} else if (wall) {
		// lapped boards 0.21 m high
		float B = 0.21; float y = lp.y - 3.65; float row = floor(y / B); float v = fract(y / B) * B;
		float LEN = 3.4; float x = s + LEN * h2(vec2(row, 4.0 + sd)) + 9.0 * LEN; float col = floor(x / LEN); float u = fract(x / LEN) * LEN; float du = min(u, LEN - u);
		float grain = vn(vec2(s * 3.0 + col * 7.0, lp.y * 60.0 + row)) * (1.0 - smoothstep(0.004, 0.02, px));
		c *= (0.95 + 0.08 * h2(vec2(row * 1.7 + sd, col * 2.3 + 5.0))) * (0.97 + 0.06 * grain);
		c *= 1.0 - 0.42 * max(line(v - B, 0.02, px * 0.7), 0.8 * line(v, 0.008, px * 0.7)) * mix(0.35, 1.0, far);
		c = mix(c, c * 1.1 + 0.01, line(v - 0.022, 0.012, px) * 0.5 * far);
		c *= 1.0 - 0.35 * line(du, 0.012, px * 0.7) * far;
		c *= 1.0 - 0.35 * dots(vec2(du - 0.05, v - 0.06), 0.012, px);
		edge = max(1.0 - smoothstep(0.0, 0.10, du), 1.0 - smoothstep(0.0, 0.05, v)); tilt = 0.10 * far;
	}
	if (wall) {
		// chipped paint, run marks from the top, grime at the foot, shade under the ledge and the roof
		float chip = smoothstep(0.70, 0.75, vn(vec2(s * 4.0 + sd, lp.y * 6.0)) * 0.5 + 0.22 * vn(vec2(s * 15.0, lp.y * 24.0)) + 0.17 * edge + 0.25 * (n1 - 0.45));
		c = mix(c, bare * (0.8 + 0.4 * n2), chip * 0.8);
		float topd = (low ? 3.35 : 6.62) - lp.y; float str = smoothstep(0.52, 0.86, vn(vec2(s * 5.0 + sd, lp.y * 0.3)));
		c = mix(c, c * vec3(0.62, 0.58, 0.54), str * (1.0 - smoothstep(0.2, 2.6, topd)) * 0.5);
		c *= 1.0 - 0.38 * (1.0 - smoothstep(0.0, 0.35, topd));
		if (low) c = mix(c, vec3(0.20, 0.19, 0.19), (1.0 - smoothstep(0.0, 0.9, lp.y + 0.5 * (n1 - 0.5))) * 0.45);
	} else {
		c *= 0.95 + 0.1 * n2;                     // ledge, frames and roof edge: rubbed and dusty
		if (ln.y > 0.7) c = mix(c, vec3(0.50, 0.47, 0.43), 0.25 * n1);
	}
	if (wall && side) {
		// a service hatch in the plates
		vec2 p = vec2(s + 0.85, lp.y - 1.28); vec2 h = vec2(0.46, 0.92);
		vec2 q = abs(p) - h + 0.12; float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.12;      // rounded corners
		float in_ = 1.0 - smoothstep(-px * 0.5, px * 0.5, d); float fr = (1.0 - smoothstep(-px * 0.5, px * 0.5, abs(d - 0.05) - 0.05));
		if (low) {
			vec3 door = base * 0.72 * (0.88 + 0.24 * n2); door = mix(door, bare, smoothstep(0.62, 0.72, n2 * 0.6 + 0.4 * (1.0 - smoothstep(0.0, 0.1, -d))) * 0.6);
			float pn = max(abs(p.x) - 0.30, abs(p.y) - 0.74); door *= 1.0 - 0.35 * line(pn, 0.014, px); door = mix(door, door * 1.25 + 0.02, line(pn + 0.014, 0.01, px) * 0.6);
			c = mix(c, base * 0.86 * (0.9 + 0.2 * n2), fr); c = mix(c, door, in_);
			c *= 1.0 - 0.6 * line(d, 0.014, px); c *= 1.0 - 0.45 * line(d - 0.105, 0.012, px);
			vec2 hg = vec2(p.x - h.x, abs(p.y) - 0.55); float hd = 1.0 - smoothstep(-px * 0.5, px * 0.5, max(abs(hg.x) - 0.05, abs(hg.y) - 0.08));
			c = mix(c, vec3(0.24, 0.24, 0.27) * (0.9 + 0.3 * n2), hd);
			float wh = length(p - vec2(-0.24, 0.05)); float ang = atan(p.y - 0.05, p.x + 0.24);
			float wheel = max(1.0 - smoothstep(0.014, 0.014 + px, abs(wh - 0.11)), (1.0 - smoothstep(0.010, 0.010 + px, wh * abs(sin(ang * 1.5)))) * step(wh, 0.11));
			c *= 1.0 - 0.4 * (1.0 - smoothstep(0.02, 0.05 + px, abs(length(p - vec2(-0.235, 0.025)) - 0.11)));
			c = mix(c, vec3(0.70, 0.55, 0.27), wheel);
			met = wheel * 0.5; rough = mix(rough, 0.45, wheel);
		}
		// a louvred vent in the boards
		vec2 g = vec2(s - 0.75, lp.y - 5.55); float gd = box(g, vec2(0.55, 0.34));
		if (!low) {
			float gi = 1.0 - smoothstep(-px * 0.5, px * 0.5, gd); float gf = 1.0 - smoothstep(-px * 0.5, px * 0.5, abs(gd - 0.035) - 0.035);
			float sl = fract((g.y + 0.34) / 0.085); float avg = smoothstep(0.02, 0.06, px);
			vec3 lv = vec3(0.36, 0.40, 0.44) * mix(mix(0.32, 1.15, smoothstep(0.1, 0.95, sl)), 0.72, avg) * (0.9 + 0.2 * n2);
			c = mix(c, lv, gi); c = mix(c, vec3(0.42, 0.46, 0.50) * (0.88 + 0.2 * n2), gf);
			c *= 1.0 - 0.5 * line(gd - 0.075, 0.012, px);
			float below = (1.0 - smoothstep(0.35, 0.6, abs(g.x))) * smoothstep(-1.5, -0.42, g.y) * step(g.y, -0.41);      // soot under it
			c *= 1.0 - 0.28 * below * smoothstep(0.3, 0.7, vn(vec2(s * 9.0, lp.y * 0.6)));
			tilt *= 1.0 - max(gi, gf);
		}
	}
	NORMAL = normalize(NORMAL - up_v * tilt);
	ALBEDO = enc(c);
	METALLIC = met; ROUGHNESS = clamp(rough + 0.12 * (n2 - 0.5), 0.05, 1.0);
}
