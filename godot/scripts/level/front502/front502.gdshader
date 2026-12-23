shader_type spatial;
render_mode cull_back;
// front502: the face of a shop window (COLOR.r 0), an upstairs window (0.5) or a shop door (1) on the plaza's building fronts, or a vehicle's window (0.33, cab514).
// UV 0..1 over the face, UV2 its size in metres, COLOR.g a seed, COLOR.b how brightly the room is lit.
// The room behind the glass is worked out per pixel from where the ray through the glass meets its walls, so it shifts as you
// walk past; there is no geometry behind it. Fine parts fade to their mean before they get smaller than a pixel.
uniform float gain = 1.0;                       // front502.gd: the old window material's brightness now (lights226 breathes it)
uniform float boost = 1.0;                      // front503.gd: COLOR.b holds its rooms' light divided by this
uniform vec3 warm = vec3(1.0, 0.72, 0.4);
uniform float glare = 0.0;                      // g936: how much of the sky an unlit window shows (a dark room is too weak behind plain glass)

varying flat vec3 id;         // kind, seed, light: flat, so the seed is the same number at every pixel
varying flat float own;       // COLOR.a: 1 = draw the frame and its bars; front503's panes sit in a model's own frame: 0.5 = bars only, 0 = glass only
void vertex() {
	float at = dot(floor(MODEL_MATRIX[3].xyz + 0.5), vec3(0.37, 0.73, 0.19));      // copies of one model get rooms of their own
	id = vec3(COLOR.r, floor(fract(COLOR.g + at) * 63.0 + 0.5) / 63.0, COLOR.b);
	own = COLOR.a;
}

