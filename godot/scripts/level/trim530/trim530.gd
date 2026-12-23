extends RefCounted
## trim530: the wall and pier dressing of Dock Plaza and the Cargo Docks (look64) was built from bare boxes, cylinders and
## balls. Same pieces, places, sizes, colours, lamps and colliders; only the drawn shape is finished: louvred shutters, fuse
## boxes with a door, planters with soil, leaves and flowers, slatted benches, ribbed drums and bins, tarps that fold over
## their load, nets that lie on the crates, turned bollards and lamp posts, horned cleats, laid rope. PC tier only,
## `--no-trim530` turns it off. look64 calls each maker with `K` = { add, ray = its _add and _ray, tint / metal = its two paint materials }.
## Nothing here draws a random number, so the rest of the dressing lands where it did.
const Bags := preload("res://scripts/level/bags514/bags514.gd")
const Wreck := preload("res://scripts/level/bags514/wreck515.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")
const Mat500 := preload("res://scripts/level/mat500/mat500.gd")
const H565 := preload("res://scripts/level/hover565/hover565.gd")
const TK := preload("res://scripts/level/terrace/tkit.gd")
const Device := preload("res://scripts/device.gd")

const ROPE := Color(0.6, 0.44, 0.3)          # the kit's rope colour, in the paint materials
const DARK := Color(0.12, 0.12, 0.13)

static var ON := not OS.get_cmdline_user_args().has("--no-trim530")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

# ------------------------------------------------------------------ on the walls
static func shutters(K: Dictionary, T: Transform3D, y: float, c: Color) -> void:
	for s in [-1, 1]:
		K.add.call(_once("shutter%d" % s, _shutter.bind(float(s))), K.tint, T * _at(Vector3(s * H565.half(), y, 0.05), Vector3(0, s * H565.swing(), 0)), c)     # hover565: closed
	K.add.call(_once("rod", _rod), TK.mat("iron"), T * _at(Vector3(0, y + 0.72, 0.05)))

static func _shutter(s: float) -> Mesh:
	var p := [[_bx(0.4, 1.2, 0.008), _at(Vector3(0, 0, -0.016)), 0.3]]
	for x in [-0.222, 0.222]: p.append([_soft(Vector3(0.028, 0.65, 0.024), 0.007), _at(Vector3(x, 0, 0)), 1.0])
	for y in [-0.61, 0.0, 0.61]: p.append([_soft(Vector3(0.196, 0.04, 0.021), 0.007), _at(Vector3(0, y, 0)), 1.0])
	for bank in [-1.0, 1.0]:
		for i in 8: p.append([_bx(0.392, 0.062, 0.009), _at(Vector3(0, bank * 0.305 + (i - 3.5) * 0.0655, 0.002), Vector3(0.6, 0, 0)), 0.86])
	for y in [-0.45, 0.45]:                      # strap hinges on the outer edge
		p.append([_bx(0.2, 0.034, 0.008), _at(Vector3(s * 0.14, y, 0.027)), DARK])
		p.append([Look501._lathe("t_pin", [0.0, -0.035, 0.013, -0.035, 0.013, 0.035, 0.0, 0.035], 8), _at(Vector3(s * 0.25, y, 0.022)), DARK])
	return _join(p)

static func _rod() -> Mesh:
	var p := [[Look501._lathe("t_rod", [0.0, -0.85, 0.022, -0.845, 0.034, -0.825, 0.022, -0.8, 0.017, -0.79, 0.017, 0.79, 0.022, 0.8, 0.034, 0.825, 0.022, 0.845, 0.0, 0.85], 10), _at(Vector3.ZERO, Vector3(0, 0, PI / 2)), 1.0]]
	for x in [-0.72, 0.72]: p.append([_bx(0.03, 0.05, 0.05), _at(Vector3(x, 0, -0.026)), 1.0])
	return _join(p)

static func vent(K: Dictionary, T: Transform3D, y: float, m: Material = null, c := Color.WHITE) -> void:
	K.add.call(_once("vent", _vent), m if m else TK.mat("iron"), T * _at(Vector3(0, y, 0.14)), c, true)
	K.add.call(_once("vent_in", func() -> Mesh: return _bx(0.6, 0.4, 0.004)), K.tint, T * _at(Vector3(0, y, 0.281)), Color(0.03, 0.03, 0.035))

static func _vent() -> Mesh:
	var p := [[_soft(Vector3(0.35, 0.25, 0.14), 0.018), _at(), 1.0], [_bx(0.72, 0.012, 0.33), _at(Vector3(0, 0.262, 0.016), Vector3(0.09, 0, 0)), 1.0]]
	for s in [-1.0, 1.0]:
		p.append([_soft(Vector3(0.016, 0.215, 0.013), 0.005), _at(Vector3(s * 0.312, 0, 0.147)), 1.0])
		p.append([_soft(Vector3(0.296, 0.016, 0.013), 0.005), _at(Vector3(0, s * 0.199, 0.147)), 1.0])
		for x in [-0.33, 0.33]: p.append([_bolt(), _at(Vector3(x, s * 0.228, 0.14), Vector3(PI / 2, 0, 0)), 1.0])
	for k in 6: p.append([_bx(0.596, 0.05, 0.005), _at(Vector3(0, -0.15 + k * 0.06, 0.15), Vector3(0.75, 0, 0)), 1.0])
	return _join(p)

static func fuse_box(K: Dictionary, T: Transform3D, x: float, c: Color) -> void:
	K.add.call(_once("fuse", _fuse), K.tint, T * _at(Vector3(x, 1.1, 0.12)), c, true)

