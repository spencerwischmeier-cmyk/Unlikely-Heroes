extends RefCounted
## g813 (level 1, PC, `--no-g813` = off): the five worst things in the Roof Gardens seen up close.
##   clover   the lawn's clover spots were typed in as a screen colour but read as light, so they came out as pale milky blotches;
##            now a low, darker green with leaves in it
##   foot     the grass cards ended in a straight dark bar against the lawn; blades now take the lawn's own colour where they
##            leave it, each at its own height, and the outer ones of a tuft are shorter
##   edge     the lawn's border fell off in a hard black line; the earth is lighter, slopes out and crumbles over the paving
##   stones   stepping stones lay through each other; they are moved apart by up to MOVE metres, and the ones still in the way are smaller
##   comb     the hives' honeycomb was the wrong way round for its grid (diamonds and hourglasses, with a seam); now six-sided cells
##            in even rows that meet at every corner, capped wax with some honey showing
## Same places, same collision; all of it is done while the level is built, nothing runs per frame.
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g813")
const TAG := "// g813"
const O1017 := preload("res://scripts/level/o1017/o1017.gd")
const MOVE := 0.2
const GAP := 0.05
const SMALLEST := 0.62
const CLEAR := 0.16            # tufts keep this much further from the stones (they stood up through them)

## g636's turf profile, from the lawn out to the deck: [metres in from the foot, height over the lawn, green]
const PROF := [[0.3, 0.002, 1.0], [0.16, 0.016, 1.0], [0.09, 0.018, 1.0], [0.04, 0.009, 0.85], [0.0, -0.008, 0.5], [-0.035, -0.019, 0.25], [-0.075, -0.0245, 0.0]]

