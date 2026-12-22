extends RefCounted
## blossom592 (`--no-blossom592` leaves it out; PC only): the ten potted trees of the Market Terrace. The pink ones had
## crowns of pink balls (mat500 gives them the same big leaves as the green ones), all stood on a six-sided stick in a plain drum.
## Now: balls of small five-petal blossoms, a trunk that forks up into each ball, a turned pot with a rim and soil.
## Same places, sizes, colours, shadows and collider.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-blossom592") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const L582 := preload("res://scripts/level/lily582/lily582.gd")
static var _kept := {}

## The pot (1.0 wide, 0.7 high) and the trunk of tkit's tree() at `pos`; false leaves the old ones to be built.
static func stand(TK, pos: Vector3, h: float) -> bool:
	if not ON: return false
	if not _kept.has("pot"):
		_kept["pot"] = K511._lathe([Vector2(0, 0.6), Vector2(0.42, 0.6), Vector2(0.43, 0.69), Vector2(0.45, 0.7), Vector2(0.49, 0.7), Vector2(0.5, 0.685), Vector2(0.5, 0.59), Vector2(0.485, 0.575), Vector2(0.455, 0.57),
			Vector2(0.45, 0.5), Vector2(0.44, 0.44), Vector2(0.455, 0.43), Vector2(0.455, 0.4), Vector2(0.435, 0.39), Vector2(0.4, 0.2), Vector2(0.37, 0.09), Vector2(0.4, 0.075), Vector2(0.4, 0.0), Vector2(0, 0.0)])
		_kept["soil"] = K511._lathe([Vector2(0, 0.665), Vector2(0.12, 0.66), Vector2(0.3, 0.635), Vector2(0.425, 0.61), Vector2(0.425, 0.6), Vector2(0, 0.6)])
	var key := "trunk %.2f" % h
	if not _kept.has(key): _kept[key] = _trunk(h)
	var turn := Transform3D(Basis(Vector3.UP, -pos.x), pos)      # tree() turns its ring of balls by pos.x
	TK.add(_kept["pot"], TK.mat("pot"), turn); TK.add(_kept["soil"], TK.mat("wood_dark"), turn, false)
	TK.add(_kept[key], TK.mat("wood_dark"), turn, false)
	return true

static func _trunk(h: float) -> Mesh:
	var st := J535._tool(); var fork := 0.62 + h * 0.36
	L582._tube(st, [Vector3(0.02, 0.58, 0), Vector3(0.0, 0.7, 0.01), Vector3(-0.045, lerpf(0.7, fork, 0.5), 0.03), Vector3(0.0, fork, 0.0), Vector3(0.02, 0.75 + h * 0.6, 0.0)], [0.15, 0.105, 0.085, 0.085, 0.04])
	for i in 5:
		var a := i * TAU / 5; var to := Vector3(cos(a) * 0.5, 0.6 + h * 0.6 + (i % 2) * 0.3, sin(a) * 0.5)
		var from := Vector3(0, fork - 0.12 + (i % 3) * 0.07, 0)
		L582._tube(st, [from, from.lerp(to, 0.45) - Vector3(0, 0.05, 0), to], [0.055, 0.042, 0.022])
	for i in 4:      # roots at the soil
		var a := i * TAU / 4 + 0.5; var d := Vector3(cos(a), 0, sin(a))
		L582._tube(st, [Vector3(0, 0.78, 0) + d * 0.05, Vector3(0, 0.67, 0) + d * 0.14, Vector3(0, 0.615, 0) + d * 0.27], [0.05, 0.045, 0.015])
	return st.commit()

## [mesh, material] for one ball of a crown, in the space of a ball 1.0 wide.
static func ball(old: Mesh, m: Material, kind: String) -> Array:
	if not ON or kind != "blossom": return [old, m]
	if not _kept.has("bloom"):
		_kept["bloom"] = _bloom()
		var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
		c.albedo_color = Color.WHITE; c.vertex_color_use_as_albedo = true; c.vertex_color_is_srgb = true; c.cull_mode = BaseMaterial3D.CULL_DISABLED; c.rim = 0.15
		_kept["paint"] = c
	return [_kept["bloom"], _kept["paint"]]

