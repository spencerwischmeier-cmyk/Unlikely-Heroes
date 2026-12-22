shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, shadows_disabled, depth_draw_never;
// tell508: a danger circle on the floor. Every edge is worked out per pixel, so it stays round and smooth up close and
// never thins to a sparkle far away. The band marks the reach; the fill grows out to meet it as the hit comes.
uniform vec3 tint : source_color = vec3(1.0, 0.2, 0.12);
uniform float radius = 3.0;    // metres; the plane is a little larger
uniform float grow = 0.0;      // 0..1, the fill's front
uniform float fill = 0.28;     // the fill's opacity
varying vec2 at;

void vertex() { at = VERTEX.xz; }

void fragment() {
	float d = length(at);
	float px = max(fwidth(d), 1e-4);
	float w = max(0.12, px * 1.5);                                        // the band, never under a pixel and a half
	float band = smoothstep(radius - w - px, radius - w + px, d) * (1.0 - smoothstep(radius - px, radius + px, d));
	float g = grow * radius;
	float in_g = 1.0 - smoothstep(g - px, g + px, d);
	float depth = 0.76 + 0.24 * smoothstep(0.0, max(g, 0.01), d);         // lighter in the middle, so the floor and whoever stands there read
	float front = in_g * smoothstep(g - max(0.3, px * 3.0), g, d);        // the moving front
	float a = (1.0 - (1.0 - fill) * (1.0 - fill)) * depth * in_g + front * 0.2;   // the old disc showed both its faces, so its film counted twice
	ALBEDO = tint;
	ALPHA = clamp(max(a, band * 0.97), 0.0, 0.97);
}
