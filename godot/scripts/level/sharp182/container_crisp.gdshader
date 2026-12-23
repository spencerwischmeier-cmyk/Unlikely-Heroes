shader_type spatial;
// sharp182: crisp cargo-container paint for the clean container mesh (sharp182.gd container_mesh()). The corrugation,
// frame rails, posts and corner castings are geometry; this paints them from the container's own scaled box space,
// so the paint detail is the same size on every face (no atlas stretch on the ends):
//   panels : per-panel paint variation, rain streaks down from the roof rail, low grime, crisp rust patches
//   +x end : two doors (centre seam, four lock rods with keepers and handles, three horizontal pressings)
//   frame  : a darker, more worn shade of the paint; corner castings dark steel with their twist-lock holes
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec3 half_ext = vec3(0.952, 0.53, 0.515);   // the mesh's half size in its own units
uniform float frame_u = 0.05;                        // frame thickness in mesh units
uniform float rust_amt = 0.8;
uniform float streaks = 0.14;
// g812: a painted colour band on each long side (a: +z, b: -z). Alpha 0 = none; _at = middle along x and y, half length, half height (m)
uniform vec4 band_a : source_color = vec4(0.0);
uniform vec4 band_a_at = vec4(0.0);
uniform vec4 band_b : source_color = vec4(0.0);
uniform vec4 band_b_at = vec4(0.0);
uniform float belly = 0.0;                            // g874: 1 = the underside has cross members (0 = flat paint)

varying vec3 lp;    // mesh-local position, in metres
varying vec3 ln;    // mesh-local normal
varying vec3 hm;    // half size in metres
varying vec3 sc;
varying float seed;
varying vec3 part;  // g633: the shaped mesh's parts (g633.gd); any other mesh is all ones

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.55 + vnoise(p * 2.13 + 7.1) * 0.3 + vnoise(p * 4.7 + 3.3) * 0.15; }

