extends RefCounted
## lamp601 (`--no-lamp601` leaves it out; PC only): the twin street lamps along the viaduct (rt_lamp_twin) and the freight
## routes' floodlight masts (rt_flood_mast). The lamps were a stick with a cone on top, bars that did not meet and a ball
## for a flame; the masts had boxes hanging between two bars. Now: a turned fluted post, scrolled arms that carry the
## lanterns, a mantle in the glass; flanged mast with a round ladder, floodlights in yokes with cooling fins, visors and a
## bezel. Each surface keeps its place, size, colour, material and order; the glass and the glowing lenses are the old ones.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-lamp601") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const T600 := preload("res://scripts/level/tram600/tram600.gd")
const SURFACES := {"rt_lamp_twin": 6, "rt_flood_mast": 5}
static var _made := {}

static func shape(path: String, old: ArrayMesh) -> ArrayMesh:
	var key := path.get_file().get_basename()
	if not ON or old == null or not SURFACES.has(key) or old.get_surface_count() != SURFACES[key]: return old
	if not _made.has(key):
		_made[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("lamp601 " + key, func() -> Mesh:     # load614: kept on disk
			var s := T600.Parts.new(SURFACES[key])
			if key == "rt_lamp_twin": _lamp(s)
			else: _mast(s)
			return s.mesh(old), preload("res://scripts/level/load614/load614_mesh.gd").mats(old))
		T600._shadows(old, _made[key])
	return _made[key]

static func _lamp(s) -> void:
	var stone: SurfaceTool = s.solid[0]; var iron: SurfaceTool = s.solid[1]; var brass: SurfaceTool = s.solid[2]
	J535._box(stone, Vector3(0.62, 0.13, 0.62), Vector3(0, 0.065, 0), 0.02); J535._box(stone, Vector3(0.54, 0.3, 0.54), Vector3(0, 0.27, 0), 0.02); J535._box(stone, Vector3(0.6, 0.08, 0.6), Vector3(0, 0.46, 0), 0.025)
	J535._put(iron, T600._lathe([Vector2(0, 4.43), Vector2(0.03, 4.42), Vector2(0.05, 4.36), Vector2(0.11, 4.29), Vector2(0.15, 4.23), Vector2(0.15, 4.2), Vector2(0.08, 4.19), Vector2(0.075, 3.0), Vector2(0.088, 1.05), Vector2(0.1, 0.95), Vector2(0.105, 0.8), Vector2(0.14, 0.72), Vector2(0.18, 0.64), Vector2(0.2, 0.55), Vector2(0.2, 0.495), Vector2(0, 0.495)]))
	for i in 8:      # reeds up the lower post
		var o := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)); J535._rod(iron, o * 0.085 + Vector3(0, 1.02, 0), o * 0.078 + Vector3(0, 2.14, 0), 0.014)
	for y: float in [0.95, 2.2, 4.0]:
		J535._put(brass, T600._lathe([Vector2(0.07, 0.03), Vector2(0.11, 0.028), Vector2(0.127, 0.0), Vector2(0.11, -0.028), Vector2(0.07, -0.03)]), Vector3(0, y, 0))
	J535._put(brass, T600._lathe([Vector2(0, 0.06), Vector2(0.01, 0.052), Vector2(0.024, 0.03), Vector2(0.048, 0.0), Vector2(0.04, -0.025), Vector2(0.02, -0.035), Vector2(0.03, -0.05), Vector2(0, -0.05)]), Vector3(0, 4.47, 0))
	var side := T600.Parts.new(6); var arm: SurfaceTool = side.solid[1]; var trim: SurfaceTool = side.solid[2]
	var bar := [Vector3(0.05, 4.13, 0), Vector3(0.28, 4.155, 0)]; var thick := [0.03, 0.026]
	for i in 7: var a := PI / 2 * (1.0 - i / 6.0); bar.append(Vector3(0.53 + 0.13 * cos(a), 4.03 + 0.13 * sin(a), 0)); thick.append(0.023)
	bar.append(Vector3(0.66, 3.98, 0)); thick.append(0.02); side.stem(1, bar, thick, 8)
	var curl := []; var fat := []
	for i in 21:      # the scroll under it, out from the post and curling in on itself
		var t := i / 20.0
		if t < 0.45: curl.append(Vector3(lerpf(0.07, 0.36, t / 0.45), 3.72 + 0.4 * sin(PI / 2 * t / 0.45), 0))
		else: var u := (t - 0.45) / 0.55; var a := PI / 2 - u * TAU * 0.85; var r := lerpf(0.11, 0.035, u); curl.append(Vector3(0.38 + r * cos(a), 4.01 + r * sin(a), 0))
		fat.append(lerpf(0.02, 0.011, t))
	side.stem(1, curl, fat, 6)
	J535._put(arm, T600._lathe([Vector2(0, 4.0), Vector2(0.03, 3.995), Vector2(0.04, 3.965), Vector2(0.09, 3.94), Vector2(0.14, 3.915), Vector2(0.152, 3.9), Vector2(0.145, 3.885), Vector2(0, 3.885)]), Vector3(0.66, 0, 0))
	for i in 4:
		var a := PI / 4 + i * PI / 2; J535._rod(trim, Vector3(0.66 + 0.118 * cos(a), 3.89, 0.118 * sin(a)), Vector3(0.66 + 0.134 * cos(a), 3.45, 0.134 * sin(a)), 0.011)
	J535._put(trim, T600._lathe([Vector2(0, 3.475), Vector2(0.128, 3.475), Vector2(0.142, 3.462), Vector2(0.138, 3.44), Vector2(0.09, 3.425), Vector2(0.03, 3.415), Vector2(0.022, 3.395), Vector2(0, 3.385)]), Vector3(0.66, 0, 0))
	J535._put(side.solid[5], T600._lathe([Vector2(0, 3.77), Vector2(0.02, 3.765), Vector2(0.045, 3.735), Vector2(0.066, 3.69), Vector2(0.07, 3.65), Vector2(0.055, 3.61), Vector2(0.03, 3.595), Vector2(0, 3.595)]), Vector3(0.66, 0, 0))
	J535._put(trim, T600._lathe([Vector2(0, 3.6), Vector2(0.035, 3.6), Vector2(0.03, 3.55), Vector2(0.05, 3.48), Vector2(0, 3.47)]), Vector3(0.66, 0, 0))      # the burner under the mantle
	s.add(side, Transform3D.IDENTITY); s.add(side, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	# the plate on the post, on two straps
	J535._box(s.solid[3], Vector3(0.36, 0.44, 0.03), Vector3(0, 3.2, 0.107), 0.01)
	for y: float in [3.035, 3.365]: J535._put(iron, T600._lathe([Vector2(0.07, 0.02), Vector2(0.09, 0.018), Vector2(0.09, -0.018), Vector2(0.07, -0.02)]), Vector3(0, y, 0))
	J535._box(brass, Vector3(0.2, 0.2, 0.02), Vector3(0, 3.22, 0.128), 0.008)
	for x: float in [-0.15, 0.15]:
		for y: float in [3.02, 3.38]: brass.append_from(T600._lathe([Vector2(0, 0.012), Vector2(0.01, 0.01), Vector2(0.015, 0.0), Vector2(0, 0.0)]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, y, 0.121)))