float h1(float n) { return fract(sin(n * 91.345) * 47453.545); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.545); }
// Every colour below is written as it looks on screen (sRGB numbers). The compat renderer takes them so; the PC renderer wants linear light.
vec3 enc(vec3 c) { c = max(c, vec3(0.0)); return OUTPUT_IS_SRGB ? c : mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 pal(float k) {
	if (k < 0.2) return vec3(0.75, 0.3, 0.2);
	if (k < 0.4) return vec3(0.18, 0.42, 0.42);
	if (k < 0.6) return vec3(0.9, 0.82, 0.62);
	if (k < 0.8) return vec3(0.5, 0.28, 0.14);
	return vec3(0.82, 0.55, 0.16);
}
float bar(float d, float half_w, float aa) { return 1.0 - smoothstep(half_w - aa, half_w + aa, abs(d)); }

// goods on shelves, on the room's back wall (q in metres)
vec3 shelves(vec2 q, float seed, float fw) {
	float row = floor(q.y / 0.46); float y = q.y - row * 0.46;
	float cw = 0.17; float col = floor(q.x / cw); float x = q.x - (col + 0.5) * cw;
	float r = h2(vec2(col + floor(seed * 63.0) * 3.0, row));
	float hh = 0.1 + 0.2 * h2(vec2(col, row + floor(seed * 63.0))); float hw = 0.045 + 0.03 * r;
	vec3 wall = vec3(0.95, 0.8, 0.6);
	float item = (1.0 - smoothstep(hw - fw, hw + fw, abs(x))) * (1.0 - smoothstep(hh - fw, hh + fw, y - 0.03 + 0.5 * x * x / hw)) * step(0.14, r);
	vec3 c = mix(wall, pal(fract(r * 7.3)) * (0.75 + 0.5 * smoothstep(-hw, hw, -x)), item);
	c = mix(c, vec3(0.3, 0.16, 0.08), 1.0 - smoothstep(0.03 - fw, 0.03 + fw, y));
	return mix(c, vec3(0.7, 0.52, 0.36), smoothstep(0.05, 0.17, fw));
}

vec3 room(vec2 p, vec2 sz, vec3 d, float seed, bool shop) {
	float depth = shop ? 1.7 : 1.3;
	vec3 lo = vec3(-0.5, -0.9, 0.0); vec3 hi = vec3(sz.x + 0.5, sz.y + 0.55, depth);
	vec3 o = vec3(p, 0.0);
	d.z = max(d.z, 0.05);
	float tx = ((d.x > 0.0 ? hi.x : lo.x) - o.x) / (abs(d.x) < 1e-4 ? 1e-4 : d.x);
	float ty = ((d.y > 0.0 ? hi.y : lo.y) - o.y) / (abs(d.y) < 1e-4 ? 1e-4 : d.y);
	float tz = depth / d.z;
	float t = min(tz, min(tx, ty));
	vec3 q = o + d * t;
	float fw = max(fwidth(p.x), fwidth(p.y)) * 1.5;
	vec3 c;
	if (t == tz) {
		if (shop) c = shelves(q.xy - lo.xy, seed, fw);
		else {
			c = mix(vec3(0.95, 0.76, 0.55), vec3(0.8, 0.86, 0.74), step(0.5, seed));
			vec2 f = abs(q.xy - vec2(sz.x * (0.3 + 0.4 * h1(seed)), sz.y * 0.62)) - vec2(0.17, 0.13);      // a picture on the wall
			float e = max(f.x, f.y);
			c = mix(c, vec3(0.32, 0.18, 0.1), 1.0 - smoothstep(-fw, fw, e));
			c = mix(c, pal(fract(seed * 5.7)), 1.0 - smoothstep(-fw, fw, e + 0.035));
			c = mix(c, vec3(0.42, 0.24, 0.13), 1.0 - smoothstep(-fw, fw, q.y - 0.12));                   // a dresser below it
		}
	} else if (t == ty) c = d.y > 0.0 ? vec3(0.95, 0.85, 0.7) : vec3(0.4, 0.22, 0.12);
	else if (shop) c = shelves(vec2(q.z + 9.0, q.y - lo.y), seed, fw / max(abs(d.x), 0.2)) * 0.9;
	else c = mix(vec3(0.95, 0.76, 0.55), vec3(0.8, 0.86, 0.74), step(0.5, seed)) * 0.85;
	vec3 lamp = vec3(sz.x * 0.5, sz.y * 0.9, depth * 0.5);
	c *= 0.55 + 0.95 / (1.0 + 1.6 * dot(q - lamp, q - lamp));
	// the hanging lamp itself, half way in
	vec2 lp = (o + d * (lamp.z / d.z)).xy - lamp.xy;
	if (lamp.z / d.z < t) {
		float r = length(lp * vec2(1.0, 1.25));
		c = mix(c, vec3(1.5, 1.35, 1.1), 1.0 - smoothstep(0.1 - fw, 0.1 + fw, r));
		c = mix(c, vec3(0.2, 0.12, 0.08), bar(lp.x, 0.008, fw) * step(0.08, lp.y) * (1.0 - smoothstep(0.0, 0.03, fw)));
	}
	return c;
}

// the inside of a tram car or a gondola (COLOR.r 0.33): daylight from the far side's windows, benches, a grab pole
vec3 cabin(vec2 p, vec2 sz, vec3 d, float fw) {
	const float FAR_Z = 2.3;
	d.z = max(d.z, 0.05);
	float pitch = max(1.4, sz.x + 0.3);
	float ty = ((d.y > 0.0 ? sz.y + 0.12 : -1.1) - p.y) / (abs(d.y) < 1e-4 ? 1e-4 : d.y);
	float tz = FAR_Z / d.z;
	vec3 q = vec3(p, 0.0) + d * min(tz, ty);
	vec3 c;
	if (tz < ty) {
		vec2 w = abs(vec2(mod(q.x - sz.x * 0.5 + pitch * 0.5, pitch) - pitch * 0.5, q.y - sz.y * 0.5)) - vec2(pitch * 0.5 - 0.17, sz.y * 0.5) + 0.08;
		float e = length(max(w, 0.0)) + min(max(w.x, w.y), 0.0) - 0.08;
		vec3 sky = mix(vec3(0.95, 0.9, 0.8), vec3(0.45, 0.66, 0.85), smoothstep(-0.1, sz.y * 1.1, q.y));
		c = mix(sky, mix(vec3(0.42, 0.36, 0.27), vec3(0.16, 0.24, 0.23), step(q.y, -0.05)), smoothstep(-fw, fw, e));
		c = mix(c, vec3(0.1), bar(e, 0.018, fw) * 0.8);
	} else if (d.y > 0.0) {
		c = vec3(0.4, 0.37, 0.3) * (0.7 + 0.5 * bar(q.z - FAR_Z * 0.5, 0.35, 0.3));
	} else c = vec3(0.13, 0.1, 0.08);
	// bench backs in front of the far wall and just inside this one
	for (int i = 0; i < 2; i++) {
		float z = i == 0 ? FAR_Z - 0.45 : 0.4;
		if (z / d.z > min(tz, ty)) continue;
		vec2 b = (vec3(p, 0.0) + d * (z / d.z)).xy;
		float x = abs(mod(b.x - sz.x * 0.5 + pitch * 0.5, pitch) - pitch * 0.5);
		float top = 0.06 - 0.05 * smoothstep(pitch * 0.5 - 0.2, pitch * 0.5 - 0.06, x);
		float on = (1.0 - smoothstep(top - fw, top + fw, b.y)) * (1.0 - smoothstep(pitch * 0.5 - 0.07 - fw, pitch * 0.5 - 0.07 + fw, x));
		vec3 seat = vec3(0.4, 0.13, 0.08) * (i == 0 ? 1.1 : 0.6) * (0.75 + 0.25 * smoothstep(-0.5, top, b.y));
		c = mix(c, mix(seat, vec3(0.55, 0.42, 0.2) * 0.8, bar(b.y - top, 0.014, fw)), on);
	}
	float pz = FAR_Z * 0.5 / d.z;                             // the grab poles
	if (pz < min(tz, ty)) {
		float px = mod((p + d.xy * pz).x + pitch * 0.12, pitch) - pitch * 0.5;
		c = mix(c, vec3(0.62, 0.5, 0.26) * (0.7 + 0.5 * smoothstep(-0.02, 0.02, px)), bar(px, 0.02, fw));
	}
	return c;
}

void fragment() {
	vec2 sz = UV2; vec2 p = UV * sz;
	float seed = id.y;
	bool door = id.x > 0.75; bool shop = id.x < 0.25;
	vec3 vd = -VIEW;
	vec3 d = normalize(vec3(dot(vd, TANGENT), dot(vd, BINORMAL), dot(vd, -NORMAL)));
	float aa = max(max(fwidth(p.x), fwidth(p.y)) * 0.75, 0.0005);
	float edge = min(min(p.x, sz.x - p.x), min(p.y, sz.y - p.y));
	float wood; vec3 paint; float relief = 0.0;
	if (door) {
		// two rails and a stile round a tall pane, a sunk panel under it, a brass kick plate
		vec2 pane = abs(p - vec2(sz.x * 0.5, sz.y * 0.66)) - vec2(sz.x * 0.5 - 0.17, sz.y * 0.34 - 0.15);
		float pd = max(pane.x, pane.y);
		float cross_ = max(bar(p.x - sz.x * 0.5, 0.016, aa), bar(p.y - sz.y * 0.74, 0.016, aa));
		wood = max(smoothstep(-aa, aa, pd), cross_);
		vec2 low = abs(p - vec2(sz.x * 0.5, sz.y * 0.255)) - vec2(sz.x * 0.5 - 0.2, sz.y * 0.1);
		float ld = max(low.x, low.y);
		relief = bar(ld, 0.02, aa) + 0.6 * bar(pd - 0.02, 0.016, aa);
		paint = seed < 0.34 ? vec3(0.09, 0.27, 0.28) : (seed < 0.67 ? vec3(0.42, 0.1, 0.07) : vec3(0.1, 0.15, 0.27));
		float kick = 1.0 - smoothstep(0.17 - aa, 0.17 + aa, p.y);
		paint = mix(paint, vec3(0.62, 0.42, 0.16), kick);
		METALLIC = 0.85 * kick * wood;
	} else {
		float n = max(1.0, floor(sz.x / 0.55 + 0.5));
		float cx = sz.x / n; float near = (floor(p.x / cx + 0.5)) * cx;
		float ty = sz.y * (shop ? 0.76 : 0.5);
		float rim = own > 0.75 ? 1.0 - smoothstep(0.055 - aa, 0.055 + aa, edge) : 0.0;
		wood = max(rim, own < 0.25 ? 0.0 : max(bar(p.x - near, 0.017, aa), bar(p.y - ty, 0.017, aa)));
		relief = own > 0.75 ? bar(edge - 0.055, 0.008, aa) * 0.8 : 0.0;
		paint = shop ? vec3(0.2, 0.11, 0.06) : vec3(0.78, 0.72, 0.6);
	}
	bool cab = id.x > 0.25 && id.x < 0.45;
	vec3 c = cab ? cabin(p, sz, d, aa * 2.0) : room(p, sz, d, seed, shop || door);
	if (!shop && !door && !cab) {
		// curtains, a hand's width behind the glass
		vec2 q = p + d.xy / max(d.z, 0.15) * 0.07;
		float side = min(q.x, sz.x - q.x);
		float w = sz.x * (0.2 + 0.07 * sin(q.y / sz.y * 3.1 + 0.4)) + 0.02;
		float fold = 0.8 + 0.2 * sin(side * 90.0) * (1.0 - smoothstep(0.01, 0.035, aa));
		c = mix(c, mix(pal(fract(seed * 3.1)), vec3(0.95, 0.78, 0.58), 0.45) * fold * 0.75, 1.0 - smoothstep(w - aa, w + aa, side));
	}
	float shade = 0.55 + 0.45 * smoothstep(0.0, 0.09, edge - (own > 0.75 ? 0.05 : 0.0));       // the frame's shadow on the glass
	ALBEDO = enc(mix(vec3(0.02), paint * (1.0 - 0.45 * clamp(relief, 0.0, 1.0)), wood));
	ROUGHNESS = mix(0.08, door ? 0.45 : 0.6, wood);
	SPECULAR = 0.5;
	EMISSION = enc(c * mix(vec3(1.0), warm, cab ? 0.0 : 0.55) * gain * boost * id.z * shade * (1.0 - wood));
	if (glare > 0.0) {
		vec3 rw = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float up = rw.y + 0.05 * sin(dot(rw.xz, vec2(9.0, 7.0)) + seed * 20.0);                      // old glass is never quite flat
		vec3 sky = mix(vec3(0.24, 0.36, 0.45), vec3(0.5, 0.72, 0.82), smoothstep(-0.25, 0.12, up));      // seen in bluish glass
		sky = mix(sky, vec3(0.3, 0.55, 0.78), smoothstep(0.12, 0.6, up));
		float f = glare + (1.0 - glare) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0) * 0.7;
		EMISSION += enc(sky) * f * shade * (1.0 - wood);
	}
}