static func _fuse() -> Mesh:
	var p := [[_soft(Vector3(0.225, 0.275, 0.092), 0.016), _at(Vector3(0, 0, -0.008)), 0.85],
		[_soft(Vector3(0.198, 0.248, 0.011), 0.008), _at(Vector3(0, 0, 0.089)), 1.0],
		[_bx(0.47, 0.012, 0.225), _at(Vector3(0, 0.28, 0.0), Vector3(0.06, 0, 0)), 0.75],
		[_soft(Vector3(0.014, 0.045, 0.012), 0.005), _at(Vector3(0.165, -0.03, 0.108)), DARK],
		[Look501._lathe("t_bezel", [0.03, 0.0, 0.046, 0.002, 0.048, 0.012, 0.04, 0.018, 0.031, 0.012], 14), _at(Vector3(0.12, 0.18, 0.098), Vector3(PI / 2, 0, 0)), DARK],
		[Look501._lathe("t_gland", [0.03, 0.0, 0.045, 0.0, 0.045, 0.025, 0.034, 0.03, 0.034, 0.05, 0.02, 0.055], 10), _at(Vector3(-0.12, 0.27, -0.06)), DARK]]
	for y in [-0.17, 0.17]: p.append([Look501._lathe("t_hinge", [0.0, -0.03, 0.011, -0.03, 0.011, 0.03, 0.0, 0.03], 8), _at(Vector3(-0.204, y, 0.093)), 0.7])
	for k in 4: p.append([_bx(0.11, 0.008, 0.004), _at(Vector3(-0.06, -0.19 + k * 0.022, 0.1005)), 0.3])
	return _join(p)

static func board(K: Dictionary, T: Transform3D, x: float) -> void:
	K.add.call(_once("board", _board), TK.mat("wood_dark"), T * _at(Vector3(x, 1.6, 0.03)), Color.WHITE, true)

static func _board() -> Mesh:
	var p := []
	for k in 4: p.append([_bx(0.88, 0.166, 0.036), _at(Vector3(0, -0.2565 + k * 0.171, -0.006)), 1.0])
	for s in [-1.0, 1.0]:
		p.append([_soft(Vector3(0.022, 0.35, 0.025), 0.006), _at(Vector3(s * 0.428, 0, 0.004)), 1.0])
		p.append([_soft(Vector3(0.45, 0.022, 0.026), 0.006), _at(Vector3(0, s * 0.33, 0.004)), 1.0])
	return _join(p)

## a sheet pinned at the top, its lower edge curling off the board
static func paper() -> Mesh:
	return _once("paper", func() -> Mesh:
		var f := func(u: float, v: float) -> Vector3:     # u, v: -1 .. 1
			var low := clampf(-v * 0.5 + 0.5, 0.0, 1.0)
			return Vector3(u * 0.12, v * 0.13, 0.002 + 0.022 * low * low * low * (0.55 + 0.45 * u))
		var p := [[_sheet(f, 4, 6), _at(), 1.0], [Look501._lathe("t_tack", [0.007, 0.0, 0.007, 0.008, 0.011, 0.011, 0.0, 0.016], 8), _at(Vector3(0, 0.112, 0.003), Vector3(PI / 2, 0, 0)), Color(0.35, 0.05, 0.04)]]
		for k in 5: p.append([_sheet(func(u: float, v: float) -> Vector3: return (f.call(u * (0.75 if k < 4 else 0.4) - (0.0 if k < 4 else 0.35), 0.5 - k * 0.24 + v * (0.05 if k else 0.09)) as Vector3) + Vector3(0, 0, 0.0025), 3, 1), _at(), 0.45])
		return _join(p))

# ------------------------------------------------------------------ plants
## the soil box of a planter (T at its foot, against the wall)
static func planter(K: Dictionary, T: Transform3D, c: Color) -> void:
	K.add.call(_once("trough", _trough), K.tint, T * _at(Vector3(0, 0.3, 0.5)), c, true)
	K.add.call(_once("soil", _soil.bind(0.82, 0.32)), K.tint, T * _at(Vector3(0, 0.615, 0.5)), Color(0.28, 0.2, 0.13) * 0.6)

static func _trough() -> Mesh:
	var h := Vector3(0.85, 0.3, 0.35)
	var xs := []
	for e in [0.03, 0.045, 0.775, 0.79]: xs.append_array([-e, e])
	var push := func(q: Vector3) -> float:           # two sunk panels front and back, one on each end
		var a := smoothstep(0.031, 0.044, absf(q.x)) * (1.0 - smoothstep(0.776, 0.789, absf(q.x))) if absf(q.z) > h.z - 0.02 else 1.0 - smoothstep(0.255, 0.27, absf(q.z))
		return -0.016 * a * (1.0 - smoothstep(0.205, 0.22, absf(q.y + 0.01))) if absf(q.y) < h.y - 0.03 else 0.0
	var p := [[Bags._shell(h, 0.02, xs, [-0.23, -0.215, 0.195, 0.21], [-0.27, -0.255, 0.255, 0.27], push, Callable(), 0.0, true), _at(Vector3(0, 0, 0)), 1.0]]
	for s in [-1.0, 1.0]:
		p.append([_soft(Vector3(0.9, 0.035, 0.04), 0.014), _at(Vector3(0, 0.32, s * 0.36)), 0.75])
		p.append([_soft(Vector3(0.04, 0.035, 0.33), 0.014), _at(Vector3(s * 0.86, 0.32, 0)), 0.75])
		p.append([_soft(Vector3(0.862, 0.03, 0.02), 0.01), _at(Vector3(0, -0.265, s * 0.343)), 0.75])
	return _join(p)

static func _soil(hx: float, hz: float) -> Mesh:
	return _sheet(func(u: float, v: float) -> Vector3: return Vector3(u * hx, 0.012 * sin(u * hx * 23.0 + v * 2.0) * cos(v * hz * 29.0 + u) + 0.03 * (1.0 - v * v), -v * hz), int(hx * 26), 6)