static func _bloom() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng := RandomNumberGenerator.new(); rng.seed = 592
	var pink := Color(1.0, 0.62, 0.72)
	const SEG := 14; const RINGS := 8; const CORE := 0.42
	for j in RINGS:      # what shows between the blossoms: shaded pink with a little green
		for i in SEG:
			var p := func(a: int, b: int) -> Vector3: return Vector3(sin(PI * b / RINGS) * cos(TAU * a / SEG), cos(PI * b / RINGS), sin(PI * b / RINGS) * sin(TAU * a / SEG))
			var q := [p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1)]
			for k in ([0, 1, 2, 0, 2, 3] if j > 0 and j < RINGS - 1 else ([0, 2, 3] if j == 0 else [0, 1, 2])):
				var v: Vector3 = q[k]; st.set_normal(v); st.set_color(Color(0.78, 0.42, 0.5).lerp(Color(0.36, 0.5, 0.26), 0.15) * (0.85 + 0.15 * v.y)); st.add_vertex(v * CORE)
	const N := 210
	for i in N:
		var y := 1.0 - 2.0 * (i + 0.5) / N; var r := sqrt(1.0 - y * y); var ph := i * 2.39996 + rng.randf_range(-0.2, 0.2)
		var o := Vector3(r * cos(ph), y, r * sin(ph)); var up := (o + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.2, 0.4), rng.randf_range(-0.35, 0.35))).normalized()
		var t := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized().rotated(up, rng.randf() * TAU); var b := up.cross(t)
		var at := o * rng.randf_range(0.425, 0.455); var size := rng.randf_range(0.075, 0.105)
		if i % 9 == 4:      # a pair of leaves here and there
			for s in [1.0, -1.0]: _petal(st, at, t * s, b * s, up, size * 1.35, 0.3, 0.25, Color(0.33, 0.62, 0.3) * rng.randf_range(0.85, 1.1))
			continue
		var col := pink.lerp(Color(1.0, 0.86, 0.89), rng.randf() * 0.6) * rng.randf_range(0.93, 1.0); col.a = 1.0
		for k in 5:
			var a := TAU * k / 5.0; var d := t * cos(a) + b * sin(a)
			_petal(st, at, d, up.cross(d), up, size, 0.36, 0.38, col)
		for k in 3:      # the yellow middle
			var a0 := TAU * k / 3.0; var a1 := TAU * (k + 1) / 3.0
			for v in [up * 0.022, (t * cos(a1) + b * sin(a1)) * size * 0.2 + up * 0.012, (t * cos(a0) + b * sin(a0)) * size * 0.2 + up * 0.012]:
				st.set_normal(up); st.set_color(Color(1.0, 0.82, 0.32)); st.add_vertex(at + v)
	st.index(); return st.commit()

## A kite folded along its middle, `len_` long, `wide` its half width and `lift` its rise, both as a share of the length.
static func _petal(st: SurfaceTool, at: Vector3, d: Vector3, side: Vector3, up: Vector3, len_: float, wide: float, lift: float, col: Color) -> void:
	var mid := at + d * len_ * 0.62 + up * len_ * lift * 0.5; var tip := at + d * len_ + up * len_ * lift; var n := (up + d * -0.2).normalized()
	for s in [1.0, -1.0]:
		var e: Vector3 = mid + side * s * len_ * wide + up * len_ * 0.1
		for v in ([[at, 0.78], [e, 1.0], [tip, 1.0]] if s < 0.0 else [[at, 0.78], [tip, 1.0], [e, 1.0]]):
			st.set_normal((n + side * s * -0.25).normalized()); st.set_color(Color(col.r * v[1], col.g * v[1], col.b * v[1])); st.add_vertex(v[0])