# ------------------------------------------------------------------ shaders
const LAWN := [
	["float mid = fbm(p * 1.4 + 5.0);", "float mid = fbm(p * 1.4 + 5.0);   " + TAG],
	["c = mix(c, vec3(0.2, 0.42, 0.16), clover * 0.6);", """vec2 k813 = p * 21.0; vec2 i813 = floor(k813);
	float leaf813 = 1.0 - smoothstep(0.24, 0.42, length(fract(k813) - 0.5 + (vec2(h2(i813), h2(i813 + 9.0)) - 0.5) * 0.4));
	leaf813 = mix(0.4, leaf813, 1.0 - smoothstep(0.2, 0.7, fwidth(k813.x) + fwidth(k813.y)));
	c = mix(c, vec3(0.026, 0.095, 0.022) + vec3(0.03, 0.085, 0.02) * leaf813 * (0.7 + 0.6 * h2(i813 + 4.0)), clover * 0.7);"""],
	["	c = mix(earth_col * (0.6 + 0.8 * mid)", """	if (COLOR.r < 0.3) {      // the foot of the turf crumbles over the paving
		float crumb = n2(p * 14.0) * 0.6 + n2(p * 43.0) * 0.4;
		if (COLOR.r * 3.3 < crumb * 1.2 - 0.08) discard;
	}
	c = mix(earth_col * vec3(1.15, 1.6, 1.75) * (0.6 + 0.8 * mid)"""],
	["COLOR.r + (blade - 0.5) * 0.4)", "COLOR.r + 0.2 + (blade - 0.5) * 0.4 + (n2(p * 9.0) - 0.5) * 0.7 * (1.0 - COLOR.r))"],
]
const GRASS := [
	["varying vec3 org;", """varying vec3 org;
varying vec3 lawn813;      // the lawn's colour under this corner of the card """ + TAG + """
float a813(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float b813(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(a813(i), a813(i + vec2(1, 0)), f.x), mix(a813(i + vec2(0, 1)), a813(i + vec2(1, 1)), f.x), f.y); }
float c813(vec2 p) { return 0.54 * b813(p) + 0.29 * b813(p * 2.1 + 3.1) + 0.17 * b813(p * 4.3 + 7.7); }"""],
	["org = MODEL_MATRIX[3].xyz;", """org = MODEL_MATRIX[3].xyz;
	vec2 p813 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	lawn813 = mix(vec3(0.0174, 0.0637, 0.0116), vec3(0.0732, 0.1878, 0.0331), smoothstep(0.25, 0.65, c813(p813 * 0.35)));
	lawn813 = mix(lawn813, vec3(0.296, 0.381, 0.0843), smoothstep(0.55, 0.8, c813(p813 * 1.4 + 5.0)) * 0.6);"""],
	["float hgt = 0.45 + 0.55 * h1(seed);", "float hgt = 0.45 + 0.55 * h1(seed);\n	float side813 = abs(i - 4.0) * 0.25; hgt *= 1.0 - 0.5 * side813 * side813;"],
	["vec3 c = mix(root_col, tip, smoothstep(0.0, 0.9, UV.y)) * (0.85 + 0.3 * h1(seed + 1.3));", """vec3 c = mix(mix(root_col, lawn813, 0.7), tip, smoothstep(0.0, 0.95, mix(UV.y, min(t, 1.0), 0.55))) * (0.85 + 0.3 * h1(seed + 1.3));
	c = mix(c, lawn813 * 0.95, 1.0 - smoothstep(0.0, 0.06 + 0.18 * h1(seed + 5.7), UV.y));"""],
	["AO = mix(0.45, 1.0, UV.y);", "AO = mix(0.78, 1.0, UV.y);"],
]
const COMB := [
	["""	vec2 p = vec2(atan(lpos.x, lpos.z) * 2.2, lpos.y * 3.2);
""", """	float side = floor(atan(lpos.x, lpos.z) / 1.0471976);
	float sa = (side + 0.5) * 1.0471976; vec2 out813 = vec2(sin(sa), cos(sa));
	float rad = dot(lpos.xz, out813) / 0.8660254;                 // the box's radius = the width of one side
	float cells = max(round(rad / 0.17), 2.0);                    // a whole number of cells a side, so they meet round the corner
	vec2 p = vec2((dot(lpos.xz, vec2(out813.y, -out813.x)) / rad + 0.5 + side) * cells, lpos.y / rad * cells);
	vec2 id = floor(p / vec2(1.0, 1.732)); vec2 id2 = floor((p - vec2(0.5, 0.866)) / vec2(1.0, 1.732)) + 0.5;
"""],
	["	float hex = max(q.x * 0.866 + q.y * 0.5, q.y);\n	float rim = smoothstep(0.36, 0.43, hex);\n	vec3 c = mix(base * 1.05, base * 0.55, rim);", """	float hex = max(q.x, q.x * 0.5 + q.y * 0.8660254);           // 0.5 on the line between two cells
	vec2 cell = dot(a, a) < dot(b, b) ? id : id2; cell.x = mod(cell.x, cells * 6.0);
	float rnd = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
	float px = fwidth(hex);
	float rim = smoothstep(0.4 - px, 0.46 + px, hex) * (1.0 - smoothstep(0.1, 0.35, px) * 0.6);
	float open = step(0.8, rnd) * (1.0 - smoothstep(0.3 - px, 0.34 + px, hex));      // one in five is still open: honey
	float dome = (open > 0.5 ? -1.0 : 1.0) * (0.25 - hex * hex) * (1.0 - smoothstep(0.08, 0.3, px));
	vec3 c = mix(base * (0.92 + 0.2 * fract(rnd * 7.0)), base * 0.5, rim);
	c = mix(c, vec3(0.62, 0.24, 0.03) * (0.8 + 0.5 * fract(rnd * 13.0)), open * 0.85);"""],
	["	ROUGHNESS = mix(0.45, 0.8, rim);", """	ROUGHNESS = mix(mix(0.6, 0.8, rim), 0.22, open);
	float hh = dome * rad / cells * 0.45;
	vec3 dpdx = dFdx(VERTEX); vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL); vec3 r2 = cross(NORMAL, dpdx); float det = dot(dpdx, r1);
	if (abs(lpos.y) < 100.0 && abs(det) > 1e-9) NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2));"""],
]

