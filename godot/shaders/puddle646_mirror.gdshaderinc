// g646: what a puddle mirrors. Godot's own screen-space reflections skip see-through materials, so the puddles showed bright sky
// where a crate or a wall should be. This follows the mirrored ray through the depth picture and takes the colour it meets.
uniform sampler2D pic646 : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D dep646 : hint_depth_texture, filter_nearest, repeat_disable;
uniform float mirror = 1.0;      // 0 with the player's "reflections" setting off
const int STEPS646 = 32;
const float FAR646 = 14.0;       // metres a ray is followed

float hash646(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float wave646(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash646(i), hash646(i + vec2(1.0, 0.0)), f.x), mix(hash646(i + vec2(0.0, 1.0)), hash646(i + vec2(1.0, 1.0)), f.x), f.y);
}
float swell646(vec2 p) { return wave646(p * 3.1 + TIME * vec2(0.22, 0.13)) + 0.5 * wave646(p * 7.3 - TIME * vec2(0.19, 0.31)); }
// slope of the water's surface; gone where a wave is smaller than a pixel
vec2 ripple646(vec2 p, float px) {
	const float e = 0.03;
	float h = swell646(p);
	return vec2(swell646(p + vec2(e, 0.0)) - h, swell646(p + vec2(0.0, e)) - h) / e * 0.006 * (1.0 - smoothstep(0.03, 0.12, px));
}
float far646(vec2 uv, mat4 ip) {       // metres in front of the lens
	float d = textureLod(dep646, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}
vec2 at646(vec3 q, mat4 pr) { vec4 c = pr * vec4(q, 1.0); return c.xy / c.w * 0.5 + 0.5; }

// rgb = the mirrored colour, a = how sure (0: nothing met, the sky stays). A step can jump over anything thinner than itself, which
// drew railings as loose dots: so a thing counts only if the ray stays behind it for a whole step, and thin ones fade out evenly.
vec4 mirror646(vec3 p, vec3 n, mat4 pr, mat4 ip) {
	vec3 r = reflect(normalize(p), n);
	float t0 = 0.0; float t1 = 0.0; bool front = true; bool hit = false; vec2 uv = vec2(0.0); float sure = 0.0;
	for (int i = 0; i < STEPS646 && !hit; i++) {
		float k = (float(i) + 1.0) / float(STEPS646);
		float t = 0.02 + FAR646 * k * k;
		vec3 q = p + r * t;
		if (q.z > -0.05) return vec4(0.0);
		uv = at646(q, pr);
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
		bool behind = -q.z > far646(uv, ip);
		if (behind && front) {               // it went behind something: close in on where
			float a = t0; t1 = t;
			for (int b = 0; b < 6; b++) {
				float tm = (a + t1) * 0.5; q = p + r * tm;
				if (-q.z > far646(at646(q, pr), ip)) t1 = tm; else a = tm;
			}
			q = p + r * t1; uv = at646(q, pr);
			hit = abs(-q.z - far646(uv, ip)) < 0.12 + 0.04 * t1;      // no: it only passed behind a nearer thing, go on
			if (hit) {
				float dt = 2.2 * FAR646 * k / float(STEPS646);
				for (int b = 0; b < 4; b++) {
					vec3 w = p + r * (t1 + dt * (1.0 + 0.25 * float(b)));
					sure += w.z > -0.05 || -w.z > far646(at646(w, pr), ip) ? 0.25 : 0.0;
				}
				hit = sure > 0.0;
			}
		}
		front = !behind;
		t0 = t;
	}
	if (!hit) return vec4(0.0);
	vec2 e = smoothstep(vec2(0.0), vec2(0.08), uv) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - uv);
	vec3 c = textureLod(pic646, uv, clamp(t1 * 0.25, 0.0, 2.0)).rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = pow(max(c, vec3(0.0)), vec3(2.2));
#endif
	return vec4(min(c, vec3(4.0)), sure * e.x * e.y * (1.0 - smoothstep(FAR646 * 0.6, FAR646, t1)));
}
