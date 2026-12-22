extends Node
## planet540 (level 1, PC): the ringed planet and the small moon in the sky. The moon stands near the sun, so it was drawn
## as a dark brown ball against the bright sky; the planet had a few blurry stripes that ignored the tilt of its ring, and
## neither it nor the ring threw a shadow on the other. Same places, sizes and colours: the night side of each now lets
## some of the sky through, as a daytime moon does, the moon has seas and craters, the planet has cloud bands
## that follow the ring's tilt, and ring and planet shade each other.
## Also gone: a thin dotted line across the sky, a quarter turn from the planet (see LINE).
## Only the sky shader's own text changes (body(), after sky429's edits). It is not run in the radiance pass, so the
## ambient light and the reflections stay as they were. Nothing per frame, nothing added.
## `--no-planet540` leaves them as they were, `--planet540-log` says what was done.

const Flake := preload("res://scripts/level/flake265/flake265.gd")
const HELP := "// a body in the sky: returns coverage in .a and its colour in .rgb"
const FROM := [
	"			float band = uv.y * 7.0 + fbm(uv * vec2(1.5, 9.0)) * 1.6;\n			c = mix(ca, cb, 0.5 + 0.5 * sin(band * 3.1));\n			c = mix(c, ca * 1.15, smoothstep(0.55, 0.9, fbm(uv * 4.0 + 3.0)) * 0.5);",
	"			c = mix(ca, cb, fbm(uv * 3.5));",
	"		c *= mix(0.22, 1.15, lit);\n		c += vec3(1.0, 0.8, 0.6) * pow(r, 6.0) * 0.35;   // rim scatter\n		o = vec4(c, (1.0 - smoothstep(0.985, 1.0, r)));",
	"			o.rgb = mix(o.rgb, rc, ring * 0.85);"]
const TO := [
	"			c = p540_giant(vec3(uv.x * 0.94 + uv.y * 0.34, uv.y * 0.94 - uv.x * 0.34, sqrt(1.0 - r * r)), ps, ca, cb);",
	"			c = p540_moon(uv, vec3(uv, sqrt(1.0 - r * r)), normalize(vec3(dot(sun, right), dot(sun, up), 0.55 - dot(sun, dir))), ca, cb, lit);",
	"""		float p540_day = banded ? smoothstep(-0.25, 0.75, dot(vec3(uv.x * 0.94 + uv.y * 0.34, uv.y * 0.94 - uv.x * 0.34, sqrt(1.0 - r * r)), ps)) : lit;
		c *= mix(banded ? vec3(0.25, 0.22, 0.3) : vec3(0.42, 0.47, 0.62), vec3(1.0), p540_day);
		if (banded) c *= 1.2;
		c += vec3(1.0, 0.86, 0.7) * pow(r, 5.0) * 0.22 * p540_day;   // rim scatter, on the day side
		float p540_px = max(fwidth(r) * 1.5, 0.004);
		o = vec4(c, (1.0 - smoothstep(1.0 - p540_px, 1.0, r)) * mix(banded ? 0.8 : 0.62, 1.0, p540_day));""",
	"""			// the planet's shadow across the ring behind it
			vec3 p540_x = vec3(ru.x, ru.y * 0.238, -ru.y * 0.971);
			float p540_a = dot(p540_x, ps);
			rc *= mix(vec3(0.72, 0.62, 0.6), vec3(1.12, 1.08, 1.0), smoothstep(0.3, 0.7, noise(vec2(rr * 13.0, 0.5))));
			rc *= 1.0 - 0.6 * step(p540_a, 0.0) * (1.0 - smoothstep(0.9, 1.04, length(p540_x - ps * p540_a)));
			o.rgb = mix(o.rgb, rc, clamp(ring * 0.85 / max(o.a + ring * 0.85 * (1.0 - o.a), 0.001), 0.0, 1.0));"""]
# sky429 softens the ring by its pixel size, which has no limit a quarter turn away from the planet: that drew a thin dotted
# line across the whole sky there
const LINE := "float rw = max(fwidth(rr), 1e-5);"
const LINE_TO := "float rw = clamp(fwidth(rr), 1e-5, 0.3);"
const START := "	vec4 o = vec4(0.0);\n	if (r < 1.0) {"
const START_TO := """	// the sun as seen from the planet, in its ring's own axes (x along the ring, y up, z toward us)
	// (turned some way toward us, so that most of the planet we see is in daylight)
	vec3 ps = normalize(vec3(dot(sun, right) * 0.94 + dot(sun, up) * 0.34, dot(sun, up) * 0.94 - dot(sun, right) * 0.34, 0.75 - dot(sun, dir)));
	vec4 o = vec4(0.0);
	if (r < 1.0) {"""
