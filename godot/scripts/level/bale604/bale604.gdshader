// bale604: the pressed scrap bale (surface 0 of junk_kit's "bale") as sheets of car body and tin squashed flat. Every sheet is
// a run of one scrap colour with its own thickness and depth, kinked in sharp creases, torn off at its ends, paint worn to
// bare steel along the fold and rust in the gaps. Colours are uniforms, so Forward+ and Compatibility read them alike.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 c0 : source_color = vec3(0.34, 0.36, 0.4);
uniform vec3 c1 : source_color = vec3(0.2, 0.32, 0.33);
uniform vec3 c2 : source_color = vec3(0.6, 0.56, 0.48);
uniform vec3 c3 : source_color = vec3(0.45, 0.2, 0.1);
uniform vec3 c4 : source_color = vec3(0.55, 0.45, 0.2);
uniform vec3 c5 : source_color = vec3(0.22, 0.22, 0.25);
uniform vec3 steel : source_color = vec3(0.62, 0.63, 0.65);
uniform vec3 rust_a : source_color = vec3(0.24, 0.13, 0.08);
uniform vec3 rust_b : source_color = vec3(0.45, 0.24, 0.12);
uniform float layers = 13.0;      // sheets per metre of height, on average

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 tint;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
// straight runs between random heights: the kinks of bent sheet
float kink(float x, float row) { float i = floor(x); return mix(hash(vec2(i, row)), hash(vec2(i + 1.0, row)), x - i); }
float noise(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 pick(float id) { return id < 0.2 ? c0 : id < 0.36 ? c1 : id < 0.52 ? c2 : id < 0.7 ? c3 : id < 0.84 ? c4 : c5; }

// height in sheets at a place on the side: the whole stack kinks together, less towards nothing lines up with the next bale
float stack(vec2 p) {
	float row = floor(p.y * 1.1);
	float up = p.y + mix(kink(p.x * 2.3, row), kink(p.x * 2.3, row + 1.0), fract(p.y * 1.1)) * 0.13 + kink(p.x * 7.0, 91.0) * 0.022;
	float s = up * layers;
	return s + 0.5 * sin(s * 1.7);      // thick sheets and thin ones
}
// how far the surface stands out, 0 to 1 (`px`: sheets per pixel, to drop what is too fine to draw); gives the sheet, the place in it, the distance to its torn end and its id
float side(vec2 p, float px, out float in_sheet, out float tear, out float id) {
	float s = stack(p); float sheet = floor(s); in_sheet = s - sheet;
	float runs = 0.45 + hash(vec2(sheet, 3.0)) * 1.3;
	float u = p.x * runs + hash(vec2(sheet, 7.0)) * 10.0 + (in_sheet - 0.5) * (hash(vec2(sheet, 8.0)) - 0.5) * 0.35 + kink(p.y * 60.0, sheet) * 0.03;
	float run = floor(u); float f = u - run;
	tear = min(f, 1.0 - f) / runs;
	id = hash(vec2(sheet * 1.31, run * 2.17));
	float out_ = 0.35 + 0.65 * hash(vec2(run * 3.7, sheet * 1.9));
	float edge = 1.0 - pow(abs(in_sheet * 2.0 - 1.0), 3.0);
	float dent = kink(p.x * 19.0 + sheet * 5.0, sheet) * 0.3 * edge;
	// most sheets are pressed from several thin ones: fine grooves along them
	float leaves = floor(1.0 + hash(vec2(sheet, 11.0)) * 4.0); float leaf = fract(in_sheet * leaves + kink(p.x * 5.0, sheet + 40.0) * 0.5);
	float groove = leaves > 1.5 ? 1.0 - smoothstep(0.0, 0.2, min(leaf, 1.0 - leaf)) : 0.0;
	return edge * (out_ - dent) * (1.0 - groove * 0.45 * (1.0 - smoothstep(0.08, 0.28, px * leaves))) * smoothstep(-0.006, 0.005, tear);
}
// the lid: crumpled panels between straight creases
float lid(vec2 p, out float id) {
	vec2 i = floor(p * 2.2); float best = 9.0; float next = 9.0; id = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) {
		vec2 c = i + vec2(float(x), float(y)); float d = distance(p * 2.2, c + vec2(hash(c), hash(c + 17.0)));
		if (d < best) { next = best; best = d; id = hash(c + 5.0); } else if (d < next) next = d;
	}
	return min((next - best) * 1.6, 1.0) * 0.6 + kink(p.x * 9.0 + p.y * 4.0, floor(id * 50.0)) * 0.25;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = COLOR;
}

