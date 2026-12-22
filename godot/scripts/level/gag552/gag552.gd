extends RefCounted
## gag552 (`--no-gag552` leaves it out; PC only): the joke machines Vesk can hit, up close (yard/yard_polish.gd,
## sky/sky_polish.gd). The yard phone, punch clock, suggestion box, Unit 42's tank, crash board, card table and radio were
## stacks of bare boxes. They have rounded cases with seams and screws, a handset on a cradle, bezels, a speaker grille,
## boarded crates and hollow cups. Each piece keeps its node, material and place; colliders, hits and jokes are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-gag552") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")

## `n`'s own meshes, in the order they were built, take the shapes named in `keys` ("" leaves one alone).
static func dress(n: Node3D, keys: Array) -> void:
	if not ON: return
	var own := T550._meshes(n)
	for i in mini(keys.size(), own.size()): if keys[i] != "": own[i].mesh = T550._keep("g552 " + keys[i], _shape.bind(keys[i]))

static func phone(b: Node3D) -> void: dress(b, ["ph_post", "ph_case", "ph_lid", "ph_handset", "ph_dial", "ph_lamp", ""])
static func clock(b: Node3D) -> void: dress(b, ["ck_stand", "ck_case", "ck_face", "", "", "ck_slot", "ck_rack"])
static func box(b: Node3D) -> void: dress(b, ["bx_stand", "bx_case", "bx_lid", "bx_band", "bx_slot", "", "bx_plate"])
## The orange water used to lie just under the solid tub's top. Now it shows, so it is warm water, not a lamp.
static func tank(b: Node3D) -> void:
	dress(b, ["tk_tub", "tk_rim_x", "tk_rim_x", "tk_rim_z", "tk_rim_z", "", "tk_towel"])
	if not ON: return
	var water := StandardMaterial3D.new(); water.albedo_color = Color(0.72, 0.34, 0.08); water.roughness = 0.12
	water.emission_enabled = true; water.emission = Color(1.0, 0.45, 0.1); water.emission_energy_multiplier = 0.35
	T550._meshes(b)[5].material_override = water
static func board(b: Node3D) -> void: dress(b, ["bd_leg", "bd_leg", "bd_slate", "bd_head", "bd_ledge", "bd_chalk"])
static func radio(b: Node3D) -> void: dress(b, ["ra_crate", "ra_case", "ra_grille", "ra_knob", "ra_band", "ra_handle", "", "ra_mug"])
## table, top, three stools, nine cards and the one turned up, then pot, thermos, mug
static func cards(b: Node3D) -> void: dress(b, ["cd_table", "cd_top", "cd_stool", "cd_stool", "cd_stool", "", "", "", "", "", "", "", "", "", "", "cd_pot", "cd_flask", "cd_mug"])

