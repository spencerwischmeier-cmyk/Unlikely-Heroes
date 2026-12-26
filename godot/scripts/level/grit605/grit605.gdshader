// grit605: broken concrete, drawn in the lump's own space. Gravel shows where it broke, between patches of smooth cast
// face with pits; hairline cracks, pale dust on top, grime towards the floor. `base` is the model's own colour.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base : source_color = vec3(0.6);
uniform vec3 stone_a : source_color = vec3(0.42, 0.39, 0.37);
uniform vec3 stone_b : source_color = vec3(0.68, 0.6, 0.5);

uniform float form = 0.0;      // g1164: 1 = the lumps stand out from each other and the floor in the shade

varying vec3 lp;
varying vec3 up_;

float h1(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
vec3 h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h1(i), h1(i + vec3(1,0,0)), f.x), mix(h1(i + vec3(0,1,0)), h1(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h1(i + vec3(0,0,1)), h1(i + vec3(1,0,1)), f.x), mix(h1(i + vec3(0,1,1)), h1(i + vec3(1,1,1)), f.x), f.y), f.z);
}
// nearest stone: x how deep inside it (over 0 = in it), y its roundness there, z its id. Stones are balls of many sizes, a bit bent
vec3 stones(vec3 p) {
	vec3 c = floor(p); vec3 r = vec3(-9.0, 0.0, 0.0);
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = c + vec3(float(x), float(y), float(z)); vec3 o = h3(g); float size = 0.2 + 0.34 * fract(o.y * 17.0); vec3 q = (p - g - o) * (0.75 + 0.5 * h3(g + 9.0)); float d = size - length(q);
		if (d > r.x) r = vec3(d, sqrt(max(0.0, 1.0 - dot(q, q) / (size * size))), o.x);
	}
	return r;
}

void vertex() {
	lp = VERTEX;
	up_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float px = length(fwidth(lp));
	float broad = noise(lp * 5.0 + 7.0) * 0.65 + noise(lp * 13.0) * 0.35;
	float broke = smoothstep(0.42 - 0.1 * form, 0.52 + 0.1 * form, broad + (noise(lp * 48.0) - 0.5) * 0.12);
	vec3 s = stones(lp * 34.0 + (vec3(noise(lp * 60.0), noise(lp * 60.0 + 9.0), noise(lp * 60.0 + 18.0)) - 0.5) * 0.7);
	float near = 1.0 - smoothstep(0.006, 0.02, px);      // stones are 1 to 3 cm
	float stone = smoothstep(0.0, 0.05, s.x) * broke;
	float round_ = max(s.y, 0.0) * step(0.0, s.x) * broke;
	float sand = noise(lp * 210.0) * (1.0 - smoothstep(0.002, 0.006, px)) + 0.5 * smoothstep(0.002, 0.006, px);
	float pits = smoothstep(0.24, 0.32, stones(lp * 24.0 + 3.0).x) * (1.0 - broke) * near;
	float vein = abs(noise(lp * 4.0 + 20.0) + (noise(lp * 22.0) - 0.5) * 0.16 - 0.5);
	float crack = (1.0 - smoothstep(0.0, 0.006 + px, vein)) * near * smoothstep(0.45, 0.6, noise(lp * 3.0 + 40.0));
	vec3 col = base * mix(1.04, mix(0.8, 0.92, form), broke) * (0.86 + 0.28 * sand) * (0.9 + 0.2 * broad);
	col = mix(col, mix(stone_a, stone_b, fract(s.z * 7.3)) * (0.9 + 0.2 * sand), stone * mix(0.35, 0.85, near));
	col *= 1.0 - 0.22 * broke * near * (1.0 - stone) - 0.45 * pits - 0.5 * crack;
	float top = smoothstep(0.55, 0.95, normalize(up_).y);
	col = mix(col, base * 1.08, top * 0.35 * noise(lp * 9.0 + 4.0));
	col *= mix(0.72, 1.0, smoothstep(-0.12, 0.22, lp.y + (broad - 0.5) * 0.2));
	float up1164 = normalize(up_).y;      // sky light alone hardly tells a top from a side
	col *= mix(1.0, mix(0.5, 1.18, smoothstep(-0.35, 0.85, up1164)) * mix(0.62, 1.0, smoothstep(0.0, 0.4, lp.y)), form);
	ALBEDO = col;
	ROUGHNESS = 0.93 - 0.2 * stone; SPECULAR = 0.3;
	// relief in metres, turned into a bend of the normal
	float h = (broke * -0.006 + round_ * 0.004 + (sand - 0.5) * 0.0012 - pits * 0.004 - crack * 0.003) * near;
	vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX); vec3 r1 = cross(dy, NORMAL); vec3 r2 = cross(NORMAL, dx); float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - clamp(g / max(abs(det), 1e-9), vec3(-1.2), vec3(1.2)) * max(abs(det), 1e-9));
}
