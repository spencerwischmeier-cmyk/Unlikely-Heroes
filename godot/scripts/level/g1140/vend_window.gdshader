shader_type spatial;
// g1140: the lit window of a vending machine (react44's "vend_glass" box). It was one flat blue sheet; now one looks through the glass
// at shelves of cans and bottles. All of it is drawn on the same box: no extra mesh, texture or draw. Object space, front is +Z.
uniform vec2 mid = vec2(-0.05, 1.18);       // middle of the window
uniform vec2 half_size = vec2(0.36, 0.525);
uniform float face_z = 0.335;
uniform vec3 lit : source_color = vec3(0.78, 0.93, 1.0);
varying vec3 pos;
varying vec3 eye;
varying float front;
const float ROW = 0.21;       // shelf to shelf
const float COL = 0.12;       // can to can

void vertex() {
	pos = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	front = NORMAL.z;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }

vec3 paint_of(float h) {
	if (h < 0.22) return vec3(0.62, 0.05, 0.04);
	if (h < 0.42) return vec3(0.80, 0.42, 0.03);
	if (h < 0.62) return vec3(0.05, 0.38, 0.16);
	if (h < 0.82) return vec3(0.04, 0.17, 0.52);
	return vec3(0.72, 0.68, 0.58);
}

void fragment() {
	vec2 p = pos.xy - mid;
	float px = max(length(fwidth(p)) * 0.7, 0.0005);
	vec3 dir = normalize(pos - eye);
	vec3 st = dir / max(-dir.z, 0.15);                  // step per metre of depth
	// back wall
	vec2 b = p + st.xy * 0.26;
	vec3 col = vec3(0.10, 0.15, 0.19) * (0.7 + 0.5 * smoothstep(-0.5, 0.5, b.y));
	col = mix(col, vec3(0.05, 0.07, 0.09), step(half_size.x, abs(b.x)));
	// shelf boards, seen from above or below
	float row0 = floor((p.y + half_size.y) / ROW);
	float edge = (st.y < 0.0 ? row0 : row0 + 1.0) * ROW - half_size.y;
	float t = (edge - p.y) / (abs(st.y) < 0.001 ? 0.001 : st.y);
	if (t > 0.0 && t < 0.26) col = (st.y < 0.0 ? vec3(0.34, 0.40, 0.44) : vec3(0.10, 0.12, 0.14)) * (1.0 - 2.4 * t);
	// a row of cans (even shelves) or bottles (odd shelves)
	vec2 q = p + st.xy * 0.09;
	vec2 id = floor(vec2(q.x / COL, (q.y + half_size.y) / ROW));
	vec2 f = vec2((fract(q.x / COL) - 0.5) * COL, fract((q.y + half_size.y) / ROW) * ROW);
	bool same = id.y == row0 && abs(q.x) < half_size.x - 0.01;
	float h = hash(id + 3.7);
	bool bottle = mod(id.y, 2.0) > 0.5;
	float top = bottle ? 0.165 : 0.115;
	float w = bottle ? mix(0.036, 0.014, smoothstep(0.095, 0.13, f.y)) : 0.040 - 0.006 * smoothstep(0.104, 0.115, f.y);
	float in_item = smoothstep(px, -px, abs(f.x) - w) * smoothstep(px, -px, f.y - top);
	if (same && h > 0.1) {
		float r = clamp(f.x / w, -1.0, 1.0);
		vec3 c = paint_of(hash(id * 1.7 + 11.0));
		float band = smoothstep(px, -px, abs(f.y - 0.055) - 0.016);
		c = mix(c, vec3(0.75, 0.72, 0.64), band);
		c = mix(c, vec3(0.42, 0.45, 0.48), smoothstep(-px, px, f.y - (top - 0.012)));
		c *= 0.35 + 0.75 * sqrt(max(1.0 - r * r, 0.0));
		c += 0.35 * smoothstep(0.22, 0.0, abs(r + 0.45));
		col = mix(col, c * (0.65 + 2.6 * f.y), in_item);
	}
	// the shelf's front lip
	vec2 l = p + st.xy * 0.03;
	float ly = fract((l.y + half_size.y) / ROW + 0.5) - 0.5;
	col = mix(col, vec3(0.50, 0.56, 0.60), smoothstep(px, -px, abs(ly * ROW) - 0.008));
	// too small to make out: one even colour of about the same light
	col = mix(col, vec3(0.20, 0.21, 0.21), smoothstep(0.02, 0.06, px));
	// light tubes down both sides, the frame, the sides of the box
	col *= 1.0 + 1.1 * smoothstep(0.16, 0.0, half_size.x - abs(p.x));
	float rim = min(half_size.x - abs(p.x), half_size.y - abs(p.y));
	float inside = smoothstep(0.012 - px, 0.012 + px, rim) * step(0.5, front);
	// a slanting sheen on the glass
	float sheen = smoothstep(0.05, 0.0, abs(p.x + p.y * 0.45 + dir.x * 0.5 - 0.08) - 0.05);
	ALBEDO = mix(vec3(0.03, 0.035, 0.04), vec3(0.02) + 0.05 * sheen, inside);
	EMISSION = (col * lit * 1.5 + 0.05 * sheen) * inside;
	ROUGHNESS = mix(0.45, 0.08, inside);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
