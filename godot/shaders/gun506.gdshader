shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// gun506: worn paint and metal for Vesk's guns, which have no texture coordinates. Everything is worked out from the
// gun's own space, so the pattern rides with it. Edges (where the surface bends quickly) rub down to bare metal, paint
// gets fine scratches, dull patches and grime underneath, shells get thin panel seams. Each layer fades out once it is
// smaller than a pixel, so nothing sparkles at a distance.
uniform vec3 tint : source_color = vec3(0.8);
uniform float metal = 0.4;
uniform float rough = 0.4;
uniform float wear = 1.0;      // how readily edges rub bare
uniform float seams = 0.0;     // 1: panel seams along the barrel
uniform float grain = 1.0;     // fine scratches
uniform vec3 bare : source_color = vec3(0.62, 0.61, 0.6);
uniform sampler2D scratch_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 op;
varying vec3 on;

float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float noise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { op = VERTEX; on = NORMAL; }

void fragment() {
	vec3 n = normalize(on);
	float px = max(length(dFdx(op)), length(dFdy(op)));                 // metres a pixel covers
	float bend = max(length(dFdx(n)), length(dFdy(n))) / max(px, 1e-5); // 1 / radius of the surface here
	float fine = 1.0 - smoothstep(0.002, 0.006, px);
	float broad = 1.0 - smoothstep(0.008, 0.03, px);
	vec3 tp = mat3(vec3(0.76, 0.42, -0.5), vec3(-0.3, 0.9, 0.31), vec3(0.58, -0.09, 0.81)) * op;   // turned, so the noise cells don't line up with flat sides
	float n1 = mix(0.5, noise3(tp * 17.0) * 0.65 + noise3(tp * 41.0) * 0.35, broad);
	float n2 = mix(0.5, noise3(tp * 120.0), fine);
	// scratches: the paint texture seen along whichever way the surface faces
	vec3 an = abs(n);
	vec2 uv = an.x > an.y && an.x > an.z ? op.zy : (an.y > an.z ? op.zx : op.xy);
	float sc = texture(scratch_tex, uv * 3.1).g;
	float line = smoothstep(0.945, 0.985, sc) * grain * fine;
	// bare edges
	float edge = smoothstep(16.0, 42.0, bend) * (1.0 - smoothstep(0.006, 0.02, px));
	float rub = smoothstep(0.62, 0.78, edge * 0.62 + n1 * 0.34 + n2 * 0.22 - 0.1) * wear;
	// grime in broad patches and underneath
	float dirt = smoothstep(0.45, 0.8, n1 * 0.85 + n2 * 0.15) * 0.17 + smoothstep(0.2, -0.9, n.y) * 0.16;
	vec3 col = tint * (1.05 - dirt) ;
	col = mix(col, mix(col, bare, 0.5), line * 0.6);
	// panel seams
	float sz = abs(fract(op.z / 0.115 + 0.31) - 0.5) * 0.115;
	float cut = (1.0 - smoothstep(0.0012, 0.0012 + max(px, 0.0004), sz)) * seams * (1.0 - smoothstep(0.003, 0.008, px)) * step(an.z, 0.6);
	col = mix(col, bare * (0.75 + 0.35 * n2), rub);
	col *= 1.0 - 0.6 * cut;
	ALBEDO = col;
	METALLIC = mix(metal, 0.85, rub);
	ROUGHNESS = clamp(mix(rough * (0.85 + dirt * 1.3) + (n1 - 0.5) * 0.16, 0.34 + 0.15 * n2, rub) + cut * 0.3 - line * 0.1, 0.12, 1.0);
	SPECULAR = 0.5;
	AO = 1.0 - 0.5 * cut;
}
