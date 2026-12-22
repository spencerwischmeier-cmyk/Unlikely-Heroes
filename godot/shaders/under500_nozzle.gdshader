shader_type spatial;
// under500: the lit throat of an island engine: bright middle, dark vanes, falls off to the rim. Never brighter than
// the flat disc it replaces (glow_cyan: 4 x the colour).
render_mode cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.25, 0.94, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;      // the quad's corners would stick out past the round lip
	float a = atan(p.y, p.x);
	float vane = smoothstep(0.03, 0.1, abs(fract(a / TAU * 9.0 + r * 0.35) - 0.5) * r);
	float hub = 1.0 - smoothstep(0.2, 0.24, r);
	float body = mix(1.0, 0.18, smoothstep(0.25, 1.0, r)) * mix(0.35, 1.0, vane);
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.6;
	EMISSION = tint * 4.0 * mix(body, 0.55, hub);
}
