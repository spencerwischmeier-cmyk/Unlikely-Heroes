shader_type spatial;
// f1007: a plain glowing strip (flat colour, opaque) in a joined batch, held a pixel wide on screen by g630's rule for painted rods. Drawn in place of the strip's own StandardMaterial3D (f1007.gd copies its values). Up close and in shadows nothing moves.
uniform vec4 albedo : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 glow : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float vcol = 0.0;
uniform float vcol_srgb = 1.0;
uniform float rough = 1.0;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform vec2 p222_fade = vec2(0.0, -1.0);   // pop222's distance dither (near, far)
varying float cam_d;
#include "res://scripts/level/g630/g630_thin.gdshaderinc"
void vertex() {
	cam_d = length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (abs(PROJECTION_MATRIX[2][3]) > 0.5) VERTEX = g630_thin(VERTEX, CUSTOM0, MODEL_MATRIX, MODELVIEW_MATRIX, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
}
void fragment() {
	if (p222_fade.y > 0.0 && cam_d > p222_fade.x) {
		float f = clamp((p222_fade.y - cam_d) / max(0.01, p222_fade.y - p222_fade.x), 0.0, 1.0);
		if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > f) discard;
	}
	vec3 c = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) c = mix(c, mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045))), vcol_srgb);
	ALBEDO = albedo.rgb * mix(vec3(1.0), c, vcol);
	ROUGHNESS = rough; METALLIC = metal; SPECULAR = spec;
	EMISSION = glow.rgb * energy;
}
