shader_type spatial;
render_mode cull_back;
// room615: front502's rooms behind windows that had none, put on the window's own surface (a material swap: no new draw).
// mode 0: env361's windows, one unit QuadMesh per window in a MultiMesh (its size is the instance's scale). The frame and the
//         cross of mullions are still the old picture's (src_tex); only the glass between them shows the room.
// mode 1: one pane of a kit mesh (the ticket booth's glass, the goliath gantry's cab window): pane_c / pane_h its box in the mesh's
//         own units, pane_n its outward axis. The face looking out shows the room; the pane's other faces keep the old colour.
// kind: 0 a shop (shelves), 0.5 a home (a picture, a dresser, curtains), 0.7 a crane cab (a console, a seat, the back window).
// The room is worked out per pixel from where the ray through the glass meets its walls (front502.gdshader), no geometry behind it.
uniform int mode = 0;
uniform sampler2D src_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float src_emit = 0.0;                   // mode 0: the old picture's own glow (lit windows 0.4)
uniform vec3 pane_c = vec3(0.0);
uniform vec3 pane_h = vec3(0.5);
uniform vec3 pane_n = vec3(0.0, 0.0, 1.0);
uniform vec3 glass_albedo : source_color = vec3(0.5);
uniform vec3 glass_emit = vec3(0.0);            // linear, energy included
uniform float kind = 0.5;
uniform float light = 1.6;
uniform float depth = 1.3;
uniform float gain = 1.0;                       // room615.gd: the old pane's glow now against when it was built (lights226 breathes it)
uniform vec3 warm = vec3(1.0, 0.72, 0.4);

varying vec3 wpos;
varying vec3 opos;
varying vec3 onrm;
varying flat vec3 rw;
varying flat vec3 uw;
varying flat vec3 nw;
varying flat vec2 sz;
varying flat vec2 org;        // mode 1: the pane's corner along r and up, in metres
varying flat vec2 scl;        // mode 1: metres per unit along r and up
varying flat float seed;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	opos = VERTEX; onrm = NORMAL;
	vec3 n = mode == 0 ? vec3(0.0, 0.0, 1.0) : pane_n;
	vec3 r = cross(vec3(0.0, 1.0, 0.0), n);
	vec3 R = mat3(MODEL_MATRIX) * r; vec3 U = mat3(MODEL_MATRIX) * vec3(0.0, 1.0, 0.0); vec3 N = mat3(MODEL_MATRIX) * n;
	scl = vec2(length(R), length(U));
	rw = R / scl.x; uw = U / scl.y; nw = normalize(N);
	vec3 c = mode == 0 ? vec3(0.0) : pane_c;
	if (mode == 0) sz = scl;
	else sz = vec2(2.0 * abs(dot(pane_h, r)) * scl.x, 2.0 * pane_h.y * scl.y);
	org = vec2(dot(c, r) * scl.x, c.y * scl.y) - sz * 0.5;
	vec3 at = floor(MODEL_MATRIX[3].xyz + c + 0.5);
	seed = floor(fract(dot(at, vec3(0.37, 0.73, 0.19)) + (mode == 0 ? 0.0 : 0.5)) * 63.0 + 0.5) / 63.0;
}