static func _shape(st: SurfaceTool, key: String) -> void:
	match key:
		"ph_post", "ck_stand", "bx_stand":
			var h: float = { ph_post = 1.2, ck_stand = 1.1, bx_stand = 1.0 }[key]
			J535._put(st, K511.tube(0.045, 0.055, h)); J535._put(st, K511.tube(0.075, 0.13, 0.05), Vector3(0, -h * 0.5 + 0.04, 0)); J535._box(st, Vector3(0.34, 0.025, 0.3), Vector3(0, -h * 0.5 + 0.012, 0), 0.008)
			for x: float in [-0.13, 0.13]: for z: float in [-0.11, 0.11]: D505._add_bolt(st, Vector3(x, -h * 0.5 + 0.025, z), 0.016, 0.012, Vector3.UP)
			J535._box(st, Vector3(0.2, 0.04, 0.16), Vector3(0, h * 0.5 - 0.09, 0), 0.01)
		"ph_case":
			J535._box(st, Vector3(0.42, 0.55, 0.22), Vector3(0, 0, -0.02), 0.045); J535._box(st, Vector3(0.36, 0.49, 0.03), Vector3(0, 0, 0.1), 0.014)
			J535._box(st, Vector3(0.36, 0.05, 0.1), Vector3(0, -0.23, 0.12), 0.015); _screws(st, 0.155, 0.215, 0.116, 0.011)
		"ph_lid":
			var one := J535._tool(); J535._box(one, Vector3(0.5, 0.03, 0.38), Vector3.ZERO, 0.012)
			st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 0.01, 0.02))); J535._box(st, Vector3(0.44, 0.05, 0.24), Vector3(0, -0.02, -0.03), 0.01)
		"ph_handset":      # earpiece, grip, mouthpiece, on two cradle pegs
			for y: float in [-0.13, 0.13]:
				st.append_from(K511._lathe([Vector2(0, 0.03), Vector2(0.036, 0.028), Vector2(0.05, 0.015), Vector2(0.05, -0.02), Vector2(0.03, -0.035), Vector2(0, -0.035)]), 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, y, 0.01)))
				J535._rod(st, Vector3(0, y * 0.55, -0.045), Vector3(0, y * 0.55, 0.05), 0.016)
			for i in 6:
				var a := lerpf(-1.0, 1.0, i / 6.0); var b := lerpf(-1.0, 1.0, (i + 1) / 6.0); J535._rod(st, Vector3(0, a * 0.13, 0.075 - a * a * 0.035), Vector3(0, b * 0.13, 0.075 - b * b * 0.035), 0.024)
		"ph_dial":
			var d := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
			st.append_from(K511._lathe([Vector2(0, 0.022), Vector2(0.018, 0.02), Vector2(0.022, 0.012), Vector2(0.062, 0.01), Vector2(0.068, 0.0), Vector2(0.068, -0.01), Vector2(0, -0.01)]), 0, d)
			for i in 9: st.append_from(K511.rim(0.0085, 0.003), 0, d * Transform3D(Basis.IDENTITY, Vector3(sin(i * 0.6) * 0.045, 0.011, cos(i * 0.6) * 0.045)))
		"ph_lamp": J535._put(st, K511._lathe([Vector2(0, 0.03), Vector2(0.018, 0.026), Vector2(0.03, 0.012), Vector2(0.035, -0.005), Vector2(0.035, -0.015), Vector2(0, -0.015)]))
		"ck_case":
			J535._box(st, Vector3(0.56, 0.6, 0.28), Vector3(0, 0, -0.02), 0.05); J535._box(st, Vector3(0.62, 0.05, 0.36), Vector3(0, 0.29, 0), 0.018)
			st.append_from(K511.rim(0.178, 0.014), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.12, 0.135))); st.append_from(K511.tube(0.19, 0.2, 0.05), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.12, 0.125)))
			J535._box(st, Vector3(0.4, 0.13, 0.05), Vector3(0, -0.18, 0.13), 0.02); _screws(st, 0.225, 0.24, 0.12, 0.013)
		"ck_face":      # the ring of hours is raised out of the plate, clear of the hands
			J535._put(st, K511._lathe([Vector2(0, 0.0), Vector2(0.158, 0.0), Vector2(0.162, 0.006), Vector2(0.17, 0.006), Vector2(0.17, -0.01), Vector2(0, -0.01)]))
			for i in 12: var one := J535._tool(); J535._box(one, Vector3(0.012 if i % 3 else 0.02, 0.008, 0.026), Vector3(0, 0.002, 0.136), 0.002); st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, i * TAU / 12), Vector3.ZERO))
		"ck_slot":
			for y: float in [-0.02, 0.02]: J535._box(st, Vector3(0.3, 0.014, 0.05), Vector3(0, y, 0.01), 0.005)
			for x: float in [-0.143, 0.143]: J535._box(st, Vector3(0.014, 0.054, 0.05), Vector3(x, 0, 0.01), 0.005)
			J535._box(st, Vector3(0.28, 0.03, 0.01), Vector3(0, 0, 0.012), 0.003)
		"ck_rack":
			J535._box(st, Vector3(0.22, 0.5, 0.02), Vector3(0, 0, -0.02), 0.006)
			for x: float in [-0.1, 0.1]: J535._box(st, Vector3(0.018, 0.5, 0.07), Vector3(x, 0, 0), 0.006)
			for i in 4: J535._box(st, Vector3(0.2, 0.05, 0.012), Vector3(0, -0.22 + i * 0.13, 0.03), 0.004); J535._box(st, Vector3(0.2, 0.01, 0.05), Vector3(0, -0.24 + i * 0.13, 0.005), 0.003)
			J535._rod(st, Vector3(0.1, 0.12, -0.02), Vector3(0.2, 0.12, -0.03), 0.014); J535._rod(st, Vector3(0.1, -0.12, -0.02), Vector3(0.2, -0.12, -0.03), 0.014)
		"bx_case":
			J535._box(st, Vector3(0.72, 0.5, 0.46), Vector3(0, 0, -0.02), 0.04); J535._box(st, Vector3(0.62, 0.4, 0.03), Vector3(0, 0, 0.225), 0.014)
			for x: float in [-0.24, 0.24]: J535._rod(st, Vector3(x - 0.05, -0.215, 0.235), Vector3(x + 0.05, -0.215, 0.235), 0.014)
			_screws(st, 0.28, 0.17, 0.24, 0.012)
		"bx_lid":
			J535._box(st, Vector3(0.78, 0.035, 0.56), Vector3(0, -0.015, 0), 0.012); J535._box(st, Vector3(0.7, 0.035, 0.48), Vector3(0, 0.015, 0), 0.015); J535._box(st, Vector3(0.78, 0.05, 0.02), Vector3(0, -0.035, 0.275), 0.006)
			for x: float in [-0.22, 0.22]: J535._rod(st, Vector3(x - 0.05, -0.02, -0.285), Vector3(x + 0.05, -0.02, -0.285), 0.016)
		"bx_band": J535._box(st, Vector3(0.12, 0.515, 0.5), Vector3.ZERO, 0.04)
		"bx_slot":
			for y: float in [-0.022, 0.022]: J535._box(st, Vector3(0.38, 0.016, 0.035), Vector3(0, y, 0), 0.006)
			J535._box(st, Vector3(0.36, 0.035, 0.012), Vector3(0, 0, -0.004), 0.003)
		"bx_plate": J535._box(st, Vector3(0.4, 0.14, 0.014), Vector3.ZERO, 0.005); _screws(st, 0.175, 0.045, 0.007, 0.009)
		"tk_tub":      # open steel tub: four walls with pressed ribs on two skids
			J535._box(st, Vector3(1.9, 0.08, 1.3), Vector3(0, -0.24, 0), 0.02)
			for s: float in [-1.0, 1.0]:
				J535._box(st, Vector3(2.0, 0.62, 0.07), Vector3(0, 0.04, s * 0.665), 0.02); J535._box(st, Vector3(0.07, 0.62, 1.4), Vector3(s * 0.965, 0.04, 0), 0.02); J535._box(st, Vector3(1.8, 0.1, 0.16), Vector3(0, -0.3, s * 0.45), 0.02)
				for i in 6: J535._box(st, Vector3(0.12, 0.44, 0.05), Vector3((i - 2.5) * 0.32, 0.03, s * 0.695), 0.022)
				for i in 4: J535._box(st, Vector3(0.05, 0.44, 0.12), Vector3(s * 0.995, 0.03, (i - 1.5) * 0.32), 0.022)
			J535._put(st, K511.tube(0.05, 0.05, 0.1), Vector3(0.7, -0.2, 0.72)); J535._wheel(st, Vector3(0.7, -0.14, 0.74), 0.06, 0.03)
		"tk_rim_x": J535._rod(st, Vector3(-1.02, 0, 0), Vector3(1.02, 0, 0), 0.045)
		"tk_rim_z": J535._rod(st, Vector3(0, 0, -0.72), Vector3(0, 0, 0.72), 0.045)
		"tk_towel":      # folded over the rim: a flap down each side
			for i in 7:
				var a := (i - 3) * PI / 7.0; var p := Vector3(sin(a) * 0.058, cos(a) * 0.058, 0); var one := J535._tool()
				J535._box(one, Vector3(0.03, 0.014, 0.6), Vector3.ZERO, 0.004); st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.BACK, -a), p))
			for s: float in [-1.0, 1.0]:
				var drop := 0.3 if s > 0.0 else 0.2
				for i in 5: J535._box(st, Vector3(0.014 + 0.012 * (i % 2), drop, 0.124), Vector3(s * 0.06, -drop * 0.5 + 0.01, (i - 2) * 0.119), 0.006)
				J535._box(st, Vector3(0.03, 0.03, 0.6), Vector3(s * 0.06, -drop + 0.06, 0), 0.006)
		"bd_leg": J535._box(st, Vector3(0.07, 1.6, 0.06), Vector3.ZERO, 0.014); J535._box(st, Vector3(0.09, 0.04, 0.5), Vector3(0, -0.78, 0.04), 0.012); J535._rod(st, Vector3(0, -0.76, -0.18), Vector3(0, -0.3, -0.02), 0.018)
		"bd_slate":
			J535._box(st, Vector3(1.38, 0.93, 0.05), Vector3(0, 0, -0.005), 0.006)
		"bd_head":      # the frame in one piece round the slate, 0.5 under this board
			J535._box(st, Vector3(1.5, 0.08, 0.1), Vector3.ZERO, 0.018)
			for s: float in [-1.0, 1.0]: J535._box(st, Vector3(0.07, 1.0, 0.09), Vector3(s * 0.715, -0.5, 0), 0.016)
			for s: float in [-1.0, 1.0]: for y: float in [0.0, -0.95]: D505._add_bolt(st, Vector3(s * 0.715, y, 0.05), 0.016, 0.01)
		"bd_ledge": J535._box(st, Vector3(1.5, 0.03, 0.15), Vector3(0, -0.01, 0), 0.01); J535._box(st, Vector3(1.5, 0.05, 0.02), Vector3(0, 0.01, 0.07), 0.007); J535._box(st, Vector3(1.5, 0.07, 0.03), Vector3(0, 0.01, -0.06), 0.01)
		"bd_chalk": st.append_from(K511.tube(0.012, 0.014, 0.11), 0, Transform3D(Basis(Vector3.BACK, 1.45), Vector3(0, -0.005, 0)))
		"ra_crate": _crate(st, Vector3(0.7, 0.6, 0.45))
		"cd_stool": _crate(st, Vector3(0.5, 0.5, 0.5))
		"cd_table": _crate(st, Vector3(1.1, 0.76, 0.8))
		"cd_top":
			for i in 5: J535._box(st, Vector3(1.3, 0.045, 0.192), Vector3(0, 0, (i - 2) * 0.2), 0.008)
		"cd_pot":
			J535._put(st, K511._lathe([Vector2(0, -0.035), Vector2(0.096, -0.035), Vector2(0.1, 0.045), Vector2(0.112, 0.05), Vector2(0.114, 0.044), Vector2(0.108, 0.038), Vector2(0.108, -0.04), Vector2(0.1, -0.05), Vector2(0, -0.05)]))
			for i in 7: st.append_from(K511.tube(0.026, 0.026, 0.008), 0, Transform3D(Basis(Vector3(1, 0, 0.4 * (i % 3)).normalized(), 0.3 * (i % 4 - 1.5)), Vector3(sin(i * 2.4) * 0.05, -0.02 + i * 0.005, cos(i * 2.4) * 0.05)))
		"cd_flask": J535._put(st, K511._lathe([Vector2(0, 0.13), Vector2(0.036, 0.13), Vector2(0.042, 0.122), Vector2(0.046, 0.06), Vector2(0.05, 0.055), Vector2(0.05, 0.045), Vector2(0.045, 0.04), Vector2(0.06, 0.015), Vector2(0.06, -0.09), Vector2(0.063, -0.095), Vector2(0.063, -0.115), Vector2(0.055, -0.12), Vector2(0, -0.12)]))
		"cd_mug": _mug(st, 0.05, 0.08)
		"ra_mug": _mug(st, 0.06, 0.12)
		"ra_case":
			J535._box(st, Vector3(0.66, 0.42, 0.26), Vector3(0, 0, -0.01), 0.05); J535._box(st, Vector3(0.6, 0.36, 0.03), Vector3(0, 0, 0.13), 0.014)
			st.append_from(K511.rim(0.138, 0.012), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.15, 0, 0.148)))
			for x: float in [-0.22, 0.22]: J535._put(st, K511.tube(0.03, 0.035, 0.03), Vector3(x, -0.21, 0.05)); J535._put(st, K511.tube(0.03, 0.035, 0.03), Vector3(x, -0.21, -0.07))
			for x: float in [0.11, 0.25]: st.append_from(K511.tube(0.018, 0.022, 0.03), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, -0.14, 0.15)))
		"ra_grille":      # lies along its own Y: a dished cone behind five bars
			J535._put(st, K511._lathe([Vector2(0, -0.004), Vector2(0.03, -0.004), Vector2(0.04, -0.012), Vector2(0.115, -0.001), Vector2(0.13, 0.004), Vector2(0.13, -0.01), Vector2(0, -0.012)]))
			for i in 7:
				var x := (i - 3) * 0.034; J535._box(st, Vector3(0.012, 0.01, 2.0 * sqrt(0.0165 - x * x)), Vector3(x, 0.01, 0), 0.003)
		"ra_knob":
			J535._put(st, K511._lathe([Vector2(0, 0.03), Vector2(0.03, 0.03), Vector2(0.036, 0.024), Vector2(0.04, 0.0), Vector2(0.052, -0.004), Vector2(0.054, -0.015), Vector2(0, -0.015)]))
			for i in 14: var one := J535._tool(); J535._box(one, Vector3(0.006, 0.024, 0.006), Vector3(0, 0.014, 0.038), 0.002); st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, i * TAU / 14), Vector3.ZERO))
		"ra_band": J535._box(st, Vector3(0.18, 0.05, 0.01), Vector3.ZERO, 0.004)
		"ra_handle":
			J535._rod(st, Vector3(-0.15, 0.03, 0), Vector3(0.15, 0.03, 0), 0.02)
			for s: float in [-1.0, 1.0]: J535._rod(st, Vector3(s * 0.15, 0.03, 0), Vector3(s * 0.2, -0.03, 0), 0.014); J535._box(st, Vector3(0.05, 0.02, 0.05), Vector3(s * 0.2, -0.025, 0), 0.006)

