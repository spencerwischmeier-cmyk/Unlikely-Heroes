// i659: mat500's leaf and blossom balls (leaf603, leaf611) and grass blades with react495's push in them, so they give way to Vesk.
// Put on the StandardMaterial3D they already use (scripts/level/i659/i659.gd): the uniforms carry that material's own names, so its
// colour, roughness, rim and backlight stay as they are, and this file has to light a leaf exactly as it did.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.75;
uniform float specular = 0.5;
uniform float metallic = 0.0;
uniform float rim = 0.0;
uniform float rim_tint = 0.0;
uniform vec4 backlight : source_color = vec4(0.0);
//R495
void vertex() {
	if (!OUTPUT_IS_SRGB) COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (distance(w, r495_b.xyz) < 3.0 || r495_p0.w + r495_p1.w + r495_p2.w + r495_p3.w > 0.0) {
		float loose = 0.25 + 0.75 * clamp(VERTEX.y + 0.5, 0.0, 1.0);      // a ball leans over from its foot
		VERTEX += inverse(mat3(MODEL_MATRIX)) * (r495_at(w) * loose);
	}
}
void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	METALLIC = metallic;
	SPECULAR = specular;
	ROUGHNESS = roughness;
	//RIM
	//BACK
}
