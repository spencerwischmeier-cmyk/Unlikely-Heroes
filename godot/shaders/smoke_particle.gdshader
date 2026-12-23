// Lit, billowing smoke puffs for chaos.gd: billboarded and spun particles with a noisy cauliflower edge, lit
// by the sun (with some light coming through), glowing ember-orange while young, soft against geometry.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

uniform float ember = 0.0;
uniform vec3 ember_col : source_color = vec3(1.0, 0.42, 0.12);
uniform float soft_k = 0.0;   // haze577: soft edge as a share of the puff's width (0 = 1.2 m for every puff)
uniform bool compat_depth = false;    // unseen529: `--unseen529` turns it on (chaos.gd)
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

varying vec4 pc;
varying float age;
varying float seed;
varying float soft_m;
varying vec2 spin;                 // g992: which way is down on the turning card
uniform bool g640 = false;         // thinner at the lens (scripts/level/g640)
uniform bool g992 = false;         // the fire lights the smoke from below, low down (chaos.gd, --no-g992)
uniform bool true583 = false;      // the dark smoke as dark as it is written, on PC too (scripts/level/true583)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return 0.5 * noise(p) + 0.27 * noise(p * 2.1 + 3.7) + 0.15 * noise(p * 4.3 + 1.3) + 0.08 * noise(p * 8.9); }

void vertex() {
	float a = INSTANCE_CUSTOM.x;
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	w = w * mat4(vec4(cos(a), -sin(a), 0, 0), vec4(sin(a), cos(a), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
	MODELVIEW_MATRIX = VIEW_MATRIX * w * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	soft_m = max(1.2, soft_k * 2.0 * abs(VERTEX.x) * length(MODEL_MATRIX[0].xyz));
	pc = COLOR;
	age = INSTANCE_CUSTOM.y;
	seed = float(INSTANCE_ID) * 3.17;
	spin = vec2(sin(a), cos(a));
}

void fragment() {
	vec2 q = UV - 0.5;
	float n = fbm(UV * 3.2 + seed + vec2(0.0, TIME * 0.05));
	float r = length(q) * 2.0 + (n - 0.5) * 0.9;
	float a = smoothstep(1.0, 0.45, r);
	// fake rounded normal so the puffs shade like volumes
	vec3 nrm = normalize(vec3(q * 1.6 + (vec2(n) - 0.5) * 0.6, 0.6));
	NORMAL = nrm;
	float d = textureLod(depth_texture, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (soft_k > 0.0 || compat_depth) d = d * 2.0 - 1.0;   // haze577, unseen529: this renderer's depth runs -1..1
#endif
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0); vp.xyz /= vp.w;
	float soft = clamp((VERTEX.z - vp.z) / soft_m, 0.0, 1.0);
	if (soft_k > 0.0) {
		soft = soft * soft * (3.0 - 2.0 * soft);
		a *= 1.0 - smoothstep(0.6, 1.0, length(q) * 2.0);   // haze577: round, and gone before the card's own border
	}
	if (g640) {
		float near_fade = smoothstep(0.3, clamp(soft_m * 0.6, 1.2, 2.5), -VERTEX.z);
		a *= near_fade;
	}
	ALBEDO = (true583 && !OUTPUT_IS_SRGB ? mix(pow((pc.rgb + vec3(0.055)) / 1.055, vec3(2.4)), pc.rgb / 12.92, lessThan(pc.rgb, vec3(0.04045))) : pc.rgb) * (0.75 + 0.5 * n);
	ALPHA = clamp(a * pc.a * soft * (0.7 + 0.6 * n), 0.0, 1.0);
	BACKLIGHT = vec3(0.35, 0.3, 0.26);
	EMISSION = ember_col * ember * pow(clamp(1.0 - age * 3.0, 0.0, 1.0), 2.0) * a;
	if (g992) {
		// the glow above lit whole puffs an even red up to 6 m over a 2 m flame. Now only their undersides, strongest in the folds, gone about 3 m up
		float low = clamp(1.0 - age * 3.4, 0.0, 1.0);
		float under = smoothstep(-0.25, 0.4, dot(q, spin) + (0.5 - n) * 0.5);
		EMISSION = mix(ember_col, vec3(1.0, 0.36, 0.08), 0.6) * ember * low * low * under * (1.3 - n) * a;
	}
}
