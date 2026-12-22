// g630: thin rods inside a joined prop kept at least a pixel wide on screen. at: the vertex; way: CUSTOM0, which g630_thin.gd
// works out: xyz = the way out from the rod's middle, w = half its thickness (0 = not part of a thin rod).
// k: metres per pixel per metre of depth. Never more than 3.5 times as thick: a scroll or hoop must not close up far off.
uniform float g630_min = 1.0;        // pixels (the bench turns it to 0)
vec3 g630_thin(vec3 at, vec4 way, mat4 model, mat4 modelview, float k) {
	if (way.w <= 0.0) return at;
	float s = length(model[0].xyz);
	float r = way.w * s;
	float px = -(modelview * vec4(at, 1.0)).z * k;
	return at + way.xyz * clamp(0.5 * g630_min * px - r, 0.0, 2.5 * r) / s;
}
