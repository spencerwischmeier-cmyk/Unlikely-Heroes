// g637: dressed stone for the routes' stonework (viaduct, Lantern Bridge, lamp feet, gate bases) on PC. The worn sandstone
// ran one picture of a brick wall through everything in world space, so its joints crossed arch stones, copings and posts anywhere.
// Here each part knows what it is (scripts/level/g637/g637.gd writes it into the mesh):
//   UV, UV2.x  where the point is in its block, -1..1 along the block's three axes
//   COLOR.rgb  sqrt(half size / 18 m) along those axes; a mesh without them (white, no UVs) is plain stone
//   UV2.y      0 one stone, 1 a course cut into stones along its length, 2 a wall of coursed blocks; plus a shade per part
// Colours, grime, streaks and moss are worn_surface.gdshader's, so the bridges keep their colours.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tex_scale = 0.22;
uniform float rough_v = 0.88;
uniform float grime = 0.45;
uniform float moss = 0.55;
uniform vec3 grime_col : source_color = vec3(0.32, 0.27, 0.22);
uniform vec3 moss_col : source_color = vec3(0.33, 0.45, 0.18);

varying vec3 wpos;
varying vec3 wnrm;
varying vec3 bp;          // place in the block, -1..1
varying flat vec3 bh;     // the block's half size, m
varying flat float kind;

const float COURSE = 0.62;
const vec3 SUN = vec3(0.433, 0.5, -0.75);      // the way to main.gd's sun

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.07; a *= 0.5; } return v; }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bp = vec3(UV, UV2.x);
	bh = COLOR.rgb * COLOR.rgb * 18.0;
	kind = UV2.y;
}

// distance (m) to the nearest edge of the stone this point is on (x), a number for that stone (y), 1 on a joint's side of it (z)
vec3 stone(vec3 w, vec3 b, vec3 an) {
	float k = floor(kind + 0.01);
	if (k > 1.5) {
		// a wall: courses in the world, every other one shifted, stones of 0.9 to 1.5 m
		float c = floor(w.y / COURSE); float dy = w.y / COURSE - c;
		vec2 h = an.x > an.z ? vec2(w.z, w.x) : vec2(w.x, w.z);
		if (an.y > max(an.x, an.z)) { c = floor(w.z / COURSE) + 500.0; dy = w.z / COURSE - (c - 500.0); h = vec2(w.x, 0.0); }
		float side = an.x > an.z ? 31.0 : 0.0;
		float u = h.x / 1.2 + 0.5 * mod(c, 2.0) + h2(vec2(c, 3.0 + side)) * 0.3;
		float i = floor(u); float j0 = (h2(vec2(i, c + side)) - 0.5) * 0.3; float j1 = 1.0 + (h2(vec2(i + 1.0, c + side)) - 0.5) * 0.3; float f = u - i;
		if (f < j0) { i -= 1.0; j1 = j0; j0 = (h2(vec2(i, c + side)) - 0.5) * 0.3 - 1.0; }
		else if (f > j1) { i += 1.0; j0 = j1; j1 = 1.0 + (h2(vec2(i + 1.0, c + side)) - 0.5) * 0.3 + 1.0; }
		float dx = min(f - j0, j1 - f) * 1.2;
		return vec3(min(dx, min(dy, 1.0 - dy) * COURSE), h2(vec2(i * 1.7 + side, c * 2.3)), 1.0);
	}
	vec3 d = (1.0 - abs(b)) * bh;
	float e = max(min(d.x, d.y), min(max(d.x, d.y), d.z));      // the middle one: the smallest is the face itself
	float id = kind - k; float joint = 0.0;
	if (k > 0.5) {
		float a = b.x; float ha = bh.x;
		if (bh.y > ha) { a = b.y; ha = bh.y; }
		if (bh.z > ha) { a = b.z; ha = bh.z; }
		float n = max(1.0, round(2.0 * ha / 1.15)); float s = (a * 0.5 + 0.5) * n; float i = clamp(floor(s), 0.0, n - 1.0);
		float dj = min(s - i, i + 1.0 - s) * 2.0 * ha / n;
		id = fract(id * 7.3 + i * 0.37 + h2(floor(wpos.xz * 0.2)));
		if (dj < e) { e = max(dj, 0.0); joint = 1.0; }
	}
	return vec3(e, id, joint);
}

// height of the surface, m; edge = how far from the stone's edge
float relief(vec3 w, vec3 b, vec3 an, float near) {
	vec3 s = stone(w, b, an);
	float chip = smoothstep(0.62, 0.8, noise(w * 5.0 + s.y * 9.0)) * 0.05;       // corners knocked off here and there
	float e = s.x - chip * smoothstep(0.12, 0.0, s.x);
	float h = -0.012 * (1.0 - smoothstep(0.0, 0.035, e));                       // rounded shoulders
	h -= 0.012 * s.z * (1.0 - smoothstep(0.005, 0.014, s.x));                   // the joint
	h += (noise(w * 3.1 + s.y * 20.0) - 0.5) * 0.010;                           // a face that isn't quite flat
	if (near > 0.0) {
		h += (noise(w * 17.0) - 0.5) * 0.0035 * near;
		float pit = max(noise(w * 26.0 + 4.0) - 0.6, 0.0); h -= pit * pit * 0.02 * near;      // shallow pits
	}
	return h;
}