static func window_box(K: Dictionary, T: Transform3D, y: float) -> void:
	K.add.call(_once("sill_box", _sill_box), TK.mat("wood_dark"), T * _at(Vector3(0, y, 0.2)), Color.WHITE, true)
	K.add.call(_once("sill_irons", _sill_irons), TK.mat("iron"), T * _at(Vector3(0, y - 0.2, 0.12)))
	K.add.call(_once("sill_soil", _soil.bind(0.51, 0.13)), K.tint, T * _at(Vector3(0, y + 0.1, 0.2)), Color(0.28, 0.2, 0.13) * 0.6)

static func lintel(K: Dictionary, T: Transform3D, y: float) -> void:
	K.add.call(_once("lintel", func() -> Mesh: return _join([[_soft(Vector3(0.6, 0.022, 0.05), 0.008), _at(Vector3(0, 0.018, 0)), 1.0],
		[_soft(Vector3(0.575, 0.02, 0.036), 0.008), _at(Vector3(0, -0.02, -0.01)), 0.9]])), K.tint, T * _at(Vector3(0, y, 0.04)), Color(0.9, 0.86, 0.78))

static func _sill_box() -> Mesh:
	var p := []
	for s in [-1.0, 1.0]:
		for k in 2: p.append([_soft(Vector3(0.545, 0.062, 0.011), 0.005), _at(Vector3(0, -0.066 + k * 0.128, s * 0.146)), 1.0])
		p.append([_soft(Vector3(0.012, 0.126, 0.138), 0.005), _at(Vector3(s * 0.532, 0, 0)), 1.0])
		for x in [-0.51, 0.51]: p.append([_soft(Vector3(0.024, 0.13, 0.008), 0.004), _at(Vector3(x, 0, s * 0.16)), 1.0])
	p.append([_bx(1.06, 0.02, 0.28), _at(Vector3(0, -0.115, 0)), 1.0])
	return _join(p)

static func _sill_irons() -> Mesh:
	var p := []
	for s in [-1.0, 1.0]:
		p.append([_bx(0.032, 0.28, 0.008), _at(Vector3(s * 0.45, 0.0, -0.112)), 1.0])
		p.append([_bx(0.032, 0.01, 0.3), _at(Vector3(s * 0.45, 0.066, 0.04)), 1.0])
		p.append([Look501._wire("t_stay", [Vector3(0, -0.12, -0.105), Vector3(0, -0.1, -0.05), Vector3(0, -0.055, 0.01), Vector3(0, 0.0, 0.05), Vector3(0, 0.035, 0.1), Vector3(0, 0.06, 0.17)], 0.011), _at(Vector3(s * 0.45, 0, 0)), 1.0])
	return _join(p)

## look64's _add: a plain ball in the leaf paint becomes leaves, a small painted one a flower. [mesh, material, place] or []
static func ball(mesh: Mesh, mat: Material, xf: Transform3D, tint: Material) -> Array:
	if not on() or mesh != TK.sphere_mesh(): return []
	var size := xf.basis.x.length()
	if mat == tint:
		if size > 0.15: return []
		var turn := Basis(Vector3.UP, fposmod(xf.origin.x * 7.1 + xf.origin.z * 3.7, TAU)) * Basis(Vector3.RIGHT, 0.5)
		return [_once("flower", _flower), mat, Transform3D(turn * Basis.from_scale(Vector3.ONE * size * 1.35), xf.origin)]
	for k in ["leaf", "leaf_dark"]:
		if mat == TK.mat(k): return [Mat500.puff(false), Mat500.leafy(mat, k), xf]
	return []

## unit flower facing up: two rings of cupped petals round a darker heart
static func _flower() -> Mesh:
	var p := []
	for ring in 2:
		var n := 6 if ring == 0 else 5
		var far := 0.5 if ring == 0 else 0.33; var up := 0.1 if ring == 0 else 0.24
		for i in n:
			var f := func(u: float, v: float) -> Vector3:
				var t := v * 0.5 + 0.5
				var w := 0.19 * sin(PI * clampf(t * 0.82 + 0.1, 0.0, 1.0)) * (1.0 if ring == 0 else 0.8)
				return Vector3(u * w, up * t * t + 0.05 * u * u + 0.06 * ring, -(0.05 + t * (far - 0.05)))
			p.append([_sheet(f, 2, 3), _at(Vector3.ZERO, Vector3(0, TAU * (i + 0.5 * ring) / n, 0)), 1.0 if ring == 0 else 0.86])
	p.append([Look501._lathe("t_heart", [0.0, 0.05, 0.1, 0.09, 0.105, 0.14, 0.06, 0.19, 0.0, 0.2], 8), _at(), Color(0.75, 0.42, 0.1)])
	return _join(p)

# ------------------------------------------------------------------ against the walls
static func bench(K: Dictionary, T: Transform3D) -> void:
	K.add.call(_once("bench", _bench), TK.mat("wood"), T, Color.WHITE, true)
	K.add.call(_once("bench_irons", _bench_irons), TK.mat("iron"), T)

static func _bench() -> Mesh:
	var p := []
	for k in 4: p.append([_soft(Vector3(0.85, 0.024, 0.041), 0.011), _at(Vector3(0, 0.46, 0.2 + k * 0.1)), 1.0])
	for k in 3: p.append([_soft(Vector3(0.85, 0.041, 0.018), 0.01), _at(Vector3(0, 0.72 + k * 0.12, 0.08 - k * 0.012), Vector3(-0.12, 0, 0)), 1.0])
	return _join(p)

