// img496: an opaque StandardMaterial3D's look plus a close-up layer, for surfaces whose own texture is too coarse (or
// missing) at arm's length. Everything it adds fades out from 5 to 12 m, so the far picture is the original's:
//   - an unsharp pass on the piece's own texture (edges already in it read crisper when it is magnified)
//   - two scales of a shared fine texture (r = shade, g b = slope, a = gloss; all average to "no change"), laid on by
//     object position in metres, so it can't stretch and stays put on moving pieces
// img496.gd puts a variant's #defines in front: TRI (world triplanar base), OBJ (with TRI: in object space), DET (wall90's
// grime layer over the albedo; both for img497's railings), TWO (two-sided), FADE (pop222's distance
// dither), VCOL (vertex colour), THIN (img495's one-pixel minimum width), RODS (the same for rods
// welded into a joined mesh, g630), COAT (clearcoat paint, also for g630).
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_r : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tex_m : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
#ifdef DET
uniform sampler2D tex_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
#endif
uniform vec4 ch_r = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 ch_m = vec4(0.0, 0.0, 1.0, 0.0);
uniform float rough = 1.0;
uniform float metal = 0.0;
uniform float spec = 0.5;
#ifdef COAT
uniform vec2 coat = vec2(0.0);       // clearcoat and its roughness
#endif
uniform float nrm = 0.0;             // the piece's own normal map depth (0 = it has none)
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_off = vec3(0.0);
uniform float tri_sharp = 1.0;
uniform float vcol_srgb = 0.0;
uniform vec2 p222_fade = vec2(0.0, -1.0);
uniform vec3 size = vec3(1.0);
uniform vec3 mid = vec3(0.0);
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float d_shade = 0.5;
uniform float d_bump = 0.5;
uniform float d_gloss = 0.3;
uniform float d_tile = 0.7;          // metres across one repeat of the finer pass
uniform float d_sharp = 0.5;
uniform vec2 d_range = vec2(5.0, 12.0);   // metres over which the fine layer fades out
uniform float d_edge = 0.0;          // uv567: how many sizes down the sharpening compares with, counted from the size on screen (0 = a plain bias, which does nothing once the texture is magnified past its own size)
uniform float d_two = 0.8;           // how much of the coarser second pass
uniform float d_drift = 0.0;         // soft hand-sized shade changes, for pieces with no texture at all

