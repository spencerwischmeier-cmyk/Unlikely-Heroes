// g1060: molten metal lying in a trough, mould or ladle: orange heat with rafts of dark crust that drift slowly. Pattern in the piece's own metres.
shader_type spatial;
render_mode cull_back, specular_disabled;
uniform vec3 hot : source_color = vec3(1.0, 0.6, 0.13);
uniform vec3 deep : source_color = vec3(1.0, 0.33, 0.035);
uniform vec2 flow = vec2(0.05, 0.02);      // metres a second
uniform float energy = 1.8;
varying vec2 lp;
varying float up;

vec2 h22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h22(i).x, h22(i + vec2(1.0, 0.0)).x, f.x), mix(h22(i + vec2(0.0, 1.0)).x, h22(i + vec2(1.0, 1.0)).x, f.x), f.y);
}
void vertex() { lp = VERTEX.xz; up = NORMAL.y; }
void fragment() {
	vec2 p = lp + flow * TIME;
	vec2 bend = vec2(vn(p * 2.4 + 3.0), vn(p * 2.4 + 41.0)) - 0.5;
	float big = vn(p * 2.3 + bend * 1.4);
	float fine = vn(p * 8.0 + bend * 3.0 + 17.0);
	float px = length(fwidth(p));
	float n = big * 0.72 + mix(fine, 0.5, clamp(px * 3.0, 0.0, 1.0)) * 0.28;
	float raft = smoothstep(0.53, 0.56 + px * 2.0, n) * step(0.5, up);      // crust floats on the top only
	float heat = smoothstep(0.3, 0.54, n);                                     // brightest away from the crust
	vec3 e = mix(hot, deep, heat) * mix(1.0, 0.75, heat);
	ALBEDO = vec3(0.05, 0.035, 0.03);
	ROUGHNESS = 0.9;
	EMISSION = mix(e, deep * 0.03, raft * 0.96) * energy;
}
