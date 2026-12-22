// img495: a line-like box or cylinder piece (at most 15 cm thick, 8 times as long) kept at least one pixel wide on screen.
// v: the vertex; box, centre: the mesh's own size and middle; k: metres per pixel per metre of depth. Returns the vertex to draw.
vec3 img495_thin(vec3 v, vec3 box, vec3 centre, mat4 model, mat4 modelview, float k) {
	vec3 e = vec3(length(model[0].xyz), length(model[1].xyz), length(model[2].xyz)) * box;
	vec3 ax = (e.x >= e.y && e.x >= e.z) ? vec3(1.0, 0.0, 0.0) : (e.y >= e.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0));
	vec3 across = e * (1.0 - ax);
	float thin = max(across.x, max(across.y, across.z));
	if (thin > 0.0 && thin <= 0.15 && dot(e, ax) >= thin * 8.0) {
		vec3 on_axis = mix(centre, v, ax);
		float z = -(modelview * vec4(on_axis, 1.0)).z;
		return on_axis + (v - on_axis) * clamp(k * z / thin, 1.0, 8.0);
	}
	return v;
}