varying vec3 opos;
varying vec3 onrm;
varying float cam_d;
varying vec3 tpos;
varying vec3 tpow;
#ifdef THIN
#include "res://scripts/level/img495/img495_thin.gdshaderinc"
#endif
#ifdef RODS
#include "res://scripts/level/g630/g630_thin.gdshaderinc"
#endif

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	opos = VERTEX * sc;
	onrm = NORMAL / max(sc, vec3(1e-5));
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cam_d = length(w - MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
#ifdef TRI
#ifdef OBJ
	mat3 to_obj = mat3(1.0);
	vec3 n = NORMAL;
	tpos = (VERTEX * uv_scale + uv_off) * vec3(1.0, -1.0, 1.0);
#else
	mat3 to_obj = inverse(MODEL_NORMAL_MATRIX);
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	tpos = (w * uv_scale + uv_off) * vec3(1.0, -1.0, 1.0);
#endif
	tpow = pow(abs(n), vec3(tri_sharp)); tpow /= dot(tpow, vec3(1.0));
	// the same frame BaseMaterial3D gives a triplanar normal map
	TANGENT = to_obj * normalize(vec3(0.0, 0.0, -1.0) * abs(n.x) + vec3(1.0, 0.0, 0.0) * (abs(n.y) + abs(n.z)));
	BINORMAL = to_obj * normalize(vec3(0.0, 1.0, 0.0) * (abs(n.x) + abs(n.z)) + vec3(0.0, 0.0, -1.0) * abs(n.y));
#else
	UV = UV * uv_scale.xy + uv_off.xy;
#endif
#ifdef THIN
	if (abs(PROJECTION_MATRIX[2][3]) > 0.5) VERTEX = img495_thin(VERTEX, size, mid, MODEL_MATRIX, MODELVIEW_MATRIX, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
#endif
#ifdef RODS
	if (abs(PROJECTION_MATRIX[2][3]) > 0.5) VERTEX = g630_thin(VERTEX, CUSTOM0, MODEL_MATRIX, MODELVIEW_MATRIX, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
#endif
}

#ifdef TRI
vec4 base_tex(sampler2D t, vec2 uv, float bias) {
	return texture(t, tpos.xy, bias) * tpow.z + texture(t, tpos.xz, bias) * tpow.y + texture(t, tpos.zy * vec2(-1.0, 1.0), bias) * tpow.x;
}
#else
vec4 base_tex(sampler2D t, vec2 uv, float bias) { return texture(t, uv, bias); }
#endif

// one scale of the fine texture: shade and gloss in xy, and the slope (object space) added to `g`
vec2 fine(vec3 p, vec3 w, inout vec3 g) {
	vec4 x = texture(detail, p.zy) - 0.5; vec4 y = texture(detail, p.xz) - 0.5; vec4 z = texture(detail, p.xy) - 0.5;
	g += vec3(0.0, x.b, x.g) * w.x + vec3(y.g, 0.0, y.b) * w.y + vec3(z.g, z.b, 0.0) * w.z;
	return x.ra * w.x + y.ra * w.y + z.ra * w.z;
}

void fragment() {
#ifdef FADE
	if (cam_d > p222_fade.x) {
		float f = clamp((p222_fade.y - cam_d) / max(0.01, p222_fade.y - p222_fade.x), 0.0, 1.0);
		if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > f) discard;
	}
#endif
	float near = 1.0 - smoothstep(d_range.x, d_range.y, cam_d);
	vec3 c = base_tex(tex_a, UV, 0.0).rgb;
#ifndef TRI
	if (d_edge > 0.0) {
		vec2 px = vec2(textureSize(tex_a, 0));
		vec2 ux = dFdx(UV) * px; vec2 uy = dFdy(UV) * px;
		float lod = max(0.0, 0.5 * log2(max(max(dot(ux, ux), dot(uy, uy)), 1e-8)));
		if (near > 0.0) {      // real edges only: faint stains in plain paint stay faint
			vec3 d = c - textureLod(tex_a, UV, lod + d_edge).rgb;
			float big = max(abs(d.r), max(abs(d.g), abs(d.b))) / (max(c.r, max(c.g, c.b)) + 0.05);
			c = clamp(c + d * d_sharp * near * smoothstep(0.06, 0.3, big), c * 0.5, c * 1.6 + 0.02);
		}
	} else
#endif
	if (near > 0.0) c = clamp(c + (c - base_tex(tex_a, UV, 1.5).rgb) * d_sharp * near, c * 0.5, c * 1.6 + 0.02);
	c *= albedo.rgb;
#ifdef DET
	c *= base_tex(tex_d, UV, 0.0).rgb;
#endif
#ifdef VCOL
	vec3 v = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) v = mix(v, mix(pow((v + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), v * (1.0 / 12.92), lessThan(v, vec3(0.04045))), vcol_srgb);
	c *= v;
#endif
	float r = dot(base_tex(tex_r, UV, 0.0), ch_r) * rough;
	METALLIC = dot(base_tex(tex_m, UV, 0.0), ch_m) * metal;
	SPECULAR = spec;
	vec3 n = NORMAL;
	if (nrm > 0.0) {
		vec3 t = vec3(base_tex(tex_n, UV, 0.0).xy * 2.0 - 1.0, 0.0);
		t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
		n = normalize(mix(NORMAL, TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z, nrm));
	}
	if (near > 0.0) {
		vec3 w = pow(abs(normalize(onrm)), vec3(4.0)); w /= w.x + w.y + w.z;
		vec3 g = vec3(0.0);
		vec2 a = fine(opos / d_tile, w, g);
		if (d_two > 0.0) a += fine(opos / (d_tile * 3.3) + 0.37, w, g) * d_two;
		vec3 junk = vec3(0.0);
		if (d_drift > 0.0) a.x += fine(opos / (d_tile * 11.0) + 0.71, w, junk).x * d_drift;
		c *= max(1.0 + a.x * d_shade * near, 0.2);
		r += a.y * d_gloss * near;
		vec3 gv = mat3(VIEW_MATRIX) * (mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz)) * g);
		n = normalize(n + (gv - n * dot(gv, n)) * d_bump * near);
	}
#ifdef COAT
	CLEARCOAT = coat.x; CLEARCOAT_ROUGHNESS = coat.y;
#endif
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.04, 1.0);
}