static func _mast(s) -> void:
	var iron: SurfaceTool = s.solid[1]; var pole: SurfaceTool = s.solid[2]; var head: SurfaceTool = s.solid[3]
	J535._box(s.solid[0], Vector3(0.9, 0.14, 0.9), Vector3(0, 0.07, 0), 0.02); J535._box(s.solid[0], Vector3(0.78, 0.07, 0.78), Vector3(0, 0.165, 0), 0.02)
	J535._put(pole, T600._lathe([Vector2(0, 9.1), Vector2(0.12, 9.1), Vector2(0.17, 4.6), Vector2(0.217, 0.24), Vector2(0.3, 0.235), Vector2(0.3, 0.195), Vector2(0, 0.19)]))
	var nut := T600._lathe([Vector2(0, 0.12), Vector2(0.018, 0.118), Vector2(0.02, 0.055), Vector2(0.045, 0.05), Vector2(0.048, 0.0), Vector2(0, 0.0)])
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.32, 0.32]: J535._put(iron, nut, Vector3(x, 0.2, z))
	for i in 4:      # webs that stiffen the foot
		var one := J535._tool(); J535._prism(one, [Vector2(0.17, 0.2), Vector2(0.3, 0.2), Vector2(0.3, 0.24), Vector2(0.215, 0.52), Vector2(0.17, 0.52)], 0.012, 0.012)
		pole.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3.ZERO))
	for i in 6:      # flanged joints; the ladder is held at each
		var y := 1.195 + i * 1.4; var r := lerpf(0.217, 0.12, (y - 0.2) / 8.9)
		J535._put(iron, T600._lathe([Vector2(r - 0.02, 0.028), Vector2(r + 0.016, 0.026), Vector2(r + 0.022, 0.006), Vector2(r + 0.012, 0.0), Vector2(r + 0.022, -0.006), Vector2(r + 0.016, -0.026), Vector2(r - 0.02, -0.028)]), Vector3(0, y, 0))
		for x: float in [-0.18, 0.18]: J535._rod(iron, Vector3(x * 0.55, y, -r * 0.8), Vector3(x, y, -0.305), 0.012)
	for x: float in [-0.18, 0.18]: s.stem(1, [Vector3(x, 0.85, -0.305), Vector3(x, 8.35, -0.305)], [0.018, 0.018], 8)
	for i in 24: s.stem(1, [Vector3(-0.18, 1.0 + i * 0.31, -0.305), Vector3(0.18, 1.0 + i * 0.31, -0.305)], [0.012, 0.012], 6)
	# the head: two round rails on a crosspiece, three floodlights in yokes
	for y: float in [9.1, 9.7]:
		s.stem(1, [Vector3(-1.105, y, 0.1), Vector3(-1.1, y, 0.1), Vector3(1.1, y, 0.1), Vector3(1.105, y, 0.1)], [0.0, 0.045, 0.045, 0.0], 10)
	for x: float in [-1.06, -0.375, 0.375, 1.06]: s.stem(1, [Vector3(x, 9.1, 0.1), Vector3(x, 9.7, 0.1)], [0.026, 0.026], 6)
	J535._box(iron, Vector3(0.34, 0.12, 0.2), Vector3(0, 9.08, 0.02), 0.02)
	var up := Vector3(0, 0.819, 0.574); var out := Vector3(0, -0.574, 0.819); var frame := Basis(Vector3.RIGHT, up, out)      # `out` is where the lenses look
	var lamp := T600.Parts.new(5); var shell: SurfaceTool = lamp.solid[3]; var yoke: SurfaceTool = lamp.solid[1]
	J535._box(shell, Vector3(0.56, 0.44, 0.2), Vector3(0, 0, -0.125), 0.05); J535._box(shell, Vector3(0.44, 0.34, 0.12), Vector3(0, 0, -0.25), 0.04)
	for i in 7: J535._box(shell, Vector3(0.012, 0.32, 0.07), Vector3(-0.18 + i * 0.06, 0, -0.33), 0.003)      # cooling fins
	for y: float in [-0.215, 0.215]: J535._box(shell, Vector3(0.59, 0.035, 0.1), Vector3(0, y, -0.015), 0.01)      # bezel
	for x: float in [-0.275, 0.275]: J535._box(shell, Vector3(0.035, 0.44, 0.1), Vector3(x, 0, -0.015), 0.01)
	J535._box(shell, Vector3(0.6, 0.014, 0.15), Vector3(0, 0.236, 0.075), 0.004)      # visor
	for x: float in [-0.312, 0.312]:
		J535._box(yoke, Vector3(0.018, 0.05, 0.3), Vector3(x, 0, -0.27), 0.005)
		yoke.append_from(T600._lathe([Vector2(0, 0.02), Vector2(0.03, 0.018), Vector2(0.04, 0.0), Vector2(0, 0.0)]), 0, Transform3D(Basis(Vector3.BACK, -signf(x) * PI / 2), Vector3(x, 0, -0.14)))
	J535._box(yoke, Vector3(0.64, 0.05, 0.018), Vector3(0, 0, -0.42), 0.005)
	for x: float in [-0.75, 0.0, 0.75]: s.add(lamp, Transform3D(frame, Vector3(x, 9.32, 0.5)))
	# the cable down the pole into its box
	s.stem(1, [Vector3(0.0, 9.05, 0.13), Vector3(0.0, 8.6, 0.14), Vector3(0.0, 5.0, 0.18), Vector3(0.0, 1.7, 0.215)], [0.013, 0.013, 0.013, 0.013], 6)
	J535._box(iron, Vector3(0.2, 0.3, 0.1), Vector3(0, 1.58, 0.24), 0.02)