void vertex() {
	sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * sc;
	ln = NORMAL;
	hm = half_ext * sc;
	part = COLOR.rgb;
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(floor(o * 2.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	vec3 an = abs(ln);
	float u; float v; float hu; float hv; int face;
	if (an.x >= an.y && an.x >= an.z) { u = lp.z; v = lp.y; hu = hm.z; hv = hm.y; face = ln.x > 0.0 ? 2 : 3; }
	else if (an.y >= an.z) { u = lp.x; v = lp.z; hu = hm.x; hv = hm.z; face = 1; }
	else { u = lp.x; v = lp.y; hu = hm.x; hv = hm.y; face = 0; }
	float fw = frame_u * max(sc.x, max(sc.y, sc.z)) * 1.02;
	// is this point on the frame? (any two of the three box coordinates near their bounds)
	vec3 e = hm - abs(lp);
	float nearc = (e.x < fw ? 1.0 : 0.0) + (e.y < fw ? 1.0 : 0.0) + (e.z < fw ? 1.0 : 0.0);
	bool corner = (e.x < fw * 1.35 ? 1.0 : 0.0) + (e.y < fw * 1.35 ? 1.0 : 0.0) + (e.z < fw * 1.35 ? 1.0 : 0.0) > 2.5;
	bool frame = nearc > 1.5;
	vec3 base = tint.rgb;
	vec3 col = base;
	float metal = 0.25; float rough = 0.55; float ao = 1.0;
	vec2 bend = vec2(0.0);   // extra normal tilt for painted-on details (door rods, handles), in (u, v)
	bool shaped = part.b < 0.5;   // g633: doors, slots and roof ribs are geometry here, not paint
	if (shaped) ao = part.g;
	if (shaped && part.r < 0.75) {
		if (part.r < 0.25) { col = (vec3(0.15, 0.145, 0.14) + base * 0.06) * smoothstep(0.1, 0.8, part.g); rough = 0.72; metal = 0.5; }
		else { col = mix(base, vec3(0.2), 0.55); rough = 0.42; metal = 0.6; }
	} else if (corner) {
		col = vec3(0.15, 0.145, 0.14) + base * 0.06; rough = 0.72; metal = 0.5;
		vec2 q = vec2(hu - abs(u), hv - abs(v));
		if (!shaped && length(q - vec2(fw * 0.65)) < fw * 0.28) { col *= 0.3; ao = 0.5; }
	} else if (frame) {
		col = base * 0.74; rough = 0.62;
	} else if (face == 2 && !shaped) {
		float x = abs(u) / (hu - fw);
		if (abs(u) < 0.012) { col = base * 0.3; ao = 0.6; }
		// three pressings across each door
		float pv = fract((v + hv) / ((hv * 2.0) / 3.0));
		col *= (pv > 0.42 && pv < 0.58) ? 0.92 : 1.0;
		if (pv > 0.4 && pv < 0.44) bend.y = -0.5; else if (pv > 0.56 && pv < 0.6) bend.y = 0.5;
		for (int i = 0; i < 2; i++) {
			float rx = (i == 0) ? 0.2 : 0.68;
			float dx = (x - rx) * (hu - fw);
			if (abs(dx) < 0.021) {
				col = mix(base, vec3(0.2), 0.55); bend = vec2(dx / 0.021 * 1.1, 0.0); metal = 0.6; rough = 0.42; ao = 1.0;
			} else if (abs(dx) < 0.034) { ao = 0.72; }
			float hb = hv - fw - 0.09;
			if ((abs(v - hb) < 0.03 || abs(v + hb) < 0.03) && abs(dx) < 0.055) { col = vec3(0.17); ao = 0.8; metal = 0.5; }
			float hy = v + hv * 0.2;
			float side = sign(u);
			if (abs(hy) < 0.02 && dx * side > -0.02 && dx * side < 0.22) {
				col = mix(base, vec3(0.15), 0.6); bend = vec2(0.0, hy / 0.02 * 1.1); metal = 0.6; ao = 1.0;
			}
		}
	} else {
		// corrugated panels and the roof: per-panel paint variation (panels change at the geometry's ribs)
		float per = (face == 1) ? 0.6 : 0.3;
		float pn = floor((u + hu) / per);
		col *= 0.955 + 0.09 * h1(pn + 7.0 * float(face) + seed * 31.0);
		if (face == 1 && !shaped) {   // a few shallow roof bows
			float rb = fract((u + hu) / per);
			if (rb < 0.08) bend.x = 0.35; else if (rb > 0.92) bend.x = -0.35;
		} else if (face != 1) {
			float st = fbm(vec2(u * 9.0 + seed * 17.0, v * 0.6 + 4.0));
			col *= 1.0 - streaks * smoothstep(0.55, 0.8, st) * (0.35 + 0.65 * smoothstep(-hv, hv, v));
		}
	}
	if (face == 0 && !frame && !corner) {      // g812
		vec4 bc = ln.z > 0.0 ? band_a : band_b;
		if (bc.a > 0.0) {
			vec4 at = ln.z > 0.0 ? band_a_at : band_b_at;
			vec2 d = at.zw - abs(vec2(u, v) - at.xy);
			float edge = min(d.x, d.y) + (vnoise(vec2(u, v) * 45.0) - 0.5) * 0.014;      // a hand-taped edge
			col = mix(col, bc.rgb, bc.a * smoothstep(-0.5, 0.5, edge / max(fwidth(v), 1e-4)));
		}
	}
	// g874: the underside between the rails: a dark floor on cross members, two forklift tunnels through them
	float bpx = fwidth(lp.x);
	if (belly > 0.5 && face == 1 && ln.y < -0.5 && !frame && !corner) {
		float pitch = 2.0 * hu / 13.0; float cx = fract((u + hu) / pitch) - 0.5;
		float px = max(bpx / pitch, 0.001); float far = smoothstep(0.25, 0.6, px);   // bars closer than a few pixels go even
		float mem = mix(1.0 - smoothstep(0.2, 0.2 + px, abs(cx)), 0.4, far);
		float tun = abs(abs(u) - hu * 0.2) - hu * 0.075; float tw = max(bpx, 0.0005);
		float inside = 1.0 - smoothstep(0.0, tw, tun);
		float wear = fbm(vec2(u, v) * 3.0 + seed * 5.0);
		vec3 floor_c = (base * 0.26 + vec3(0.022, 0.018, 0.015)) * (0.75 + 0.5 * wear) * mix(0.55 + 0.45 * smoothstep(0.2, 0.42, abs(cx)), 0.8, far);
		col = mix(floor_c, base * (0.62 + 0.16 * wear), mem);
		if (abs(cx) > 0.14 && abs(cx) < 0.2) bend.x = -0.8 * sign(cx) * (1.0 - far);
		col = mix(col, base * 0.55, inside); bend *= 1.0 - inside;
		col *= 1.0 - 0.6 * (1.0 - smoothstep(0.012, 0.012 + tw, abs(tun)));
		ao = mix(0.75, 1.0, mem); metal = 0.15; rough = 0.7;
	}
	if (face != 1) col *= mix(0.82, 1.0, smoothstep(-hv, -hv + 0.5, v));
	else col *= 0.94 + 0.06 * fbm(vec2(u, v) * 1.5 + seed * 9.0);   // roof: puddle-dried blotches
	// rust: crisp-edged patches, heavier on the frame and the lower panels
	float n = fbm(vec2(u * 2.8, v * 1.1) + seed * 13.0 + float(face) * 5.3);
	float n2 = vnoise(vec2(u, v) * 14.0 + seed * 7.0);
	float bias = ((frame || corner) ? 0.14 : 0.0) + 0.1 * (1.0 - smoothstep(-hv, -hv + 0.7, v)) * (face != 1 ? 1.0 : 0.0);
	float rust = smoothstep(0.75, 0.78, n * 0.8 + n2 * 0.25 + bias) * rust_amt;
	vec3 rust_col = mix(vec3(0.3, 0.17, 0.1), vec3(0.5, 0.28, 0.15), n2);
	// a softer weathered halo round each patch (dull, darker paint) so the rust is not a sticker
	float halo = smoothstep(0.68, 0.75, n * 0.8 + n2 * 0.25 + bias) * (1.0 - rust);
	col *= 1.0 - 0.12 * halo;
	col = mix(col, rust_col, rust);
	rough = mix(rough, 0.9, rust); metal = mix(metal, 0.1, rust);
	// paint grain up close
	col *= 0.975 + 0.05 * vnoise(vec2(u, v) * 70.0);
	if (bend != vec2(0.0)) {
		vec3 du; vec3 dv;
		if (face >= 2) { du = vec3(0, 0, 1); dv = vec3(0, 1, 0); }
		else if (face == 1) { du = vec3(1, 0, 0); dv = vec3(0, 0, 1); }
		else { du = vec3(1, 0, 0); dv = vec3(0, 1, 0); }
		vec3 nl = normalize(sign(ln) * step(vec3(0.5), an) - du * bend.x - dv * bend.y);
		mat3 rot = mat3(MODEL_MATRIX[0].xyz / sc.x, MODEL_MATRIX[1].xyz / sc.y, MODEL_MATRIX[2].xyz / sc.z);
		NORMAL = normalize((VIEW_MATRIX * vec4(rot * nl, 0.0)).xyz);
	}
	ALBEDO = col;
	AO = ao; AO_LIGHT_AFFECT = 0.4;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.45;
}