void fragment() {
	vec3 an = abs(normalize(wnrm));
	float px = length(fwidth(wpos));                                            // m a pixel
	float near = 1.0 - smoothstep(0.006, 0.02, px);
	vec3 s = stone(wpos, bp, an);
	float joint = s.z * (1.0 - smoothstep(0.008, 0.02 + px, s.x)) * clamp(0.028 / max(px, 0.001), 0.0, 1.0);
	float edge = 1.0 - smoothstep(0.0, 0.05, s.x);
	// the sandstone's own colours, without its picture of a wall
	vec3 tw = pow(an, vec3(4.0)); tw /= tw.x + tw.y + tw.z; vec3 p = wpos * tex_scale + s.y * vec3(0.37, 0.61, 0.23);
	vec3 base = (textureLod(albedo_tex, p.zy, 6.0).rgb * tw.x + textureLod(albedo_tex, p.xz, 6.0).rgb * tw.y + textureLod(albedo_tex, p.xy, 6.0).rgb * tw.z) * tint.rgb;
	base *= 0.90 + 0.20 * s.y;                                                  // no two stones quite the same
	base = mix(base, base * vec3(1.05, 0.97, 0.88), fract(s.y * 5.7) * 0.6);
	float grain = noise(wpos * vec3(9.0, 34.0, 9.0) + s.y * 11.0);              // faint beds in the stone
	base *= 0.94 + 0.12 * mix(0.5, grain, 1.0 - smoothstep(0.01, 0.05, px));
	base *= 1.0 + (noise(wpos * 60.0) - 0.5) * 0.22 * near;
	base *= 1.0 + edge * 0.10 * (1.0 - joint);                                  // rubbed edges
	float up = clamp(wnrm.y, 0.0, 1.0);
	float side = 1.0 - up;
	float g = smoothstep(0.32, 0.62, fbm(wpos * 0.22 + 3.1)) * grime;
	float streak = smoothstep(0.5, 0.8, fbm(vec3(wpos.x * 1.6, wpos.y * 0.18, wpos.z * 1.6))) * side * grime;
	base = mix(base, base * grime_col * 1.05, clamp(g * 0.7 + streak * 0.6, 0.0, 1.0));
	base = mix(base, base * vec3(0.34, 0.31, 0.29), joint * 0.85);
	base *= 0.74 * (0.9 + 0.2 * noise(wpos * 1.3));
	float mn = fbm(wpos * 0.35 + 7.0);
	float m = max(smoothstep(0.5, 0.72, mn) * up, smoothstep(0.46, 0.6, mn) * max(joint, 0.35 * edge * s.z) * 0.8) * moss;
	base = mix(base, moss_col * (0.6 + 0.6 * noise(wpos * 14.0)), clamp(m, 0.0, 1.0));
	ALBEDO = base;
	METALLIC = 0.0;
	ROUGHNESS = clamp(rough_v + 0.05 - 0.12 * (grain - 0.5) * near, 0.05, 1.0);
	SPECULAR = 0.3;
	AO = 1.0 - joint * 0.45;
	AO_LIGHT_AFFECT = 0.3;
	// relief from three nearby points on the face; a joint thinner than a pixel is left to its colour
	float fade = 1.0 - smoothstep(0.012, 0.05, px);
	if (fade > 0.0) {
		vec3 wx = dFdx(wpos); vec3 wy = dFdy(wpos); vec3 bx = dFdx(bp); vec3 by = dFdy(bp);
		float h0 = relief(wpos, bp, an, near); float hx = relief(wpos + wx, bp + bx, an, near) - h0; float hy = relief(wpos + wy, bp + by, an, near) - h0;
		vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL); vec3 r2 = cross(NORMAL, dx); float det = dot(dx, r1);
		vec3 gr = sign(det) * (hx * r1 + hy * r2) * fade;
		float lim = abs(det) * 1.2 / max(length(gr), 1e-9);                      // no steeper than about 50 degrees
		vec3 nw = normalize((INV_VIEW_MATRIX * vec4(abs(det) * NORMAL - gr * min(1.0, lim), 0.0)).xyz);
		// a joint on a side turned away from the sun mustn't lean into it: the shadow map can't shade something this small
		float base_sun = dot(normalize(wnrm), SUN);
		nw -= SUN * max(dot(nw, SUN) - max(base_sun, 0.0), 0.0) * (1.0 - smoothstep(0.0, 0.2, base_sun));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
}
