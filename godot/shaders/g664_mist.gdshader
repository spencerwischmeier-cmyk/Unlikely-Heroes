// g664: a soft bank of cloud round the foot of a pier, pole or trunk, or round a rock where it meets a cloud layer. An
// ellipsoid with a true thickness (worked out, not marched): what stands in it sinks away the deeper it goes, with no
// outline against the solid and no card edge. Drawn from its box's inside, so it also holds up with the lens in it.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform vec3 lit : source_color = vec3(1.0, 0.93, 0.84);
uniform vec3 shade : source_color = vec3(0.60, 0.67, 0.86);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying flat vec3 mid;
varying flat vec3 rad;
varying flat float thick;      // INSTANCE_CUSTOM.x: how dense this bank is
varying vec3 wpos;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.103, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float billow(vec3 p) { return n3(p) * 0.55 + n3(p * 2.1 + 7.0) * 0.3 + n3(p * 4.3 + 3.0) * 0.15; }
// the density (h2 - s2)^2 summed from the ray's middle to s
float upto(float s, float h2) { return s * (h2 * h2 - s * s * (h2 * 2.0 / 3.0 - s * s * 0.2)); }
void vertex() {
	thick = INSTANCE_CUSTOM.x;
	mid = MODEL_MATRIX[3].xyz;
	rad = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// in units of the bank's own radii it is a ball
	vec3 o = (CAMERA_POSITION_WORLD - mid) / rad;
	vec3 e = wpos - CAMERA_POSITION_WORLD;
	float len = length(e); vec3 ray = e / len;
	vec3 d = ray / rad; float dl = length(d); d /= dl;
	float at = -dot(o, d);
	float h2 = 1.0 - dot(o, o) + at * at;
	if (h2 <= 0.0 || at + sqrt(h2) <= 0.0) discard;
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = OUTPUT_IS_SRGB ? vec3(SCREEN_UV, raw) * 2.0 - 1.0 : vec3(SCREEN_UV * 2.0 - 1.0, raw);
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float far = length(v.xyz / v.w) * dl;          // how far the ray runs before it meets something solid
	float h = sqrt(h2);
	float a = max(at - h, 0.0);
	if (far <= a) discard;
	// lumps: read a third of the way in and in the middle, so they shift against each other as the view moves
	vec3 drift = vec3(0.05, -0.02, 0.04) * TIME;
	float size = 1.6 / min(rad.x, 9.0);
	vec3 q0 = mid + (o + d * (at - h * 0.6)) * rad; vec3 q1 = mid + (o + d * at) * rad;
	float n = billow(q0 * size + drift) * 0.6 + billow(q1 * size - drift + 11.0) * 0.4;
	// how near its end is the solid behind here (1 = at the foot or below): cloud is thickest there, with no hollows
	vec3 hit = o + d * far;
	// (that height wanders by a few metres, or a wide stone pier is cut off along a level line)
	hit.y += (n3((mid + hit * rad) * 0.42) - 0.5) * 0.36 + (n3((mid + hit * rad) * 1.1 + 5.0) - 0.5) * 0.14;
	float low = smoothstep(0.42, 0.02, hit.y) * smoothstep(1.0, 0.7, length(hit));
	h2 -= smoothstep(0.72, 0.3, n) * mix(0.5, 0.12, low);      // the hollows eat into the edge
	if (h2 <= 0.0) discard;
	h = sqrt(h2);
	float s0 = clamp(-at, -h, h); float s1 = clamp(far - at, -h, h);
	float sum = max(upto(s1, h2) - upto(s0, h2), 0.0);
	vec3 up = o + d * (at - h);                    // where the ray enters: its upper side is lit
	ALBEDO = mix(shade, lit, clamp(0.5 + 0.35 * up.y + (n - 0.5) * 1.3, 0.0, 1.0));
	ALPHA = (1.0 - exp(-sum * thick * (1.0 + 14.0 * low))) * 0.96;
}
