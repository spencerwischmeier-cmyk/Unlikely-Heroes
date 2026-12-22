shader_type spatial;
render_mode unshaded, shadows_disabled;
// way521: the gold objective marker. Its faces catch a light from up and to the left of the view, so it reads as a cut
// stone (and the floor ring as a round rail), with a thin bright line along each edge of the stone.
uniform vec3 col : source_color = vec3(1.0, 0.82, 0.3);
uniform float edges = 1.0;        // 1 = the stone (COLOR holds how near each corner is), 0 = the ring

void fragment() {
	vec3 n = normalize(NORMAL);
	float lit = dot(n, normalize(vec3(-0.45, 0.7, 0.55)));
	vec3 c = col * mix(vec3(0.62, 0.5, 0.42), vec3(1.0), smoothstep(-0.55, 0.55, lit));
	c = mix(c, vec3(1.0, 0.95, 0.72), smoothstep(0.6, 1.0, lit) * 0.4);
	vec3 w = COLOR.rgb;
	float near = min(w.r, min(w.g, w.b));
	float px = max(fwidth(near), 1e-4);
	float line = (1.0 - smoothstep(0.02, 0.02 + px * 1.5, near)) * clamp(0.035 / px, 0.0, 1.0);
	ALBEDO = mix(c, vec3(1.0, 0.96, 0.78), line * edges * 0.85);
}
