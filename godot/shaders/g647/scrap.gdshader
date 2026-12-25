// g647: the Junkyard's scrap metal seen up close (PC). Same paint, rust, grime and steel colours and the same broad blotches as
// shaders/scrap.gdshader, but the wear has edges: paint flakes off in chips you can see the thickness of, rust is scaly and runs down
// from the chips, plates carry fine scratches. All of it fades back to the old soft look where it would be finer than a pixel.
// (The file name matters: pop222 knows this material by it.)
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float chip = 0.85;
uniform float rust = 0.7;
uniform float grime = 0.75;
uniform float pit_depth = 0.5;
uniform sampler2D pit_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float pit_scale = 2.5;
uniform float g1140 = 0.0;     // 1 = open faces show their paint, dirt and rust keep to the corners (g1140.gd)
uniform float g841 = 0.0;      // 1 = a long beam's dents are not stretched with it

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 tint;
varying vec2 uvm;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm3(vec3 p) { return 0.5 * noise(p) + 0.3 * noise(p * 2.03 + 1.7) + 0.2 * noise(p * 4.11 + 3.1); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = COLOR;
	// UV is in metres of the unstretched piece. Along an axis the piece is stretched, the dents repeat that much more often
	vec3 sc = max(vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)), vec3(1.0));
	vec3 at = abs(TANGENT); vec3 ab = abs(BINORMAL);
	vec2 k = vec2(at.x > max(at.y, at.z) ? sc.x : (at.y > at.z ? sc.y : sc.z), ab.x > max(ab.y, ab.z) ? sc.x : (ab.y > ab.z ? sc.y : sc.z));
	uvm = UV * mix(vec2(1.0), k, g841);
}

// x = paint gone, y = rust, z = height in millimetres. `k` 1 up close .. 0 far off, `f` the same for the finest grain
vec3 layers(vec3 p, float edge, float cav, float n1, float k, float f) {
	float n2 = noise(p * 11.0);
	float n3 = (noise(p * 39.0) - 0.5) * f;
	float w = edge * chip + (n2 - 0.5) * 0.55 + (n1 - 0.5) * 0.35 + n3 * 0.22 + smoothstep(0.52, 0.7, noise(p * 3.1 + 19.0)) * 0.34 * k;
	float gone = mix(smoothstep(0.42, 0.62, w), smoothstep(0.5, 0.535, w), k);
	// runs: rust washed down the steep sides, long and thin
	float run = smoothstep(0.62, 0.8, noise(vec3(p.x * 17.0, p.y * 1.3, p.z * 17.0)) + n3 * 0.15) * k;
	float r = fbm3(p * 0.9 + 7.0) + cav * 0.3 + gone * 0.15 + k * ((n2 - 0.5) * 0.14 + n3 * 0.16);
	float rr = mix(smoothstep(0.52, 0.72, r), smoothstep(0.57, 0.64, r) * 0.92 + 0.35 * run * smoothstep(0.46, 0.6, r), k);
	float scale_ = noise(p * 27.0) * 0.6 + noise(p * 63.0) * 0.4;         // rust scale
	return vec3(gone, clamp(rr, 0.0, 1.0), (0.7 * (1.0 - gone) * k + rr * scale_ * 1.6 * f));
}

