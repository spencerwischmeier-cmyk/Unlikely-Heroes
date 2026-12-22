shader_type spatial;
render_mode blend_mix, cull_back, shadows_disabled, depth_draw_never, specular_schlick_ggx;
// face538: the glass over Gizmart's face. Mostly clear: faint scan lines and a darker rim under it, and a real reflection.
uniform vec2 size = vec2(0.9, 0.5);
varying vec2 at;

void vertex() { at = VERTEX.xy; }

void fragment() {
	float row = at.y * 90.0;
	float seen = 1.0 - smoothstep(0.35, 0.9, fwidth(row));                       // far off the lines would shimmer: gone by then
	float line = smoothstep(0.55, 0.95, abs(fract(row) * 2.0 - 1.0)) * 0.34 * seen;
	vec2 e = abs(at) / (size * 0.5);
	float rim = smoothstep(0.75, 1.02, max(e.x, e.y)) * 0.55;
	ALBEDO = vec3(0.01, 0.03, 0.03);
	ROUGHNESS = 0.08; METALLIC = 0.0; SPECULAR = 0.6;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALPHA = clamp(max(line, rim) + 0.08 + edge * 0.4, 0.0, 0.9);
}