static func _bench_irons() -> Mesh:
	var p := []
	for x in [-0.66, 0.66]:
		p.append([Look501._wire("t_leg_b", [Vector3(0, 0, 0.13), Vector3(0, 0.2, 0.16), Vector3(0, 0.42, 0.13), Vector3(0, 0.6, 0.085), Vector3(0, 1.0, 0.03)], 0.02), _at(Vector3(x, 0, 0)), 1.0])
		p.append([Look501._wire("t_leg_f", [Vector3(0, 0, 0.57), Vector3(0, 0.1, 0.53), Vector3(0, 0.25, 0.485), Vector3(0, 0.36, 0.5), Vector3(0, 0.425, 0.54)], 0.02), _at(Vector3(x, 0, 0)), 1.0])
		p.append([Look501._wire("t_brace", [Vector3(0, 0.22, 0.165), Vector3(0, 0.31, 0.24), Vector3(0, 0.34, 0.33), Vector3(0, 0.31, 0.42), Vector3(0, 0.22, 0.49)], 0.012), _at(Vector3(x, 0, 0)), 1.0])
		p.append([_bx(0.045, 0.016, 0.44), _at(Vector3(x, 0.426, 0.34)), 1.0])
		for z in [0.13, 0.565]: p.append([_soft(Vector3(0.04, 0.009, 0.045), 0.005), _at(Vector3(x, 0.009, z)), 1.0])
		for k in 4: p.append([_bolt(), _at(Vector3(x, 0.481, 0.2 + k * 0.1)), 1.0])
		for k in 3: p.append([_bolt(), _at(Vector3(x, 0.72 + k * 0.12, 0.097 - k * 0.012), Vector3(PI / 2, 0, 0)), 1.0])
	return _join(p)

static func bin(K: Dictionary, T: Transform3D) -> void:
	K.add.call(_once("bin", _bin), K.metal, T * _at(Vector3(0, 0, 0.4)), Color(0.28, 0.42, 0.4), true)

static func _bin() -> Mesh:
	var p := [[Look501._lathe("t_bin", [0.0, 0.03, 0.235, 0.03, 0.24, 0.0, 0.262, 0.0, 0.268, 0.05, 0.262, 0.06, 0.266, 0.16, 0.275, 0.17, 0.275, 0.2, 0.266, 0.21, 0.266, 0.72, 0.275, 0.73, 0.275, 0.76, 0.266, 0.77, 0.266, 0.895], 28), _at(), 1.0],
		[Look501._lathe("t_lid", [0.262, 0.885, 0.296, 0.885, 0.302, 0.895, 0.3, 0.925, 0.285, 0.945, 0.2, 0.972, 0.08, 0.985, 0.0, 0.987], 28), _at(), 0.7],
		[Look501._lathe("t_knob", [0.02, 0.98, 0.02, 1.0, 0.036, 1.008, 0.036, 1.022, 0.0, 1.03], 12), _at(), 0.5],
		[_bx(0.27, 0.1, 0.03), _at(Vector3(0, 0.6, 0.258)), Color(0.06, 0.05, 0.05)],
		[_soft(Vector3(0.155, 0.01, 0.034), 0.005), _at(Vector3(0, 0.664, 0.272), Vector3(0.3, 0, 0)), 0.75],
		[_soft(Vector3(0.155, 0.01, 0.022), 0.005), _at(Vector3(0, 0.54, 0.262)), 0.75]]
	for s in [-1.0, 1.0]: p.append([_soft(Vector3(0.01, 0.066, 0.026), 0.005), _at(Vector3(s * 0.146, 0.601, 0.258)), 0.75])
	return _join(p)

static func barrel(K: Dictionary, T: Transform3D, c: Color) -> void:
	K.add.call(_once("drum", _drum), K.metal, T, c, true)

static func _drum() -> Mesh:
	return _join([[Look501._lathe("t_drum", [0.0, 0.015, 0.345, 0.015, 0.35, 0.0, 0.372, 0.0, 0.378, 0.012, 0.366, 0.03, 0.366, 0.05, 0.361, 0.06, 0.366, 0.07, 0.366, 0.278], 28), _at(), 1.0],
		[Look501._lathe("t_hoop", [0.366, 0.278, 0.372, 0.285, 0.384, 0.298, 0.384, 0.312, 0.372, 0.325, 0.366, 0.332], 28), _at(), 0.7],
		[Look501._lathe("t_drum2", [0.366, 0.332, 0.366, 0.578], 28), _at(), 1.0],
		[Look501._lathe("t_hoop", [], 28), _at(Vector3(0, 0.3, 0)), 0.7],
		[Look501._lathe("t_drum3", [0.366, 0.632, 0.366, 0.84, 0.361, 0.85, 0.366, 0.86, 0.366, 0.88], 28), _at(), 1.0],
		[Look501._lathe("t_chime", [0.366, 0.88, 0.378, 0.898, 0.372, 0.915, 0.356, 0.915, 0.35, 0.9, 0.35, 0.885], 28), _at(), 0.7],
		[Look501._lathe("t_top", [0.35, 0.886, 0.3, 0.886, 0.292, 0.893, 0.0, 0.893], 28), _at(), 0.6],
		[Look501._lathe("t_bung", [0.055, 0.89, 0.055, 0.903, 0.046, 0.909, 0.03, 0.909, 0.026, 0.902, 0.0, 0.902], 12), _at(Vector3(0.2, 0, 0.06)), 0.35],
		[Look501._lathe("t_bung2", [0.03, 0.89, 0.03, 0.902, 0.022, 0.907, 0.0, 0.907], 10), _at(Vector3(-0.22, 0, -0.05)), 0.35]])

static func net_stack(K: Dictionary, T: Transform3D) -> void:
	var small := _once("crate_a", Wreck._boards.bind(Vector3(0.385, 0.4, 0.4), 4, 0.03)); var big := _once("crate_b", Wreck._boards.bind(Vector3(0.435, 0.35, 0.4), 4, 0.03))
	K.add.call(small, TK.mat("wood"), T * _at(Vector3(-0.4, 0.4, 0.55), Vector3(0, 0.05, 0)), Color.WHITE, true)
	K.add.call(small, TK.mat("wood_dark"), T * _at(Vector3(0.42, 0.4, 0.55), Vector3(0, -0.04, 0)), Color.WHITE, true)
	K.add.call(big, TK.mat("wood"), T * _at(Vector3(0.0, 1.15, 0.55), Vector3(0, 0.1, 0)), Color.WHITE, true)
	K.add.call(_once("net", _net), K.tint, T, ROPE)

