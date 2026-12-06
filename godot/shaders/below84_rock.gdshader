// below84: drifting rocks / tiny islands in the middle distance. Lit with per-instance colour (use_colors) and a
// slow bob keyed on INSTANCE_CUSTOM.x (one phase per rock so its parts move together). No instance uniforms.
shader_type spatial;
render_mode cull_back;
uniform float amp = 0.9;
varying vec3 col;
void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float sy = max(0.001, length(MODEL_MATRIX[1].xyz));
	VERTEX.y += sin(TIME * (0.35 + 0.1 * fract(ph * 7.0)) + ph * 40.0) * amp / sy;
	col = COLOR.rgb;
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
