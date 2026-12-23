extends RefCounted
## string539 (`--no-string539` leaves it out; PC only): the strings of lanterns and flags. The plaza's lanterns were
## eight-sided buckets of flat orange and the flags stiff triangles beside a tilted cord; the lanterns are glass in a wire
## cage with a cap and hook, and the flags are cut cloth folded over the cord and following it. The lantern bridge's paper
## lanterns hung on nothing: they have hoops, caps and a cord from gate to gate. The Roof Gardens' glow pods hang from a
## stem with leaves, and the round pads they hang under are round. Same places, sizes, colours, light and motion.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-string539") and preload("res://scripts/device.gd").tier() == "pc"
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const O895 := preload("res://scripts/level/o895/o895.gd")
static var _kept := {}

## Plaza strings, before the MultiMeshes are filled: `segs` and `lans` hold transforms, `flags` [transform, colour].
static func plaza(L: Node3D, seg: MultiMesh, lan: MultiMesh, flag: MultiMesh, segs: Array, lans: Array, flags: Array, dark: Material) -> void:
	if not ON: return
	(seg.mesh as CylinderMesh).radial_segments = 10
	var jar := CylinderMesh.new(); jar.top_radius = 0.115; jar.bottom_radius = 0.142; jar.height = 0.28; jar.radial_segments = 32; jar.rings = 1
	lan.mesh = jar; flag.mesh = _pennant()
	for f in flags:      # hung square to the cord it is sewn on, not to the horizon
		var at: Vector3 = f[0].origin + Vector3(0, 0.3, 0)
		for s: Transform3D in segs:
			if s.origin.distance_squared_to(at) > 0.0001: continue
			var x := s.basis.y.normalized(); var y := (x * x.y - Vector3.UP).normalized()
			f[0] = Transform3D(Basis(x, y, x.cross(y)), s.origin + y * 0.3); break
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _cage(0.115, 0.142, 0.28, 0.28); mm.instance_count = lans.size()
	for i in lans.size(): mm.set_instance_transform(i, lans[i])
	var mmi := MultiMeshInstance3D.new(); mmi.name = "String539Cages"; mmi.multimesh = mm; mmi.material_override = dark
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.add_child(mmi)

## The two lamps on the plaza arch: `hat` sits 0.3 over the glowing body.
static func arch(body: MeshInstance3D, hat: MeshInstance3D) -> void:
	if not ON: return
	var c := CylinderMesh.new(); c.top_radius = 0.165; c.bottom_radius = 0.13; c.height = 0.42; c.radial_segments = 32; c.rings = 1
	body.mesh = c
	var st := J535._tool(); J535._put(st, _cage(0.165, 0.13, 0.42, 0.0), Vector3(0, -0.3, 0)); hat.mesh = st.commit()

## One string of the lantern bridge: hoops and caps for every paper lantern, and the cord they hang from.
static func paper(L: Node3D, balls: Array, dark: Material) -> void:
	if not ON or balls.is_empty(): return
	var cut: int = O895.STRETCH if O895.on() else balls.size()      # o895: a few lanterns a piece
	var last := Vector3.INF
	for i in range(0, balls.size(), cut): last = _stretch(L, balls.slice(i, i + cut), last, dark)