## the net lies on the crates: up the front, over the lower tops, up and over the crate on top (its turn is in `front`)
static func _net() -> Mesh:
	var g := 0.022
	var front := func(x: float, y: float) -> float:
		if y > 0.8: return 0.95 - 0.1 * x + g
		return (0.95 - 0.05 * (x + 0.4) if x < 0.01 else 0.95 + 0.04 * (x - 0.42)) + g
	var edge := 0.5
	var p := []
	for i in 7:
		var x := -0.75 + i * 0.25
		var pts := [Vector3(x, 0.03, front.call(x, 0.0) + 0.05), Vector3(x, 0.12, front.call(x, 0.0) + 0.012), Vector3(x, 0.42, front.call(x, 0.0)), Vector3(x, 0.79, front.call(x, 0.0))]
		if absf(x) < edge: pts.append_array([Vector3(x, 0.84, front.call(x, 1.0)), Vector3(x, 1.15, front.call(x, 1.0)), Vector3(x, 1.5, front.call(x, 1.0)), Vector3(x, 1.5 + g, front.call(x, 1.0) - 0.04), Vector3(x, 1.5 + g, 0.16)])
		else: pts.append_array([Vector3(x, 0.8 + g, front.call(x, 0.0) - 0.04), Vector3(x, 0.8 + g, 0.16)])
		p.append([_rope(pts, 0.016), _at(), 1.0])
	for j in 5:
		var y := 0.2 + j * 0.27; var w := 0.8 if y < 0.8 else 0.46
		var pts := []
		for k in 13:
			var x := lerpf(-w, w, k / 12.0)
			pts.append(Vector3(x, y - 0.022 * absf(sin((x + 0.75) * PI / 0.25)), front.call(x, y) + 0.006))
		p.append([_rope(pts, 0.016), _at(), 1.0])
		for i in 7:
			var x := -0.75 + i * 0.25
			if absf(x) < w: p.append([_knot(), _at(Vector3(x, y, front.call(x, y) + 0.004)), 0.8])
	for z in [0.22, 0.42, 0.62, 0.82]:
		var s: float = 0.1 * (z - 0.55)
		p.append([_rope([Vector3(-0.83, 0.45, z), Vector3(-0.83, 0.79, z), Vector3(-0.79, 0.8 + g, z), Vector3(-0.5 + s, 0.83, z), Vector3(-0.475 + s, 0.9, z), Vector3(-0.475 + s, 1.48, z), Vector3(-0.44 + s, 1.5 + g, z),
			Vector3(0.44 + s, 1.5 + g, z), Vector3(0.475 + s, 1.48, z), Vector3(0.475 + s, 0.9, z), Vector3(0.5 + s, 0.83, z), Vector3(0.81, 0.8 + g, z), Vector3(0.85, 0.79, z), Vector3(0.85, 0.45, z)], 0.016), _at(), 1.0])
	return _join(p)

static func tarp(K: Dictionary, T: Transform3D, c: Color) -> void:
	K.add.call(_once("tarp", _tarp), K.tint, T * _at(Vector3(0, 0, 0.62)), c, true)
	K.add.call(_once("tarp_ropes", _tarp_ropes), K.tint, T * _at(Vector3(0, 0, 0.62)), ROPE)

const TA := 0.77      # half length and depth of the load
const TB := 0.51
## [how far out 0..1.1, height] of the cloth from the middle of the top (0) to the hem (1)
static func _drape(t: float) -> Vector2:
	if t < 0.42: var u := t / 0.42; return Vector2(u * 0.93, 1.2 - 0.2 * u * u)
	if t < 0.54: var u := (t - 0.42) / 0.12; return Vector2(0.93 + 0.07 * sin(u * PI / 2), 1.0 - 0.1 * (1.0 - cos(u * PI / 2)))
	var v := (t - 0.54) / 0.46
	return Vector2(1.0 + 0.07 * v * v, 0.9 - 0.87 * v)

static func _on_tarp(a: float, t: float, folds := 1.0) -> Vector3:
	var d := _drape(t); var ca := cos(a); var sa := sin(a)
	var x := signf(ca) * pow(absf(ca), 0.42) * TA; var z := signf(sa) * pow(absf(sa), 0.42) * TB
	var low := smoothstep(0.5, 1.0, t)
	var tied := 1.0 - exp(-pow((absf(x) - 0.45) / 0.07, 2.0))                                   # flat where the ropes hold it
	var f := (0.035 * sin(a * 11.0 + 0.7 * sin(a * 3.0)) + 0.015 * sin(a * 23.0 + 1.0)) * low * tied * folds
	var top := (1.0 - smoothstep(0.3, 0.5, t)) * folds
	var y := d.y + top * (0.05 * exp(-pow((x * d.x - 0.35) / 0.22, 2.0)) - 0.07 * exp(-pow((x * d.x + 0.12) / 0.14, 2.0)) + 0.012 * sin(x * d.x * 21.0 + z * 9.0)) * (1.0 if t > 0.0 else 0.0) - top * (0.052 if t == 0.0 else 0.0)
	return Vector3(x * (d.x + f), y + 0.03 * low * sin(a * 7.0) * folds * (1.0 if t < 1.0 else 0.4), z * (d.x + f * 1.4))

