// i658: rings on open water (the Roof Gardens' channels and pond, the plaza fountain), drawn by the water itself, so they bend what
// shows through and stop where the water stops. The puddles have their own (puddle502.gdshaderinc, rings654); same waves.
uniform vec4 rings658[8];           // world x, z, age in seconds, size in metres (0 = none)
uniform float ring_y658 = 0.0;      // height of the water they are on: the bowl over the pond shares its material
varying float wy658;

// slope of the rings at p (xy) and how much of a crest it is (z). drift: how the water carries them, metres a second
vec3 rings658_at(vec2 p, float px, vec2 drift) {
	vec3 o = vec3(0.0);
	if (abs(wy658 - ring_y658) > 0.3) return o;
	for (int i = 0; i < 8; i++) {
		vec4 r = rings658[i];
		if (r.w <= 0.0) continue;
		float k = r.z / 1.1;
		vec2 d = p - r.xy - drift * r.z; float l = length(d);
		float f = l - r.w * (0.12 + 1.15 * (1.0 - (1.0 - k) * (1.0 - k)));      // metres from the front
		if (abs(f) > 0.4) continue;
		float a = exp(-f * f * 34.0) * (1.0 - k) * (1.0 - smoothstep(0.05, 0.14, px));
		o.xy += d / max(l, 0.01) * -sin(f * 38.0) * a;
		o.z += max(cos(f * 38.0), 0.0) * a;
	}
	return o;
}
