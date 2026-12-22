extends RefCounted
## tarp574 (PC only, `--no-tarp574` leaves it out): what wall564 left of the env361 wall kit (env361_kit.gd). The lashed
## tarps were a row of flat boards with dark strips between them and square rods for ropes: now one cloth sheet that
## gathers at its ties, hangs in soft folds and ends in a sewn hem, on a laid rope with loops and eyelets. The planters'
## solid block is a slatted trough with soil in it on bent brackets; the cable trays have lipped rails, channel rungs and
## round cables. Same places, sizes, colours; still batched. The greenery is leaf502's.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-tarp574") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const SUB := 5          # sheet columns per fold
const ROWS := 9

static var _kept := {}

## The unit shape for the kit's piece `key` (1 x 1 x 1 about its middle, front towards +Z), or `mesh` as it was.
static func shape(key: String, mesh: Mesh) -> Mesh:
	if not ON: return mesh
	match key:
		"pl_box": return _unit("trough", _trough, Vector3(1.2, 0.28, 0.32))
		"pl_brk": return _unit("bracket", _bracket, Vector3(0.05, 0.3, 0.22))
		"tray_rail": return _unit("rail", _rail, Vector3(4.0, 0.05, 0.12))
		"tray_rung": return _unit("rung", _rung, Vector3(0.04, 0.3, 0.05))
		"tray_cab": return _unit("cable", _cable, Vector3(4.0, 0.06, 0.06))
	return mesh

## Builds at real size, then shrinks to the unit the kit stretches.
static func _unit(key: String, make: Callable, size: Vector3) -> Mesh:
	if not _kept.has(key):
		var st := J535._tool(); make.call(st)
		var out := J535._tool(); out.append_from(st.commit(), 0, Transform3D(Basis.from_scale(Vector3.ONE / size), Vector3.ZERO)); out.index()
		_kept[key] = out.commit()
	return _kept[key]

# ---------------------------------------------------------------- tarps
## The whole tarp: true when it is drawn here. `cloth` carries the kit's weathered colour.
static func tarp(B, W, a: float, b0: float, b1: float, ww: float, cloth: Material, rope: Material, seed_: int) -> bool:
	if not ON: return false
	var cols := maxi(int(ww / 0.45), 4)
	var v := posmod(seed_, 2)
	var x := Transform3D(W.basis(ww, b1 - b0, 1.0), W.p(a, b1, 0.0))
	B.add("tarp574", _sheet(cols, v), cloth, x)
	B.add("tarp574_rope", _lashing(cols, v), rope, x)
	return true

## How far the cloth stands off the wall and how high its top edge hangs, at `s` = 0..cols along it and `t` = 0..1 down.
static func _at(s: float, t: float, cols: int, v: int) -> Vector3:
	var u := s / cols
	var tie := fmod(s, 2.0) / 2.0                                       # ties every two folds
	var sag := 0.085 * sin(tie * PI) + 0.012
	var hem := 1.0 - 0.02 - 0.035 * (0.5 + 0.5 * sin(s * 1.7 + v * 2.1)) - 0.018 * sin(s * 4.3 + v)
	var y := -lerpf(sag, hem, t)
	var ph := s * PI + 0.5 * sin(s * 0.9 + v * 1.3) + 0.35 * t * sin(s * 0.6 + v * 2.0)
	var open := smoothstep(0.0, 0.75, t)
	var z := 0.075 + 0.02 * t + (0.01 + 0.032 * open) * sin(ph) + 0.01 * open * sin(ph * 2.3 + 1.0 + v)
	# short creases run out of each tie and die away
	var near := minf(tie, 1.0 - tie) * 0.9; var d := sqrt(near * near + t * t)
	z += 0.012 * exp(-d * 4.5) * sin(atan2(t, near + 0.001) * 11.0) * smoothstep(0.0, 0.1, d)
	return Vector3(u - 0.5, y, maxf(z, 0.022))

