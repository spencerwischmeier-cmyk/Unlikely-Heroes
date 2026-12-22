shader_type spatial;
render_mode unshaded, shadows_disabled;
// cele533: scrap glowing in one colour that still shows its shape: brighter where it faces up and the lens, white-hot on
// its turning edges.
uniform vec3 col : source_color = vec3(1.0);

void fragment() {
	vec3 n = normalize(NORMAL);
	float up = 0.5 + 0.5 * dot(n, normalize((VIEW_MATRIX * vec4(0.3, 1.0, 0.2, 0.0)).xyz));
	float rim = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = col * mix(0.3, 1.15, up * up) + mix(col, vec3(1.0), 0.5) * rim * 0.8;
}
