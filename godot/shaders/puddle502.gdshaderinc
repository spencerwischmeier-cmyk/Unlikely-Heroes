// wet502: one look for every flat puddle and oil patch (PC). Water is clear and dark: it wets the floor under it, and it shows the
// sky at a low angle (Fresnel), instead of a flat blue or black fill. The rim is uneven, with a damp band round it.
// The pieces' own meshes and places are kept: `half_size` is the mesh's half size, `edge` how far out (0..1) the water reaches.
uniform vec2 half_size = vec2(1.0);
uniform float edge = 0.8;
uniform vec3 tint : source_color = vec3(0.05, 0.07, 0.085);
uniform float body = 0.62;       // how much the water hides of the floor, looking straight down
uniform float film = 0.0;        // oil: a thin colour film
uniform float film1033 = 0.0;    // g1033: 1 = its colours in narrow, duller bands, as a film on dark oil has them
uniform float lip_k = 1.0;       // g646: how bright the water's lip is (on the PC renderer it read as a white outline)
uniform float near_out = 0.0;    // g646: inside this many metres the twin with the mirror takes over (0 = draw everywhere)
uniform float damp654 = 0.0;     // g654: 1 = damp floor all round, fading out unevenly
uniform vec4 rings[6];           // g654: rings from feet and shots: world x, z, age in seconds, size in metres (0 = none)
const float SWAP = 4.0;          // ... over this many metres
#ifdef MIRROR
#include "res://shaders/puddle646_mirror.gdshaderinc"
#endif
varying vec2 lp;
varying vec2 wp;
varying float up;
varying flat float oil654;      // g654: this copy is oil (its colour says so)

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	lp = VERTEX.xz / half_size;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	up = NORMAL.y;
	oil654 = damp654 * step(COLOR.g + COLOR.b, 0.01);
}
// g654: slope of the rings at p (xy) and how much of a crest it is (z)
vec3 rings654(vec2 p, float px) {
	vec3 o = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		vec4 r = rings[i];
		if (r.w <= 0.0) continue;
		float k = r.z / 0.9;
		vec2 d = p - r.xy; float l = length(d);
		float f = l - r.w * (0.12 + 1.05 * (1.0 - (1.0 - k) * (1.0 - k)));      // metres from the front
		if (abs(f) > 0.36) continue;
		float a = exp(-f * f * 40.0) * (1.0 - k) * (1.0 - smoothstep(0.05, 0.14, px));
		o.xy += d / max(l, 0.01) * -sin(f * 42.0) * a * 0.32;
		o.z += max(cos(f * 42.0), 0.0) * a;
	}
	return o;
}
void fragment() {
	// + inside, - outside, in shares of the radius. Big lobes move the outline, small ones break it up
	float d = length(lp);
	float n = (vn(wp * 1.5 + 7.3) - 0.62) * 0.4 + (vn(wp * 4.3) - 0.5) * 0.2 + (vn(wp * 13.0) - 0.5) * 0.05;
	float s = edge - d + n * edge;
	// never reaches the mesh's own edge. (g654: there it was cut off along a smooth arc with no damp floor beyond it: now it stays
	// ragged there too and leaves room for the damp band)
	s = min(s, damp654 > 0.0 ? (0.89 + (vn(wp * 5.1 + 3.7) - 0.5) * 0.15 - d) * 1.3 : (0.985 - d) * 1.6);
	float aa = fwidth(s) + 0.0001;
	float damp_ = smoothstep(-0.16, 0.0, s) * smoothstep(0.0, 0.05, 0.985 - d);
	if (damp654 > 0.0) damp_ = pow(smoothstep(-0.2 - 0.12 * vn(wp * 6.7), 0.0, s), 1.4) * smoothstep(0.0, 0.08, 0.985 - d);
	float water = smoothstep(0.0, max(0.03, aa * 1.5), s);
	float deep = smoothstep(0.02, 0.45, s);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - nv, 3.4);      // gentler than real water (5), so it reads as wet from the player's height
	float film_ = max(film, oil654); float body_ = mix(body, 0.86, oil654);
	vec3 col = mix(tint, vec3(0.0024, 0.002, 0.0028), oil654);
	if (film_ > 0.0) {
		float ph = vn(wp * 2.2) * 5.0 + vn(wp * 6.0) * 1.6 + nv * 3.0;
		ph += film1033 * (vn(wp * 3.1 + 11.0) * 6.0 + vn(wp * 15.0) * 0.7);
		vec3 rb = 0.5 + 0.5 * cos(6.2832 * (ph * 0.35 + vec3(0.0, 0.33, 0.67)));
		rb = mix(rb, vec3(dot(rb, vec3(0.33))) * 0.7, 0.45 * film1033);
		col = mix(col, rb * 0.13, film_ * deep * smoothstep(0.1, 0.6, vn(wp * 1.1 + 3.0)));
	}
	float lip = water * (1.0 - smoothstep(0.02, 0.09 + aa, s));      // the water's lip catches a little light
	ALBEDO = col + vec3(0.16, 0.19, 0.2) * lip * lip_k;
	SPECULAR = mix(0.5 * lip_k, 1.0, lip_k < 1.0 ? smoothstep(0.6, 1.0, water) : water);      // (a half-wet rim caught the whole sun)
	ROUGHNESS = mix(0.55, 0.06, water);
	float a_water = mix(mix(body_ * 0.8, body_, deep), 1.0, min(fr * 1.5, 1.0));
	ALPHA = clamp(mix(damp_ * mix(0.36, 0.55, damp654), a_water, water), 0.0, 1.0) * step(0.5, up);
	vec3 rg = rings654(wp, fwidth(wp.x) + fwidth(wp.y)) * water;
	ALBEDO = mix(ALBEDO, vec3(0.62, 0.7, 0.74), min(rg.z, 1.0) * 0.55);      // the crest catches the light
	ALPHA = max(ALPHA, min(rg.z, 1.0) * 0.6 * water * step(0.5, up));
#ifdef MIRROR
	// calm water: slow, very shallow waves that die out at the rim
	vec2 wv = ripple646(wp, fwidth(wp.x) + fwidth(wp.y)) * deep + rg.xy;
	vec3 mn = normalize((VIEW_MATRIX * vec4(-wv.x, 1.0, -wv.y, 0.0)).xyz);
	NORMAL = mn;
	vec4 m = mirror > 0.0 && water > 0.0 ? mirror646(VERTEX, mn, PROJECTION_MATRIX, INV_PROJECTION_MATRIX) * vec4(vec3(1.0), mirror) : vec4(0.0);
	float share = m.a * water;
	SPECULAR *= 1.0 - share;                // what stands there covers the sky and the sun
	EMISSION = m.rgb * share * mix(0.16, 1.0, min(fr * 1.5, 1.0)) / max(ALPHA, 0.2);      // 0.16 = what SPECULAR 1 gives the sky straight down
	ALPHA *= 1.0 - smoothstep(near_out - SWAP, near_out, length(VERTEX));
#else
	if (rg.z > 0.001 || dot(rg.xy, rg.xy) > 0.00001) NORMAL = normalize((VIEW_MATRIX * vec4(-rg.x, 1.0, -rg.y, 0.0)).xyz);
	if (near_out > 0.0) ALPHA *= smoothstep(near_out - SWAP, near_out, length(VERTEX));
#endif
}
