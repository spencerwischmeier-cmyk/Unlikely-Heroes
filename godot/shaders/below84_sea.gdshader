// below84: the cloud sea far below the islands. Unshaded billows lit from the sun's side (two noise taps),
// slow drift, fading into the live fog colour with distance and to nothing at the far edge (the sky49 skyline
// rings show behind it). `lite` = fewer octaves for the phone tier.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec3 lit : source_color = vec3(1.0, 0.93, 0.84);
uniform vec3 shade : source_color = vec3(0.52, 0.6, 0.84);
uniform vec3 haze : source_color = vec3(0.7, 0.78, 0.9);
uniform float scale = 0.0085;
uniform vec2 wind = vec2(0.012, 0.005);
uniform vec2 sun_dir = vec2(0.6, 0.8);
uniform float lite = 0.0;
uniform float far_fade = 2900.0;
uniform float far_end = 100000.0;     // g661: where the camera's own far plane cuts it, while g661.gd holds that plane farther out
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	int n = lite > 0.5 ? 3 : 5;
	for (int i = 0; i < n; i++) { v += a * noise(p); p = p * 2.03 + 3.1; a *= 0.5; }
	return v;
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz * scale + TIME * wind;
	float n = fbm(p);
	float ns = fbm(p + sun_dir * 0.35);
	float rel = clamp(0.55 + (n - ns) * 9.0, 0.0, 1.0);     // sun-facing slopes of a billow are bright
	float body = smoothstep(0.3, 0.62, n);
	vec3 c = mix(shade, lit, rel * (0.25 + 0.75 * body));
	float d = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	float dh = d / max(1.0, abs(CAMERA_POSITION_WORLD.y - wpos.y));  // flat angle = near the horizon
	c = mix(c, haze, smoothstep(180.0, 1500.0, d) * 0.8);
	ALBEDO = c;
	ALPHA = (1.0 - smoothstep(far_fade * 0.55, far_fade, d)) * (0.9 + 0.1 * body) * step(-VERTEX.z, far_end);
}
