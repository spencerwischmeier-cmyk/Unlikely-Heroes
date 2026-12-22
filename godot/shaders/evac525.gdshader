shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// evac525: an engine's flame on a cone pointing down. UV.y is 0 at the nozzle and 1 at the tip. Bright and near white at
// the nozzle, orange and thin toward the tip, softer at the edges, with slow streaks running down it.
uniform vec3 col : source_color = vec3(1.0, 0.6, 0.25);
uniform float power = 5.0;
instance uniform float room = 1.15;      // how wide the part may swell before the flame only grows longer

float hash(float n) { return fract(sin(n) * 43758.5453); }

void vertex() {      // at take-off the owner swells the whole part: the flame grows longer but stays inside its bell
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX.xz *= min(1.0, room / max(s, 0.01));
}

void fragment() {
	float down = clamp(UV.y, 0.0, 1.0); float left = max(1.0 - down, 0.0001);      // never a negative power: that draws a black speck
	float edge = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float a = UV.x * 14.0; float i = floor(a); float f = fract(a);
	float streak = mix(hash(i), hash(mod(i + 1.0, 14.0)), f * f * (3.0 - 2.0 * f));
	float run = 0.5 + 0.5 * sin(down * 9.0 - TIME * 14.0 + streak * 20.0);
	float body = pow(left, 1.6) * smoothstep(0.0, 0.75, edge);
	ALBEDO = mix(col, vec3(1.0, 0.9, 0.7), pow(left, 5.0)) * power * mix(1.0, 0.65 + 0.5 * run * streak, smoothstep(0.05, 0.4, down));
	ALPHA = clamp(body, 0.0, 1.0);
}
