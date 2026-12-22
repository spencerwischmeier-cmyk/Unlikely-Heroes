// g650 option D: the big smoke column drawn as a see-through volume on a box mesh, so it covers the sky as well as what stands
// under it (smoke_column.gdshader, the fog version, never reaches the sky and stops in a hard line at the skyline).
// Same plume shape, noise, lean and speeds as smoke_column.gdshader. Drawn by scripts/level/g650/g650.gd.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled;

const int STEPS = 28;
uniform float density = 0.42;          // per metre
uniform float lean = 0.18;
uniform vec3 size = vec3(10.0, 30.0, 10.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float far_from = 100.0;        // fades out over this range: about where the fog version stops (volumetric_fog_length)
uniform float far_to = 125.0;
uniform vec3 dark : source_color = vec3(0.17, 0.155, 0.15);
uniform vec3 lit : source_color = vec3(0.56, 0.47, 0.41);
uniform vec3 ember : source_color = vec3(1.0, 0.38, 0.1);
uniform sampler3D noise_tex : repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 wp;
varying flat vec3 cam_l;
varying flat mat3 to_l;

float dens(vec3 l, vec3 w) {
	vec3 p = l / size + 0.5;
	if (any(lessThan(p, vec3(0.0))) || any(greaterThan(p, vec3(1.0)))) return 0.0;
	float h = p.y;
	float r = length(p.xz - vec2(0.5 + lean * h * h, 0.5)) / mix(0.12, 0.48, sqrt(h));
	if (r > 1.8) return 0.0;           // beyond the noise's reach
	float n = textureLod(noise_tex, w * 0.09 + vec3(0.0, -TIME * 0.12, TIME * 0.03), 0.0).r;
	float n2 = textureLod(noise_tex, w * 0.23 + vec3(TIME * 0.02, -TIME * 0.3, 0.0), 0.0).r;
	float d = smoothstep(1.0, 0.35, r + (n - 0.5) * 1.1 + (n2 - 0.5) * 0.5);
	vec2 e = smoothstep(vec2(0.5), vec2(0.42), abs(p.xz - 0.5));   // never cut off by the box's sides
	return d * smoothstep(0.0, 0.06, h) * smoothstep(1.0, 0.45, h) * e.x * e.y;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mat4 inv = inverse(MODEL_MATRIX);
	cam_l = (inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	to_l = mat3(inv);
}

void fragment() {
	float seen = 1.0 - smoothstep(far_from, far_to, distance(CAMERA_POSITION_WORLD, NODE_POSITION_WORLD));
	vec3 dw = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 d = to_l * dw;
	vec3 t1 = (-size * 0.5 - cam_l) / d;
	vec3 t2 = (size * 0.5 - cam_l) / d;
	vec3 a = min(t1, t2);
	vec3 b = max(t1, t2);
	float t0 = max(max(a.x, a.y), max(a.z, 0.0));
	float te = min(b.x, min(b.y, b.z));
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	te = min(te, length(v.xyz / v.w));
	if (te <= t0 || seen <= 0.0) discard;
	float st = (te - t0) / float(STEPS);
	float t = t0 + st * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float tr = 1.0;
	vec3 acc = vec3(0.0);
	vec3 sl = to_l * sun_dir;
	for (int i = 0; i < STEPS; i++) {
		vec3 lp = cam_l + d * t;
		vec3 w = CAMERA_POSITION_WORLD + dw * t;
		float q = dens(lp, w);
		if (q > 0.01) {
			float s = dens(lp + sl * 1.6, w + sun_dir * 1.6) + dens(lp + sl * 4.0, w + sun_dir * 4.0);
			float k = 1.0 - exp(-density * q * st);
			vec3 c = mix(dark, lit, exp(-s * 1.5));
			c += ember * 0.12 * smoothstep(0.12, 0.0, lp.y / size.y + 0.5);
			acc += tr * k * c;
			tr *= 1.0 - k;
			if (tr < 0.02) break;
		}
		t += st;
	}
	ALPHA = 1.0 - tr;
	ALBEDO = acc / max(ALPHA, 0.001);
	ALPHA *= seen;
}
