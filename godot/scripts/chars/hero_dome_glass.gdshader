shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// The dome-suit hero's helmet glass (scripts/chars/hero_dome_fx.gd).
uniform vec3 tint : source_color = vec3(0.72, 0.9, 1.0);
uniform float face_alpha = 0.07;
uniform float rim_alpha = 0.75;
uniform float near_a = 1.0;   // cam462: fades the glass out with the lens right at the dome (PC; 1 = as before)
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	ALBEDO = tint * 0.35;
	METALLIC = 0.0;
	ROUGHNESS = 0.03;
	SPECULAR = 1.0;
	EMISSION = tint * f * 0.35;
	ALPHA = clamp(mix(face_alpha, rim_alpha, f), 0.0, 1.0) * near_a;
}
