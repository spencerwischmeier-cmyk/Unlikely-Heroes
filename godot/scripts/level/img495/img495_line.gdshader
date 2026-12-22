shader_type spatial;
// img495: a plain painted piece (flat colour, opaque) that never gets thinner than one pixel on screen, so far pipes, rods
// and cables stay whole lines under TAA instead of breaking into dashes. Drawn in place of the piece's own
// StandardMaterial3D (img495.gd copies its values); up close, and in shadow passes, nothing moves.
uniform vec4 albedo : source_color = vec4(1.0);
uniform float vcol = 0.0;          // 1 = vertex colour (sRGB) times albedo
uniform float vcol_srgb = 1.0;
uniform float rough = 0.7;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform vec2 p222_fade = vec2(0.0, -1.0);   // pop222's distance dither (near, far), measured the same way
uniform vec3 size = vec3(0.0);     // the mesh's own size and middle (line-like instances are found per instance)
uniform vec3 mid = vec3(0.0);
uniform float tube = 0.0;          // > 0: a built cable of this radius, widened along its normals instead
varying float cam_d;
void vertex() {
	cam_d = length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (abs(PROJECTION_MATRIX[2][3]) > 0.5) {      // perspective: the view, not the sun's shadow map
		float k = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);     // metres per pixel per metre of depth
		if (tube > 0.0) {
			float z = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
			VERTEX += NORMAL * clamp(0.5 * k * z - tube, 0.0, tube * 7.0);
		} else {
			vec3 e = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)) * size;
			vec3 ax = (e.x >= e.y && e.x >= e.z) ? vec3(1.0, 0.0, 0.0) : (e.y >= e.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0));
			vec3 across = e * (1.0 - ax);
			float thin = max(across.x, max(across.y, across.z));
			if (thin > 0.0 && thin <= 0.15 && dot(e, ax) >= thin * 8.0) {
				vec3 on_axis = mix(mid, VERTEX, ax);
				float z = -(MODELVIEW_MATRIX * vec4(on_axis, 1.0)).z;
				VERTEX = on_axis + (VERTEX - on_axis) * clamp(k * z / thin, 1.0, 8.0);
			}
		}
	}
}
void fragment() {
	if (p222_fade.y > 0.0 && cam_d > p222_fade.x) {
		float f = clamp((p222_fade.y - cam_d) / max(0.01, p222_fade.y - p222_fade.x), 0.0, 1.0);
		if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > f) discard;
	}
	vec3 c = COLOR.rgb;
	c = mix(c, mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045))), vcol_srgb);
	ALBEDO = albedo.rgb * mix(vec3(1.0), c, vcol);
	ROUGHNESS = rough; METALLIC = metal; SPECULAR = spec;
}