static func _stretch(L: Node3D, balls: Array, last: Vector3, dark: Material) -> Vector3:
	var st := J535._tool(); var far := J535._tool()      # far (o612): cords and caps, few-sided
	var mids: Array = []      # o895: [tool, hoops, metres]
	if O895.on():
		for q: Array in [["mid", 24, 4, 4.0], ["mid2", 14, 3, 12.0]]:
			if not _kept.has(q[0]): _kept[q[0]] = O895.hoops(q[1], q[2])
			mids.append([J535._tool(), _kept[q[0]], q[3]])
	for b: MeshInstance3D in balls:
		var s := b.mesh as SphereMesh; s.radial_segments = 32; s.rings = 16
		J535._put(st, _hoops(), b.position)
		for q: Array in mids: J535._put(q[0], q[1], b.position)
		var top := b.position + Vector3(0, 0.34, 0)
		for q: Array in [[0.085, 0.07, 0.245], [0.06, 0.085, -0.245]]:      # and the caps
			var cap := CylinderMesh.new(); cap.top_radius = q[1]; cap.bottom_radius = q[0]; cap.height = 0.045; cap.radial_segments = 8; cap.rings = 0
			far.append_from(cap, 0, Transform3D(Basis.IDENTITY, b.position + Vector3(0, q[2], 0)))
		if last != Vector3.INF:
			J535._rod(st, last, top, 0.012)
			var way := top - last; var y := way.normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.FORWARD).normalized()
			var c := CylinderMesh.new(); c.top_radius = 0.012; c.bottom_radius = 0.012; c.height = way.length(); c.radial_segments = 4; c.rings = 0; c.cap_top = false; c.cap_bottom = false
			var at := Transform3D(Basis(x, y, x.cross(y)), (last + top) * 0.5)
			far.append_from(c, 0, at)
			for q: Array in mids: (q[0] as SurfaceTool).append_from(c, 0, at)
		last = top
		if b.material_override is StandardMaterial3D: _paper(b.material_override)
	var made: ArrayMesh
	if O895.on(): made = O895.cord(st.commit(), mids.map(func(q: Array) -> Array: return [q[0].commit(), q[2]]), far.commit())
	else: made = preload("res://scripts/level/o612/o612.gd").with_far(st.commit(), far.commit(), 30.0)
	var mi := J535._mesh(L, made, dark); mi.name = "String539Cord"; O895.own(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return last

## A Roof Gardens glow pod gets its stem and leaves (they bob with it).
static func pod(ball: MeshInstance3D, green: Material) -> void:
	if not ON: return
	var s := ball.mesh as SphereMesh; s.radial_segments = 32; s.rings = 16
	if ball.material_override is StandardMaterial3D: _paper(ball.material_override, 0.75)
	if not _kept.has("stem"):
		var st := J535._tool(); var pts: Array = []
		for i in 7: pts.append(Vector3(sin(i * 0.52) * 0.05, 0.23 + i * 0.11, 0))
		for i in 6: J535._rod(st, pts[i], pts[i + 1], 0.02 - i * 0.001)
		J535._put(st, K511._lathe([Vector2(0, 0.285), Vector2(0.03, 0.28), Vector2(0.05, 0.262), Vector2(0.11, 0.235), Vector2(0.13, 0.205), Vector2(0.12, 0.2), Vector2(0, 0.24)]))
		for i in 5: _leaf(st, i * TAU / 5)
		_kept["stem"] = st.commit()
	J535._mesh(ball, _kept["stem"], green).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func disc(d: Node3D) -> void:
	if ON and d is MeshInstance3D and (d as MeshInstance3D).mesh is CylinderMesh: ((d as MeshInstance3D).mesh as CylinderMesh).radial_segments = 48

## Glow picture for a ball: brightest round the middle, dimmer at the caps, thin seams between the hoops.
static func _paper(m: StandardMaterial3D, seam := 0.6) -> void:
	if m.emission_texture != null: return
	var key := "paper%.2f" % seam
	if not _kept.has(key):
		var img := Image.create(4, 128, false, Image.FORMAT_RGB8)
		for y in 128:
			var v := (y + 0.5) / 128.0
			var k := lerpf(0.3, 1.0, pow(sin(PI * v), 0.8)) * lerpf(seam, 1.0, smoothstep(0.0, 0.18, absf(fposmod(v * 8.0 + 0.5, 1.0) - 0.5)))
			for x in 4: img.set_pixel(x, y, Color(k, k, k))
		img.generate_mipmaps(); _kept[key] = ImageTexture.create_from_image(img)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; m.emission_texture = _kept[key]

## Cap, base, six wires and (when `hook` is set) a wire up to the cord at that height, round a body `h` high.
static func _cage(rt: float, rb: float, h: float, hook: float) -> Mesh:
	var st := J535._tool(); var y := h * 0.5
	J535._put(st, K511._lathe([Vector2(0, y + 0.1), Vector2(0.028, y + 0.095), Vector2(0.036, y + 0.07), Vector2(rt * 0.75, y + 0.045), Vector2(rt + 0.035, y + 0.005), Vector2(rt + 0.04, y - 0.012), Vector2(rt + 0.02, y - 0.012), Vector2(0, y)]))
	J535._put(st, K511._lathe([Vector2(rb - 0.02, -y + 0.02), Vector2(rb + 0.012, -y + 0.02), Vector2(rb + 0.018, -y), Vector2(rb * 0.8, -y - 0.03), Vector2(rb * 0.25, -y - 0.045), Vector2(0, -y - 0.05)]))
	for i in 6:
		var d := Vector3(sin(i * TAU / 6), 0, cos(i * TAU / 6))
		J535._rod(st, d * (rb + 0.008) + Vector3(0, -y, 0), d * (rt + 0.008) + Vector3(0, y, 0), 0.0055)
	if hook > 0.0: J535._rod(st, Vector3(0, y + 0.09, 0), Vector3(0, hook, 0), 0.008)
	return st.commit()

static func _hoops() -> Mesh:
	if _kept.has("hoops"): return _kept["hoops"]
	var st := J535._tool()
	for v in range(1, 8):      # on the ball's own seams
		var a: float = PI * v / 8.0
		J535._put(st, K511.rim(0.22 * sin(a) + 0.002, 0.004), Vector3(0, 0.25 * cos(a), 0))
	J535._put(st, K511.tube(0.07, 0.085, 0.045), Vector3(0, 0.245, 0)); J535._put(st, K511.tube(0.085, 0.06, 0.045), Vector3(0, -0.245, 0))
	J535._rod(st, Vector3(0, 0.26, 0), Vector3(0, 0.34, 0), 0.008); J535._rod(st, Vector3(0, -0.26, 0), Vector3(0, -0.36, 0), 0.01)
	_kept["hoops"] = st.commit()
	return _kept["hoops"]

## A cloth pennant, point at +Y as the old prism had it, its sleeve round the cord 0.3 back from the middle.
static func _pennant() -> Mesh:
	var st := J535._tool(); st.set_smooth_group(0)
	var p := func(u: float, v: float) -> Vector3:      # u across, v from the cord to the point
		return Vector3((u - 0.5) * lerpf(0.46, 0.01, v), lerpf(-0.27, 0.27, v), 0.03 * sin(v * 3.6) * (1.0 - 0.3 * v) + 0.018 * sin(u * TAU + 0.6) * (1.0 - v) * smoothstep(0.0, 0.3, v))
	var shade := func(v: float) -> Color: return Color(0.72, 0.72, 0.72) if v < 0.1 else Color.WHITE
	for j in 10: for i in 8:
		var q := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			var c: Vector2 = q[k] / Vector2(8, 10)
			st.set_color(shade.call(float(j) / 10.0)); st.set_uv(c); st.add_vertex(p.call(c.x, c.y))
	st.generate_normals(); st.index()
	var out := st.commit()
	st = J535._tool(); st.set_color(Color(0.72, 0.72, 0.72))
	for s in 12: for k in [0, 1, 2, 0, 2, 3]:
		var a := TAU * (s + (1 if k == 1 or k == 2 else 0)) / 12.0; var n := Vector3(0, cos(a), sin(a))
		st.set_color(Color(0.72, 0.72, 0.72)); st.set_normal(n); st.set_uv(Vector2(s / 12.0, 0)); st.add_vertex(n * 0.034 + Vector3(0.23 if k >= 2 else -0.23, -0.3, 0))
	st.index(); var sleeve := st.commit()
	st = J535._tool(); st.append_from(out, 0, Transform3D.IDENTITY); st.append_from(sleeve, 0, Transform3D.IDENTITY)
	return st.commit()

static func _leaf(st: SurfaceTool, a: float) -> void:
	var out := Vector3(sin(a), 0, cos(a)); var side := Vector3(cos(a), 0, -sin(a)); var one := J535._tool()
	for face in [1.0, -1.0]:
		for i in 6:
			var q: Array = []
			for k in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]:
				var t: float = k[0] / 6.0
				q.append(out * (0.05 + 0.24 * sin(t * 1.7)) + Vector3(0, 0.26 - 0.2 * t * t + 0.002 * face, 0) + side * float(k[1]) * 0.075 * sin(PI * minf(t * 0.8 + 0.2, 1.0)))
			var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
			if n.y * face < 0.0: n = -n
			for k in ([0, 1, 2, 0, 2, 3] if face > 0.0 else [0, 2, 1, 0, 3, 2]): one.set_normal(n); one.set_uv(Vector2.ZERO); one.add_vertex(q[k])
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)
