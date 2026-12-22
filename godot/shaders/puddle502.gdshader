shader_type spatial;
// wet502: one look for every flat puddle and oil patch (PC). Water is clear and dark: it wets the floor under it, and it shows the
// sky at a low angle (Fresnel), instead of a flat blue or black fill. The rim is uneven, with a damp band round it.
// The pieces' own meshes and places are kept: `half_size` is the mesh's half size, `edge` how far out (0..1) the water reaches.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
uniform vec2 half_size = vec2(1.0);
uniform float edge = 0.8;
uniform vec3 tint : source_color = vec3(0.05, 0.07, 0.085);
uniform float body = 0.62;       // how much the water hides of the floor, looking straight down
uniform float film = 0.0;        // oil: a thin colour film
varying vec2 lp;
varying vec2 wp;
varying float up;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	lp = VERTEX.xz / half_size;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	up = NORMAL.y;
}
void fragment() {
	// + inside, - outside, in shares of the radius. Big lobes move the outline, small ones break it up
	float d = length(lp);
	float n = (vn(wp * 1.5 + 7.3) - 0.62) * 0.4 + (vn(wp * 4.3) - 0.5) * 0.2 + (vn(wp * 13.0) - 0.5) * 0.05;
	float s = edge - d + n * edge;
	s = min(s, (0.985 - d) * 1.6);             // never reaches the mesh's own edge
	float aa = fwidth(s) + 0.0001;
	float damp_ = smoothstep(-0.16, 0.0, s) * smoothstep(0.0, 0.05, 0.985 - d);
	float water = smoothstep(0.0, max(0.03, aa * 1.5), s);
	float deep = smoothstep(0.02, 0.45, s);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - nv, 3.4);      // gentler than real water (5), so it reads as wet from the player's height
	vec3 col = tint;
	if (film > 0.0) {
		float ph = vn(wp * 2.2) * 5.0 + vn(wp * 6.0) * 1.6 + nv * 3.0;
		vec3 rb = 0.5 + 0.5 * cos(6.2832 * (ph * 0.35 + vec3(0.0, 0.33, 0.67)));
		col = mix(col, rb * 0.13, film * deep * smoothstep(0.1, 0.6, vn(wp * 1.1 + 3.0)));
	}
	float lip = water * (1.0 - smoothstep(0.02, 0.09 + aa, s));      // the water's lip catches a little light
	ALBEDO = col + vec3(0.16, 0.19, 0.2) * lip;
	SPECULAR = mix(0.5, 1.0, water);
	ROUGHNESS = mix(0.55, 0.06, water);
	float a_water = mix(mix(body * 0.8, body, deep), 1.0, min(fr * 1.5, 1.0));
	ALPHA = clamp(mix(damp_ * 0.36, a_water, water), 0.0, 1.0) * step(0.5, up);
}