## every edit has to find its line exactly once, or the shader stays as it was
static func edited(code: String, edits: Array, what: String) -> String:
	if not ON or code.contains(TAG): return code
	var out := code
	for e: Array in edits:
		if out.count(e[0]) != 1: push_warning("[g813] %s has changed at '%s', left as it was" % [what, String(e[0]).strip_edges().left(50)]); return code
		out = out.replace(e[0], e[1])
	return out

static func comb(code: String) -> String: return edited(code, COMB, "the comb")

static var _held: Array[Shader] = []      # a shader nobody holds is read from its file again, without the edits
## the turf's shader, before g636 copies it for the rim; both files are shared, so a Continue finds them done
static func shaders() -> void:
	if not ON: return
	for s: Array in [["res://shaders/g636_lawn.gdshader", LAWN], ["res://shaders/grass_tuft.gdshader", GRASS]]:
		var sh: Shader = load(s[0]); var c := edited(sh.code, s[1], s[0])
		if s[1] == GRASS and c != sh.code: c = c.replace("(0.6 + 0.8 * UV.y)", "(1.4 * UV.y)")      # foliage375's fan of normals starts straight up, like the lawn's
		if c != sh.code: sh.code = c
		if not _held.has(sh): _held.append(sh)

# ------------------------------------------------------------------ stepping stones
## once they are laid and before the grass is sown round them
static func stones(root: Node3D) -> void:
	if not ON: return
	var n := root.get_node_or_null("MM_pave") as MultiMeshInstance3D
	if n == null or n.multimesh == null: return
	var mm := n.multimesh; var xf: Array[Transform3D] = []; var home: Array[Vector3] = []; var r := PackedFloat32Array()
	for i in mm.instance_count:
		var x := mm.get_instance_transform(i); var s := x.basis.get_scale()
		xf.append(x); home.append(x.origin); r.append(maxf(s.x, s.z) * 0.97)
	var t0 := Time.get_ticks_usec()
	var near: Array[PackedInt32Array] = O1017.near(home, r, GAP, MOVE) if O1017.ON else ([] as Array[PackedInt32Array])      # o1017: only those that can touch
	for step in 40:
		var moved := false
		for i in xf.size():
			for j: int in (near[i] if O1017.ON else range(i + 1, xf.size())):
				var d := xf[j].origin - xf[i].origin
				if absf(d.y) > 0.3: continue
				d.y = 0.0; var lack := r[i] + r[j] + GAP - d.length()
				if lack <= 0.001: continue
				var o := d.normalized() if d.length() > 0.01 else Vector3.RIGHT
				xf[i].origin -= o * lack * 0.5; xf[j].origin += o * lack * 0.5; moved = true
		for i in xf.size(): xf[i].origin = home[i] + (xf[i].origin - home[i]).limit_length(MOVE)
		if not moved: break
	# what is still too close gets smaller; a stone that would be a pebble is left out
	for i in xf.size():
		var k := 1.0
		for j in xf.size():
			if j == i or r[j] <= 0.0 or absf(xf[j].origin.y - xf[i].origin.y) > 0.3: continue
			var room := Vector2(xf[j].origin.x - xf[i].origin.x, xf[j].origin.z - xf[i].origin.z).length() - r[j] - GAP
			k = minf(k, room / r[i])
		if k < SMALLEST: k = 0.0
		r[i] *= k
		xf[i].basis = xf[i].basis.scaled_local(Vector3(k, 1.0 if k > 0.0 else 0.0, k))
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	if O1017.LOG: print("[o1017] stones %.1f ms, %s" % [(Time.get_ticks_usec() - t0) / 1000.0, str(xf).md5_text()])
