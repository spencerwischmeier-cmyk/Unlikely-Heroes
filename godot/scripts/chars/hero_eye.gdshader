shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// The dome-suit pilot's eyeball (scripts/chars/hero_face.gd): white, blue iris, pupil, a fixed catch light.
// The iris colour never changes (eye colour is not used for emotion in this game).
uniform vec2 look = vec2(0.0);           // -1..1 left/right, down/up
uniform float pupil = 0.42;              // pupil size as a share of the iris
uniform float iris = 0.5;                // iris radius (unit sphere, angle-ish)
uniform vec3 iris_col : source_color = vec3(0.16, 0.42, 0.78);
uniform vec3 iris_rim : source_color = vec3(0.05, 0.16, 0.36);
varying vec3 op_v;
void vertex() { op_v = VERTEX; }
void fragment() {
	vec3 op = normalize(op_v);
	vec3 d = normalize(vec3(look.x * 0.55, look.y * 0.45, 1.0));
	float a = acos(clamp(dot(op, d), -1.0, 1.0));
	vec3 col = vec3(0.96, 0.96, 0.94);
	col *= mix(0.82, 1.0, smoothstep(1.6, 0.6, acos(clamp(op.z, -1.0, 1.0))));   // soft shading toward the rim
	if (a < iris) {
		float t = a / iris;
		col = mix(iris_col * 1.25, iris_rim, smoothstep(0.55, 1.0, t));
		col = mix(col, vec3(0.02), smoothstep(pupil + 0.03, pupil - 0.03, t));
	}
	ALBEDO = col;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	// painted catch light, upper left, stays put while the eye looks around
	vec3 hl = normalize(vec3(-0.35, 0.45, 1.0));
	float h = smoothstep(0.17, 0.12, acos(clamp(dot(op, hl), -1.0, 1.0)));
	EMISSION = vec3(h * 0.9);
}
