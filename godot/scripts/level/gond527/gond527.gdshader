// gond527: the finish of a cable gondola's body and roof (gond527.gd), worked out from the mesh's own position.
// Cabin: 2.2 x 1.9 x 2.6 m round its middle; windows 0.3 m above the middle, 1.7 m wide on the ends (z), 2.0 m on the sides (x).
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float roof = 0.0;
uniform float belly = 0.0;     // g874: 1 = the underside has a frame

varying vec3 lp;
varying vec3 ln;

// Every colour below is written as it looks on screen (sRGB numbers). The compat renderer takes them so; the PC renderer wants linear light.
vec3 enc(vec3 c) { c = max(c, vec3(0.0)); return OUTPUT_IS_SRGB ? c : mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1137) + 0.37); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return 0.55 * vn(p) + 0.3 * vn(p * 2.07 + 3.7) + 0.15 * vn(p * 4.3 + 9.1); }
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
// a line `w` wide at distance d, never thinner than the pixel, fainter instead
float line(float d, float w, float px) { float k = max(w, px); return (1.0 - smoothstep(k * 0.5, k * 0.5 + px, abs(d))) * min(1.0, w / px); }

void vertex() { lp = VERTEX; ln = NORMAL; }

void fragment() {
	vec3 an = abs(ln);
	bool sx = an.x > an.z;                                   // a long side (x) or an end (z)
	float wall = 1.0 - smoothstep(0.55, 0.85, an.y);
	vec2 p = sx ? vec2(lp.z * sign(ln.x), lp.y) : vec2(lp.x, lp.y);
	vec2 q = p + (sx ? 7.3 : 0.0) + (ln.x + ln.z > 0.0 ? 3.1 : 0.0);        // own wear on each side
	float px = max(max(fwidth(lp.x), fwidth(lp.y)), fwidth(lp.z));
	float n1 = fbm(q * 2.3); float n2 = vn(q * 21.0);
	vec3 c; float met = 0.1; float rough = 0.36 + 0.14 * n1; float cc = 0.35;
	float dip = 0.0;                                         // how deep a groove is here, for the bump
	if (roof < 0.5) {
		vec3 yel = vec3(0.943, 0.712, 0.1425);
		c = yel * (0.93 + 0.1 * n1);
		// lower body a shade deeper under a pressed waist line, cream pin line over it
		float low = 1.0 - smoothstep(-0.30 - px, -0.30 + px, lp.y);
		c = mix(c, c * vec3(0.93, 0.87, 0.85), low);
		float pin = line(lp.y + 0.255, 0.035, px) * wall;
		c = mix(c, vec3(0.95, 0.9, 0.78), pin);
		float seam = line(lp.y + 0.30, 0.014, px) * wall;
		// the windows' rubber, and a thin bright trim outside it
		vec2 wh = sx ? vec2(1.0, 0.4) : vec2(0.85, 0.4);
		float dw = rbox(p - vec2(0.0, 0.3), wh, 0.05);
		float rub = (1.0 - smoothstep(0.045, 0.045 + px, dw)) * wall;
		float trim = line(dw - 0.055, 0.016, px) * wall;
		// two leaves of a sliding door on the long sides; one panel seam down each end's lower half
		if (sx) {
			float door = rbox(p - vec2(0.0, -0.02), vec2(0.62, 0.80), 0.06);
			seam = max(seam, max(line(door, 0.016, px), line(p.x, 0.012, px) * step(door, 0.0)) * wall * step(lp.y, 0.3));
			// a grab handle beside the middle seam
			float hd = rbox(p - vec2(0.09, -0.42), vec2(0.018, 0.09), 0.018);
			float hs = rbox(p - vec2(0.098, -0.434), vec2(0.022, 0.092), 0.02);
			c = mix(c, c * 0.45, (1.0 - smoothstep(0.0, 0.012 + px, hs)) * wall);
			c = mix(c, vec3(0.8, 0.81, 0.82), (1.0 - smoothstep(0.0, px, hd)) * wall);
			met = mix(met, 0.8, (1.0 - smoothstep(0.0, px, hd)) * wall);
		} else {
			seam = max(seam, line(abs(p.x) - 0.45, 0.012, px) * low * wall);
		}
		// rivets along the waist and round the lower edge
		float rx = abs(fract(p.x / 0.13) - 0.5) * 0.13;
		float ry = min(abs(lp.y + 0.36), abs(lp.y + 0.665));
		float rv = length(vec2(rx, ry));
		float keep = (1.0 - smoothstep(0.004, 0.012, px)) * wall * step(abs(p.x), sx ? 1.12 : 0.92);
		c *= 1.0 - 0.4 * (1.0 - smoothstep(0.010, 0.022, rv)) * keep;
		c = mix(c, yel * 1.15, (1.0 - smoothstep(0.006, 0.011, rv)) * keep * 0.8);
		c *= 1.0 - 0.72 * seam; dip = seam;
		// bumper strip
		float bump = 1.0 - smoothstep(-0.715 - px, -0.715, lp.y);           // and the whole underside
		c = mix(c, vec3(0.16, 0.16, 0.175) * (0.85 + 0.35 * n1), bump);
		c *= 1.0 - 0.5 * line(lp.y + 0.70, 0.02, px) * wall;
		c = mix(c, vec3(0.15, 0.155, 0.17), rub); c = mix(c, vec3(0.76, 0.77, 0.78), trim);
		met = mix(met, 0.85, trim); rough = mix(rough, 0.75, max(rub, bump)); cc *= 1.0 - max(rub, bump);
		// dust that ran down under the windows, road grime at the foot, chips along the waist and the bumper
		float body = 1.0 - max(max(rub, bump), trim);
		float run = smoothstep(0.5, 0.85, vn(vec2(q.x * 13.0, q.y * 0.6))) * (1.0 - smoothstep(-0.75, -0.12, lp.y)) * wall;
		float foot = 1.0 - smoothstep(-0.93, -0.35 + 0.35 * n1, lp.y);
		c = mix(c, vec3(0.42, 0.33, 0.22), clamp(run * 0.22 + foot * 0.42, 0.0, 0.6) * body);
		float chip = smoothstep(0.80, 0.88, n2 * 0.55 + 0.5 * max(seam, 1.0 - smoothstep(0.0, 0.07, abs(lp.y + 0.69))) + 0.12 * n1) * body * wall;
		c = mix(c, vec3(0.5, 0.48, 0.46), chip); met = mix(met, 0.6, chip);
		rough = mix(rough, 0.8, foot * 0.6 * body);
		// g874: the belly, 1.9 x 2.3 m inside the bumper: a pressed pan with ribs, a hatch in a yellow frame, two worn skids
		float bel = smoothstep(0.6, 0.85, -ln.y) * belly;
		if (bel > 0.0) {
			vec2 b = lp.xz; float bn = fbm(b * 3.1 + 5.0);
			float pan = rbox(b, vec2(0.90, 1.10), 0.10);
			float in_pan = 1.0 - smoothstep(-px, 0.0, pan);
			float hatch = rbox(b, vec2(0.34, 0.40), 0.06);
			float skid = abs(abs(b.x) - 0.64) - 0.055;
			vec3 u = mix(vec3(0.20, 0.205, 0.22), vec3(0.37, 0.385, 0.41), in_pan) * (0.85 + 0.3 * bn);
			float rz = abs(fract(b.y / 0.36) - 0.5) * 0.36;
			float ribs = in_pan * smoothstep(0.02, 0.03, hatch);
			u *= 1.0 + 0.28 * (1.0 - smoothstep(0.03, 0.03 + px, rz)) * ribs;
			float groove = max(line(pan, 0.02, px), line(rz - 0.045, 0.016, px) * ribs);
			u = mix(u, vec3(0.80, 0.60, 0.15) * (0.8 + 0.3 * bn), line(hatch - 0.03, 0.045, px));
			groove = max(groove, line(hatch, 0.014, px));
			float on = (1.0 - smoothstep(0.0, px, skid)) * (1.0 - smoothstep(1.02, 1.02 + px, abs(b.y)));
			u = mix(u, vec3(0.58, 0.58, 0.59) * (0.75 + 0.4 * vn(vec2(b.x * 40.0, b.y * 2.0))), on);
			groove = max(groove, line(skid, 0.022, px) * step(abs(b.y), 1.03));
			vec2 bb = abs(b) - vec2(0.27, 0.33);
			float bolt = 1.0 - smoothstep(0.018, 0.018 + px, length(bb));
			u = mix(u, vec3(0.62, 0.62, 0.63), bolt);
			u = mix(u, vec3(0.36, 0.25, 0.16), 0.45 * smoothstep(0.5, 0.8, bn) * (1.0 - on));
			u *= 1.0 - 0.6 * groove;
			c = mix(c, u, bel); met = mix(met, 0.35 + 0.4 * on, bel); rough = mix(rough, 0.6 - 0.2 * on, bel); dip = mix(dip, groove, bel);
		}
	} else {
		c = vec3(0.16, 0.18, 0.21) * (0.9 + 0.25 * n1);
		// pressed ribs across the lid, a gutter lip round it, dust on top
		float r = abs(fract(lp.z / 0.24) - 0.5) * 0.24;
		float keep = 1.0 - smoothstep(0.015, 0.06, px);
		float top = smoothstep(0.6, 0.9, ln.y);
		float rib = (1.0 - smoothstep(0.02, 0.035, r)) * top * keep;
		c *= 1.0 + 0.4 * rib; dip = (1.0 - smoothstep(0.0, 0.02, abs(r - 0.035))) * top * keep * 0.6;
		float lip = line(lp.y + 0.05, 0.022, px) * (1.0 - top);
		c = mix(c, vec3(0.55, 0.56, 0.58), lip * 0.8);
		c = mix(c, vec3(0.45, 0.4, 0.33), top * 0.3 * smoothstep(0.35, 0.75, n1));
		met = 0.4; rough = 0.5 + 0.3 * n1; cc = 0.0;
	}
	ALBEDO = enc(c);
	METALLIC = met;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	CLEARCOAT = cc; CLEARCOAT_ROUGHNESS = 0.3;
	AO = 1.0 - 0.5 * dip; AO_LIGHT_AFFECT = 0.4;
}