## Four screw heads at (+-x, +-y, z).
static func _screws(st: SurfaceTool, x: float, y: float, z: float, r: float) -> void:
	for s: float in [-1.0, 1.0]: for t: float in [-1.0, 1.0]: D505._add_bolt(st, Vector3(s * x, t * y, z), r, r * 0.6)

## A boarded crate, `s` big: planks between corner posts, a lid of planks.
static func _crate(st: SurfaceTool, s: Vector3) -> void:
	J535._box(st, s - Vector3(0.07, 0.04, 0.07), Vector3.ZERO, 0.004)
	for a: float in [-1.0, 1.0]:
		for i in 3:
			var y := (i - 1) * s.y * 0.31
			J535._box(st, Vector3(s.x - 0.08, s.y * 0.28, 0.025), Vector3(0, y, a * (s.z * 0.5 - 0.025)), 0.006); J535._box(st, Vector3(0.025, s.y * 0.28, s.z - 0.08), Vector3(a * (s.x * 0.5 - 0.025), y, 0), 0.006)
		for b: float in [-1.0, 1.0]: J535._box(st, Vector3(0.07, s.y - 0.02, 0.07), Vector3(a * (s.x * 0.5 - 0.035), 0, b * (s.z * 0.5 - 0.035)), 0.01)
	var n := maxi(3, roundi(s.z / 0.16))
	for i in n: J535._box(st, Vector3(s.x, 0.03, s.z / n - 0.008), Vector3(0, s.y * 0.5 - 0.015, (i - (n - 1) * 0.5) * s.z / n), 0.006)

static func _mug(st: SurfaceTool, r: float, h: float) -> void:
	var y := h * 0.5
	J535._put(st, K511._lathe([Vector2(0, -y * 0.8), Vector2(r * 0.82, -y * 0.75), Vector2(r * 0.88, y * 0.96), Vector2(r * 0.94, y), Vector2(r, y * 0.94), Vector2(r * 0.94, -y * 0.9), Vector2(r * 0.86, -y), Vector2(0, -y)]))
	for i in 7:
		var a := lerpf(-1.4, 1.4, i / 7.0); var b := lerpf(-1.4, 1.4, (i + 1) / 7.0)
		J535._rod(st, Vector3(r * 0.9 + cos(a) * r * 0.6, sin(a) * y * 0.62, 0), Vector3(r * 0.9 + cos(b) * r * 0.6, sin(b) * y * 0.62, 0), r * 0.12)
