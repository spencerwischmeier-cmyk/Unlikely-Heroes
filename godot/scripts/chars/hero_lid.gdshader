shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Fur eyelids over the pilot's eyes (scripts/chars/hero_face.gd). One sphere draws both lids: the upper lid
// covers everything above `up_edge`, the lower lid everything below `lo_edge`, with a dark lash line on each edge.
// `tilt` turns the upper edge (+ = inner corner down, an angry/determined look); `side` mirrors it per eye.
uniform float up_edge = 0.7;
uniform float lo_edge = -0.75;
uniform float tilt = 0.0;
uniform float side = 1.0;
uniform vec3 fur : source_color = vec3(0.32, 0.38, 0.44);
varying vec3 op_v;
void vertex() { op_v = VERTEX; }
void fragment() {
	vec3 op = normalize(op_v);
	if (op.z < -0.1) discard;
	float yu = op.y + op.x * side * tilt;
	float yl = op.y - op.x * side * tilt * 0.3;
	bool upper = yu > up_edge;
	bool lower = yl < lo_edge;
	if (!upper && !lower) discard;
	float edge = upper ? (yu - up_edge) : (lo_edge - yl);
	vec3 c = fur * mix(0.75, 1.0, smoothstep(0.0, 0.25, op.z));
	c = mix(vec3(0.06, 0.07, 0.09), c, smoothstep(0.0, 0.09, edge));
	ALBEDO = c;
	ROUGHNESS = 0.85;
}