static func _sheet(cols: int, v: int) -> Mesh:
	var key := "sheet%d_%d" % [cols, v]
	if _kept.has(key): return _kept[key]
	var tool := J535._tool(); var nx := cols * SUB
	var put := func(st: SurfaceTool, p: Vector3, uv: Vector2, c: float) -> void:
		st.set_color(Color(c, c, c * 0.98)); st.set_uv(uv); st.add_vertex(p)
	tool.set_smooth_group(0)
	var g: Array = []
	for j in ROWS + 1:
		var row: Array = []
		for i in nx + 1: row.append(_at(float(i) / SUB, float(j) / ROWS, cols, v))
		g.append(row)
	var tone := func(i: int, j: int) -> float:
		var t := float(j) / ROWS
		var c: float = 1.06 - 0.3 * smoothstep(0.55, 1.0, t + 0.09 * sin(i * 0.8 + v))          # splashed and dusty low down
		c += clampf((g[j][i].z - 0.085) * 3.2, -0.2, 0.12)                                             # valleys hold the dirt
		return c * (0.97 if (i / (SUB * 2)) % 2 == 0 else 1.03)                                     # sewn from panels
	var quad := func(st: SurfaceTool, q: Array) -> void:          # four of [point, uv, tone], first two along +X, wound to face out
		for k in [0, 1, 2, 1, 3, 2]: put.call(st, q[k][0], q[k][1], q[k][2])
	for j in ROWS:
		for i in nx:
			var q: Array = []
			for e in [[i, j], [i + 1, j], [i, j + 1], [i + 1, j + 1]]: q.append([g[e[1]][e[0]], Vector2(float(e[0]) / SUB, float(e[1]) / ROWS), tone.call(e[0], e[1])])
			quad.call(tool, q)
	tool.index(); tool.generate_normals()
	var cloth := tool.commit()
	# the edges fold back to the wall; hem and panel seams stand a little proud
	tool = J535._tool(); tool.set_smooth_group(-1)
	var back := func(p: Vector3) -> Vector3: return Vector3(p.x, p.y, 0.004)
	for i in nx:
		var a: Vector3 = g[ROWS][i]; var b: Vector3 = g[ROWS][i + 1]
		quad.call(tool, [[a, Vector2.ZERO, 0.5], [b, Vector2.ZERO, 0.5], [back.call(a), Vector2.ZERO, 0.4], [back.call(b), Vector2.ZERO, 0.4]])
		a = g[0][i]; b = g[0][i + 1]
		quad.call(tool, [[back.call(a), Vector2.ZERO, 0.8], [back.call(b), Vector2.ZERO, 0.8], [a, Vector2.ZERO, 1.0], [b, Vector2.ZERO, 1.0]])
	for j in ROWS:
		var a: Vector3 = g[j][0]; var b: Vector3 = g[j + 1][0]
		quad.call(tool, [[back.call(a), Vector2.ZERO, 0.7], [a, Vector2.ZERO, 0.8], [back.call(b), Vector2.ZERO, 0.6], [b, Vector2.ZERO, 0.7]])
		a = g[j][nx]; b = g[j + 1][nx]
		quad.call(tool, [[a, Vector2.ZERO, 0.8], [back.call(a), Vector2.ZERO, 0.7], [b, Vector2.ZERO, 0.7], [back.call(b), Vector2.ZERO, 0.6]])
	tool.index(); tool.generate_normals()
	var edge := tool.commit()
	tool = J535._tool(); tool.set_smooth_group(0)
	var up := Vector3(0, 0, 0.007)
	for i in nx:
		var q: Array = []
		for t: float in [0.93, 0.995]:
			for k in 2: q.append([_at(float(i + k) / SUB, t, cols, v) + up, Vector2.ZERO, 0.8 if t < 0.95 else 0.7])
		quad.call(tool, q)
	for c in range(2, cols, 2):
		for j in ROWS:
			var q: Array = []
			for dj in 2:
				for off in [-0.035, 0.035]: q.append([_at(c + off, float(j + dj) / ROWS, cols, v) + up * 0.8, Vector2.ZERO, tone.call(c * SUB, j + dj) * 0.86])
			quad.call(tool, q)
	tool.index(); tool.generate_normals()
	var trim := tool.commit()
	var out := J535._tool()
	for m in [cloth, edge, trim]: out.append_from(m, 0, Transform3D.IDENTITY)
	_kept[key] = out.commit()
	return _kept[key]

## The rope through the ties: it dips a little between them. Loops and eyelets come at every tie.
static func _lashing(cols: int, v: int) -> Mesh:
	var key := "lash%d_%d" % [cols, v]
	if _kept.has(key): return _kept[key]
	var st := J535._tool(); st.set_smooth_group(0)
	var wide := cols * 0.47; var n := cols * 7; const R := 5
	var ring := func(i: int, k: int) -> Array:
		var s := float(i) / n * cols; var tie := fmod(s, 2.0) / 2.0
		var c := Vector3(s / cols - 0.5, 0.005 - 0.018 * sin(tie * PI), 0.075)
		var w := TAU * k / R; var lay := cos(3.0 * w - i * 2.05)                    # three strands laid round each other
		var r := 0.0155 + 0.0035 * lay
		return [c + Vector3(0, sin(w) * r, cos(w) * r), 0.86 + 0.18 * lay]
	for i in n:
		for k in R:
			var q := [ring.call(i, k), ring.call(i + 1, k), ring.call(i, (k + 1) % R), ring.call(i + 1, (k + 1) % R)]
			for e in [0, 2, 1, 1, 2, 3]:
				var c: float = q[e][1]; st.set_color(Color(c, c, c)); st.set_uv(Vector2.ZERO); st.add_vertex(q[e][0])
	st.index(); st.generate_normals()
	var out := J535._tool(); out.append_from(st.commit(), 0, Transform3D.IDENTITY)
	for c in range(0, cols + 1, 2):
		var s := clampf(float(c), 0.14, cols - 0.14)
		var p := _at(s, 0.065, cols, v)
		var loop := TorusMesh.new(); loop.inner_radius = 0.026; loop.outer_radius = 0.04; loop.rings = 9; loop.ring_segments = 4
		var eye := TorusMesh.new(); eye.inner_radius = 0.013; eye.outer_radius = 0.027; eye.rings = 9; eye.ring_segments = 3
		var sq := Basis.from_scale(Vector3(1.0 / wide, 1, 1))                         # the sheet is stretched along X only
		var mid := Vector3(p.x, (p.y + 0.01) * 0.5, 0.082)
		_tinted(out, loop, Color(0.92, 0.92, 0.92), Transform3D(sq * Basis.from_scale(Vector3(1, absf(p.y) * 0.5 / 0.033 + 0.45, 1)) * Basis(Vector3.UP, 0.35) * Basis(Vector3.BACK, PI / 2), mid))
		_tinted(out, eye, Color(0.75, 0.86, 1.1), Transform3D(sq * Basis(Vector3.RIGHT, PI / 2), p + Vector3(0, 0, 0.015)))
	_kept[key] = out.commit()
	return _kept[key]

