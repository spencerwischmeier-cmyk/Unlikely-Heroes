shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// g649: the hot mouth of Dodger's jet nozzles, seen from below and behind the flame
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float r = length(p.xz) / 0.052;
	float vane = 0.75 + 0.25 * smoothstep(-0.2, 0.2, sin(atan(p.x, p.z) * 8.0));
	vec3 hot = mix(vec3(0.5, 0.92, 1.0), vec3(0.02, 0.2, 0.6), smoothstep(0.0, 0.9, r)) * mix(1.0, vane, smoothstep(0.3, 0.6, r));
	ALBEDO = mix(vec3(0.01, 0.012, 0.015), hot, 0.8 * (1.0 - smoothstep(0.86, 1.0, r)));
}