void fragment() {
	vec3 n = normalize(wnrm);
	float top = smoothstep(0.7, 0.85, abs(n.y));
	vec2 p = vec2(wpos.x + wpos.z, wpos.y);
	float in_sheet; float tear; float id; float a; float b; float c;
	float px = fwidth(p.y) * layers;
	float h = side(p, px, in_sheet, tear, id);
	const float reach = 0.003;
	float far = smoothstep(0.15, 0.7, px + fwidth(p.x) * 2.0);      // sheets thinner than a pixel melt into their average
	vec2 slope = vec2(side(p + vec2(reach, 0.0), px, a, b, c) - h, side(p + vec2(0.0, reach), px, a, b, c) - h) / reach * 0.022;
	slope = clamp(slope, vec2(-1.4), vec2(1.4)) * (1.0 - far);
	float grain = noise(p * vec2(38.0, 170.0)); float blot = noise(p * vec2(7.0, 26.0) + id * 40.0);
	vec3 paint = pick(id) * (0.78 + 0.34 * blot);
	paint *= mix(vec3(1.0), tint.rgb * 1.4, 0.2);
	// the fold that catches every knock is bare; paint has flaked in blots
	float worn = smoothstep(0.62, 0.95, h + (grain - 0.5) * 0.5) * 0.6;
	float flake = smoothstep(0.7, 0.74, blot * 0.75 + grain * 0.25);
	float bare = max(worn, flake * 0.8);
	float gap = 1.0 - smoothstep(0.05, 0.42, h);
	float rust = smoothstep(0.5, 0.68, noise(p * vec2(2.1, 5.0) + 3.0) * 0.62 + noise(p * vec2(21.0, 60.0)) * 0.3 + gap * 0.12 + flake * 0.08);
	vec3 col = mix(paint, steel * (0.72 + 0.4 * grain), bare);
	col = mix(col, mix(rust_a, rust_b, grain * 0.6 + blot * 0.4), rust * 0.85);
	float shade = 1.0 - gap * 0.86;
	// the lid
	float id2; float h2 = lid(wpos.xz, id2); float skip;
	vec2 q = wpos.xz;
	vec2 slope2 = vec2(lid(q + vec2(reach, 0.0), skip) - h2, lid(q + vec2(0.0, reach), skip) - h2) / reach * 0.03;
	slope2 = clamp(slope2, vec2(-0.8), vec2(0.8)) * (1.0 - smoothstep(0.02, 0.12, fwidth(q.x) + fwidth(q.y)));
	float g2 = noise(q * 60.0); float b2 = noise(q * 6.0 + id2 * 9.0);
	float rust2 = smoothstep(0.4, 0.78, b2 * 0.6 + noise(q * 2.0) * 0.4 + g2 * 0.05);
	vec3 col2 = mix(mix(pick(id2) * (0.75 + 0.35 * b2), steel * 0.85, smoothstep(0.72, 0.78, g2 * 0.4 + b2 * 0.6) * 0.7), mix(rust_a, rust_b, g2), rust2 * 0.85);
	float shade2 = 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.14, h2));

	shade = mix(shade, 0.72, far);
	ALBEDO = mix(col * shade, col2 * shade2, top);
	float r = mix(rust, rust2, top); float m = mix(bare, 0.3, top);
	METALLIC = clamp(0.35 + m * 0.5 - r * 0.45, 0.0, 1.0);
	ROUGHNESS = clamp(0.5 - m * 0.12 + r * 0.38 + mix(gap, 0.0, top) * 0.3 + far * 0.1, 0.25, 1.0);
	AO = mix(1.0 - gap * 0.7 * (1.0 - far), shade2, top); AO_LIGHT_AFFECT = 0.5;
	// `along` grows with x and z both: its direction on this face
	vec3 dir = vec3(1.0, 0.0, 1.0); dir -= n * dot(dir, n);
	vec3 bent = n - (dir * slope.x + vec3(0.0, 1.0, 0.0) * slope.y) * (1.0 - top) - vec3(slope2.x, 0.0, slope2.y) * top;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bent), 0.0)).xyz);
}
