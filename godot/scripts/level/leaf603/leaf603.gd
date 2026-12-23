extends RefCounted
## leaf603 (`--no-leaf603` leaves it out; PC only): the leaf and blossom balls of mat500 (clipped and potted bushes, the
## terrace trees' crowns, moss, the reactive bush) with leaves that look like leaves. They were large kites far apart on a
## smooth green ball. Now each leaf is a small pointed oval folded along its middle, about twice as many, over a second layer of
## shaded leaves and a dark lumpy core. Same unit ball (nothing reaches past radius 0.5), same material.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-leaf603") and preload("res://scripts/device.gd").tier() == "pc"

const G642 := preload("res://scripts/level/g642/g642.gd")
const G1057 := preload("res://scripts/level/g1057/g1057.gd")

static func _h(a: float, b: float) -> float: return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

## From where a leaf is a few pixels (about 25 m) only the core and two flat triangles per lit leaf are drawn.
const FAR := 0.03
const L611 := preload("res://scripts/level/leaf611/leaf611.gd")      # smaller groups, the joined bush

static func puff(big: bool) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_core(st, 0.445 if big else 0.42, 16 if big else 12, 9 if big else 7)
	var body: int = (st.commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(); var at := body
	var far := PackedInt32Array(range(body))
	for inner in 2:      # the lit layer, then a shaded one close to the core
		var n := [300 if big else 130, 260 if big else 110][inner] as int
		for i in n:
			var y := 1.0 - 2.0 * (i + 0.5) / n; var rr := sqrt(1.0 - y * y); var ph := i * 2.39996 + _h(i, 1.0 + inner * 9.0) * 0.4 + inner * 1.3
			_leaf(st, Vector3(rr * cos(ph), y, rr * sin(ph)), i + inner * 1000, 0.13 if big else 0.19, (0.452 if big else 0.428) + inner * 0.014, inner == 1)
			if inner == 0:
				for k: int in [0, 3, 2, 0, 4, 3]: far.append(at + k * 3 + 2)      # rim corner k is the last corner of its triangle
				at += LIT
	var arr := st.commit_to_arrays(); arr[Mesh.ARRAY_INDEX] = PackedInt32Array(range((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
	var lods := G642.steps(body, 300 if big else 130, 260 if big else 110) if G642.ON else { FAR: far }      # g642: four small steps
	var m := ArrayMesh.new(); _far[big] = [far, arr[Mesh.ARRAY_INDEX].size()]
	L611.ball(m, lods); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
	return m

static var _far := {}      # big -> [the light version's corners, corners of the ball]

## o612: a bush joined from balls loses their light versions; it gets them back (only with --no-leaf611: leaf611's join() carries them over). `balls`: the kinds in each surface, in order.
static func shrub_far(m: ArrayMesh, balls: Array) -> ArrayMesh:
	if not load("res://scripts/level/o612/o612.gd").on(): return m
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
		var far := PackedInt32Array(); var at := 0
		for big: bool in balls[s]:
			for k: int in _far[big][0]: far.append(ix[at + k])
			at += int(_far[big][1])
		a[Mesh.ARRAY_INDEX] = ix
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], { FAR * 0.7: far }); out.surface_set_material(s, m.surface_get_material(s))
	return out

static func _core(st: SurfaceTool, r: float, seg: int, rings: int) -> void:
	var at := func(i: int, j: int) -> Vector3:
		var th := PI * j / rings; var ph := TAU * (i % seg) / seg
		return Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
	for j in rings:
		for i in seg:
			var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			for k: int in ([0, 2, 1, 0, 3, 2] if j > 0 and j < rings - 1 else ([0, 3, 2] if j == 0 else [0, 2, 1])):
				var v: Vector3 = q[k]; var lump := 1.0 - 0.09 * _h(roundf(v.x * 40.0) + roundf(v.y * 40.0) * 3.0, roundf(v.z * 40.0))
				var g := 0.24 + 0.06 * v.y if G1057.ON else 0.42 + 0.1 * v.y      # g1057: as light as that, it read as a smooth ball between the leaves
				st.set_color(Color(g, g, g)); st.set_normal(v); st.add_vertex(v * r * lump)

## One leaf on the ball at `o`: up out of the core, folded along the middle, the tip bent back down. Six corners round a
## middle point on the outside, two flat halves on the inside, which only shows at the ball's edge. A shaded leaf is flat.
const LIT := 24      # corners of a lit leaf
static func _leaf(st: SurfaceTool, o: Vector3, i: int, size: float, from: float, inner: bool) -> void:
	var t := o.cross(Vector3.UP if absf(o.y) < 0.95 else Vector3.RIGHT).normalized().rotated(o, _h(i, 2.0) * TAU)
	t = (t + (Vector3.UP - o * o.y) * 0.35).normalized()
	var b := o.cross(t); var l := size * (0.75 + 0.5 * _h(i, 3.0)); var w := l * (0.25 + 0.07 * _h(i, 6.0)); var lift := l * (0.05 if inner else 0.2 + 0.35 * _h(i, 4.0))
	var p := func(along: float, side: float, up: float) -> Vector3:
		var v := o * (from - 0.02 + up * lift) + t * l * (along - 0.4) + b * w * side
		return v if v.length() < 0.5 else v.normalized() * 0.5
	var rim := [p.call(0.0, 0.0, 0.0), p.call(0.28, -0.92, 0.95), p.call(0.66, -0.72, 1.25), p.call(1.0, 0.0, 0.9), p.call(0.66, 0.72, 1.25), p.call(0.28, 0.92, 0.95)]
	var mid: Vector3 = p.call(0.47, 0.0, 0.62)
	var shade := (0.8 + 0.3 * _h(i, 5.0)) * (0.87 + 0.13 * o.y) * (0.66 if inner else 1.0); var warm := (_h(i, 7.0) - 0.5) * 0.1
	var col := func(g: float) -> Color: return Color(g * (1.0 + warm), g, g * (1.0 - warm))
	var dark: Color = col.call(shade * 0.58); var full: Color = col.call(shade); var tip: Color = col.call(shade * 1.1); var rib: Color = col.call(shade * 0.84)
	var tint := [dark, full, full, tip, full, full]
	if inner:
		for q: Array in [[0, 4, 2], [2, 4, 3]]:
			for k: int in q: st.set_color(tint[k]); st.set_normal((o + t * 0.2 + b * (0.3 if k == 4 else -0.3 if k == 2 else 0.0)).normalized()); st.add_vertex(rim[k])
		return
	for k in 6:
		var m := (k + 1) % 6; var half := -1.0 if k < 3 else 1.0
		var nr := (o + t * 0.2 + b * half * 0.4).normalized()
		for c: Array in [[mid, rib], [rim[m], tint[m]], [rim[k], tint[k]]]: st.set_color(c[1]); st.set_normal(nr); st.add_vertex(c[0])
	var under := (o + t * 0.2).normalized()
	for q: Array in [[0, 2, 3], [0, 3, 4]]:
		for k: int in q: st.set_color((tint[k] as Color) * 0.8); st.set_normal(under); st.add_vertex(rim[k])