static func _tarp() -> Mesh:
	var n := 72; var m := 17
	var at := func(i: int, j: int) -> Vector3:
		if j == m: return Vector3(0, 0.03, 0)
		return _on_tarp(TAU * i / n, float(j) / (m - 1))
	return _join([[Look501._blob(at, n, m), _at(), func(q: Vector3) -> float: return 0.72 + 0.28 * smoothstep(0.0, 0.85, q.y)]])

static func _tarp_ropes() -> Mesh:
	var p := []
	for s in [-1.0, 1.0]:                              # over the load at x = +-0.45, front to back
		var pts := []
		for side in [1.0, -1.0]:
			var run := []
			for j in range(16, -1, -1):
				var t := j / 16.0; var w := _drape(t).x * TA
				if w <= 0.455: break
				var ca := pow(0.45 / w, 1.0 / 0.42)
				var q := _on_tarp(atan2(side * sqrt(1.0 - ca * ca), s * ca), t)
				run.append(q + Vector3(0, 0.013 if t < 0.5 else 0.0, side * (0.016 if t > 0.4 else 0.0)))
			if side < 0.0: run.reverse()
			pts.append_array(run)
		p.append([_rope(pts, 0.017), _at(), 1.0])
	var ring := []
	for i in 73: var q := _on_tarp(TAU * i / 72.0, 0.86); ring.append(Vector3(q.x * 1.018, q.y, q.z * 1.024))
	p.append([_rope(ring, 0.017), _at(), 1.0])
	for x in [-0.45, 0.45]: p.append([_knot(), Transform3D(Basis.from_scale(Vector3.ONE * 1.7), _on_tarp(atan2(1.0, 0.0), 0.86) + Vector3(x, 0, 0.022)), 0.85])
	return _join(p)

# ------------------------------------------------------------------ standing on the floor
static func lamp_post(K: Dictionary, T: Transform3D) -> void:
	K.add.call(_once("post", _post), TK.mat("iron"), T, Color.WHITE, true)
	K.add.call(_once("post_foot", _post_foot), TK.mat("iron"), T, Color.WHITE, true)      # on its own: cam254 finds the post by a piece standing in its collider

static func _post() -> Mesh:
	var p := [[Look501._lathe("t_post", [0.062, 0.46, 0.055, 1.05, 0.075, 1.065, 0.075, 1.1, 0.053, 1.115,
			0.042, 2.86, 0.062, 2.875, 0.062, 2.9, 0.04, 2.915, 0.04, 3.13, 0.055, 3.145, 0.04, 3.19, 0.0, 3.215], 16), _at(), 1.0],
		[Look501._lathe("t_shade", preload("res://scripts/level/g932/g932.gd").up_flat([0.0, 3.215, 0.03, 3.205, 0.045, 3.17, 0.09, 3.14, 0.19, 3.06, 0.195, 3.04, 0.175, 3.045, 0.08, 3.115, 0.0, 3.12]), 18), _at(Vector3(0.38, 0, 0)), 1.0],
		[Look501._wire("t_arm", [Vector3(0.0, 3.08, 0), Vector3(0.12, 3.17, 0), Vector3(0.25, 3.235, 0), Vector3(0.35, 3.24, 0), Vector3(0.38, 3.2, 0)], 0.017), _at(), 1.0],
		[Look501._wire("t_scroll", [Vector3(0.0, 2.86, 0), Vector3(0.1, 2.9, 0), Vector3(0.17, 2.98, 0), Vector3(0.2, 3.08, 0), Vector3(0.2, 3.2, 0)], 0.012), _at(), 1.0]]
	return _join(p)

static func _post_foot() -> Mesh:
	var p := [[Look501._lathe("t_post_foot", [0.0, 0.02, 0.2, 0.0, 0.2, 0.045, 0.185, 0.06, 0.15, 0.07, 0.135, 0.1, 0.13, 0.24, 0.145, 0.26, 0.145, 0.285, 0.11, 0.3, 0.075, 0.34, 0.062, 0.46], 16), _at(), 1.0]]
	for k in 4: p.append([_bolt(), _at(Vector3(cos(k * PI / 2 + 0.78) * 0.172, 0.052, sin(k * PI / 2 + 0.78) * 0.172)), 1.0])
	return _join(p)

static func bollard(K: Dictionary, T: Transform3D, hh: float, c: Color, tall: bool) -> void:
	K.add.call(_once("boll%.1f" % hh, _boll.bind(hh)), K.metal, T, c, true)
	K.add.call(_once("bands%.1f" % hh, func() -> Mesh:
		var r := 0.142
		return _join([[Look501._lathe("t_band_y", [r - 0.01, -0.05, r, -0.048, r, 0.048, r - 0.01, 0.05], 24), _at(Vector3(0, hh * 0.65, 0)), Color(0.96, 0.78, 0.18)],
			[Look501._lathe("t_band_k", [r - 0.01, -0.03, r, -0.028, r, 0.028, r - 0.01, 0.03], 24), _at(Vector3(0, hh * 0.45, 0)), DARK]])), K.tint, T, Color.WHITE)
	if tall: K.add.call(_once("loop", _hank.bind(0.165, 3, 0.02)), K.tint, T * _at(Vector3(0, hh * 0.86, 0), Vector3(0.1, 0, 0.06)), ROPE)

static func _boll(hh: float) -> Mesh:
	var p := [[Look501._lathe("t_boll%.1f" % hh, [0.0, 0.01, 0.2, 0.0, 0.2, 0.02, 0.19, 0.028, 0.155, 0.032, 0.142, 0.06, 0.138, hh * 0.45, 0.134, hh * 0.8, 0.128, hh * 0.86, 0.134, hh * 0.92, 0.152, hh * 0.955, 0.158, hh, 0.15, hh + 0.035, 0.12, hh + 0.07, 0.07, hh + 0.09, 0.0, hh + 0.098], 24), _at(), 1.0]]
	for k in 4: p.append([_bolt(), _at(Vector3(cos(k * PI / 2 + 0.78) * 0.174, 0.022, sin(k * PI / 2 + 0.78) * 0.174)), 0.8])
	return _join(p)

