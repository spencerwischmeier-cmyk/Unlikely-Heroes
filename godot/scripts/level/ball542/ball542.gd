extends RefCounted
## ball542 (`--no-ball542` leaves it out; PC only): the cargo balloons that hold containers over the dock rails were a
## smooth ball with three fat tubes round it, two strings and a flat square fin. The envelope is now sewn from twelve
## bulging panels with the cream bands dyed into the cloth, eight lines run from a load tape to the ring, and the fin is
## sewn cloth too. The glowing ball on the Signal Mast's dish sits behind a ribbed lens in a guard (lamp531). Same places,
## sizes, colours and glow.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-ball542") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const M := preload("res://scripts/mats.gd")
const HALF := Vector3(3.25, 2.47, 2.6)      # the old envelope, half its size each way
const MID := Vector3(0, 3.6, 0)
const PANELS := 12
static var _kept := {}

## Builds a balloon's cloth and lines under `n` (its ring at the origin). `c` is the envelope's colour.
static func build(n: Node3D, c: Color, cream: Color) -> void:
	var key := c.to_html()
	if not _kept.has(key): _kept[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("b542 " + preload("res://scripts/level/load614/load614_mesh.gd").hex([c, cream]), _envelope.bind(c, cream))   # load614: kept on disk between launches
	if not _kept.has("cloth"):
		var m := M.cloth(Color.WHITE); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.cull_mode = BaseMaterial3D.CULL_BACK
		_kept["cloth"] = m; _kept["lines"] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("b542 lines", _lines); _kept["line_mat"] = M.std(Color(0.2, 0.2, 0.22), 0.3, 0.7)
	J535._mesh(n, _kept[key], _kept["cloth"])
	J535._mesh(n, _kept["lines"], _kept["line_mat"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func dish_eye(ball: MeshInstance3D) -> void:
	if not ON: return
	ball.rotation.x = PI / 2      # the lens looks out of the dish
	preload("res://scripts/level/lamp531/lamp531.gd").signal_light(ball, 0.32)

## A point of the envelope: `u` from the tail (0) to the nose (1), `a` round it. Panels bulge between their seams.
static func _at(u: float, a: float) -> Vector3:
	var x := -cos(u * PI); var r := pow(maxf(0.0, 1.0 - x * x), 0.5)
	r *= 1.0 - 0.035 * pow(absf(cos(a * PANELS * 0.5)), 6.0) * smoothstep(0.0, 0.5, r)
	return MID + Vector3(x, r * cos(a), r * sin(a)) * HALF

static func _envelope(c: Color, cream: Color) -> Mesh:
	var st := J535._tool()
	# rings: the bands' edges are doubled so their colour ends in a clean line
	var us: Array = []
	for i in 49: us.append(i / 48.0)
	for x in [-1.62, -1.38, -0.12, 0.12, 1.38, 1.62]: us.append(acos(-x / HALF.x) / PI)
	us.sort()
	var around := PANELS * 8
	for i in us.size() - 1:
		var mx := -cos((us[i] + us[i + 1]) * 0.5 * PI) * HALF.x; var band := false
		for x in [-1.5, 0.0, 1.5]: band = band or absf(mx - x) < 0.12
		for j in around:
			var q := [[us[i], j], [us[i + 1], j], [us[i + 1], j + 1], [us[i], j + 1]]
			var seam := j % 8 == 0 or j % 8 == 7
			for k in [0, 1, 2, 0, 2, 3]:
				var u: float = q[k][0]; var a: float = TAU * q[k][1] / around
				var du := _at(minf(u + 0.004, 1.0), a) - _at(maxf(u - 0.004, 0.0), a); var da := _at(clampf(u, 0.01, 0.99), a + 0.01) - _at(clampf(u, 0.01, 0.99), a - 0.01)
				var nn := du.cross(da).normalized(); var p := _at(u, a)
				if nn.dot(p - MID) < 0.0: nn = -nn
				if u < 0.001 or u > 0.999: nn = Vector3(signf(u - 0.5), 0, 0)
				st.set_color((cream if band else c).darkened(0.09 if seam else 0.0)); st.set_normal(nn); st.set_uv(Vector2(u, a)); st.add_vertex(p)
	_fin(st, cream)
	st.index()
	return st.commit()

## The tail fin: a cloth pocket stretched on its frame, thick at the root.
static func _fin(st: SurfaceTool, cream: Color) -> void:
	var line := [Vector2(-2.75, 3.12), Vector2(-3.55, 3.06), Vector2(-3.86, 3.3), Vector2(-3.94, 4.1), Vector2(-3.8, 4.5), Vector2(-3.45, 4.52), Vector2(-2.75, 4.42)]
	var mid := Vector2(-3.25, 3.8)
	for s in [1.0, -1.0]:
		for i in line.size():
			var a: Vector2 = line[i]; var b: Vector2 = line[(i + 1) % line.size()]
			for ring in 4:
				var t0 := ring / 4.0; var t1 := (ring + 1) / 4.0
				var q := [[a, t0], [b, t0], [b, t1], [a, t1]]
				for k in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):
					var t: float = q[k][1]; var e: Vector2 = (q[k][0] as Vector2).lerp(mid, t); var out := (q[k][0] as Vector2) - mid
					var nn := Vector3(out.x * (1.0 - t) * 0.5, out.y * (1.0 - t) * 0.5, s * (0.35 + t)).normalized()
					st.set_color(cream.darkened(0.16 if ring == 0 else 0.0)); st.set_normal(nn); st.set_uv(e)
					st.add_vertex(Vector3(e.x, e.y, s * (0.012 + 0.09 * sqrt(1.0 - (1.0 - t) * (1.0 - t)))))

## Eight lines from a tape round the envelope's lower half down to the ring, with a patch where each is sewn on.
static func _lines() -> Mesh:
	var st := J535._tool()
	for x in [-1.9, -0.65, 0.65, 1.9]:
		for s in [-1.0, 1.0]:
			var u: float = acos(-x / HALF.x) / PI
			var p := _at(u, PI + s * 0.62)
			J535._rod(st, Vector3(signf(x) * 0.3, 0.03, s * 0.19), p, 0.016)
			var y := ((p - MID) / (HALF * HALF)).normalized(); var x_ := Vector3.RIGHT.slide(y).normalized()
			st.append_from(preload("res://scripts/level/kit511/kit511.gd").tube(0.07, 0.1, 0.05), 0, Transform3D(Basis(x_, y, x_.cross(y)), p))
	return st.commit()
