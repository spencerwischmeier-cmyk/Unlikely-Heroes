extends RefCounted
## g749 (level 1, PC, `--no-g749` = off): the Roof Gardens' streams and pond, by the shore and from afar.
##   shore    froth stood wherever the water was less than 18 cm deep: the streams are 12 cm deep, so close by they were milky white
##            from side to side. It now keeps to the stone: a thin broken line that drifts with the stream, on a darker wet band.
##            The surfaces carry their distance to the stone in UV (stream(), disc())
##   far      ripples, light nets and froth finer than a pixel fade out and the sheen softens, so far water no longer sparkles
## The shader is water_hd.gdshader with these lines put in; i658's rings and screen508's far twin still find theirs.
## Same places, same collision; nothing per frame.
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g749")

const EDITS := [
	["varying vec3 wpos;", "varying vec3 wpos;\nvarying vec2 shore749;      // metres to the stone; y = 2 where the mesh carries it"],
	["void vertex() { wpos", "void vertex() { shore749 = UV; wpos"],
	["ripple(p + vec2(0.0, e)) - h0) / e;\n", """ripple(p + vec2(0.0, e)) - h0) / e;
	float px749 = fwidth(p.x) + fwidth(p.y);                       // metres a pixel covers
	float near749 = 1.0 - smoothstep(0.07, 0.3, px749);
	g *= near749;
"""],
	["(1.0 - smoothstep(0.0, 0.18 + fn * 0.12, thick0))", "(1.0 - smoothstep(0.0, (0.18 + fn * 0.12) * (shore749.y > 1.5 ? 0.2 : 1.0), thick0))"],
	["caustic(p + g * 0.3) * 0.9", "caustic(p + g * 0.3) * 0.9 * near749"],
	["length(flow) * 0.6);\n", """length(flow) * 0.6 * near749 * (shore749.y > 1.5 ? smoothstep(0.45, 0.8, n2((p - flow * TIME * 0.7) * vec2(19.0))) : 1.0));
	if (shore749.y > 1.5) {
		float sd = max(shore749.x, 0.0);
		vec2 q = p - flow * TIME * 0.7;
		float br = mix(0.5, n2(q * 7.0 + TIME * 0.15) * 0.55 + n2(q * 26.0 - TIME * 0.4) * 0.45, near749);
		float line = smoothstep(0.014 + br * 0.04 + px749 * 0.5, 0.0, sd - 0.012) * smoothstep(0.4, 0.62, br);
		col *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.2, sd));        // the stone shades the water beside it
		foam = max(foam, line * (dot(flow, flow) > 0.01 ? 0.6 : 0.3));
	}
"""],
	["	ROUGHNESS = mix(0.04, 0.5, foam);", "	ROUGHNESS = mix(mix(0.2, 0.04, near749), 0.5, foam);"],
]

## o808 (`--no-o808` = off): the same picture, but the noise for the froth is worked out only where froth can be: within a line's
## width of the stone (before, over the whole surface), and on the stream's crests.
const EDITS808 := [
	["(shore749.y > 1.5 ? smoothstep(0.45, 0.8, n2((p - flow * TIME * 0.7) * vec2(19.0))) : 1.0)", "(shore749.y > 1.5 && h0 > 0.78 && near749 > 0.0 && dot(flow, flow) > 0.0 ? smoothstep(0.45, 0.8, n2((p - flow * TIME * 0.7) * vec2(19.0))) : 1.0)"],
	["""		vec2 q = p - flow * TIME * 0.7;
		float br = mix(0.5, n2(q * 7.0 + TIME * 0.15) * 0.55 + n2(q * 26.0 - TIME * 0.4) * 0.45, near749);
		float line = smoothstep(0.014 + br * 0.04 + px749 * 0.5, 0.0, sd - 0.012) * smoothstep(0.4, 0.62, br);
""", """		float line = 0.0;
		if (sd < 0.066 + px749 * 0.5) {      // the widest a line gets (br = 1)
			vec2 q = p - flow * TIME * 0.7;
			float br = mix(0.5, n2(q * 7.0 + TIME * 0.15) * 0.55 + n2(q * 26.0 - TIME * 0.4) * 0.45, near749);
			line = smoothstep(0.014 + br * 0.04 + px749 * 0.5, 0.0, sd - 0.012) * smoothstep(0.4, 0.62, br);
		}
"""],
]

static func shader(code: String) -> String:
	if not ON: return code
	var out := code
	for e: Array in EDITS + ([] if OS.get_cmdline_user_args().has("--no-o808") else EDITS808):
		if out.count(e[0]) != 1: print("[g749] water_hd has changed at '%s', water left as it was" % String(e[0]).strip_edges()); return code
		out = out.replace(e[0], e[1])
	return out

## a stream's surface, w by d metres: the stone is along its two long sides
static func stream(w: float, d: float) -> Mesh:
	var along_x := w > d; var half := minf(w, d) * 0.5; var far := maxf(w, d) * 0.5
	var v := PackedVector3Array(); var uv := PackedVector2Array()
	for i in 3:
		for s: float in [-far, far]:
			var c := (i - 1) * half
			v.append(Vector3(s, 0, c) if along_x else Vector3(c, 0, s)); uv.append(Vector2(half - absf(c), 2.0))
	var ix := PackedInt32Array()
	for i in 2:
		var a := i * 2
		ix.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2] if along_x else [a, a + 2, a + 1, a + 1, a + 2, a + 3])
	return _flat(v, uv, ix)

## the pond's surface; `stone` = the radius the stone lip leaves open
static func disc(r: float, stone: float) -> Mesh:
	var v := PackedVector3Array([Vector3.ZERO]); var uv := PackedVector2Array([Vector2(stone, 2.0)]); var ix := PackedInt32Array()
	const N := 40
	for i in N:
		v.append(Vector3(cos(TAU * i / N), 0, sin(TAU * i / N)) * r); uv.append(Vector2(stone - r, 2.0))
		ix.append_array([0, 1 + i, 1 + (i + 1) % N])
	return _flat(v, uv, ix)

## the same layout as the engine's own flat shapes (normal, tangent, UV), so the water stays one look for the warm-up
static func _flat(v: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array) -> Mesh:
	var n := PackedVector3Array(); var t := PackedFloat32Array()
	for i in v.size(): n.append(Vector3.UP); t.append_array([1.0, 0.0, 0.0, 1.0])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TANGENT] = t; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
