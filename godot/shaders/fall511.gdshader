// Waterfall sheets (fall511, in place of fall_hd.gdshader; swapped in by scripts/level/gardens/gardens_look.gd).
// fall_hd multiplied TIME by a speed that grows down the sheet, so the streaks were squeezed tighter every second: after about a
// minute the falls were white grain. Here the pattern is laid out in seconds of falling, not metres: it moves at one steady rate,
// stretches where the water is fast, and looks the same after an hour. Uses the kit's QuadMesh UVs (x across, y down).
// It does not read the screen picture (fall_hd did), so a waterfall in view no longer asks for a copy of the frame by itself.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled;

uniform vec3 body_col : source_color = vec3(0.24, 0.55, 0.6);
uniform vec3 white_col : source_color = vec3(0.93, 0.97, 1.0);
uniform float v0 = 2.6;          // metres a second over the lip
uniform float g = 5.0;           // gentler than real gravity: a tall slow fall
varying flat float hgt;          // the sheet's height in metres

float h2(vec2 p) { p = fract(mod(p, 512.0) * vec2(0.1234, 0.4562)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
// noise that settles to its middle value where a cell gets smaller than a pixel, so it cannot sparkle
float nf(vec2 p, vec2 w) { return mix(n2(p), 0.5, smoothstep(0.4, 1.0, max(w.x, w.y))); }

void vertex() { hgt = abs(VERTEX.y) * 2.0; }

void fragment() {
	float d = UV.y * hgt;                                        // metres fallen
	float s = (sqrt(v0 * v0 + 2.0 * g * d) - v0) / g - TIME;     // seconds of falling: steady flow
	float x = UV.x;
	vec2 fw = vec2(fwidth(x), fwidth(UV.y) * hgt / sqrt(v0 * v0 + 2.0 * g * d));
	x += (n2(vec2(s * 1.3, 4.0)) - 0.5) * 0.05 * UV.y;           // the whole sheet drifts a little as it falls
	float s1 = nf(vec2(x * 11.0, s * 2.4), fw * vec2(11.0, 2.4));
	float s2 = nf(vec2(x * 27.0 + 3.0, s * 6.0), fw * vec2(27.0, 6.0));
	float s3 = nf(vec2(x * 58.0 + 9.0, s * 13.0), fw * vec2(58.0, 13.0));
	float streak = s1 * 0.5 + s2 * 0.32 + s3 * 0.18;
	// ragged sides, more so further down, and the sheet parting into strands and spray
	float down = smoothstep(0.05, 0.9, UV.y);
	float wob = (n2(vec2(s * 4.0, 1.0)) - 0.5) * mix(0.05, 0.16, down);
	float wob2 = (n2(vec2(s * 4.0, 11.0)) - 0.5) * mix(0.05, 0.16, down);
	float side = smoothstep(0.0, 0.12, UV.x + wob - 0.03) * smoothstep(1.0, 0.88, UV.x - wob2 + 0.03);
	float fade = smoothstep(1.0, 0.4, UV.y);
	float white_ = smoothstep(0.40, 0.72, streak + down * 0.16);
	float gap = smoothstep(0.30, 0.50, streak + 0.24 * (1.0 - down));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((s2 - 0.5) * 0.5, 0.0, (s1 - 0.5) * 0.5, 0.0)).xyz);
	vec3 col = mix(body_col, white_col, white_);
	ALBEDO = col * 0.65;
	EMISSION = col * mix(0.22, 0.34, white_);                    // it lets light through: never as dark as the rock behind it
	ROUGHNESS = mix(0.12, 0.55, white_);
	SPECULAR = 0.5;
	BACKLIGHT = vec3(0.4);
	ALPHA = clamp(side * fade * gap * mix(0.5, 0.92, white_), 0.0, 1.0);
}
