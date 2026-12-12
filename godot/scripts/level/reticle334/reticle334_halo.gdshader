// reticle334: a soft ink halo around every reticle stroke (the crosshair's own outline, grown a little).
// Runs on the CanvasGroup the crosshair Control is wrapped in; the group's buffer is premultiplied.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float radius = 1.75;        // in real screen pixels
uniform vec4 ink : source_color = vec4(0.02, 0.035, 0.08, 0.9);

void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	float m = 0.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5235988;
		vec2 d = vec2(cos(a), sin(a)) * SCREEN_PIXEL_SIZE;
		m = max(m, textureLod(screen_texture, SCREEN_UV + d * radius * 0.5, 0.0).a);
		m = max(m, textureLod(screen_texture, SCREEN_UV + d * radius, 0.0).a * 0.9);
		m = max(m, textureLod(screen_texture, SCREEN_UV + d * radius * 1.7, 0.0).a * 0.45);
	}
	float sa = ink.a * m * (1.0 - c.a);
	float oa = c.a + sa;
	vec3 rgb = c.rgb + ink.rgb * sa;
	COLOR = vec4(rgb / max(oa, 1e-4), oa);
}
