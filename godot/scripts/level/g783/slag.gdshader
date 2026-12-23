// g783: slag under the arena's floor grates: a dark crust with glowing seams, `depth` metres below the bars (it slides behind them)
shader_type spatial;
render_mode cull_back, specular_disabled;
uniform vec3 hot : source_color = vec3(1.0, 0.46, 0.1);
uniform vec3 ember : source_color = vec3(0.75, 0.14, 0.03);
uniform float depth = 0.22;
uniform float energy = 3.4;
varying vec3 wpos;

vec2 h22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h22(i).x, h22(i + vec2(1.0, 0.0)).x, f.x), mix(h22(i + vec2(0.0, 1.0)).x, h22(i + vec2(1.0, 1.0)).x, f.x), f.y);
}
// distance to the nearest seam between two lumps
float seam(vec2 p) {
	vec2 i = floor(p); float a = 9.0; float b = 9.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) {
		vec2 c = i + vec2(float(x), float(y)); float d = distance(p, c + 0.15 + 0.7 * h22(c));
		if (d < a) { b = a; a = d; } else if (d < b) b = d;
	}
	return b - a;
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec2 p = wpos.xz + v.xz / max(-v.y, 0.18) * depth;
	p += (vec2(vn(p * 7.0), vn(p * 7.0 + 31.0)) - 0.5) * 0.12;
	float px = length(fwidth(p));
	float s = seam(p * 2.5 + (vec2(vn(p * 1.4 + 9.0), vn(p * 1.4 + 53.0)) - 0.5) * 1.1);
	float live = smoothstep(0.3, 0.7, vn(p * 1.9 + 17.0));      // some seams have gone cold
	float pulse = 0.75 + 0.5 * vn(p * 1.3 + TIME * 0.12);      // heat wandering through it
	float w = 0.05 + 0.09 * vn(p * 2.1 + 5.0);
	float g = (1.0 - smoothstep(w * 0.3, w + px * 3.0, s)) * (0.08 + 0.92 * live);
	float halo = 1.0 - smoothstep(0.0, 0.5, s);
	ALBEDO = vec3(0.035, 0.028, 0.026) * (0.6 + 0.8 * vn(p * 23.0));
	ROUGHNESS = 0.95;
	EMISSION = (hot * g * energy + ember * (halo * halo * (0.25 + 1.1 * live) + 0.05)) * pulse;
}
