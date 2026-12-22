shader_type spatial;
// under500: soft cloud round the foot of a pier, tower or trunk that would else end in a flat cut in mid-air.
// Camera-facing quads (one multimesh); fades where it meets solids and close to the lens. Colours of the cloud sea.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec3 lit : source_color = vec3(1.0, 0.93, 0.84);
uniform vec3 shade : source_color = vec3(0.60, 0.67, 0.86);
uniform sampler2D puff : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying float vdist;
varying float seed;
void vertex() {
	seed = INSTANCE_CUSTOM.x;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 c = MODEL_MATRIX[3].xyz + vec3(sin(TIME * 0.11 + seed * 40.0), 0.25 * sin(TIME * 0.17 + seed * 23.0), cos(TIME * 0.09 + seed * 31.0)) * sc * 0.06;
	vec3 right = INV_VIEW_MATRIX[0].xyz; vec3 up = INV_VIEW_MATRIX[1].xyz;
	float a = seed * TAU; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	vec3 w = c + (right * q.x + up * q.y * 0.72) * sc;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	vdist = -VERTEX.z;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float m = texture(puff, UV).r;
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = OUTPUT_IS_SRGB ? vec3(SCREEN_UV, raw) * 2.0 - 1.0 : vec3(SCREEN_UV * 2.0 - 1.0, raw);
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float gap = (-v.z / v.w) - vdist;
	ALBEDO = mix(shade, lit, 0.35 + 0.65 * m);
	ALPHA = smoothstep(0.02, 0.75, m) * clamp(gap / 1.6, 0.0, 1.0) * smoothstep(4.0, 14.0, vdist) * 0.95;
}
