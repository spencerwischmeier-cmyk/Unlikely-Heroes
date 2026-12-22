shader_type spatial;
// pond505: the plaza fountain's water, drawn just over the sculpted (painted) surface, which shows through as the tiled bottom (PC).
// UV.x runs from the inner wall (0) to the rim (1). Small waves run out from the falling water, light nets move on the tiles, the
// sky shows at a low angle, and a thin broken line of froth sits where the water meets stone. Nothing here glows.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
uniform vec3 tint : source_color = vec3(0.015, 0.15, 0.17);
uniform vec3 froth : source_color = vec3(0.78, 0.86, 0.86);
uniform float body = 0.34;
uniform float width_m = 0.87;    // inner wall to rim
uniform float froth_in = 0.19;    // how far out from the inner wall the froth sits
#include "res://shaders/rings658.gdshaderinc"
varying vec2 ws658;              // the same in the world
varying vec2 wp;                 // metres from the fountain's middle

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float height(vec2 p) {
	float r = length(p);
	float ring = sin(r * 26.0 - TIME * 3.6 + vn(p * 2.3) * 5.0) * (0.35 + 0.65 * vn(p * 1.3 + TIME * 0.2));
	return ring * 0.30 + vn(p * 5.0 + TIME * vec2(0.35, 0.22)) + 0.5 * vn(p * 11.0 - TIME * vec2(0.4, 0.55));
}
// the light net on the bottom: thin bright lines between slowly moving cells
float net(vec2 p) {
	vec2 q = p + 0.35 * vec2(vn(p * 1.7 + TIME * 0.35), vn(p * 1.7 - TIME * 0.3 + 9.0));
	float a = abs(vn(q * 4.2 + TIME * 0.12) - 0.5);
	float b = abs(vn(q * 5.1 - TIME * 0.15 + 4.0) - 0.5);
	float l = 1.0 - clamp(min(a, b) * 4.5, 0.0, 1.0);
	return l * l * smoothstep(0.25, 0.75, vn(p * 1.1 + TIME * 0.1));      // strong in places, gone in others
}
void vertex() { wp = VERTEX.xz; vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; ws658 = w.xz; wy658 = w.y; }
void fragment() {
	float px = fwidth(wp.x) + fwidth(wp.y);                  // detail smaller than a pixel fades out, so it can't shimmer
	float near_ = 1.0 - smoothstep(0.03, 0.12, px);
	float e = 0.02;
	float h = height(wp);
	vec2 g = vec2(height(wp + vec2(e, 0.0)) - h, height(wp + vec2(0.0, e)) - h) / e;
	vec3 rg = rings658_at(ws658, px, vec2(0.0));             // i658: rings from feet, shots and bots
	vec3 n = normalize(vec3(-g.x, 0.0, -g.y) * 0.022 * near_ + vec3(-rg.x * 0.45, 1.0, -rg.y * 0.45));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - nv, 4.0);
	float rim = (1.0 - UV.x) * width_m;                      // metres to the rim
	float wall = UV.x * width_m;                             // metres to the inner wall
	float br = vn(wp * 5.0 + TIME * 0.25) * 0.6 + vn(wp * 23.0 - TIME * 0.4) * 0.4;
	float fo = smoothstep(0.035 + px, 0.0, rim - br * 0.035) * smoothstep(0.35, 0.8, br) * 0.7;
	fo = max(fo, smoothstep(0.05 + px, 0.0, wall - froth_in - br * 0.05) * smoothstep(0.42, 0.72, br) * 0.6);
	float wet = 1.0 - smoothstep(0.0, 0.10, rim);            // darker where the stone shades it
	float c = net(wp + rg.xy * 0.06) * near_ * (1.0 - fr);
	fo = max(fo, min(rg.z, 1.0) * 0.75);
	ALBEDO = mix(mix(tint, tint * 0.45, wet), froth, clamp(fo + c * 0.3, 0.0, 1.0));
	ROUGHNESS = mix(0.07, 0.6, fo);
	SPECULAR = 0.8;
	ALPHA = clamp(max(mix(body, 0.92, fr) + wet * 0.2, max(fo * 0.75, c * 0.27)), 0.0, 1.0);
}