float h1(float n) { return fract(sin(n * 91.345) * 47453.545); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.545); }
vec3 enc(vec3 c) { c = max(c, vec3(0.0)); return OUTPUT_IS_SRGB ? c : mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 pal(float k) {
	if (k < 0.2) return vec3(0.75, 0.3, 0.2);
	if (k < 0.4) return vec3(0.18, 0.42, 0.42);
	if (k < 0.6) return vec3(0.9, 0.82, 0.62);
	if (k < 0.8) return vec3(0.5, 0.28, 0.14);
	return vec3(0.82, 0.55, 0.16);
}
float bar(float d, float half_w, float aa) { return 1.0 - smoothstep(half_w - aa, half_w + aa, abs(d)); }

vec3 shelves(vec2 q, float s, float fw) {
	float row = floor(q.y / 0.46); float y = q.y - row * 0.46;
	float cw = 0.17; float col = floor(q.x / cw); float x = q.x - (col + 0.5) * cw;
	float r = h2(vec2(col + floor(s * 63.0) * 3.0, row));
	float hh = 0.1 + 0.2 * h2(vec2(col, row + floor(s * 63.0))); float hw = 0.045 + 0.03 * r;
	vec3 wall = vec3(0.95, 0.8, 0.6);
	float item = (1.0 - smoothstep(hw - fw, hw + fw, abs(x))) * (1.0 - smoothstep(hh - fw, hh + fw, y - 0.03 + 0.5 * x * x / hw)) * step(0.14, r);
	vec3 c = mix(wall, pal(fract(r * 7.3)) * (0.75 + 0.5 * smoothstep(-hw, hw, -x)), item);
	c = mix(c, vec3(0.3, 0.16, 0.08), 1.0 - smoothstep(0.03 - fw, 0.03 + fw, y));
	return mix(c, vec3(0.7, 0.52, 0.36), smoothstep(0.05, 0.17, fw));
}

// front502's room, with its depth and margins from the uniforms; a crane cab when kind > 0.6
vec3 room(vec2 p, vec2 s, vec3 d, float sd, float fw) {
	bool shop = kind < 0.25; bool cab = kind > 0.6;
	vec3 lo = cab ? vec3(-0.15, -0.6, 0.0) : vec3(-0.5, -0.9, 0.0);
	vec3 hi = cab ? vec3(s.x + 0.15, s.y + 0.25, depth) : vec3(s.x + 0.5, s.y + 0.55, depth);
	vec3 o = vec3(p, 0.0);
	d.z = max(d.z, 0.05);
	float tx = ((d.x > 0.0 ? hi.x : lo.x) - o.x) / (abs(d.x) < 1e-4 ? 1e-4 : d.x);
	float ty = ((d.y > 0.0 ? hi.y : lo.y) - o.y) / (abs(d.y) < 1e-4 ? 1e-4 : d.y);
	float tz = depth / d.z;
	float t = min(tz, min(tx, ty));
	vec3 q = o + d * t;
	vec3 c;
	if (cab) {
		vec3 wall = vec3(0.62, 0.64, 0.6);
		if (t == tz) {
			// the back window: sky over the yard, in a dark frame
			vec2 w = abs(q.xy - vec2(s.x * 0.5, s.y * 0.55)) - vec2(s.x * 0.5 - 0.12, s.y * 0.32);
			float e = max(w.x, w.y);
			vec3 sky = mix(vec3(0.92, 0.88, 0.8), vec3(0.5, 0.68, 0.86), smoothstep(0.0, s.y, q.y));
			c = mix(sky * 1.25, wall, smoothstep(-fw, fw, e));
			c = mix(c, vec3(0.12), bar(e, 0.02, fw));
		} else if (t == ty) c = d.y > 0.0 ? vec3(0.42, 0.42, 0.4) : vec3(0.14, 0.13, 0.12);
		else c = wall * 0.85;
		c *= 0.8;
		// the operator's seat, half way in, and the console just inside the glass with its lit buttons
		float zs = depth * 0.55;
		if (zs / d.z < t) {
			vec2 b = (o + d * (zs / d.z)).xy - vec2(s.x * 0.5, 0.0);
			float back = (1.0 - smoothstep(0.2 - fw, 0.2 + fw, abs(b.x))) * (1.0 - smoothstep(s.y * 0.55 - fw, s.y * 0.55 + fw, b.y + 0.35));
			c = mix(c, vec3(0.22, 0.12, 0.07) * (0.8 + 0.3 * smoothstep(-0.2, 0.2, b.x)), back);
		}
		float zc = 0.3;
		if (zc / d.z < t) {
			vec2 b = (o + d * (zc / d.z)).xy;
			float top = s.y * 0.12 - 0.35;
			float on = 1.0 - smoothstep(top - fw, top + fw, b.y);
			vec2 g = vec2(mod(b.x, 0.09) - 0.045, b.y - top + 0.06);
			float led = (1.0 - smoothstep(0.012 - fw, 0.012 + fw, length(g))) * step(0.35, h2(floor(vec2(b.x / 0.09, 7.0 + sd * 63.0))));
			vec3 lc = mix(vec3(1.4, 0.35, 0.15), vec3(0.3, 1.3, 0.4), step(0.6, h2(floor(vec2(b.x / 0.09, 3.0)))));
			c = mix(c, mix(vec3(0.2, 0.22, 0.24), lc, led), on);
		}
		return c;
	}
	if (t == tz) {
		if (shop) c = shelves(q.xy - lo.xy, sd, fw);
		else {
			c = mix(vec3(0.95, 0.76, 0.55), vec3(0.8, 0.86, 0.74), step(0.5, sd));
			vec2 f = abs(q.xy - vec2(s.x * (0.3 + 0.4 * h1(sd)), s.y * 0.62)) - vec2(0.17, 0.13);
			float e = max(f.x, f.y);
			c = mix(c, vec3(0.32, 0.18, 0.1), 1.0 - smoothstep(-fw, fw, e));
			c = mix(c, pal(fract(sd * 5.7)), 1.0 - smoothstep(-fw, fw, e + 0.035));
			c = mix(c, vec3(0.42, 0.24, 0.13), 1.0 - smoothstep(-fw, fw, q.y - 0.12));
		}
	} else if (t == ty) c = d.y > 0.0 ? vec3(0.95, 0.85, 0.7) : vec3(0.4, 0.22, 0.12);
	else if (shop) c = shelves(vec2(q.z + 9.0, q.y - lo.y), sd, fw / max(abs(d.x), 0.2)) * 0.9;
	else c = mix(vec3(0.95, 0.76, 0.55), vec3(0.8, 0.86, 0.74), step(0.5, sd)) * 0.85;
	vec3 lamp = vec3(s.x * 0.5, s.y * 0.9, depth * 0.5);
	c *= 0.55 + 0.95 / (1.0 + 1.6 * dot(q - lamp, q - lamp));
	vec2 lp = (o + d * (lamp.z / d.z)).xy - lamp.xy;
	if (lamp.z / d.z < t) {
		float r = length(lp * vec2(1.0, 1.25));
		c = mix(c, vec3(1.5, 1.35, 1.1), 1.0 - smoothstep(0.1 - fw, 0.1 + fw, r));
		c = mix(c, vec3(0.2, 0.12, 0.08), bar(lp.x, 0.008, fw) * step(0.08, lp.y) * (1.0 - smoothstep(0.0, 0.03, fw)));
	}
	return c;
}

void fragment() {
	vec2 p;
	bool glass = true;
	vec4 src = vec4(0.0);
	if (mode == 0) {
		p = (opos.xy + 0.5) * sz;
		src = texture(src_tex, UV);
		// window_mat's picture, 48 x 72: a 3 px frame, a 2 px cross at the middle and at 38% down (env361_kit.gd)
		float fx = min(UV.x, 1.0 - UV.x) * 48.0; float fy = min(UV.y, 1.0 - UV.y) * 72.0;
		float mx = abs(UV.x - 0.5) * 48.0; float my = abs(UV.y * 72.0 - 27.5);
		glass = fx > 3.0 && fy > 3.0 && mx > 1.75 && my > 1.75;
	} else {
		vec3 rel = opos - pane_c;
		glass = dot(onrm, pane_n) > 0.7 && all(lessThan(abs(rel), pane_h + vec3(0.01)));
		vec3 r = cross(vec3(0.0, 1.0, 0.0), pane_n);
		p = vec2(dot(opos, r) * scl.x, opos.y * scl.y) - org;
	}
	if (!glass) {
		if (mode == 0) { ALBEDO = src.rgb; ROUGHNESS = src_emit > 0.0 ? 0.7 : 0.35; EMISSION = src.rgb * src_emit; }
		else { ALBEDO = glass_albedo; ROUGHNESS = 0.4; EMISSION = glass_emit * gain; }
	} else {
		vec3 vd = normalize(wpos - CAMERA_POSITION_WORLD);
		vec3 d = normalize(vec3(dot(vd, rw), dot(vd, uw), dot(vd, -nw)));
		float aa = max(max(fwidth(p.x), fwidth(p.y)) * 0.75, 0.0005);
		float edge = min(min(p.x, sz.x - p.x), min(p.y, sz.y - p.y));
		vec3 c = room(p, sz, d, seed, aa * 2.0);
		if (kind > 0.25 && kind < 0.6) {
			// curtains, a hand's width behind the glass
			vec2 q = p + d.xy / max(d.z, 0.15) * 0.07;
			float side = min(q.x, sz.x - q.x);
			float w = sz.x * (0.2 + 0.07 * sin(q.y / sz.y * 3.1 + 0.4)) + 0.02;
			float fold = 0.8 + 0.2 * sin(side * 90.0) * (1.0 - smoothstep(0.01, 0.035, aa));
			c = mix(c, mix(pal(fract(seed * 3.1)), vec3(0.95, 0.78, 0.58), 0.45) * fold * 0.75, 1.0 - smoothstep(w - aa, w + aa, side));
		}
		float shade = 0.55 + 0.45 * smoothstep(0.0, 0.09, edge);
		// a dark (unlit) env361 window keeps a share of its old glass, so the sky's glint and tint still lie on it
		bool dim = mode == 0 && src_emit <= 0.0;
		ALBEDO = dim ? src.rgb * 0.45 : enc(vec3(0.02));
		ROUGHNESS = dim ? 0.3 : 0.08;
		SPECULAR = 0.5;
		EMISSION = enc(c * mix(vec3(1.0), warm, kind > 0.6 ? 0.15 : 0.55) * light * gain * shade);
	}
}
