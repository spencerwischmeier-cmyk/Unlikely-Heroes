shader_type spatial;
// g743: the running gear under the tram cars (level/tram600), whose tipped one shows its whole belly along the viaduct. It was
// one clean grey. Worked out in the car's own space, so each part has its own paint: sooty floor plate, iron frame with rust
// creeping out of the joints, a primer-red air tank with a cream band, copper pipes, mustard gear boxes; worn metal507 skin,
// oil under the boxes and road dust. `bright` = 1 on the surface that was steel (wheels, springs, tank, pipes).
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float bright = 0.0;
uniform vec3 iron : source_color = vec3(0.27, 0.29, 0.33);
uniform vec3 soot : source_color = vec3(0.17, 0.165, 0.18);
uniform vec3 steel : source_color = vec3(0.56, 0.57, 0.6);
uniform vec3 rust : source_color = vec3(0.47, 0.26, 0.15);
uniform vec3 rust_dark : source_color = vec3(0.28, 0.16, 0.12);
uniform vec3 tank : source_color = vec3(0.6, 0.2, 0.15);
uniform vec3 cream : source_color = vec3(0.9, 0.84, 0.7);
uniform vec3 copper : source_color = vec3(0.72, 0.42, 0.25);
uniform vec3 mustard : source_color = vec3(0.72, 0.51, 0.16);
uniform vec3 dust : source_color = vec3(0.6, 0.5, 0.4);
uniform sampler2D worn : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D worn_rough : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 p;
varying vec3 pn;

float h1(vec3 q) { q = fract(q * 0.1031); q += dot(q, q.zyx + 31.32); return fract((q.x + q.y) * q.z); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h1(i), h1(i + vec3(1, 0, 0)), f.x), mix(h1(i + vec3(0, 1, 0)), h1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h1(i + vec3(0, 0, 1)), h1(i + vec3(1, 0, 1)), f.x), mix(h1(i + vec3(0, 1, 1)), h1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float box(vec3 q, vec3 at, vec3 half_) { vec3 d = abs(q - at) - half_; return max(d.x, max(d.y, d.z)); }

void vertex() { p = VERTEX; pn = NORMAL; }

void fragment() {
	vec3 w = pow(abs(normalize(pn)), vec3(6.0)); w /= w.x + w.y + w.z;
	vec3 u = p * 0.9 + vec3(0.37, 0.21, 0.13);
	vec3 skin = texture(worn, u.zy).rgb * w.x + texture(worn, u.xz).rgb * w.y + texture(worn, u.xy).rgb * w.z;
	float gloss = texture(worn_rough, u.zy).r * w.x + texture(worn_rough, u.xz).r * w.y + texture(worn_rough, u.xy).r * w.z;
	skin = mix(vec3(0.86), skin, 0.6);
	float blot = noise(p * 2.3) * 0.5 + noise(p * 7.0) * 0.28 + noise(p * 24.0) * 0.22;
	bool under = p.y < 0.45 && abs(p.x) < 1.24;
	vec3 c = bright > 0.5 ? steel : iron;
	float rough = 0.7; float metal = bright > 0.5 ? 0.35 : 0.1;
	float eaten = smoothstep(0.6, 0.67, blot);                                  // rust, more of it at the joints below
	if (under) {
		if (bright > 0.5) {
			if (length(vec2(p.x - 0.78, p.y - 0.25)) < 0.185 && abs(p.z - 0.1) < 0.66) {
				c = mix(tank, cream, step(abs(p.z - 0.1), 0.055)); metal = 0.0; rough = 0.5; eaten *= 0.8;
			} else if (p.x > 0.24 && p.x < 0.48 && abs(p.z) < 3.7 && p.y > 0.22) { c = copper; metal = 0.45; rough = 0.45; eaten *= 0.3; }
		} else {
			float boxes = min(box(p, vec3(-0.72, 0.25, 0.35), vec3(0.32, 0.14, 0.51)), box(p, vec3(-0.72, 0.27, -0.75), vec3(0.26, 0.12, 0.36)));
			if (boxes < 0.0) { c = mustard; metal = 0.0; rough = 0.55; eaten = 0.9 * smoothstep(0.7, 0.75, blot); }
			else if (p.y > 0.374 && abs(pn.y) > 0.7) {                            // the floor plate between the frame's members
				float rib = abs(fract((p.z + 3.75) / 0.75 + 0.5) - 0.5) * 0.75; float sill = abs(abs(p.x) - 0.62);
				float edge = 1.0 - smoothstep(0.06, 0.13, min(rib, sill) + (blot - 0.5) * 0.34);
				c = mix(iron * 0.8, soot, 0.5 + 0.5 * noise(p * 1.4 + 9.0));
				eaten = max(eaten * 0.7, edge * 0.85);
				float oil = smoothstep(0.55, 0.75, noise(vec3(p.x * 2.0, 4.0, p.z * 1.1)) + 0.3 * (1.0 - smoothstep(0.5, 0.9, length(vec2(p.x + 0.72, p.z)))));
				c = mix(c, soot * 0.35, 0.75 * oil); rough = mix(0.85, 0.35, oil);
			}
		}
	}
	c = mix(c, mix(rust_dark, rust, noise(p * 13.0)), eaten); rough = mix(rough, 0.95, eaten); metal *= 1.0 - eaten;
	c = mix(c, dust, 0.28 * smoothstep(0.35, 0.8, noise(p * 0.9 + 21.0)));
	ALBEDO = c * skin * 1.12;
	ROUGHNESS = clamp(rough * (0.65 + 0.75 * gloss), 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.4;
}