const FUNCS := """
// planet540: q = point on the planet in its ring's axes. The bands run round the same axis as the ring
vec3 p540_giant(vec3 q, vec3 ps, vec3 ca, vec3 cb) {
	const vec3 pole = vec3(0.0, 0.971, 0.238);
	float lat = dot(q, pole);
	float lon = atan(q.x, dot(q, vec3(0.0, -0.238, 0.971)));
	float curl = fbm(vec2(lon * 3.0, lat * 16.0) + 4.0) - 0.5;
	float y = lat + curl * 0.05 * (1.0 - lat * lat);
	float wide = noise(vec2(y * 7.0 + 20.0, 1.5));
	float fine = noise(vec2(y * 24.0 + 5.0, lon * 0.35));
	float streak = fbm(vec2(lon * 2.2, y * 42.0) + 11.0);
	float k = smoothstep(0.22, 0.78, wide * 0.62 + fine * 0.26 + streak * 0.16);
	vec3 c = mix(ca * 1.12, cb, k);
	c = mix(c, vec3(1.0, 0.9, 0.78), smoothstep(0.62, 0.86, noise(vec2(y * 11.0 + 47.0, 3.0))) * 0.55);
	c = mix(c, cb * 0.85, smoothstep(0.72, 0.98, abs(lat)) * 0.5);   // duller poles
	// one long storm on the southern bands
	vec2 st = vec2((lon - 0.35) * 0.55, (lat + 0.27) * 1.5);
	float sd = length(st) / 0.15;
	c = mix(c, mix(vec3(0.86, 0.45, 0.32), vec3(1.0, 0.82, 0.66), 0.5 + 0.5 * sin(sd * 9.0 + curl * 6.0)), (1.0 - smoothstep(0.75, 1.0, sd)) * 0.6);
	// the ring's shadow: from here toward the sun, where does the line cross the ring?
	float t = -lat / (abs(dot(pole, ps)) < 0.02 ? 0.02 : dot(pole, ps));
	if (t > 0.0) {
		float rr = length(q + ps * t);
		c *= 1.0 - 0.45 * smoothstep(1.32, 1.44, rr) * (1.0 - smoothstep(2.08, 2.25, rr));
	}
	return c;
}

// planet540: a pale moon with dark seas and a few craters, lit from the sun's side
vec3 p540_moon(vec2 uv, vec3 q, vec3 s, vec3 ca, vec3 cb, out float lit) {
	vec2 p = uv / (0.55 + 0.45 * q.z);
	float sea = smoothstep(0.44, 0.6, fbm(p * 1.7 + vec2(5.3, 2.1)));
	vec3 c = mix(ca, cb * 0.68, sea * 0.85) * (0.8 + 0.16 * fbm(p * 9.0));
	vec2 tip = vec2(0.0);
	for (int o = 0; o < 2; o++) {
		float sc = o == 0 ? 2.6 : 5.5;
		vec2 g = p * sc + float(o) * 9.7; vec2 id = floor(g);
		vec2 ce = vec2(hash(id + 1.3), hash(id + 7.9)) * 0.5 + 0.25;
		float rad = mix(0.12, 0.3, hash(id + 3.1)) * step(0.45, hash(id + 5.5));
		vec2 v = fract(g) - ce; float d = length(v) / max(rad, 0.001);
		tip += v / max(rad, 0.001) * (1.0 - smoothstep(0.75, 1.15, d)) * smoothstep(0.1, 0.8, d) * (o == 0 ? 0.55 : 0.4);
		c *= 1.0 + 0.14 * smoothstep(0.8, 1.0, d) * (1.0 - smoothstep(1.0, 1.5, d)) * step(0.01, rad);
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = pow(c, vec3(2.0)) * 0.8;      // the PC renderer reads these numbers as light: as pale as the sky round it otherwise
#endif
	lit = smoothstep(-0.1, 0.5, dot(normalize(q - vec3(tip, 0.0)), s));
	return c;
}

"""
static var _log := OS.get_cmdline_user_args().has("--planet540-log")

func _ready() -> void:
	_go()

func _go() -> void:
	# after sky429 has made its own changes to the sky shader (it retries for up to ten seconds)
	var alone := OS.get_cmdline_user_args().has("--no-sky429")
	for i in 30:
		if not await Flake.wait(self, 0.5): return
		var env = Game.main.get("env") if Game.main else null
		if not (env is Environment) or env.sky == null or not (env.sky.sky_material is ShaderMaterial): continue
		var m := env.sky.sky_material as ShaderMaterial
		if m.shader == null or not (alone or m.shader.code.contains("sky429_t")): continue
		var ok := apply(m)
		if _log or not ok: print("[planet540] ", "planet and moon redrawn" if ok else "the sky shader has changed, planet and moon left as they were")
		return
	if _log: print("[planet540] the sky never got ready, planet and moon left as they were")

static func edit(code: String) -> String:
	for t: String in FROM + [START, HELP]: if not code.contains(t): return ""
	for i in FROM.size(): code = code.replace(FROM[i], TO[i])
	code = code.replace(LINE, LINE_TO)
	return code.replace(START, START_TO).replace(HELP, FUNCS + HELP)

static func apply(m: ShaderMaterial) -> bool:
	var code := edit(m.shader.code)
	if code == "": return false
	var keep := {}
	for p in m.shader.get_shader_uniform_list(): keep[p.name] = m.get_shader_parameter(p.name)
	var sh := Shader.new(); sh.code = code
	m.shader = sh
	for k in keep: if keep[k] != null: m.set_shader_parameter(k, keep[k])
	return true
