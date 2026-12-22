shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled, depth_draw_never;
// jet532: one of Vesk's jet flames. The part is 0.75 m long, nozzle up. White-hot down the middle, blue at the soft
// edge, with standing bright knots like a real jet's and a quick flutter toward the tip.
uniform vec3 hot : source_color = vec3(0.85, 0.97, 1.0);
uniform vec3 cool : source_color = vec3(0.25, 0.8, 1.0);
uniform float dim = 1.0;            // jetfx425's crosshair dimming
uniform float near_min = 0.35;      // m from the lens: gone (jetfx425)
uniform float near_max = 1.2;

varying float along;                // 0 at the nozzle, 1 at the tip

void vertex() { along = 0.5 - VERTEX.y / 0.75; }

void fragment() {
	float down = clamp(along, 0.0, 1.0); float left = max(1.0 - down, 0.0001);
	// how near the middle of the flame this is, seen from the lens; measured round its axis so a slanted flame keeps its core
	vec3 axis = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 v = VIEW - axis * dot(VIEW, axis); vec3 n = NORMAL - axis * dot(NORMAL, axis);
	float face = clamp(dot(n, v) / max(length(n) * length(v), 0.0001), 0.0, 1.0);
	float knots = 0.5 + 0.5 * cos(down * 25.0);
	float flutter = 0.5 + 0.5 * sin(down * 17.0 - TIME * 46.0 + UV.x * 12.566);
	float body = smoothstep(0.0, 0.7, face) * (1.0 - pow(down, 2.5)) * mix(1.0, 0.75 + 0.25 * flutter, down);
	float core = smoothstep(mix(0.55, 0.93, down), 1.0, face) * smoothstep(0.0, 0.5, left);
	core *= mix(1.0, 0.45 + 0.55 * knots, smoothstep(0.03, 0.12, down));
	ALBEDO = mix(cool * mix(1.5, 1.0, down), hot * 4.0, clamp(core, 0.0, 1.0));
	ALPHA = clamp(body * mix(mix(0.9, 0.7, down), 1.0, core) * dim * smoothstep(near_min, near_max, length(VERTEX)), 0.0, 1.0);
}
