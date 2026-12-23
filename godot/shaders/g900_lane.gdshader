shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, shadows_disabled, depth_draw_never;
// g900: a floor stripe of the Crane Bot's rivet fan (boss449), on a 1 x 1 plane scaled to its width and length.
uniform vec4 tint : source_color = vec4(1.0);
uniform float soft = 0.5;      // 0 = even across, 1 = fades from the middle line out
varying float len;

void vertex() { len = length(MODEL_MATRIX[2].xyz); }

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;                 // 0 middle, 1 side
	float ends = min(UV.y, 1.0 - UV.y) * len;             // metres from the nearer end
	float px = max(fwidth(across), 1e-4);
	float mid = 1.0 - smoothstep(0.15, 0.75, across);     // the hot line
	float body = mix(1.0, mix(0.62, 1.25, mid), soft);
	ALBEDO = tint.rgb * mix(1.0, 1.0 + 0.7 * mid, soft);
	ALPHA = clamp(tint.a * body, 0.0, 1.0) * smoothstep(0.0, 0.7, ends) * (1.0 - smoothstep(1.0 - max(0.12, px * 1.5), 1.0, across));
}
