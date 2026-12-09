// Far skyline impostor (scripts/level/sky/skyline_far.gd). One open ring of band mesh around the camera per layer:
// the fragment draws a silhouette strip procedurally from UV (stepped towers, spires, floating islands with
// rocky undersides, a few drifting airships). Nothing is a texture or a real mesh, so a layer costs a handful of
// ALU ops on a thin strip near the horizon. Colour is the silhouette tone mixed toward the live fog colour, so
// it matches every area's haze (aerial perspective): farther layers = more haze, lower contrast.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;

uniform vec3 sil : source_color = vec3(0.42, 0.5, 0.66);     // silhouette tone (shaded side)
uniform vec3 haze : source_color = vec3(0.93, 0.84, 0.74);   // live fog colour (set each frame)
uniform vec3 sun_col : source_color = vec3(1.0, 0.8, 0.55);
uniform float haze_mix = 0.5;      // 0 = pure silhouette tone, 1 = pure haze
uniform float seed = 1.0;
uniform float cols = 90.0;         // tower slots around the ring
uniform float isl_cols = 9.0;      // island slots around the ring
uniform float sun_az = 2.6;        // 0..1 of ring where the sun is (u coordinate)
uniform float top_ev = 0.29;       // elevation span of the strip: v=0 -> bot_ev, v=1 -> top_ev (in ring radii)
uniform float bot_ev = -0.07;
uniform float city_h = 0.5;        // tower height scale (0..1 of strip)
uniform float lite = 0.0;          // 1 = phone: no window lights, no airships
uniform float lights = 0.0;        // window glow amount (nearer layers)
uniform float ships = 0.0;         // airship count scale
uniform float horizon_y = 0.0;     // elevation (ring radii) of the camera-level horizon
uniform float soft = 0.0;          // sky171: 0 = hard cut-out edges (old look), 1 = soft anti-aliased silhouettes, lower contrast

// soft edges: step() with a ramp as wide as `soft` asks (sx across a slot, sy up the strip)
float sx(float e, float x) { float w = mix(0.00001, 0.045, soft); return smoothstep(e - w, e + w, x); }
float sy(float e, float x) { float w = mix(0.00001, 0.016, soft); return smoothstep(e - w, e + w, x); }

float h1(float n) { return fract(sin(n * 127.1 + seed * 31.7) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.3) * 43758.5453); }

void vertex() { }

