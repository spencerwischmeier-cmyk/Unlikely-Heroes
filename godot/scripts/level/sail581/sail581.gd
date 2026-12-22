extends RefCounted
## sail581 (`--no-sail581` = off; PC only, phones and the web keep the plain sheets): the five big sun sails over the Market Terrace
## (terrace/tkit.gd sail()). They were flat sheets of 6 x 6 squares in one plain colour, right over everybody's head, and their
## edges ran dead straight. They are sewn from panels now, with a hem over a rope, eyelets in doubled corners, folds that run
## out of the corners, a weave, sun fading and a patch or two, and the edges draw in a little between the corners as a tight
## sail does. Same corners, colours, stripes and sag, one draw each, nothing solid before or after. They breathe by 2 cm.
const Device := preload("res://scripts/device.gd")
const N := 14
const DRAW_IN := 0.03              # how far an edge's middle comes in, as a part of the sail's size
static var ON: bool = not OS.get_cmdline_user_args().has("--no-sail581")

static func on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

static func make(root: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, sag: float, stripe: Color) -> void:
	var at := func(u: float, v: float) -> Vector3:
		var uu := lerpf(u, 0.5, DRAW_IN * 8.0 * v * (1.0 - v)); var vv := lerpf(v, 0.5, DRAW_IN * 8.0 * u * (1.0 - u))
		return a.lerp(b, uu).lerp(d.lerp(c, uu), vv) + Vector3(0, -sag * 16.0 * u * (1.0 - u) * v * (1.0 - v), 0)
	var size := Vector2((a.distance_to(b) + d.distance_to(c)) * 0.5, (a.distance_to(d) + b.distance_to(c)) * 0.5)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := []
	for j in N + 1:
		for i in N + 1:
			var u := float(i) / N; var v := float(j) / N; var e := 0.02
			var tu: Vector3 = at.call(minf(u + e, 1.0), v) - at.call(maxf(u - e, 0.0), v)
			var tv: Vector3 = at.call(u, minf(v + e, 1.0)) - at.call(u, maxf(v - e, 0.0))
			var n := tu.cross(tv).normalized()
			if n.y < 0.0: n = -n
			grid.append([at.call(u, v), n, Vector2(u, v), tu.normalized()])
	for j in N:
		for i in N:
			var q := [j * (N + 1) + i, j * (N + 1) + i + 1, (j + 1) * (N + 1) + i + 1, (j + 1) * (N + 1) + i]
			for t in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				var p := [grid[t[0]], grid[t[1]], grid[t[2]]]
				if ((p[1][0] - p[0][0]) as Vector3).cross(p[2][0] - p[0][0]).dot(p[0][1]) > 0.0: p.reverse()      # front faces run clockwise
				for x in p:
					st.set_color(Color(1, 1, 1, 1)); st.set_normal(x[1]); st.set_tangent(Plane(x[3], 1.0)); st.set_uv(x[2]); st.add_vertex(x[0])
	# the hem's rope, and a brass ring at each corner (vertex alpha: 1 cloth, 0.5 rope, 0 ring)
	for k in 4:
		var path := []
		for i in N + 1:
			var f := float(i) / N
			path.append(at.call([f, 1.0, 1.0 - f, 0.0][k], [0.0, f, 1.0, 1.0 - f][k]))
		_tube(st, path, 0.026, Color(1, 1, 1, 0.5))
		var corner: Vector3 = path[0]; var into: Vector3 = (at.call(0.5, 0.5) - corner).normalized()
		var side := into.cross(Vector3.UP).normalized(); var ring := []
		for i in 13: ring.append(corner + into * 0.02 + (into * cos(i * TAU / 12) + side * sin(i * TAU / 12)) * 0.085)
		_tube(st, ring, 0.018, Color(1, 1, 1, 0.0))
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/sail581/sail581.gdshader")
	var two := col if stripe.a == 0.0 else stripe
	m.set_shader_parameter("one", Vector3(col.r, col.g, col.b)); m.set_shader_parameter("two", Vector3(two.r, two.g, two.b))
	m.set_shader_parameter("size", size); m.set_shader_parameter("seed", fposmod(a.x * 0.37 + a.z * 1.13 + col.r * 7.0, 31.0))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m
	root.add_child(mi)

static func _tube(st: SurfaceTool, path: Array, r: float, c: Color) -> void:
	const K := 6
	var pts := []
	for i in path.size():
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3.UP).normalized(); var y := d.cross(x)
		var ring := []
		for k in K: ring.append(x * cos(k * TAU / K) + y * sin(k * TAU / K))
		pts.append(ring)
	for i in path.size() - 1:
		for k in K:
			var j := (k + 1) % K
			for t in [[[i, k], [i, j], [i + 1, j]], [[i, k], [i + 1, j], [i + 1, k]]]:
				var q := []
				for e in t: q.append([path[e[0]] + pts[e[0]][e[1]] * r, pts[e[0]][e[1]], Vector2(e[0], e[1])])
				if ((q[1][0] - q[0][0]) as Vector3).cross(q[2][0] - q[0][0]).dot(q[0][1]) > 0.0: q.reverse()
				for v in q: st.set_color(c); st.set_normal(v[1]); st.set_tangent(Plane(Vector3.RIGHT, 1.0)); st.set_uv(v[2]); st.add_vertex(v[0])
