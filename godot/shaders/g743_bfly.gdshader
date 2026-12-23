shader_type spatial;
// g743: a butterfly drawn by a particle (env422_air's garden set). It flies along the particle's +y (its velocity) with its back
// up, beats its wings in bursts with short glides between, and grows in and out with the particle's alpha.
// COLOR = the wing's own paint times the particle's tint; UV.x = 1 on the wings, 0 on the body.
render_mode cull_disabled, skip_vertex_transform, diffuse_lambert, specular_schlick_ggx;

uniform float size = 0.62;

vec3 to_linear(vec3 c) { return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))); }

void vertex() {
	vec3 vel = MODEL_MATRIX[1].xyz;
	float k = length(vel) * size * smoothstep(0.0, 1.0, COLOR.a);
	vec3 f = normalize(vec3(vel.x, vel.y * 0.45, vel.z) + vec3(0.0001, 0.0, 0.0));
	float ph = INSTANCE_CUSTOM.x * 57.0;
	float burst = smoothstep(-0.55, 0.1, sin(TIME * 1.9 + ph * 0.37));      // 0 = gliding
	float beat = sin(TIME * 27.0 + ph);
	float a = mix(0.28, 0.35 + 0.85 * beat, burst);
	vec3 p = VERTEX; vec3 n = NORMAL;
	if (UV.x > 0.5) {
		float s = p.x < 0.0 ? -1.0 : 1.0;
		p = vec3(p.x * cos(a) - s * p.y * sin(a), abs(p.x) * sin(a) + p.y * cos(a), p.z);
		n = vec3(n.x * cos(a) - s * n.y * sin(a), s * n.x * sin(a) + n.y * cos(a), n.z);
	}
	p.y -= 0.02 * beat * burst;                                             // the body bobs against the beat
	vec3 side = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, f);
	f = normalize(f + up * 0.35); up = cross(side, f);                       // head a little up
	vec3 w = MODEL_MATRIX[3].xyz + (side * p.x + up * p.y - f * p.z) * k;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(side * n.x + up * n.y - f * n.z, 0.0)).xyz);
}

void fragment() {
	vec3 c = COLOR.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = to_linear(c);
#endif
	ALBEDO = c;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.45) * c;                                             // sun through thin wings
}
