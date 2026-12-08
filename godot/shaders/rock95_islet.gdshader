// rock95: distant sky-islets (scripts/level/rock95/islets.gd). One material for the islet bodies and all their props.
// Colour = vertex colour x multimesh colour; INSTANCE_CUSTOM.x = bob phase, .y = mode (0 plain, 1 rock strata, 2 waterfall).
// Mesh vertex alpha < 0.75 marks windmill blade vertices, which spin about their hub (mesh-local (0, hub.y, hub.z)).
// No instance uniforms, no lights.
shader_type spatial;
render_mode cull_back;
uniform float amp = 0.9;
uniform vec3 hub = vec3(0.0, 1.0, 0.4);
uniform float spin = 0.9;
uniform float fall_boost = 1.0;   // fog100: 0 = the original waterfall look
varying vec3 col;
varying vec3 lp;
varying float mode;
void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	mode = INSTANCE_CUSTOM.y;
	vec3 v = VERTEX;
	if (COLOR.a < 0.75 && COLOR.a > 0.05) {
		float a = TIME * spin + ph * 20.0;
		vec2 d = v.xy - hub.xy;
		v.xy = hub.xy + vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
	}
	lp = v;
	float sy = max(0.001, length(MODEL_MATRIX[1].xyz));
	v.y += sin(TIME * (0.35 + 0.1 * fract(ph * 7.0)) + ph * 40.0) * amp / sy;
	VERTEX = v;
	col = COLOR.rgb;
}
void fragment() {
	vec3 c = col;
	float em = 0.0;
	if (mode > 1.5) {
		float s = 0.5 + 0.5 * sin(lp.y * 14.0 + TIME * 5.0 + lp.x * 20.0);
		// fog100: a clearer, brighter ribbon: deeper blue between the white bands and a hot core, so fog does not eat it
		if (fall_boost > 0.5) { c = mix(vec3(0.38, 0.72, 0.98), vec3(1.0, 1.0, 1.0), s * s); em = 0.9; }
		else { c = mix(vec3(0.62, 0.84, 0.96), vec3(0.95, 0.99, 1.0), s); em = 0.35; }
	} else if (mode > 0.5) {
		// strata: soft horizontal bands that follow the craggy surface, a little wobble from the angle round the rock
		float w = lp.x * 3.0 + lp.z * 2.0;
		float y = -lp.y * 9.0 + 0.35 * sin(w) + 0.2 * sin(w * 2.7 + 1.3);
		float band = fract(y);
		float id = floor(y);
		float k = 0.82 + 0.18 * fract(sin(id * 12.9898) * 43758.5);
		c *= k * (0.88 + 0.16 * smoothstep(0.0, 0.18, band) - 0.12 * smoothstep(0.82, 1.0, band));
		// warmer toward the top, bluer-grey toward the tip
		c = mix(c, c * vec3(1.12, 1.0, 0.86), clamp(1.0 + lp.y * 1.4, 0.0, 1.0) * 0.4);
	}
	ALBEDO = c;
	EMISSION = c * em + c * 0.06;
	ROUGHNESS = 0.9;
}
