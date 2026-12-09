// sky171: rock for the cones hanging under the islands (scripts/level/sky171/sky171.gd). One shared material.
// Strata + cheap noise between two rock tones (matches below84's rock spikes), darker toward the tip, and a haze mix
// toward the live fog colour with distance so far undersides sit back in the air instead of reading as dark cut-outs.
// Lit normally (cull_back, mesh winding is outward). No textures, no instance uniforms.
shader_type spatial;
render_mode cull_back;
uniform vec3 rock_a : source_color = vec3(0.47, 0.44, 0.47);
uniform vec3 rock_b : source_color = vec3(0.6, 0.52, 0.47);
uniform vec3 haze : source_color = vec3(0.93, 0.84, 0.74);
uniform float haze_near = 35.0;
uniform float haze_far = 320.0;
uniform float haze_max = 0.55;
varying vec3 lp;
varying vec3 wp;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	lp = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float n = vnoise(wp * vec3(0.9, 0.5, 0.9));
	float n2 = vnoise(wp * 3.1);
	float strata = 0.5 + 0.5 * sin(wp.y * 2.3 + n * 4.0);
	vec3 c = mix(rock_a, rock_b, clamp(strata * 0.55 + n * 0.45, 0.0, 1.0));
	c *= 0.85 + 0.3 * n2;
	c *= mix(1.0, 0.72, smoothstep(0.35, 1.0, UV.y));          // darker toward the tip
	float d = length(wp - CAMERA_POSITION_WORLD);
	c = mix(c, haze, smoothstep(haze_near, haze_far, d) * haze_max);
	ALBEDO = c;
	ROUGHNESS = 0.92;
}
