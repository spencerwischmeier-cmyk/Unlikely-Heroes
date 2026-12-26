extends RefCounted
## g1153: the sky and the far city, second look after g1059. PC only; each part has its own switch, `--no-g1153` = all off.
##  cloud  `--no-g1153-cloud`: the big cloud puffs (docks/sky.gd PUFF) melt into whatever stands behind them over 6 m (sky429). That is
##         right for a rock close by, but on a city tower 200 m off it is a line across the tower: solid above, gone below, and there
##         again further down. The melting depth now grows with the distance, to 60 m, so a far tower sinks into its cloud.
##  foot   `--no-g1153-foot`: the two far lighthouses (far586) ended in the air in a clean cut drum. Each stands on a small rock of its own
##         now, with a terrace, grass and a keeper's house, in the same mesh and the same draw. One of them stood inside a city tower: 38 m further.
##  far    `--no-g1153-far`: the floating islands on the far skyline rings (shaders/skyline_far.gdshader, far542) were one flat pale tone,
##         paler than the planet behind them, like paper cut-outs. The rock has a sunny and a shaded side and ledges now, the deck catches
##         the light, the tips thin out into the haze, and the sky behind shows through more the farther the island is.
## Shader text and one mesh only: no new draws, no lights, nothing runs per frame. Grade, tonemap, glow and exposure are not touched.
const Device := preload("res://scripts/device.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g1153")
static var CLOUD: bool = _on("cloud")
static var FOOT: bool = _on("foot")
static var FAR: bool = _on("far")

static func _on(part: String) -> bool: return ON and not OS.get_cmdline_user_args().has("--no-g1153-" + part)

## One replacement in a shader's text; if the text has changed the shader stays as it was and the log says so.
static func _edit(code: String, edits: Array, what: String) -> String:
	for e in edits:
		if not code.contains(e[0]):
			print("[g1153] ", what, ": the shader has changed, left as it was")
			return code
	for e in edits: code = code.replace(e[0], e[1])
	return code

# ------------------------------------------------------------------ cloud
const PUFF := [["clamp((sky429_scene + VERTEX.z) / 6.0, 0.0, 1.0)", "smoothstep(0.0, 1.0, (sky429_scene + VERTEX.z) / mix(6.0, 60.0, smoothstep(60.0, 260.0, sky429_vz)))"]]

## sky429 has just given the puffs their soft depth edge.
static func puff(code: String) -> String:
	return _edit(code, PUFF, "cloud") if CLOUD else code

# ------------------------------------------------------------------ far
const ISLAND := [
	["	float iu = u * isl_cols + h1(7.0) * 3.0;", "	float g1153_in = 0.0; float g1153_low = 0.0; float g1153_l = 0.0;\n	float iu = u * isl_cols + h1(7.0) * 3.0;"],
	["			a = max(a, inside);\n", """			a = max(a, inside);
			// g1153: how much of this is island, how deep in the rock, and how much light falls on it
			g1153_in = inside;
			if (inside > 0.0) {
			g1153_low = clamp(-Y / max(under, 0.05), 0.0, 1.0) * smoothstep(0.0, 0.25, -Y);
			float to_sun = sign(sin((sun_az - u) * 6.2831)) * (0.35 + 0.65 * abs(sin((sun_az - u) * 6.2831)));
			float rib = vn(X * 9.0 + Y * 2.5 + s1 * 3.1) - 0.5;
			float ledge = vn(Y * 13.0 + X * 1.5 + s1 * 0.7) - 0.5;
			float rock = 0.42 + 0.3 * X * to_sun + 0.55 * rib + 0.4 * ledge - 0.35 * g1153_low;
			float wall = 0.62 + 0.38 * sign(hx * to_sun) * step(0.06, abs(hx));
			g1153_l = clamp(mix(rock, max(wall, land * 0.95), smoothstep(-0.03, 0.0, Y - hill + 0.03)), 0.0, 1.0);
			}
"""],
	["	c += vec3(1.0, 0.82, 0.5) * glow * 0.9;", """	// g1153: a shaded and a sunny tone, both nearer than the haze says, so the island is a body and not a pale hole in the planet
	if (g1153_in > 0.0) c = mix(c, mix(mix(sil * vec3(0.4, 0.34, 0.44), haze, haze_mix * 0.45), mix(sil * vec3(1.0, 0.85, 0.8), mix(haze, sun_col, 0.6), 0.1 + 0.35 * haze_mix), g1153_l), g1153_in);
	c += vec3(1.0, 0.82, 0.5) * glow * 0.9;"""],
	["	c = mix(c, haze, mist * mix(0.55, 0.75, soft));", "	c = mix(c, haze, mist * mix(0.55, 0.75, soft));\n	a *= 1.0 - g1153_in * 0.75 * g1153_low * g1153_low;"],
	["* mix(1.0, 0.72, soft), 0.0, 1.0);", "* mix(1.0, mix(0.72, 1.1 - 0.9 * haze_mix, g1153_in), soft), 0.0, 1.0);"],
]

## far542 has just drawn the islands' outline.
static func island(code: String) -> String:
	return _edit(code, ISLAND, "far") if FAR else code

