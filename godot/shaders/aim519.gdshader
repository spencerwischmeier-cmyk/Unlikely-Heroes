shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
// aim519: an enemy's aim line. A smooth bright core as wide as the old rod, with a soft edge round it, and never thinner
// than about a pixel, so a far line stays a line instead of breaking into crawling dots.
instance uniform vec4 tint : source_color = vec4(1.0, 0.15, 0.1, 0.6);
const float SOFT = 2.6;           // how far the soft edge reaches, in rod radii
varying float thin;
varying flat vec3 axis;
varying float end;               // metres along, from the middle
varying flat float half_len;

void vertex() {
	vec3 mid = (MODELVIEW_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	float r = length(VERTEX.xz) * length(MODEL_MATRIX[0].xyz);
	float px = r * VIEWPORT_SIZE.y * 0.5 * abs(PROJECTION_MATRIX[1][1]) / max(-mid.z, 0.05);      // the rod's radius in pixels
	thin = max(1.0, 0.65 / max(px, 1e-3));
	axis = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	half_len = 0.5 * length(MODEL_MATRIX[1].xyz);
	end = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	VERTEX.xz *= SOFT * thin;
}

void fragment() {
	if (abs(dot(normalize(NORMAL), axis)) > 0.5) discard;         // the end caps
	vec3 v = normalize(VIEW - axis * dot(VIEW, axis));
	float c = clamp(dot(normalize(NORMAL), v), 0.0, 1.0);
	float x = sqrt(1.0 - c * c) * SOFT;                           // how far off the middle, in rod radii
	float aa = max(fwidth(x), 0.08);
	float core = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, x);
	float soft = 1.0 - x / SOFT;
	ALBEDO = tint.rgb;
	ALPHA = tint.a * max(core, 0.3 * soft * soft) / sqrt(thin) * smoothstep(0.0, 0.12, half_len - abs(end));
}
