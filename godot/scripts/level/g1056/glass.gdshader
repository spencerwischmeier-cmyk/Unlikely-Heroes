// g1056: a wreck's windows: old glass under dust, two wiped arcs front and back, a crack. Object space, front to -z (junk556's car glass)
shader_type spatial;
render_mode cull_back;
varying vec3 p;
varying vec3 n;
float h21(vec2 q) { vec3 v = fract(vec3(q.xyx) * 0.1031); v += dot(v, v.yzx + 33.33); return fract((v.x + v.y) * v.z); }
float vn(vec2 q) {
	vec2 i = floor(q); vec2 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() {
	bool side = abs(n.x) > 0.7;
	vec2 q = side ? vec2(p.z * 1.1 + 7.0, p.y) : vec2(p.x + (n.z > 0.0 ? 3.0 : 0.0), p.y);
	float px = length(fwidth(q));
	float blot = vn(q * 6.0) * 0.6 + vn(q * 17.0 + 3.0) * 0.4;
	float dust = 0.38 + 0.5 * blot + 0.35 * (1.0 - smoothstep(-0.24, 0.0, p.y));
	dust += (vn(vec2(q.x * 34.0, q.y * 3.0)) - 0.5) * 0.3 * smoothstep(-0.1, 0.25, p.y);      // rain runs
	float wiped = 0.0;
	if (!side) for (int k = -1; k <= 1; k += 2) {      // where someone last wiped it
		vec2 o = vec2(p.x - float(k) * 0.33 + 0.08, p.y + 0.27); float r = length(o);
		wiped = max(wiped, smoothstep(0.09, 0.11, r) * (1.0 - smoothstep(0.37, 0.39, r + 0.02 * vn(q * 30.0))));
	}
	dust = clamp(dust * mix(1.0, 0.22 + 0.25 * vn(vec2(length(p.xy) * 60.0, 2.0)), wiped), 0.0, 1.0);
	// a star where something hit it
	vec2 s = side ? q - vec2(7.6, 0.05) : p.xy - vec2(0.3 * sign(n.z), 0.07); float sr = length(s); float sa = atan(s.y, s.x);
	float ray = abs(fract(sa / TAU * 9.0 + 0.55 * vn(vec2(sr * 22.0, floor(sa / TAU * 9.0)))) - 0.5) * sr * 0.7;
	float len = 0.12 + 0.25 * h21(vec2(floor(sa / TAU * 9.0 + 0.5), 4.0));
	float crack = (1.0 - smoothstep(0.0004, 0.0012 + px * 0.7, ray)) * (1.0 - smoothstep(len * 0.7, len, sr)) * smoothstep(0.0, 0.01, sr);
	crack = max(crack, 1.0 - smoothstep(0.007, 0.01 + px, sr));
	vec3 pane = vec3(0.035, 0.05, 0.055);
	vec3 film = vec3(0.36, 0.29, 0.21) * (0.85 + 0.25 * vn(q * 24.0));
	ALBEDO = mix(mix(pane, film, dust * 0.8), vec3(0.62, 0.66, 0.66), crack * 0.55);
	ROUGHNESS = mix(0.18, 0.9, max(dust, crack));
	SPECULAR = 0.5;
}
