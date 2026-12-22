// g636: the clipped hedges' small leaves, the beds' stems and ground cover and the grass along the lawns' edges
// (scripts/level/g636/g636.gd). Real leaves, not cut-out cards: no alpha, so nothing to shimmer.
//   COLOR  the leaf's shade in the mesh times the plant's colour (MultiMesh)
//   UV.x   how far the leaf moves in the wind (0 = held), UV.y a number per leaf
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 sun_tint : source_color = vec3(1.0, 0.86, 0.45);
uniform float translucency = 0.25;
varying vec3 nrm;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = w.x * 0.45 + w.z * 0.37;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + ph * 0.6);
	VERTEX += NORMAL * sin(TIME * 3.7 + UV.y * 40.0 + ph) * 0.012 * UV.x * gust;
	nrm = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	c = max(mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 1.2), vec3(0.0));
	c = mix(c, c * vec3(1.14, 1.06, 0.7), fract(UV.y * 13.7) * 0.35);
	NORMAL = normalize(nrm);      // the same from both sides
	ALBEDO = c;
	ROUGHNESS = 0.58;
	SPECULAR = 0.35;
	BACKLIGHT = c * sun_tint * translucency;
}
