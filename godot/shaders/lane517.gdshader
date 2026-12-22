shader_type spatial;
render_mode unshaded, cull_back, blend_mix, shadows_disabled, depth_draw_never;
// lane517: a danger lane on the floor (the Crew Chief's charge), in tell508's manner: side lines worked out per pixel, and
// a fill that runs from the Chief down the lane, reaching the end as the charge starts.
uniform vec3 tint : source_color = vec3(1.0, 0.2, 0.12);
uniform float width = 2.0;     // metres
uniform float glow = 0.15;     // the old slab's opacity, 0.15 to 0.5
uniform float grow = 0.0;      // 0..1 along the lane
varying vec2 at;               // metres across from the middle, metres down the lane
varying flat float len;
varying float top;

void vertex() {
	len = length(MODEL_MATRIX[2].xyz);
	at = vec2(VERTEX.x * length(MODEL_MATRIX[0].xyz), (0.5 - VERTEX.z) * len);
	top = NORMAL.y;
}

void fragment() {
	if (top < 0.5) discard;
	float side = width * 0.5 - abs(at.x);                                  // metres in from the edge
	float px = max(fwidth(at.x), 1e-4);
	float w = max(0.09, px * 1.5);
	float line = 1.0 - smoothstep(w - px, w + px, side);
	float g = grow * len;
	float pz = max(fwidth(at.y), 1e-4);
	float in_g = 1.0 - smoothstep(g - pz, g + pz, at.y);
	float front = in_g * smoothstep(g - max(0.9, pz * 3.0), g, at.y);
	float film = 1.0 - (1.0 - glow) * (1.0 - glow);                        // the old slab showed two faces
	float a = film * mix(0.55, 1.0, in_g) * mix(0.95, 1.0, 1.0 - smoothstep(0.0, 0.5, side)) + front * 0.18;
	ALBEDO = tint;
	ALPHA = clamp(max(a, line * (0.55 + glow * 0.8)), 0.0, 0.97) * smoothstep(0.0, 0.5, at.y);
}
