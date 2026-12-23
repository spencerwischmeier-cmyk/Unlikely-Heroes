// g1030: the slag line along the back edge of the Crane Bot's stage: a ragged hot line between dark crust. Drawn on unit boxes, x along.
shader_type spatial;
render_mode cull_back, specular_disabled;
uniform vec3 hot : source_color = vec3(1.0, 0.46, 0.1);
uniform vec3 ember : source_color = vec3(0.75, 0.14, 0.03);
uniform float energy = 3.4;      // as g783's slag under the grates
varying vec3 wpos;
varying float across;
varying float top;

float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; across = VERTEX.z * 2.0; top = NORMAL.y; }
void fragment() {
	float x = wpos.x;
	float bend = (vn(vec2(x * 3.1, 2.0)) - 0.5) * 0.7 + (vn(vec2(x * 17.0, 5.0)) - 0.5) * 0.3;
	float w = 0.12 + 0.5 * vn(vec2(x * 5.3, 9.0)) + (vn(vec2(x * 31.0, across * 2.0)) - 0.5) * 0.3;
	float d = abs(across - bend);
	float px = fwidth(across);
	float live = smoothstep(0.25, 0.6, vn(vec2(x * 1.3, 17.0)));      // some stretches have gone cold
	float pulse = 0.75 + 0.5 * vn(vec2(x * 0.9 + TIME * 0.12, 3.0));
	float g = (1.0 - smoothstep(w * 0.35, w + px, d)) * (0.1 + 0.9 * live);
	float halo = 1.0 - smoothstep(0.0, 1.0, d);
	ALBEDO = vec3(0.035, 0.028, 0.026) * (0.6 + 0.8 * vn(wpos.xz * 23.0));
	ROUGHNESS = 0.95;
	EMISSION = (hot * g * energy + ember * halo * halo * (0.25 + 1.1 * live)) * pulse * step(0.5, top);
}