# ------------------------------------------------------------------ on the pier edge
static func cleat(K: Dictionary, T: Transform3D) -> void:
	K.add.call(_once("cleat", _cleat), TK.mat("iron"), T * _at(Vector3.ZERO, Vector3(0, 0.3, 0)))

static func _cleat() -> Mesh:
	var xs := [-0.25, -0.246, -0.235, -0.2, -0.15, -0.1, -0.05, 0.0, 0.05, 0.1, 0.15, 0.2, 0.235, 0.246, 0.25]
	var horn := func(x: float, i: int) -> Vector3:
		var e := absf(x) / 0.25; var r := 0.0 if e > 0.999 else lerpf(0.036, 0.02, e) * pow(1.0 - pow(e, 16.0), 0.5)
		return Vector3(x, 0.128 + 0.035 * e * e + cos(TAU * i / 10) * r * 0.85, sin(TAU * i / 10) * r)
	var p := [[_soft(Vector3(0.15, 0.011, 0.075), 0.008), _at(Vector3(0, 0.011, 0)), 1.0], [Bags._skin(horn, xs, 10), _at(), 1.0]]
	for s in [-1.0, 1.0]:
		p.append([Look501._lathe("t_foot", [0.045, 0.018, 0.034, 0.03, 0.026, 0.055, 0.026, 0.09, 0.032, 0.115], 12), _at(Vector3(s * 0.075, 0, 0)), 1.0])
		for z in [-0.05, 0.05]: p.append([_bolt(), _at(Vector3(s * 0.125, 0.02, z)), 1.0])
	return _join(p)

## a small hank of rope, wound on a cleat or hung on a rail
static func hank(K: Dictionary, xf: Transform3D) -> void:
	K.add.call(_once("hank", _hank.bind(0.07, 4, 0.012)), K.tint, xf, ROPE)

static func _hank(r: float, turns: int, thick: float) -> Mesh:
	var pts := []
	for i in turns * 18 + 1:
		var a := TAU * i / 18.0; var k := a / TAU
		pts.append(Vector3(cos(a) * (r + thick * 0.7 * sin(k * 2.6)), thick * 1.5 * sin(k * 1.9 + 0.4 * sin(a)), sin(a) * (r + thick * 0.7 * sin(k * 2.6))))
	return _rope(pts, thick)

static func coil(K: Dictionary, T: Transform3D, c: Color) -> void:
	# some pier edges run on under a wall, and the coil there stood half inside it: bring it out in front
	var z := 0.4
	var wall: Dictionary = K.ray.call(T * Vector3(0, 0.15, 1.5), T * Vector3(0, 0.15, 0.0))
	if wall: z = clampf((T.affine_inverse() * (wall.position as Vector3)).z + 0.37, 0.4, 1.1)
	for part in ["coil", "coil_end"]:            # two pieces: look272 hides whatever touches a hidden crate, and the end reaches further
		K.add.call(_once(part, _coil if part == "coil" else _coil_end), K.tint, T * _at(Vector3(0, 0, z)), c)

static func _coil() -> Mesh:
	var pts := []; var r := 0.034
	for layer in 4:                                    # out and in again, a layer at a time
		for i in 48:
			var u := i / 48.0; var a := TAU * (layer * 2 + u * 2.0)
			var in_out := u if layer % 2 == 0 else 1.0 - u
			pts.append(Vector3(cos(a) * lerpf(0.22, 0.305, in_out), r + (layer + smoothstep(0.9, 1.0, u)) * r * 1.8, sin(a) * lerpf(0.22, 0.305, in_out)))
	return _rope(pts, r)

static func _coil_end() -> Mesh:
	var r := 0.034
	var tail := [Vector3(0.24, r, 0.02), Vector3(0.3, r, 0.12), Vector3(0.36, r, 0.17), Vector3(0.42, r, 0.23), Vector3(0.41, r, 0.3), Vector3(0.34, r, 0.31), Vector3(0.29, r, 0.26), Vector3(0.31, r * 1.6, 0.19), Vector3(0.39, r * 2.9, 0.18), Vector3(0.48, r * 1.8, 0.24), Vector3(0.54, r, 0.34), Vector3(0.64, r, 0.47), Vector3(0.7, r, 0.56)]
	return _join([[_rope(_smooth(tail, 3), r * 0.9), _at(), 0.95],
		[Look501._lathe("t_whip", [0.0, -0.03, r * 1.02, -0.03, r * 1.02, 0.03, 0.0, 0.035], 10), _at(Vector3(0.7, r, 0.56), Vector3(PI / 2, 0.59, 0)), Color(0.35, 0.3, 0.25)]])

## the ring hung on a rail, built upright: axis along +z, middle at the origin
static func life_ring() -> Mesh:
	return _once("lifebuoy", func() -> Mesh:
		var tor := func(a0: float, a1: float, seg: int, grow: float) -> Mesh:
			return _sheet(func(u: float, v: float) -> Vector3:
				var a := lerpf(a0, a1, u * 0.5 + 0.5); var b := PI * v
				var d := 0.21 + (0.088 + grow) * cos(b)
				return Vector3(cos(a) * d, sin(a) * d, sin(b) * (0.062 + grow)), seg, 14, false)
		var p := [[tor.call(0.0, TAU, 40, 0.0), _at(), Color(0.96, 0.94, 0.9)]]
		var line := []
		for i in 49:
			var a := TAU * i / 48.0 + PI / 4
			var sag := absf(sin((a - PI / 4) * 2.0))
			line.append(Vector3(cos(a), sin(a), 0) * (0.312 + 0.028 * sag) + Vector3(0, -0.012 * sag, 0))
		p.append([_rope(line, 0.009), _at(), Color(0.7, 0.6, 0.42)])
		for k in 4:
			var a := k * PI / 2 + PI / 4
			p.append([tor.call(a - 0.2, a + 0.2, 6, 0.005), _at(), Color(0.75, 0.05, 0.03)])
		return _join(p))

