shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, shadows_disabled, depth_draw_never;
// deck518: one live plate of the Crane Bot's electric deck. A crisp line round the plate, a thin film, and arcs that crawl
// along it and jump to a new path a few times a second. `level` is the old film's opacity, so the plate builds up and zaps
// exactly as it did.
uniform vec3 tint : source_color = vec3(0.45, 0.85, 1.0);
uniform vec2 size = vec2(3.3, 30.0);      // metres
uniform float level = 0.0;
uniform float rate = 11.0;                // new arc paths a second (reduced flashing: they only drift)
varying vec2 at;
varying flat float id;

void vertex() { at = VERTEX.xz; id = floor(MODEL_MATRIX[3].x * 3.7); }

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float wob(float x, float s) { float i = floor(x); return mix(hash(vec2(i, s)), hash(vec2(i + 1.0, s)), fract(x)) - 0.5; }

void fragment() {
	vec2 in_e = size * 0.5 - abs(at);                                      // metres in from the edges
	float e = min(in_e.x, in_e.y);
	float px = max(fwidth(at.x) + fwidth(at.y), 1e-4);
	float w = max(0.07, px * 1.2);
	float line = 1.0 - smoothstep(w - px, w + px, e);
	float film = 0.52 + 0.45 * exp(-e * 2.2);
	float arc = 0.0;
	for (int i = 0; i < 4; i++) {
		float s = id * 7.0 + float(i) * 31.0;
		float t = TIME * rate * (0.8 + 0.13 * float(i)) + hash(vec2(s, 3.0)) * 10.0;
		float k = floor(t);
		float mid = (hash(vec2(k, s + 1.0)) - 0.5) * size.y * 0.8;         // where along the plate this arc sits
		float reach = 1.0 - smoothstep(2.5, 4.5, abs(at.y - mid));
		float path = (hash(vec2(k, s + 2.0)) - 0.5) * size.x * 0.55
			+ wob(at.y * 1.1, s + k) * 1.3 + wob(at.y * 4.3, s + k + 5.0) * 0.45 + wob(at.y * 13.0, s + k + 9.0) * 0.14;
		float d = abs(at.x - path);
		float th = max(0.028, px);
		arc = max(arc, ((1.0 - smoothstep(th * 0.5, th * 1.6, d)) + 0.28 * exp(-d * 7.0)) * reach * (1.0 - 0.5 * fract(t)));
	}
	ALBEDO = mix(tint, vec3(0.92, 0.98, 1.0), clamp(arc, 0.0, 1.0));
	ALPHA = clamp(level * film + clamp(level * 1.6, 0.0, 1.0) * max(line * 0.85, arc), 0.0, 0.97) * step(0.001, level);
}
