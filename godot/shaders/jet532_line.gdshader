shader_type spatial;
render_mode unshaded, shadows_disabled;
// jet532: the tow line. A 1 m cylinder stretched along Y: two bright strands twisted round each other, the twist running
// along the line; far off, where the strands would be finer than a pixel, it settles to their average.
uniform vec3 col : source_color = vec3(1.0, 0.8, 0.35);
uniform float power = 3.0;
varying float along;

void vertex() { along = VERTEX.y * length(MODEL_MATRIX[1].xyz); }

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float a = UV.x * 12.566 + along * 60.0;
	float strand = abs(sin(a * 0.5));
	float seen = 1.0 - smoothstep(0.25, 0.9, fwidth(along) * 60.0);
	strand = mix(0.8, smoothstep(0.05, 0.8, strand), seen);
	float shine = pow(face, 3.0);
	ALBEDO = mix(col * power * 0.5, mix(col, vec3(1.0, 0.95, 0.8), shine * 0.5) * power * 1.05, strand * mix(0.45, 1.0, face));
}
