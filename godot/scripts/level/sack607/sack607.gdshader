// sack607: woven sackcloth. UV: x metres from the middle of the sack, y once round it (0 on top). The weave shows up close and
// melts into streaks of thicker thread further off; a double line of stitches at each end, dust on top, damp dirt below.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base : source_color = vec3(0.8, 0.7, 0.5);
uniform vec3 thread : source_color = vec3(0.36, 0.24, 0.15);

const float ROUND = 0.78;      // metres round a full sack
const float PITCH = 0.0062;    // metres from thread to thread
const float HEM = 0.262;

varying vec3 lp;
varying vec3 up_;

float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
// height of the cloth, 0 to 1: threads going over and under each other
float weave(vec2 p) {
	vec2 q = p / PITCH + (vec2(noise(p.yx * vec2(9.0, 60.0)), noise(p * vec2(9.0, 60.0) + 7.0)) - 0.5) * 1.2;
	vec2 s = abs(sin(q * PI)); float over = mod(floor(q.x) + floor(q.y), 2.0);
	return mix(s.x * (0.55 + 0.45 * s.y), s.y * (0.55 + 0.45 * s.x), over);
}
// the sewing: x the thread, y the pull of the cloth round it
vec2 sewn(vec2 p) {
	float d = abs(abs(abs(p.x) - HEM) - 0.0045); float dash = smoothstep(0.2, 0.3, abs(fract(p.y / 0.021) - 0.5));
	return vec2((1.0 - smoothstep(0.0013, 0.0024, d)) * dash, 1.0 - smoothstep(0.0, 0.012, abs(abs(p.x) - HEM)));
}
float relief(vec2 p, float near) { vec2 s = sewn(p); return weave(p) * 0.0011 * near + s.x * 0.0016 - s.y * 0.0035; }

void vertex() {
	lp = VERTEX;
	up_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = vec2(UV.x, UV.y * ROUND); vec2 px_ = dFdx(p); vec2 py_ = dFdy(p);
	float px = max(length(px_), length(py_));
	float near = 1.0 - smoothstep(0.0016, 0.0042, px);
	vec2 id = floor(lp.xy * vec2(1.7, 5.0));      // sacks differ a little
	float w = mix(0.62, weave(p), near);
	vec2 q = p + id * 3.1;
	float slub = noise(q * vec2(14.0, 230.0)) + noise(q.yx * vec2(14.0, 230.0) + 5.0) - 1.0;      // thick threads, both ways
	slub *= 1.0 - smoothstep(0.004, 0.012, px);
	float broad = noise(q * 9.0) * 0.6 + noise(q * 27.0) * 0.4;
	vec2 s = sewn(p); s.x *= 1.0 - smoothstep(0.003, 0.009, px);
	vec3 col = base * (0.72 + 0.4 * w) * (1.0 + 0.3 * slub) * (0.86 + 0.24 * broad);
	col *= 1.0 - 0.3 * s.y;
	col = mix(col, base * 0.62, 0.35 * smoothstep(HEM + 0.006, HEM + 0.026, abs(p.x)));      // the raw edge
	col = mix(col, thread, s.x * 0.85);
	float top = smoothstep(0.6, 0.95, normalize(up_).y);
	col = mix(col, base * 1.04, 0.25 * top * noise(q * 6.0 + 3.0));
	float low = 1.0 - smoothstep(-0.02, 0.1, lp.y + (broad - 0.5) * 0.1);
	col *= mix(vec3(1.0), vec3(0.62, 0.55, 0.5), low * 0.8);
	ALBEDO = col; ROUGHNESS = 0.96; SPECULAR = 0.15;
	float k = relief(p, near); float kx = relief(p + px_, near) - k; float ky = relief(p + py_, near) - k;
	vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX); vec3 r1 = cross(dy, NORMAL); vec3 r2 = cross(NORMAL, dx); float det = dot(dx, r1);
	vec3 g = sign(det) * (kx * r1 + ky * r2) / max(abs(det), 1e-9);
	NORMAL = normalize(NORMAL - clamp(g, vec3(-0.9), vec3(0.9)));
}
