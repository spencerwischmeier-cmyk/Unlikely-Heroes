shader_type spatial;
// spark516: the tail of an enemy's shot. A cone lit from inside: full where you look through its middle, gone at its
// edges, thinning towards its point, with sparks running back along it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.38, 0.12);
uniform float energy = 3.0;
uniform float still = 0.0;                                                      // i678: 1 with flashing reduced: the ripple holds still
uniform float calm = 0.0;                                                       // g997: 1: dimmer within 2.6 m of the lens

uniform float swell = 0.0;                                                      // g1155: 1: seen from the side it swells out of the bolt, no cut-off end

varying flat vec3 axis;

void vertex() { axis = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }

void fragment() {
	float v = clamp(UV.y * 2.0, 0.0, 1.0);                                        // 0 at the bolt, 1 at the point (a cylinder's side uses half the texture)
	float mid = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 0.9);
	mid = mix(mid, 0.9, smoothstep(0.55, 0.9, abs(dot(axis, VIEW))));             // coming at the lens it stays as bright as it was: that shot matters most
	float side = swell * (1.0 - smoothstep(0.55, 0.9, abs(dot(axis, VIEW))));
	mid *= mix(1.0, smoothstep(0.85 * (1.0 - smoothstep(0.0, 0.4, v)), 1.0, mid + 0.02), side);
	float body = mix(smoothstep(0.0, 0.10, v), smoothstep(0.0, 0.22, v), side) * (1.0 - v * v);
	float run = 0.75 + 0.25 * sin(UV.x * 50.0 + sin(v * 9.0) * 2.0) * sin(v * 26.0 - TIME * 60.0 * (1.0 - still));
	float hot = mid * mid * (1.0 - smoothstep(0.0, 0.45, v));
	ALBEDO = mix(color, vec3(1.0, 0.8, 0.5), hot) * energy;
	float past = calm * (1.0 - smoothstep(0.55, 0.9, abs(dot(axis, VIEW))));      // flying past, not at the lens
	ALPHA = mix(1.0, smoothstep(0.3, 2.6, length(VERTEX)), past) * clamp(mid * body * run * 1.4, 0.0, 1.0) * smoothstep(0.15, 0.7, length(VERTEX));   // clear of the lens, as cam269 does
}