static func _tinted(st: SurfaceTool, m: Mesh, c: Color, x: Transform3D) -> void:
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var one := J535._tool(); var turn := x.basis.inverse().transposed()
	for i: int in a[Mesh.ARRAY_INDEX]:
		one.set_color(c); one.set_uv(Vector2.ZERO); one.set_normal((turn * n[i]).normalized()); one.add_vertex(x * v[i])
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

# ---------------------------------------------------------------- planters
static func _trough(st: SurfaceTool) -> void:
	for k in 3: _plank(st, Vector3(1.16, 0.082, 0.022), Vector3(0, -0.088 + k * 0.088, 0.142), 0.92 + 0.08 * ((k * 2) % 3))
	_plank(st, Vector3(1.16, 0.258, 0.022), Vector3(0, 0, -0.142), 0.9)                                                     # wall side
	for x: float in [-0.585, 0.585]:
		for k in 3: _plank(st, Vector3(0.022, 0.082, 0.27), Vector3(x, -0.088 + k * 0.088, 0), 0.95 + 0.05 * (k % 2))
	for x: float in [-0.575, 0.575]: for z: float in [-0.14, 0.14]: _plank(st, Vector3(0.045, 0.27, 0.036), Vector3(x, -0.005, z), 0.85)
	for z: float in [-0.145, 0.145]: _plank(st, Vector3(1.2, 0.02, 0.03), Vector3(0, 0.13, z), 1.08)                    # rim
	for x: float in [-0.585, 0.585]: _plank(st, Vector3(0.03, 0.02, 0.3), Vector3(x, 0.13, 0), 1.08)
	_plank(st, Vector3(1.15, 0.02, 0.27), Vector3(0, -0.125, 0), 0.7)
	_plank(st, Vector3(1.15, 0.03, 0.27), Vector3(0, 0.085, 0), 0.36)                                                             # soil
static func _plank(st: SurfaceTool, sz: Vector3, at: Vector3, c: float) -> void:
	var one := J535._tool(); J535._box(one, sz, at, 0.005)
	_tinted(st, one.commit(), Color(c, c, c), Transform3D.IDENTITY)

## Flat bar bent into an L with a brace; it reaches out from the wall (-Z) under the trough.
static func _bracket(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.05, 0.3, 0.014), Vector3(0, 0, -0.103), 0.004)
	J535._box(st, Vector3(0.05, 0.014, 0.22), Vector3(0, 0.143, 0), 0.004)
	J535._rod(st, Vector3(0, -0.12, -0.1), Vector3(0, 0.138, 0.085), 0.011)
	for y: float in [-0.12, 0.09]: J535._bolt(st, Vector3(0, y, -0.096), 0.012, 0.01)

# ---------------------------------------------------------------- cable trays
static func _rail(st: SurfaceTool) -> void:
	J535._box(st, Vector3(4.0, 0.012, 0.12), Vector3.ZERO, 0.003)
	for z: float in [-0.054, 0.054]: J535._box(st, Vector3(4.0, 0.05, 0.012), Vector3(0, 0, z), 0.003)
static func _rung(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.04, 0.3, 0.01), Vector3(0, 0, 0.02), 0.003)
	for x: float in [-0.016, 0.016]: J535._box(st, Vector3(0.008, 0.3, 0.05), Vector3(x, 0, 0), 0.002)
static func _cable(st: SurfaceTool) -> void:
	var c := CylinderMesh.new(); c.top_radius = 0.03; c.bottom_radius = 0.03; c.height = 4.0; c.radial_segments = 14; c.rings = 1
	st.append_from(c, 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO))
