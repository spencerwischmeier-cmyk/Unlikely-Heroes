shader_type spatial;
render_mode cull_back;
// g936: the panes of the gardens' greenhouses (g936.gd greenhouse()). The bought model paints them as flat tan board; where its
// picture is tan inside a window, this draws glass: the sky's reflection, a green, damp room and a bench of pots behind it.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
varying vec3 lp;        // the model's own space, in metres
varying vec3 ln;
varying vec3 eye;
varying vec3 sc;
void vertex() {
	sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * sc; ln = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * sc;
	VERTEX += NORMAL * 0.004 / sc;
}
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.545); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
// as in front502: colours are written as they look on screen
vec3 enc(vec3 c) { return OUTPUT_IS_SRGB ? c : mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
void fragment() {
	vec3 a = texture(paint, UV).rgb;
	if (!OUTPUT_IS_SRGB) a = pow(a, vec3(1.0 / 2.2));
	float tan_ = smoothstep(0.42, 0.52, a.r) * smoothstep(0.14, 0.2, a.r - a.b) * smoothstep(-0.02, 0.05, a.r - a.g);
	if (tan_ < 0.5) discard;
	vec3 n = normalize(ln); vec3 d = normalize(lp - eye);
	// what stands 0.35 and 0.9 m behind the glass
	vec3 r = abs(n.y) > 0.9 ? vec3(1, 0, 0) : normalize(cross(vec3(0, 1, 0), n)); vec3 up = cross(n, r);
	float into = max(dot(-n, d), 0.12);
	vec3 q1 = lp + d * (0.35 / into); vec3 q2 = lp + d * (0.9 / into);
	vec2 p1 = vec2(dot(q1, r), dot(q1, up)); vec2 p2 = vec2(dot(q2, r), dot(q2, up));
	vec3 c = mix(vec3(0.17, 0.27, 0.2), vec3(0.5, 0.62, 0.5), smoothstep(-1.3, 1.5, q2.y));           // light falls in from the roof
	float far = smoothstep(0.42, 0.62, vn(p2 * 3.2) * 0.65 + vn(p2 * 8.0) * 0.35 + 0.12 - 0.12 * q2.y);
	c = mix(c, vec3(0.13, 0.27, 0.15) * (0.8 + 0.6 * vn(p2 * 11.0)), far * 0.85);
	float near = smoothstep(0.5, 0.58, vn(p1 * 4.0 + 7.0) * 0.6 + vn(p1 * 13.0) * 0.4 + 0.02 - 0.22 * max(q1.y + 0.2, 0.0));
	c = mix(c, vec3(0.2, 0.42, 0.18) * (0.6 + 0.8 * vn(p1 * 17.0 + 3.0)), near);
	c *= 0.9 + 0.2 * vn(lp.xy * 1.7 + lp.z);                                                           // damp on the glass
	float mist = smoothstep(0.0, 0.5, vn(vec2(dot(lp, r) * 6.0, dot(lp, up) * 1.5)));
	c = mix(c, vec3(0.62, 0.7, 0.62), 0.12 * mist);
	ALBEDO = vec3(0.02); ROUGHNESS = 0.09; SPECULAR = 0.5; METALLIC = 0.0;
	EMISSION = enc(c) * 0.55;
}