# ------------------------------------------------------------------ foot
const TOWER := [["		if (lp.y < 95.0) {", """		if (lp.y < -0.05 || rad > 8.2) {      // g1153: the rock it stands on
			if (lp.y < -2.0) {
				float bed = lp.y * 0.55 + 0.9 * sin(turn * TAU * 2.0) + 0.5 * sin(turn * TAU * 5.0 + 1.0);
				c *= mix(1.0, 0.9 + 0.2 * hash(vec2(floor(bed), 2.0)), show);
				c *= 1.0 - 0.12 * line(abs(fract(bed + 0.5) - 0.5) / 0.55, 0.08, px);
			}
			rough = 0.9;
		} else if (lp.y < 95.0) {"""]]
const STONE := Color(0.7, 0.68, 0.65)
const GRASS := Color(0.45, 0.58, 0.34)
const ROCK := Color(0.6, 0.48, 0.42)
const WALL := Color(0.9, 0.86, 0.78)
const ROOF := Color(0.72, 0.32, 0.24)
const DARK := Color(0.12, 0.14, 0.19)

static func tower(code: String) -> String:
	return _edit(code, TOWER, "foot") if FOOT else code

## Where a lighthouse goes: the one at (300, 60) stood inside a city tower and came out through its roof, so it moves 38 m to open sky.
static func place(base: Vector3) -> Vector3:
	return Vector3(336, base.y, 74) if FOOT and base.x > 0.0 else base

## Adds the rock to a lighthouse's mesh (far586, base at y 0). lathe and box are far586's own.
static func foot(st: SurfaceTool, lathe: Callable, box: Callable, seed: int) -> void:
	if not FOOT: return
	# a plinth, a paved terrace with a kerb
	lathe.call(st, [[11.6, -1.0, STONE], [11.6, -0.4, STONE], [11.1, -0.4, STONE], [11.1, -0.75, STONE], [8.9, -0.75, STONE], [8.7, 0.0, STONE], [7.0, 0.0, STONE]], 48)
	# the keeper's house on the grass
	var along := Vector3(0, 0, 1).rotated(Vector3.UP, 0.4 * seed); var out := along.cross(Vector3.UP); var at := out * 14.2 + Vector3.UP * 0.4
	box.call(st, at, along, Vector3(2.9, 1.9, 1.9), WALL)
	for s: float in [-1.6, 0.0, 1.6]:
		for side: float in [-1.0, 1.0]: box.call(st, at + along * s + out * 1.92 * side + Vector3.UP * (0.2 if s != 0.0 else -0.3), along, Vector3(0.45, 0.7 if s != 0.0 else 1.2, 0.05), DARK)
	box.call(st, at + along * 1.8 + Vector3.UP * 3.4, along, Vector3(0.4, 1.1, 0.4), STONE)
	var e := at + Vector3.UP * 1.9; var top := e + Vector3.UP * 1.9
	for side: float in [-1.0, 1.0]:
		_tri(st, e + along * 3.3 + out * 2.4 * side, e - along * 3.3 + out * 2.4 * side, top - along * 3.3, out * side + Vector3.UP, ROOF)
		_tri(st, e + along * 3.3 + out * 2.4 * side, top - along * 3.3, top + along * 3.3, out * side + Vector3.UP, ROOF)
		_tri(st, e + along * 3.0 * side + out * 2.0, e + along * 3.0 * side - out * 2.0, top + along * 3.0 * side, along * side, WALL)
	# grass, then a rock that steps in to a point: ring by ring, each corner pushed in or out
	var rng := RandomNumberGenerator.new(); rng.seed = 1153 + seed
	var sides := 18; var rings := [[11.5, -0.9], [18.0, -1.6], [18.6, -3.4], [15.2, -8.5], [13.6, -13.0], [9.2, -19.0], [7.4, -25.0], [3.4, -32.0], [0.3, -38.0]]
	var pts := []
	for j in rings.size():
		var row := PackedVector3Array(); var wild := 0.0 if j == 0 else (0.07 if j < 3 else 0.2)
		for i in sides:
			var a := TAU * i / sides; var r: float = rings[j][0] * (1.0 + rng.randf_range(-wild, wild))
			row.append(Vector3(cos(a) * r, rings[j][1] + (rng.randf_range(-1.6, 1.6) if j > 2 else 0.0), sin(a) * r))
		pts.append(row)
	for j in rings.size() - 1:
		for i in sides:
			var k := (i + 1) % sides; var col := GRASS if j == 0 else (GRASS.lerp(ROCK, 0.5) if j == 1 else ROCK * rng.randf_range(0.9, 1.08))
			col.a = 1.0
			var a: Vector3 = pts[j][i]; var b: Vector3 = pts[j][k]; var c: Vector3 = pts[j + 1][k]; var d: Vector3 = pts[j + 1][i]
			var way := Vector3.UP * 20.0 if j == 0 else Vector3(a.x + c.x, 0.0, a.z + c.z)
			_tri(st, a, b, c, way, col); _tri(st, a, c, d, way, col)

## A flat triangle that faces `way`.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, way: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(way) > 0.0:      # the front is the clockwise side
		var t := b; b = c; c = t
	else: n = -n
	for v in [a, b, c]: st.set_color(col); st.set_custom(0, Color(0, 0, 0, 0)); st.set_normal(n); st.add_vertex(v)
