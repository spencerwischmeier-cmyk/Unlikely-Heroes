// shed556: the docks warehouses' boarded walls and seamed roof (shed556.gd), worked out from the model's own position (metres; front at +z).
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base = vec3(0.247, 0.498, 0.525);  // the old paint, as it looks on screen (sRGB numbers)
uniform int part = 0;                           // 0 walls, 1 the roof (and the sign board, left plain)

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
	vec3 c = base; float met = 0.0; float rough = 0.78; float tilt = 0.0;
	if (part == 0) {
		bool side = abs(ln.x) > 0.7; bool back = !side && lp.z < -1.0;
		float s = side ? lp.z : lp.x; float sd = side ? (ln.x > 0.0 ? 5.0 : 11.0) : (back ? 17.0 : 0.0);
		// boards 0.205 m high, four to each of the model's bands; ends staggered
		float B = 0.205; float row = floor((lp.y - 0.01) / B); float v = fract((lp.y - 0.01) / B) * B;
		float LEN = 5.2; float x = s + LEN * h2(vec2(row, 4.0 + sd)); float col = floor(x / LEN); float u = fract(x / LEN) * LEN;
		float du = min(u, LEN - u);
		float tone = h2(vec2(row * 1.7 + 11.0 + sd, col * 2.3 + 5.0));
		float n1 = fbm(vec2(s * 0.8, lp.y * 0.8) + sd);
		float grain = vn(vec2(s * 3.0 + col * 7.0, lp.y * 60.0 + row)) * (1.0 - smoothstep(0.004, 0.02, px));
		c = base * (0.96 + 0.08 * tone) * (0.9 + 0.2 * n1) * (0.97 + 0.06 * grain);
		// each board laps over the one below: shade under its lower edge, a lit edge just above
		float far = 1.0 - smoothstep(0.03, 0.12, px);
		c *= 1.0 - 0.5 * max(line(v - B, 0.02, px * 0.7), 0.8 * line(v, 0.008, px * 0.7)) * mix(0.35, 1.0, far);
		c = mix(c, c * 1.22 + 0.015, line(v - 0.022, 0.012, px) * 0.5 * far);
		c *= 1.0 - 0.4 * line(du, 0.012, px * 0.7) * far;
		tilt = 0.10 * far;
		c *= 1.0 - 0.35 * dots(vec2(du - 0.05, v - 0.06), 0.012, px);
		// flaked paint shows the wood, mostly at board ends and low edges; grime at the foot, drips below the roof
		float edge = max(1.0 - smoothstep(0.0, 0.10, du), 1.0 - smoothstep(0.0, 0.05, v));
		float flake = smoothstep(0.70, 0.76, vn(vec2(s * 3.2 + sd, lp.y * 9.0)) * 0.55 + 0.2 * vn(vec2(s * 14.0, lp.y * 30.0)) + 0.17 * edge + 0.22 * (n1 - 0.45));
		c = mix(c, vec3(0.50, 0.44, 0.37) * (0.85 + 0.3 * grain), flake * 0.75);
		float str = smoothstep(0.55, 0.9, vn(vec2(s * 3.7 + sd, lp.y * 0.25)));
		c = mix(c, c * vec3(0.66, 0.63, 0.6), str * smoothstep(4.0, 7.4, lp.y) * 0.42);
		c = mix(c, vec3(0.27, 0.24, 0.22), (1.0 - smoothstep(0.0, 1.1, lp.y + 0.6 * (n1 - 0.5))) * 0.45);
		if (side || back) {
			// under the eaves
			float eave = side ? 7.76 - lp.y : 7.76 + 0.508 * (4.9 - abs(lp.x)) - lp.y;
			c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.55, eave));
			// cream corner boards, a band at the eaves
			float corner = side ? min(abs(lp.z + 2.95), abs(lp.z + 0.3)) : 4.9 - abs(lp.x);
			float tr = 1.0 - smoothstep(-px * 0.5, px * 0.5, min(corner - 0.2, back ? abs(lp.y - 7.62) - 0.12 : 1.0));
			vec3 cream = vec3(0.86, 0.80, 0.69) * (0.86 + 0.2 * n1);
			if (back) {
				// a double loading door with braces, and the hoist hatch above it
				vec2 p = vec2(lp.x, lp.y - 1.75); float d1 = box(p, vec2(1.6, 1.75));
				vec2 q = vec2(lp.x, lp.y - 5.55); float d2 = box(q, vec2(0.85, 0.95));
				float dd = min(d1, d2); bool door = d1 < d2; vec2 r = door ? vec2(abs(p.x) - 0.8, p.y) : q; vec2 h = door ? vec2(0.8, 1.75) : vec2(0.85, 0.95);
				float plank = rep(lp.x + 0.1, 0.2); float pt = h2(vec2(floor(lp.x / 0.2), 3.0));
				vec3 w = vec3(0.43, 0.30, 0.20) * (0.82 + 0.3 * pt) * (0.88 + 0.24 * fbm(vec2(lp.x * 9.0, lp.y * 1.2)));
				w *= 1.0 - 0.55 * line(plank - 0.1, 0.014, px * 0.7);
				float fr = max(abs(r.x) - h.x + 0.14, abs(r.y) - h.y + 0.16);                 // the leaf's frame
				float br = abs(r.y * h.x - r.x * h.y) / length(h) - 0.07;      // and its brace
				float fm = 1.0 - smoothstep(-px * 0.5, px * 0.5, min(-fr, br));
				w = mix(w, vec3(0.52, 0.37, 0.25) * (0.88 + 0.2 * n1), fm);
				w *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.05 + px, min(-fr, br))) * (1.0 - fm);
				w *= 1.0 - 0.6 * line(door ? p.x : 9.0, 0.03, px);
				w = mix(w, vec3(0.16, 0.16, 0.18), 1.0 - smoothstep(-px * 0.5, px * 0.5, box(vec2(abs(r.x) - (h.x - 0.2), abs(r.y) - h.y * 0.62), vec2(0.2, 0.045))));      // iron hinges
				float inside = 1.0 - smoothstep(-px * 0.5, px * 0.5, dd);
				tr = max(tr, (1.0 - smoothstep(-px * 0.5, px * 0.5, abs(dd - 0.09) - 0.09)) * step(0.0, dd));
				c = mix(c, w, inside); tilt *= 1.0 - inside;
				c *= 1.0 - 0.4 * (1.0 - smoothstep(0.18, 0.28 + px, dd)) * step(0.18, dd);
				c *= 1.0 - 0.45 * inside * (1.0 - smoothstep(0.0, 0.10, -dd));
			}
			c = mix(c, cream, tr); tilt *= 1.0 - tr;
		}
	} else if (lp.y > 7.4 && abs(ln.x) > 0.2) {
		// the roof: folded seams every 0.42 m down the slope, sheet ends, dust and rust from the edges
		float run = abs(lp.x) * 1.12; float n1 = fbm(vec2(lp.z * 1.3, run) + step(0.0, lp.x) * 9.0);
		float cell = floor(lp.z / 0.42); float tone = h2(vec2(cell, step(0.0, lp.x) * 5.0 + floor(run / 2.6 + 0.5 * mod(cell, 2.0))));
		c = base * (0.95 + 0.25 * tone) * (0.88 + 0.24 * n1);
		float z = rep(lp.z, 0.42) - 0.21;
		c = mix(c, c * 1.35 + 0.03, line(z + 0.02, 0.025, px) * 0.7);
		c *= 1.0 - 0.45 * line(z + 0.0, 0.02, px * 0.7);
		c *= 1.0 - 0.35 * line(rep(run + 1.3 * mod(cell, 2.0), 2.6) - 1.3, 0.016, px * 0.7);
		c = mix(c, vec3(0.47, 0.30, 0.20), smoothstep(0.62, 0.82, vn(vec2(lp.z * 2.6, run * 0.9)) * 0.7 + 0.3 * smoothstep(4.0, 5.3, abs(lp.x))) * 0.55);
		c = mix(c, vec3(0.52, 0.48, 0.43), smoothstep(0.5, 0.9, n1) * 0.18);
		met = 0.3; rough = 0.5 + 0.2 * n1;
	}
	NORMAL = normalize(NORMAL - up_v * tilt);
	ALBEDO = enc(c);
	METALLIC = met; ROUGHNESS = clamp(rough, 0.05, 1.0);
}
