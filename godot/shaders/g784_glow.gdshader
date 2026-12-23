shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// g784: the glowing parts of Vesk's guns. Full brightness where the surface faces the viewer, deeper and dimmer toward
// the edges, so coils, bombs and petals keep a round shape instead of one flat bright patch.
uniform vec3 tint : source_color = vec3(1.0);
uniform float energy = 3.0;

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.6;
	EMISSION = mix(tint * tint * 0.16, tint * 0.8, pow(face, 1.7)) * energy;
}
