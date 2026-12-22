// vfx498: a flat blast mark (scorch, shock ring) drawn onto the floor that is really there. The mesh is a box as wide as
// the mark; each pixel looks up the surface behind it, and is painted only where that surface lies within a few
// centimetres of the mark's own plane. So a mark never hangs in the air past a ledge, and isn't cut by an uneven floor.
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float up = 0.06;      // metres above / below the mark's plane that still take the mark
uniform float down = 0.24;
instance uniform float gone = 0.0;      // 0 = full, 1 = faded out (a node's own transparency doesn't reach this shader)
uniform float near_a = 0.3;   // fades out this close to the lens (as cam269 does for the flat card)
uniform float near_b = 1.2;

varying flat vec3 v_o;
varying flat vec3 v_x;
varying flat vec3 v_y;
varying flat vec3 v_z;

void vertex() {
	float zl = max(length(MODEL_MATRIX[2].xyz), 0.0001);
	VERTEX.z = (VERTEX.z > 0.0 ? up : -down) / zl;      // the box is as thick as the reach, whatever the mark's size
	v_o = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_x = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	v_y = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	v_z = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
}

void fragment() {
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec3 r = p.xyz / p.w - v_o;
	vec2 q = vec2(dot(r, v_x) / dot(v_x, v_x), dot(r, v_y) / dot(v_y, v_y));
	float h = dot(r, v_z);
	if (abs(q.x) > 0.5 || abs(q.y) > 0.5 || h > up || h < -down) discard;
	float a = textureLod(tex, vec2(q.x + 0.5, 0.5 - q.y), 0.0).a;
	a *= 1.0 - smoothstep(up * 0.6, up, h);
	a *= smoothstep(-down, -down * 0.6, h);
	a *= smoothstep(near_a, near_b, length(p.xyz / p.w));
	ALBEDO = albedo.rgb;
	ALPHA = albedo.a * a * (1.0 - gone);
}