void fragment() {
	float u = UV.x;
	float ev = mix(bot_ev, top_ev, UV.y);              // elevation of this fragment in ring radii
	float y = (ev - horizon_y) / (top_ev - horizon_y); // 0 at the horizon line, 1 at the strip top
	float aa = 0.012;                                  // soft edge
	float a = 0.0;
	float lit = 0.0;                                   // 0 shaded .. 1 sun-facing edge
	float glow = 0.0;

	// ---- city towers: stepped slabs, taller toward some districts
	float cu = u * cols;
	float ci = floor(cu); float cf = fract(cu);
	float dens = h1(ci * 1.3);
	if (dens > 0.18) {
		float cluster = 0.5 + 0.5 * sin(u * 6.2831 * 3.0 + seed * 2.0) * sin(u * 6.2831 * 7.0 + seed);
		float th = (0.15 + 0.85 * h1(ci)) * city_h * (0.35 + 0.65 * cluster);
		float w = 0.28 + 0.38 * h1(ci + 7.0);
		float x0 = 0.5 - w * 0.5;
		// tiers: each higher tier is narrower and sits on the lower one
		float t1 = th; float t2 = th * 0.78; float t3 = th * 0.6;
		float in1 = sx(abs(cf - 0.5), w * 0.5) * sy(y, t1 * step(0.35, h1(ci + 3.0)) );
		float in2 = sx(abs(cf - 0.5), w * 0.36) * sy(y, t1 * 1.18);
		float in3 = sx(abs(cf - 0.5), w * 0.22) * sy(y, t1 * 1.3) * step(0.55, h1(ci + 9.0));
		float spire = sx(abs(cf - 0.5), 0.025) * sy(y, t1 * 1.55) * step(0.7, h1(ci + 11.0));
		float low = sx(abs(cf - 0.5), w * 0.5) * sy(y, t2 * 0.6 + 0.02);
		float body = max(max(in1, in2), max(max(in3, spire), low));
		body *= sy(0.0, y);
		a = max(a, body);
		lit = max(lit, step(cf, 0.5 - w * 0.5 + 0.12) * body);
		if (lights > 0.0 && lite < 0.5 && body > 0.0) {
			vec2 wc = vec2(cu * 9.0, y * 60.0);
			float wl = step(0.86, h2(floor(wc))) * step(0.3, fract(wc.x)) * step(0.3, fract(wc.y));
			glow = max(glow, wl * lights * step(0.2, h1(ci + 5.0)));
		}
	}

	// ---- floating islands: flat top with little towers, rocky inverted-cone underside
	float iu = u * isl_cols + h1(7.0) * 3.0;
	float ii = floor(iu); float ifr = fract(iu);
	float ip = h1(ii * 3.7 + 2.0);
	if (ip > 0.2) {
		float cx = 0.25 + 0.5 * h1(ii + 5.0);
		float cy = 0.22 + 0.4 * h1(ii + 9.0);            // island height (fraction of strip)
		float rw = 0.18 + 0.2 * h1(ii + 13.0);           // half-width in slot units
		float dx = (ifr - cx) / rw;
		float adx = abs(dx);
		if (adx < 1.0) {
			float thick = 0.012;
			float depth = 0.14 + 0.1 * h1(ii + 17.0);
			float edge_n = 0.5 + 0.5 * sin(dx * 11.0 + h1(ii) * 6.0);
			float under = depth * (1.0 - adx * adx) * (0.8 + 0.2 * edge_n);
			float topv = cy + thick; float botv = cy - under;
			float inside = sy(botv, y) * sy(y, topv);
			// little towers on the deck
			float tw = fract(dx * 3.0 + 0.5);
			float tid = floor(dx * 3.0 + 0.5);
			float tt = sx(abs(tw - 0.5), 0.2) * sy(y, topv + 0.012 + 0.06 * h1(ii * 5.0 + tid)) * step(0.45, h1(ii * 2.0 + tid)) * step(adx, 0.8);
			inside = max(inside, tt * sy(topv - 0.001, y));
			a = max(a, inside);
			lit = max(lit, inside * step(dx, -0.3));
			if (lights > 0.0 && lite < 0.5) glow = max(glow, tt * step(0.7, h2(vec2(floor(y * 50.0), tid))) * lights * 0.6);
			// glow gem under the rock
			glow = max(glow, (1.0 - smoothstep(0.0, 0.012, length(vec2(dx * rw * 4.0, y - (cy - under - 0.005))))) * 0.0);
		}
	}

	// ---- drifting airships (cheap blobs sliding along the ring)
	float ship_a = 0.0;
	if (lite < 0.5 && ships > 0.0) {
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float dir = h1(fk + 50.0) > 0.5 ? 1.0 : -1.0;
			float ph = fract(h1(fk + 60.0) + dir * TIME * (0.0006 + 0.0003 * h1(fk + 40.0)));
			float dx = fract(u - ph + 0.5) - 0.5;
			float sy = 0.25 + 0.5 * h1(fk + 70.0);
			float e = length(vec2(dx / 0.0045, (y - sy) / 0.02));
			float envelope = 1.0 - smoothstep(0.85, 1.0, e);
			float gond = (1.0 - smoothstep(0.7, 1.0, length(vec2(dx / 0.0016, (y - sy + 0.024) / 0.006))));
			ship_a = max(ship_a, max(envelope, gond * 0.8) * step(fk, ships - 0.5));
		}
	}
	a = max(a, ship_a * 0.9);

	// ---- tone: silhouette toward haze, sun-facing edges warm, fade at the strip bottom into the cloud sea
	float sun_side = pow(max(cos((u - sun_az) * 6.2831), 0.0), 3.0);
	vec3 base = mix(sil, haze, haze_mix);
	vec3 c = mix(base, mix(base, sun_col, 0.55), lit * (0.4 + 0.6 * sun_side));
	c = mix(c, base * 1.1, (1.0 - clamp(y * 1.6, 0.0, 1.0)) * 0.0);
	c += vec3(1.0, 0.82, 0.5) * glow * 0.9;
	// mist at the base of everything: the strip fades into haze towards the horizon line and below it
	float mist = 1.0 - smoothstep(0.0, 0.5 * city_h + 0.04, y);
	c = mix(c, haze, mist * mix(0.55, 0.75, soft));
	float vfade = smoothstep(0.0, 0.1, UV.y) * (1.0 - smoothstep(0.85, 1.0, UV.y));
	ALBEDO = c;
	ALPHA = clamp(a * vfade * mix(0.95, 0.8, haze_mix) * mix(1.0, 0.72, soft), 0.0, 1.0);
}
