shader_type spatial;
// sil286: an edge that only adds contrast where an enemy's outline is losing it. Drawn as a second pass over the enemy's
// own livery mesh after the scene: near the silhouette it looks at the enemy's drawn pixel and at the backdrop just
// outside the outline (a few pixels out along the screen-space normal). When the two are close in value it lays a band
// that pushes the outline away from the backdrop: darker than the enemy over a bright backdrop (sky, sunlit tiles, pale
// walls), lighter over a dark one (steel, shade). Where they already differ it does nothing. Unshaded, no flashing.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float k = 0.75;      // band opacity at most
uniform float w = 0.55;      // where the band starts, in 1 - N.V
uniform float reach = 3.0;   // pixels out to read the backdrop
uniform bool dbg = false;     // (dev) paint the band magenta wherever it could act

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float band = smoothstep(w, w + 0.2, f);
	if (band <= 0.001) discard;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 n = vec2(NORMAL.x, -NORMAL.y);
	n = length(n) > 0.001 ? normalize(n) : vec2(0.0, 1.0);
	vec3 me = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec3 bg = textureLod(screen, SCREEN_UV + n * px * reach * (1.0 + 2.0 * (1.0 - band)), 0.0).rgb;
	float lm = lum(me);
	float lb = lum(bg);
	// value gap in a perceptual-ish scale (sqrt of linear luminance)
	float gap = abs(sqrt(lb) - sqrt(lm));
	float need = 1.0 - smoothstep(0.06, 0.2, gap);
	vec3 col = lb > lm ? me * 0.3 : mix(me, vec3(1.0), 0.55);
	ALBEDO = col;
	ALPHA = clamp(k * band * need, 0.0, 0.9);
	if (dbg) { ALBEDO = mix(vec3(0.0, 1.0, 0.0), vec3(1.0, 0.0, 1.0), need); ALPHA = band; }
}
