// g661: tells TAA "nothing here was here a frame ago". Godot runs vertex() twice, first with last frame's camera and time to find
// how far each pixel moved. In that first run the thing is put far off screen, so TAA takes its pixels fresh, and the pixels it
// just left too (their last known speed was huge): no trail. g661.gd sets the camera's far plane to one of two values in turn;
// g661_was is near / (far - near) of the frame before, which is how the first run is told from the second. 0 = off.
// The drawn picture never moves. (Not the near plane: the sun's shadow edges shimmer with it, by rounding. They don't use far.)
global uniform float g661_was;

vec3 g661_fresh(vec3 at, mat4 proj, mat4 modelview) {
	if (g661_was <= 0.0 || abs(proj[2][3]) < 0.5 || abs(proj[2][2] / g661_was - 1.0) > 0.012) return at;
	return (inverse(modelview) * vec4(6.0 / proj[0][0], 0.0, -1.0, 1.0)).xyz;
}