void fragment() {
	float edge = UV2.x;
	// g647.gd bakes open faces at 0.84 and corners at 1: over the rust's threshold everywhere, so every piece was the same brown
	float corner = clamp((UV2.y - 0.84) / 0.16, 0.0, 1.0);
	float cav = mix(UV2.y, 0.16 + 0.8 * corner, g1140);
	float px = length(fwidth(wpos));
	float k = 1.0 - smoothstep(0.012, 0.04, px);
	float f = 1.0 - smoothstep(0.004, 0.013, px);
	float n1 = fbm3(wpos * 1.9);
	float n2 = noise(wpos * 11.0);
	vec3 l = layers(wpos, edge, cav, n1, k, f);
	float chipm = l.x;
	// pale paints (cream, sky blue, pink) age down so they don't glare in the low sun; everything gets a
	// patchy dirt film so flat plates don't read as clean cards
	vec3 tc = mix(tint.rgb, pow(tint.rgb, vec3(2.2)), g1140);      // the paint list is in screen colours
	float lum = dot(tc, vec3(0.3, 0.59, 0.11));
	vec3 paint = tc * mix(1.0, 0.6, smoothstep(0.4, 0.8, lum)) * (0.82 + 0.3 * n1);
	paint = mix(paint, paint * vec3(0.62, 0.55, 0.48), smoothstep(0.4, 0.75, fbm3(wpos * 0.6 + 11.0)) * grime);
	// fine scratches: thin curved lines, a few long ones across each face
	float s1 = noise(wpos * vec3(5.0, 9.0, 3.0) + 31.0);
	float s2 = noise(wpos.zxy * vec3(4.0, 7.0, 11.0) + 57.0);
	float line = min(abs(s1 - 0.5) / max(fwidth(s1), 0.0001), abs(s2 - 0.46) / max(fwidth(s2), 0.0001));
	float scratch = (1.0 - smoothstep(0.5, 1.4, line)) * f * smoothstep(0.5, 0.62, noise(wpos * 2.7 + 5.0));
	vec3 steel = vec3(0.52, 0.52, 0.54) * mix(1.0, 0.72, k) * (0.75 + 0.35 * n2);
	float rr = clamp(l.y * mix(rust, min(rust * 1.3, 1.0), k) + cav * rust * 0.35 * n1, 0.0, 1.0);
	float grain = mix(0.5, noise(wpos * 41.0), f);
	vec3 rust_c = mix(vec3(0.16, 0.06, 0.025), vec3(0.52, 0.22, 0.08), clamp(noise(wpos * 5.0) + (grain - 0.5) * 0.7, 0.0, 1.0));
	vec3 c = mix(paint, steel, max(chipm, scratch * 0.45 * (1.0 - chipm)));
	// the bare rim round a chip has started to rust
	c = mix(c, rust_c, max(rr, (1.0 - abs(chipm * 2.0 - 1.0)) * 0.6 * k * rust));
	float down = clamp(-wnrm.y, 0.0, 1.0);
	float up = clamp(wnrm.y, 0.0, 1.0);
	c *= 1.0 - grime * clamp(cav * 0.75 + down * 0.3, 0.0, 0.85);
	c *= 1.0 - 0.45 * mix(smoothstep(0.88, 1.0, cav), corner, g1140);      // the corners themselves (g647.gd: open faces sit at 0.84)
	c = mix(c, vec3(0.42, 0.36, 0.3), up * 0.18 * grime * n1);
	ALBEDO = c;
	METALLIC = mix(0.12, 0.92, chipm) * (1.0 - rr);
	float film = k * smoothstep(0.35, 0.65, noise(wpos * vec3(6.0, 2.2, 6.0) + 3.0)) * 0.22;      // dust and old water marks dull the shine in patches
	ROUGHNESS = clamp(mix(0.38 + 0.2 * n1 + film, 0.26 + 0.16 * grain, chipm) + rr * 0.5 + up * 0.1, 0.05, 1.0);
	CLEARCOAT = (1.0 - chipm) * (1.0 - rr) * 0.35;
	CLEARCOAT_ROUGHNESS = 0.35;
	NORMAL_MAP = texture(pit_nrm, uvm * pit_scale).rgb;
	NORMAL_MAP_DEPTH = pit_depth * (mix(0.3, 0.12, k) + rr * mix(1.4, 0.8, k) + chipm * mix(0.4, 0.15, k));
	if (k > 0.01) {      // the thickness of the paint and the rust, from the heights right next to this spot
		vec3 n = normalize(wnrm);
		vec3 a = normalize(cross(n, abs(n.y) < 0.8 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 b = cross(n, a);
		float e = max(0.003, px);
		float ha = layers(wpos + a * e, edge, cav, n1, k, f).z - l.z;
		float hb = layers(wpos + b * e, edge, cav, n1, k, f).z - l.z;
		vec3 g = (a * ha + b * hb) * 0.001 / e;
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g, 0.0)).xyz * k);
	}
}
