// g634: open bar grating on one flat sheet. UV is in metres: bearing bars stand across x, thin cross rods across y.
// For each pixel the eye's ray is followed down between the bars: it meets a bar's top, a bar's side, or the pan below.
// Every edge is averaged over the pixel, and past the distance where bars are finer than pixels the sheet takes their mean.
shader_type spatial;
render_mode cull_back;
uniform vec3 steel : source_color = vec3(0.52, 0.56, 0.6);
uniform vec3 pan : source_color = vec3(0.15, 0.17, 0.2);
uniform float pitch = 0.048;
uniform float bar = 0.011;
uniform float rod_pitch = 0.12;
uniform float rod = 0.012;
uniform float depth = 0.04;

// share of the pixel (f wide) covered by a stripe of width w every p, centred on 0
float stripe(float x, float p, float w, float f) {
	f = max(f, 1e-5);
	float a = (x - f * 0.5) / p + w / p * 0.5, b = (x + f * 0.5) / p + w / p * 0.5, d = w / p;
	return clamp((floor(b) * d + min(fract(b), d) - floor(a) * d - min(fract(a), d)) * p / f, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV;
	vec2 fw = fwidth(UV);
	vec3 v = -VIEW;
	float dz = max(-dot(v, NORMAL), 0.05);
	vec2 s = vec2(dot(v, normalize(TANGENT)), dot(v, normalize(BINORMAL))) / dz;      // how far the ray drifts per metre down
	float bt = stripe(p.x, pitch, bar, fw.x);
	float rt = stripe(p.y, rod_pitch, rod, fw.y);
	// the bar the ray runs into: its side, if it gets there before the pan
	float u = mod(p.x + pitch * 0.5, pitch) - pitch * 0.5;
	float gap = (s.x > 0.0 ? mod(-u, pitch) : mod(u, pitch)) - bar * 0.5;
	float t = max(gap, 0.0) / max(abs(s.x), 1e-4);
	float side = 1.0 - smoothstep(depth * 0.92, depth * 1.08, t);
	float down = clamp(t / depth, 0.0, 1.0);
	vec3 sidec = steel * mix(0.62, 0.2, down);
	vec2 q = p + s * depth;
	float panr = stripe(q.y, rod_pitch, rod * 2.6, fw.y);      // the rods' shade on the pan
	vec3 low = mix(pan * (1.0 - 0.45 * panr), sidec, side);
	// far off: the same shares, evenly
	float far = smoothstep(0.35, 0.9, fw.x / pitch);
	float wall = clamp(abs(s.x) * depth / (pitch - bar), 0.0, 1.0);
	low = mix(low, mix(pan * 0.9, steel * mix(0.62, 0.41, wall), wall), far);
	float idx = floor(p.x / pitch + 0.5);
	float tone = 1.0 + (fract(sin(idx * 12.9898) * 43758.5) - 0.5) * 0.22 * (1.0 - far);
	float top = max(bt, rt * 0.85);
	ALBEDO = mix(low, steel * tone, top);
	METALLIC = 0.55 * top;
	ROUGHNESS = mix(0.8, 0.42, top);
	AO = mix(0.55, 1.0, top);
	AO_LIGHT_AFFECT = 0.4;
}
