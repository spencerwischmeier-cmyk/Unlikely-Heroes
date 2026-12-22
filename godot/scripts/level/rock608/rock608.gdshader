// rock608: sandstone in beds, worked out in the world, so neighbouring lumps read as one cliff. Beds of uneven height with
// their own shade and thin layers inside, joints worn back between them, upright cracks that stop at a joint, grain up close,
// dark streaks where water runs down, pale dust on the ledges. hi and lo are the stone's two colours.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 hi : source_color = vec3(0.93, 0.7, 0.5);
uniform vec3 lo : source_color = vec3(0.62, 0.4, 0.3);

varying vec3 wp;
varying vec3 wn;

float h1(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h1(i), h1(i + vec3(1,0,0)), f.x), mix(h1(i + vec3(0,1,0)), h1(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h1(i + vec3(0,0,1)), h1(i + vec3(1,0,1)), f.x), mix(h1(i + vec3(0,1,1)), h1(i + vec3(1,1,1)), f.x), f.y), f.z);
}
// the bed a point lies in: x its number, y how far it is from the nearest joint (0 = in it, 1 = middle), z height in the beds
vec3 bed(vec3 p) {
	float y = p.y * 1.9 + (noise(p * vec3(0.35, 0.2, 0.35)) - 0.5) * 1.5 + (noise(p * vec3(1.6, 0.9, 1.6) + 4.0) - 0.5) * 0.3;
	y += 0.2 * sin(y * 2.1) + 0.07 * sin(y * 4.7 + 1.0);      // uneven beds (kept small enough never to fold back)
	float f = fract(y);
	return vec3(floor(y), min(f, 1.0 - f) * 2.0, y);
}
float crack(vec3 p, float id, float px) {
	vec3 q = p * vec3(1.0, 0.35, 1.0) + id * 7.3;
	float v = abs(noise(q * 1.5) + (noise(p * 6.0) - 0.5) * 0.1 + (noise(p * 21.0) - 0.5) * 0.035 - 0.5);
	return (1.0 - smoothstep(0.001, 0.011 + px * 1.5, v)) * smoothstep(0.42, 0.62, noise(q * 0.8 + 30.0));
}
// how far the stone stands out, in metres
float relief(vec3 p, float px, float near) {
	vec3 b = bed(p);
	float h = -0.045 * (1.0 - smoothstep(0.0, 0.16, b.y)) + 0.03 * h1(vec3(b.x, 3.0, 8.0));
	h += 0.014 * noise(vec3(p.x * 1.3, b.z * 7.0, p.z * 1.3)) + 0.016 * noise(p * 5.0);
	h -= 0.02 * crack(p, b.x, px);
	if (near > 0.0) h += near * (0.0045 * noise(p * 26.0) + 0.0009 * noise(p * 95.0));
	return h;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 dx = dFdx(wp); vec3 dy = dFdy(wp); float px = max(length(dx), length(dy));
	float near = 1.0 - smoothstep(0.008, 0.03, px); float mid = 1.0 - smoothstep(0.03, 0.14, px);
	vec3 b = bed(wp); float tone = h1(vec3(b.x, 1.0, 5.0));
	float layers = mix(0.5, noise(vec3(wp.x * 1.3, b.z * 7.0, wp.z * 1.3)), mid);
	float broad = noise(wp * 0.7 + 11.0) * 0.6 + noise(wp * 2.3) * 0.4;
	float grain = near > 0.0 ? mix(0.5, noise(wp * 26.0) * 0.5 + noise(wp * 95.0) * 0.5, near) : 0.5;
	vec3 n = normalize(wn);
	vec3 col = mix(lo, hi, clamp(0.12 + 0.5 * tone + 0.45 * (layers - 0.5) + 0.65 * (broad - 0.35), 0.0, 1.0));
	col *= 0.74 + 0.52 * grain;
	float joint = 1.0 - smoothstep(0.0, 0.13 + px * 2.0, b.y);
	col *= 1.0 - 0.38 * joint * mix(0.4, 1.0, mid);
	if (mid > 0.0) col *= 1.0 - 0.6 * crack(wp, b.x, px) * mid;
	float wall = 1.0 - smoothstep(0.25, 0.6, abs(n.y));
	col = mix(col, lo * 0.72, 0.4 * wall * smoothstep(0.52, 0.75, noise(wp * vec3(2.2, 0.22, 2.2) + 50.0)));      // run-off
	col = mix(col, hi * 1.04, 0.5 * smoothstep(0.45, 0.85, n.y) * (0.5 + 0.5 * grain));      // dust
	ALBEDO = col; ROUGHNESS = 0.94; SPECULAR = 0.25;
	if (mid > 0.0) {
		float k = relief(wp, px, near); float kx = relief(wp + dx, px, near) - k; float ky = relief(wp + dy, px, near) - k;
		vec3 vx = dFdx(VERTEX); vec3 vy = dFdy(VERTEX); vec3 r1 = cross(vy, NORMAL); vec3 r2 = cross(NORMAL, vx); float det = dot(vx, r1);
		vec3 g = sign(det) * (kx * r1 + ky * r2) / max(abs(det), 1e-9);
		NORMAL = normalize(NORMAL - clamp(g, vec3(-1.0), vec3(1.0)) * mid);
	}
}
