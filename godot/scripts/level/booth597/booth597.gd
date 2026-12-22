extends RefCounted
## booth597 (`--no-booth597` leaves it out; PC only): the ticket booth of the Roof Gardens cable station
## (rt_ticket_booth) was a bare block: a brass ball hung in the air over its roof, the sky showed through the gable, the
## awning's edge was a row of balls. Now: boarded walls round a real window, a closed gable, a seamed roof with its finial
## on the ridge, a scalloped edge, a bracket lamp, a counter on brackets, a framed price board. Each surface keeps its
## place, size, colour, material and order.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-booth597") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const P596 := preload("res://scripts/level/posy596/posy596.gd")
static var _made: Mesh

static func shape(path: String, old: Mesh) -> Mesh:
	if not ON or old == null or not path.contains("rt_ticket_booth") or old.get_surface_count() != 11: return old
	if _made == null:
		var s := P596.Parts.new(11, 597); _booth(s); _made = s.mesh(old); P596._shadows(old, _made)
	return _made

static func _booth(s) -> void:
	var wall: SurfaceTool = s.solid[1]
	J535._box(s.solid[0], Vector3(1.5, 0.09, 1.2), Vector3(0, 0.045, 0), 0.015); J535._box(s.solid[0], Vector3(1.45, 0.08, 1.15), Vector3(0, 0.12, 0), 0.018)
	# front: boards under the counter, posts, a lintel; the other three sides boarded all the way up
	for i in 10: J535._box(wall, Vector3(0.127, 0.86, 0.03), Vector3(-0.567 + i * 0.126, 0.65, 0.528), 0.008)
	for x: float in [-0.665, 0.665]: J535._box(wall, Vector3(0.07, 2.45, 0.07), Vector3(x, 1.385, 0.515), 0.01); J535._box(wall, Vector3(0.07, 2.45, 0.07), Vector3(x, 1.385, -0.515), 0.01)
	J535._box(wall, Vector3(1.28, 0.74, 0.05), Vector3(0, 2.21, 0.515), 0.006); J535._box(wall, Vector3(1.28, 0.08, 0.05), Vector3(0, 1.1, 0.515), 0.006)
	for x: float in [-0.59, 0.59]: J535._box(wall, Vector3(0.09, 0.74, 0.05), Vector3(x, 1.49, 0.515), 0.006)
	J535._box(wall, Vector3(1.26, 0.035, 0.03), Vector3(0, 1.86, 0.535), 0.008)
	for x: float in [-0.675, 0.675]:
		for i in 8: J535._box(wall, Vector3(0.03, 2.42, 0.122), Vector3(x, 1.385, -0.42 + i * 0.12), 0.008)
	for i in 10: J535._box(wall, Vector3(0.127, 2.42, 0.03), Vector3(-0.567 + i * 0.126, 1.385, -0.528), 0.008)
	J535._box(wall, Vector3(1.3, 2.42, 0.28), Vector3(0, 1.385, -0.375), 0.002)      # no daylight between the boards; deep, or the sun's shadow leaks a bright line into the corner
	for x: float in [-0.655, 0.655]: J535._box(wall, Vector3(0.05, 2.42, 1.02), Vector3(x * 0.977, 1.385, 0), 0.002)
	J535._box(wall, Vector3(1.32, 0.03, 1.0), Vector3(0, 2.58, 0), 0.005); J535._box(wall, Vector3(1.3, 0.03, 1.0), Vector3(0, 0.95, 0), 0.005)      # ceiling, desk inside
	for z: float in [-0.53, 0.53]:      # the two gables, closed
		var one := J535._tool()
		J535._prism(one, [Vector2(-0.69, 2.565), Vector2(-0.69, 2.6), Vector2(0.0, 2.85), Vector2(0.69, 2.6), Vector2(0.69, 2.565)], 0.015, 0.015); one.index()
		wall.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, z)))
	J535._box(s.solid[2], Vector3(1.08, 0.62, 0.012), Vector3(0, 1.49, 0.47), 0.002)
	# brass: bars with collars, a rail over and under them, the finial on the ridge
	var brass: SurfaceTool = s.solid[3]
	for i in 5:
		var x := -0.4 + i * 0.2; J535._rod(brass, Vector3(x, 1.17, 0.485), Vector3(x, 1.84, 0.485), 0.011)
		J535._put(brass, P596._lathe([Vector2(0, 0.03), Vector2(0.018, 0.024), Vector2(0.025, 0.0), Vector2(0.018, -0.024), Vector2(0, -0.03)]), Vector3(x, 1.5, 0.485))
	for y: float in [1.21, 1.8]: J535._box(brass, Vector3(1.06, 0.022, 0.018), Vector3(0, y, 0.485), 0.005)
	J535._put(brass, P596._lathe([Vector2(0, 0.26), Vector2(0.012, 0.25), Vector2(0.018, 0.22), Vector2(0.045, 0.195), Vector2(0.055, 0.16), Vector2(0.045, 0.125), Vector2(0.02, 0.1), Vector2(0.018, 0.06), Vector2(0.034, 0.045), Vector2(0.05, 0.02), Vector2(0.055, -0.03), Vector2(0, -0.03)]), Vector3(0, 2.87, 0.62))
	var wood: SurfaceTool = s.solid[4]
	J535._box(wood, Vector3(1.3, 0.04, 0.34), Vector3(0, 1.17, 0.62), 0.014); J535._box(wood, Vector3(1.22, 0.035, 0.03), Vector3(0, 1.135, 0.755), 0.008)
	for x: float in [-0.5, 0.0, 0.5]: s.stem(4, [Vector3(x, 0.86, 0.55), Vector3(x, 0.93, 0.56), Vector3(x, 1.02, 0.61), Vector3(x, 1.09, 0.7), Vector3(x, 1.15, 0.72)], [0.022, 0.025, 0.026, 0.024, 0.022], 8)
	# roof: a slab each side with standing seams, a ridge cap, barge boards and gutters
	var roof: SurfaceTool = s.solid[5]
	for k: float in [1.0, -1.0]:
		var one := J535._tool(); var run := 0.86
		J535._box(one, Vector3(run, 0.035, 1.36), Vector3(run * 0.5, 0, 0), 0.008)
		for i in 7: J535._box(one, Vector3(run - 0.02, 0.026, 0.02), Vector3(run * 0.5, 0.027, -0.6 + i * 0.2), 0.006)
		for z: float in [-0.68, 0.7]: J535._box(one, Vector3(run + 0.01, 0.09, 0.03), Vector3(run * 0.5, -0.025, z), 0.008)
		J535._box(one, Vector3(0.05, 0.045, 1.38), Vector3(run - 0.015, -0.03, 0.01), 0.015)
		var tilt := Basis(Vector3.BACK, -0.36); if k < 0.0: tilt = Basis(Vector3.UP, PI) * tilt
		roof.append_from(one.commit(), 0, Transform3D(tilt, Vector3(0, 2.855, 0.0)))
	J535._rod(roof, Vector3(0, 2.872, -0.69), Vector3(0, 2.872, 0.71), 0.03)
	for i in 7:      # the scalloped edge, seven tabs in turn
		var st: SurfaceTool = s.solid[6 if i % 2 == 0 else 7]; var x := -0.63 + i * 0.21; var tab := J535._tool(); var line := [Vector2(-0.103, 0.064), Vector2(0.103, 0.064), Vector2(0.103, -0.02)]
		for q in 7: line.append(Vector2(0.103 * cos(PI * (q + 1) / 8.0), -0.02 - 0.075 * sin(PI * (q + 1) / 8.0)))
		line.append(Vector2(-0.103, -0.02)); J535._prism(tab, line, 0.008, 0.008); tab.index()
		st.append_from(tab.commit(), 0, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x, 2.46, 0.63)))
	s.stem(8, [Vector3(0, 2.36, 0.545), Vector3(0, 2.45, 0.58), Vector3(0, 2.53, 0.68), Vector3(0, 2.53, 0.78), Vector3(0, 2.49, 0.82)], [0.014, 0.014, 0.013, 0.012, 0.012], 8)
	J535._put(s.solid[8], P596._lathe([Vector2(0, 0.035), Vector2(0.03, 0.03), Vector2(0.05, 0.0), Vector2(0.115, -0.045), Vector2(0.12, -0.055), Vector2(0.11, -0.055), Vector2(0.04, -0.015), Vector2(0, -0.01)]), Vector3(0, 2.475, 0.82))
	J535._put(s.solid[9], P596._lathe([Vector2(0, 0.08), Vector2(0.03, 0.075), Vector2(0.04, 0.045), Vector2(0.075, 0.0), Vector2(0.08, -0.03), Vector2(0.06, -0.07), Vector2(0.03, -0.088), Vector2(0, -0.092)]), Vector3(0, 2.38, 0.82))
	# price board: a frame round a panel, a heading and five rows of a name and a price
	J535._box(s.solid[10], Vector3(0.02, 0.56, 0.76), Vector3(0.702, 1.75, 0), 0.004)
	for y: float in [1.465, 2.035]: J535._box(s.solid[10], Vector3(0.045, 0.035, 0.8), Vector3(0.712, y, 0), 0.01)
	for z: float in [-0.385, 0.385]: J535._box(s.solid[10], Vector3(0.045, 0.6, 0.035), Vector3(0.712, 1.75, z), 0.01)
	J535._box(wall, Vector3(0.006, 0.045, 0.36), Vector3(0.714, 1.965, 0), 0.002)
	for i in 5:
		var y := 1.875 - i * 0.082; var long: float = [0.36, 0.28, 0.4, 0.31, 0.25][i]
		J535._box(wall, Vector3(0.006, 0.026, long), Vector3(0.714, y, 0.33 - long * 0.5), 0.002); J535._box(wall, Vector3(0.006, 0.026, 0.11), Vector3(0.714, y, -0.28), 0.002)