# ------------------------------------------------------------------ shape makers
static func _once(key: String, make: Callable) -> Mesh:
	if not _made.has(key): _made[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("t530 " + key, make)   # load614: kept on disk between launches
	return _made[key]

static func _at(p := Vector3.ZERO, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), p)

static func _bx(x: float, y: float, z: float) -> Mesh:
	var b := BoxMesh.new(); b.size = Vector3(x, y, z)
	return b

static func _soft(h: Vector3, r: float) -> Mesh:
	return Bags._shell(h, r, [], [], [], Callable(), Callable(), 0.0, true)

static func _bolt() -> Mesh:
	return Look501._lathe("t_bolt", [0.014, 0.0, 0.014, 0.009, 0.009, 0.013, 0.0, 0.013], 6)

static func _knot() -> Mesh:
	return Look501._lathe("t_knot", [0.0, -0.02, 0.019, -0.011, 0.023, 0.0, 0.019, 0.011, 0.0, 0.02], 7)

## parts [mesh, place, shade, wear] as one surface; shade: a number, a colour, or shade(point), painted on the points;
## wear (for the junkyard's scrap paint, may be left out): x worn edges, y hollows
static func _join(parts: Array) -> ArrayMesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var X := PackedInt32Array(); var W := PackedVector2Array()
	for p in parts:
		var ar: Array = (p[0] as Mesh).surface_get_arrays(0)
		var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
		var t: Transform3D = p[1]; var from := V.size(); var nb := t.basis.inverse().transposed()
		var own := PackedColorArray() if ar[Mesh.ARRAY_COLOR] == null else ar[Mesh.ARRAY_COLOR] as PackedColorArray
		for i in v.size():
			var q := t * v[i]
			var c := Color.WHITE
			if p[2] is Color: c = p[2]
			else: var g: float = p[2].call(q) if p[2] is Callable else p[2]; c = Color(g, g, g)
			V.append(q); N.append((nb * n[i]).normalized()); C.append(c * own[i] if own.size() else c); W.append(p[3] if p.size() > 3 else Vector2.ZERO)
		if ar[Mesh.ARRAY_TEX_UV] == null: U.resize(V.size())
		else: U.append_array(ar[Mesh.ARRAY_TEX_UV])
		if ar[Mesh.ARRAY_INDEX] == null: for i in v.size(): X.append(from + i)
		else: for i in (ar[Mesh.ARRAY_INDEX] as PackedInt32Array): X.append(from + i)
	var out := []; out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = V; out[Mesh.ARRAY_NORMAL] = N; out[Mesh.ARRAY_TEX_UV] = U; out[Mesh.ARRAY_TEX_UV2] = W; out[Mesh.ARRAY_COLOR] = C; out[Mesh.ARRAY_INDEX] = X
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return am

## a sheet from f(u, v), both -1 .. 1, seen from the side where u runs right and v runs up. `back`: draw its other side too
static func _sheet(f: Callable, nu: int, nv: int, back := true) -> Mesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var X := PackedInt32Array()
	for s in ([1.0, -1.0] if back else [1.0]):
		var from := V.size()
		for i in nu + 1:
			for j in nv + 1:
				var u := 2.0 * i / nu - 1.0; var v := 2.0 * j / nv - 1.0; var e := 0.01
				var du: Vector3 = f.call(u + e, v) - f.call(u - e, v); var dv: Vector3 = f.call(u, v + e) - f.call(u, v - e)
				V.append(f.call(u, v)); N.append((du.cross(dv)).normalized() * s); U.append(Vector2(u, v))
		for i in nu:
			for j in nv:
				var a := from + i * (nv + 1) + j; var b := a + nv + 1
				X.append_array([a, b + 1, b, a, a + 1, b + 1] if s > 0.0 else [a, b, b + 1, a, b + 1, a + 1])
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = V; ar[Mesh.ARRAY_NORMAL] = N; ar[Mesh.ARRAY_TEX_UV] = U; ar[Mesh.ARRAY_INDEX] = X
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return am

## a rope of three strands along `pts`: the strands stand out and the lay between them is painted darker
static func _rope(pts: Array, r: float) -> Mesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var X := PackedInt32Array()
	var way := 0.0; var a := Vector3.ZERO; var n := 6
	for i in pts.size():
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i == 0: a = d.cross(Vector3.UP if absf(d.y) < 0.7 else Vector3.RIGHT).normalized()
		else: a = (a - d * a.dot(d)).normalized(); way += (pts[i] - pts[i - 1]).length()        # carried along, so it does not twist by itself
		var b := d.cross(a); var turn := way / (r * 9.0)
		for k in n:
			var th := TAU * k / n + turn; var o := a * cos(th) + b * sin(th)
			var hi := k % 2 == 0
			V.append(pts[i] + o * r * (1.0 if hi else 0.86)); N.append(o); var g := 1.0 if hi else 0.68; C.append(Color(g, g, g))
	for i in pts.size() - 1:
		for k in n:
			var p := i * n + k; var q := i * n + (k + 1) % n
			X.append_array([p, q + n, q, p, p + n, q + n])
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = V; ar[Mesh.ARRAY_NORMAL] = N; ar[Mesh.ARRAY_COLOR] = C; ar[Mesh.ARRAY_INDEX] = X
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return am

static func _smooth(p: Array, k: int) -> Array:
	var out := []
	for i in p.size() - 1:
		for s in k: out.append((p[i] as Vector3).cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], float(s) / k))
	out.append(p[-1])
	return out
