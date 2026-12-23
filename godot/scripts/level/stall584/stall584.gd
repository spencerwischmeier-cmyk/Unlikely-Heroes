extends RefCounted
## stall584 (PC only, `--no-stall584` leaves it out): two dockside models up close. The striped balloon (dk_blimp: moored
## at the docks, the sky ferry people step off, one in the far lanes) was a faceted egg with boards for fins and a box for
## a cabin; the fish stalls (dk_fish_stall) a wooden block under eight flat slabs, with fish like
## wrapped sweets. Each surface keeps its place, size, material and order, only the shapes in it are new. The chalk marks
## stay as they are.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-stall584") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")

static var _made := {}      # old mesh -> new one

## The new shape of model `path` ("dk_blimp", "dk_fish_stall") for its joined mesh; any other mesh comes back as it is.
static func shape(path: String, old: Mesh) -> Mesh:
	if not ON or old == null: return old
	var blimp := path.contains("dk_blimp")
	if not blimp and not path.contains("dk_fish_stall"): return old
	if _made.has(old): return _made[old]
	if old.get_surface_count() != (8 if blimp else 15): return old
	_made[old] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("s584 %s %s %s" % [path, old.resource_path, old.get_aabb()], _draw.bind(old, blimp), preload("res://scripts/level/load614/load614_mesh.gd").mats(old))     # load614: kept on disk between launches
	return _made[old]

static func _draw(old: Mesh, blimp: bool) -> ArrayMesh:
	var own := _blimp() if blimp else _stall(); var out := ArrayMesh.new()
	for s in old.get_surface_count():
		if own.has(s):
			var st: SurfaceTool = own[s]; st.index(); st.generate_tangents(); st.commit(out)
		else: out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, old.surface_get_arrays(s))
		out.surface_set_material(s, old.surface_get_material(s))
	return out

## A route kit's mesh, reshaped. The new one goes back into the kit list, where life144 looks for the cloth it sways.
static func kit(RL: GDScript, path: String) -> Mesh:
	var k: Dictionary = RL.kit(path); k.mesh = shape(path, k.mesh); return k.mesh

## The same for a loaded scene.
static func fit(n: Node, path: String) -> void:
	if not ON or n == null: return
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): mi.mesh = shape(path, mi.mesh)

# ---- the striped balloon: nose at -z, hull 8 long and 3.35 across, cabin below
static func _blimp() -> Dictionary:
	var own := {}
	for s in 8: own[s] = J535._tool()
	# cloth in ten bands, each blown up a little between its seams
	for band in 10: _band(own[1 if band % 2 == 1 else 0], -4.0 + band * 0.8)
	var brass: SurfaceTool = own[2]; var nose := Basis(Vector3.RIGHT, -PI / 2)      # +y turns to -z
	brass.append_from(K511._lathe([Vector2(0, 0.28), Vector2(0.05, 0.27), Vector2(0.07, 0.22), Vector2(0.06, 0.18), Vector2(0.13, 0.15), Vector2(0.21, 0.07), Vector2(0.27, -0.05), Vector2(0.3, -0.09), Vector2(0.3, -0.12), Vector2(0.24, -0.12)] as Array[Vector2]), 0, Transform3D(nose, Vector3(0, 0, -3.95)))
	# the ring round the propeller, and the cabin's brass: a rub rail and sills
	brass.append_from(K511._lathe([Vector2(0.34, 0.07), Vector2(0.375, 0.075), Vector2(0.395, 0.04), Vector2(0.39, -0.03), Vector2(0.37, -0.07), Vector2(0.345, -0.05), Vector2(0.335, 0.0), Vector2(0.34, 0.07)] as Array[Vector2]), 0, Transform3D(nose, Vector3(0, -2.55, 1.25)))
	for x: float in [-1.0, 1.0]:
		J535._rod(brass, Vector3(x * 0.505, -2.72, -0.86), Vector3(x * 0.505, -2.72, 0.86), 0.016)
		J535._box(brass, Vector3(0.05, 0.022, 1.72), Vector3(x * 0.515, -2.655, 0), 0.006)
	# fins: a swept fin and a rudder behind a gap
	for k in 4:
		var one := J535._tool()
		J535._prism(one, [Vector2(2.55, 0.95), Vector2(3.05, 1.16), Vector2(3.68, 1.25), Vector2(3.68, 0.3), Vector2(3.2, 0.3)], 0.045, 0.018)
		J535._prism(one, [Vector2(3.72, 1.25), Vector2(3.98, 1.24), Vector2(4.1, 1.12), Vector2(4.06, 0.42), Vector2(3.98, 0.3), Vector2(3.72, 0.3)], 0.034, 0.014)
		for y: float in [0.5, 1.02]: J535._rod(one, Vector3(0, y, 3.62), Vector3(0, y, 3.8), 0.034)
		one.index(); own[3].append_from(one.commit(), 0, Transform3D(Basis(Vector3.BACK, k * PI / 2), Vector3.ZERO))
	# struts, propeller cage and shaft
	var dark: SurfaceTool = own[4]
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.22, -0.78, 0.62, 0.95]: J535._rod(dark, Vector3(x * 0.4, -2.22, z * 0.86), Vector3(x * 0.52, -1.52, z), 0.022)
		J535._rod(dark, Vector3(x * 0.36, -2.55, 1.0), Vector3(x * 0.36, -2.55, 1.25), 0.014)
	J535._rod(dark, Vector3(0, -2.2, 1.0), Vector3(0, -2.18, 1.25), 0.014)
	_cabin(own[5])
	for x: float in [-1.0, 1.0]:
		for i in 4: J535._box(own[6], Vector3(0.03, 0.27, 0.35), Vector3(x * 0.505, -2.5, -0.6 + 0.4 * i), 0.012)
	# two twisted blades on a hub
	var prop: SurfaceTool = own[7]
	prop.append_from(K511._lathe([Vector2(0, 0.09), Vector2(0.035, 0.07), Vector2(0.055, 0.02), Vector2(0.055, -0.06), Vector2(0, -0.06)] as Array[Vector2]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -2.55, 1.3)))
	for side: float in [-1.0, 1.0]:
		var rows := []
		for r: Array in [[0.03, 0.03, 0.9], [0.1, 0.045, 0.75], [0.2, 0.05, 0.5], [0.28, 0.038, 0.35], [0.315, 0.012, 0.3]]:
			var c := Vector3(side * r[0], -2.55, 1.3); var w: float = r[1]; var a: float = r[2] * side
			var wide := Vector3(0, cos(a), sin(a)) * w; var thick := Vector3(0, -sin(a), cos(a)) * 0.008
			rows.append([c - wide, c - wide * 0.3 + thick, c + wide * 0.5 + thick, c + wide, c + wide * 0.5 - thick, c - wide * 0.3 - thick])
		_loft(prop, rows)
	return own

static func _band(st: SurfaceTool, z0: float) -> void:
	const S := 72; const N := 6; var one := J535._tool()
	var at := func(i: int, s: int) -> Vector3:
		var u := float(i) / N; var z := clampf(z0 + 0.8 * u, -3.999, 3.999); var a := TAU * s / S
		var r := sqrt(1.0 - pow(z / 4.0, 2.0)) * (0.988 + 0.014 * sqrt(maxf(0.0, sin(PI * u))) + 0.016 * sqrt(absf(sin(a * 6.0))))
		return Vector3(sin(a) * r * 1.66, cos(a) * r * 1.685, z)
	for i in N:
		for s in S:
			for c in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var p: Vector3 = at.call(i + c[0], (s + c[1]) % S); var du: Vector3 = at.call(mini(i + c[0] + 1, N), s + c[1]) - at.call(maxi(i + c[0] - 1, 0), s + c[1])
				var dv: Vector3 = at.call(i + c[0], s + c[1] + 1) - at.call(i + c[0], s + c[1] - 1)
				one.set_normal(dv.cross(du).normalized() if du.cross(dv).dot(p) < 0.0 else du.cross(dv).normalized())
				one.set_uv(Vector2((s + c[1]) * 0.146, p.z)); one.add_vertex(p)
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

## A little boat of a cabin: rounded ends, sides that draw in below, a roof with an overhang.
static func _cabin(st: SurfaceTool) -> void:
	var rows := []
	for r: Array in [[-1.1, 0.42], [-1.05, 0.62], [-0.95, 0.84], [-0.82, 1.0], [0.82, 1.0], [0.95, 0.9], [1.05, 0.72], [1.1, 0.55]]:
		var w: float = 0.5 * r[1]; var low: float = -2.88 + 0.16 * (1.0 - r[1]); var ring := []
		for p: Vector2 in [Vector2(0.55, low), Vector2(0.86, low + 0.05), Vector2(1.0, -2.74), Vector2(1.0, -2.27), Vector2(-1.0, -2.27), Vector2(-1.0, -2.74), Vector2(-0.86, low + 0.05), Vector2(-0.55, low)]: ring.append(Vector3(p.x * w, p.y, r[0]))
		rows.append(ring)
	_loft(st, rows)
	var roof := []
	for r: Array in [[-1.14, 0.4], [-1.08, 0.7], [-0.9, 1.0], [0.9, 1.0], [1.06, 0.8], [1.12, 0.55]]:
		var w: float = 0.54 * r[1]; roof.append([Vector3(w, -2.275, r[0]), Vector3(w, -2.245, r[0]), Vector3(w * 0.8, -2.2, r[0]), Vector3(-w * 0.8, -2.2, r[0]), Vector3(-w, -2.245, r[0]), Vector3(-w, -2.275, r[0])])
	_loft(st, roof)
	for x: float in [-1.0, 1.0]:
		for i in 5: J535._box(st, Vector3(0.03, 0.31, 0.035), Vector3(x * 0.512, -2.5, -0.8 + 0.4 * i), 0.008)      # window posts

## Closed rings of corners joined flat, ends closed.
static func _loft(st: SurfaceTool, rows: Array) -> void:
	var mids := rows.map(func(r: Array) -> Vector3: return r.reduce(func(s: Vector3, p: Vector3) -> Vector3: return s + p, Vector3.ZERO) / r.size())
	for i in rows.size() - 1:
		var n: int = rows[i].size()
		for s in n:
			var q := [rows[i][s], rows[i][(s + 1) % n], rows[i + 1][(s + 1) % n], rows[i + 1][s]]
			J535._face(st, q, (q[0] + q[1] + q[2] + q[3]) * 0.25 - (mids[i] + mids[i + 1]) * 0.5)
	J535._face(st, rows[0], mids[0] - mids[1]); J535._face(st, rows[-1], mids[-1] - mids[-2])

# ---- the fish stall: customers at +z, counter 2.4 wide, awning from 2.34 at the back to 2.0 at the front
static func _stall() -> Dictionary:
	var own := {}
	for s in 14: own[s] = J535._tool()
	var pale: SurfaceTool = own[0]; var dark: SurfaceTool = own[1]
	# counter: upright boards on two rails, between corner posts, on a plinth
	J535._box(pale, Vector3(2.3, 0.84, 0.9), Vector3(0, 0.46, 0), 0.01)
	for z: float in [-1.0, 1.0]:
		for i in 9: J535._box(pale, Vector3(0.245, 0.76 - 0.008 * (i % 3), 0.035), Vector3(-1.0 + 0.25 * i, 0.47, z * 0.468), 0.01)
		J535._box(pale, Vector3(2.36, 0.09, 0.05), Vector3(0, 0.055, z * 0.475), 0.012)
		J535._box(pale, Vector3(2.36, 0.07, 0.05), Vector3(0, 0.845, z * 0.475), 0.012)
		for i in 9:
			for y: float in [0.055, 0.845]: J535._bolt(pale, Vector3(-1.0 + 0.25 * i, y, z * 0.5), 0.012, 0.006, Vector3(0, 0, z))
	for x: float in [-1.0, 1.0]:
		for i in 4: J535._box(pale, Vector3(0.035, 0.76, 0.215), Vector3(x * 1.168, 0.47, -0.33 + 0.22 * i), 0.01)
		J535._box(pale, Vector3(0.05, 0.09, 0.98), Vector3(x * 1.175, 0.055, 0), 0.012); J535._box(pale, Vector3(0.05, 0.07, 0.98), Vector3(x * 1.175, 0.845, 0), 0.012)
	# the crate beside it: slats with gaps on corner cleats
	var c := Vector3(1.6, 0, 0.2)
	J535._box(pale, Vector3(0.55, 0.025, 0.4), c + Vector3(0, 0.3, 0), 0.006)
	for i in 3:
		var y := 0.06 + 0.115 * i
		for z: float in [-1.0, 1.0]: J535._box(pale, Vector3(0.6, 0.095, 0.02), c + Vector3(0, y, z * 0.215), 0.006)
		for x: float in [-1.0, 1.0]: J535._box(pale, Vector3(0.02, 0.095, 0.41), c + Vector3(x * 0.29, y, 0), 0.006)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: J535._box(pale, Vector3(0.04, 0.33, 0.04), c + Vector3(x * 0.26, 0.175, z * 0.185), 0.006)
	# counter top in two boards, posts with braces and shoes, the bars the cloth is laced to, the slate's frame
	for z: float in [-1.0, 1.0]: J535._box(dark, Vector3(2.5, 0.075, 0.545), Vector3(0, 0.92, z * 0.277), 0.02)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var h := 2.0 if z > 0.0 else 2.25
			J535._box(dark, Vector3(0.08, h, 0.08), Vector3(x * 1.15, h * 0.5, z * 0.45), 0.014); J535._box(dark, Vector3(0.12, 0.06, 0.12), Vector3(x * 1.15, 0.03, z * 0.45), 0.014)
			J535._rod(dark, Vector3(x * 1.15, h - 0.42, z * 0.43), Vector3(x * 1.15, (2.17 - z * 0.03) - 0.07, z * 0.08), 0.022)
	J535._rod(dark, Vector3(-1.24, 1.985, 0.56), Vector3(1.24, 1.985, 0.56), 0.022); J535._rod(dark, Vector3(-1.24, 2.3, -0.57), Vector3(1.24, 2.3, -0.57), 0.022)
	for y: float in [-1.0, 1.0]: J535._box(dark, Vector3(0.96, 0.045, 0.055), Vector3(-0.6, 1.75 + y * 0.25, 0.455), 0.01)
	for x: float in [-1.0, 1.0]:
		J535._box(dark, Vector3(0.045, 0.54, 0.055), Vector3(-0.6 + x * 0.46, 1.75, 0.455), 0.01)
		J535._rod(dark, Vector3(-0.6 + x * 0.4, 1.985, 0.455), Vector3(-0.6 + x * 0.4, 1.985, 0.55), 0.007)
	J535._box(own[13], Vector3(0.9, 0.5, 0.03), Vector3(-0.6, 1.75, 0.455), 0.006)
	_ice(own[2])
	for i in 8: _awning(own[9 if i % 2 == 0 else 10], -1.09 + 0.3125 * i)
	# the catch, on its side on the ice: colour (surface), x along the row
	var g := RandomNumberGenerator.new(); g.seed = 11
	for e: Array in [[-0.17, [3, 4, 5, 6, 7, 8, 3]], [0.19, [4, 5, 6, 7, 8, 3, 4]]]:
		for i in 7: _fish(own[e[1][i]], own[11], Transform3D(Basis.from_euler(Vector3(g.randf_range(-0.16, 0.16), g.randf_range(-0.3, 0.3) + 0.25, g.randf_range(-0.05, 0.05))), Vector3(-0.89 + 0.297 * i, 1.086, e[0])), 1.0)
	for i in 4: _fish(own[3 + i], own[11], Transform3D(Basis.from_euler(Vector3(g.randf_range(-0.1, 0.1), PI / 2 + g.randf_range(-0.15, 0.15), 0)), Vector3(1.43 + 0.115 * i, 0.34, 0.2)), 0.88)
	# the hanging scale: hook, three chains, a dished pan
	var hang: SurfaceTool = own[11]; var pan := Vector3(0.8, 1.55, 0.3)
	J535._rod(hang, Vector3(0.8, 2.035, 0.3), Vector3(0.8, 1.86, 0.3), 0.009); J535._rod(hang, Vector3(0.8, 1.87, 0.3), Vector3(0.8, 1.8, 0.3), 0.022)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4; J535._rod(hang, Vector3(0.8, 1.81, 0.3), pan + Vector3(cos(a) * 0.132, 0.02, sin(a) * 0.132), 0.004)
	own[12].append_from(K511._lathe([Vector2(0, -0.012), Vector2(0.08, -0.008), Vector2(0.125, 0.012), Vector2(0.135, 0.026), Vector2(0.142, 0.026), Vector2(0.14, 0.012), Vector2(0.09, -0.022), Vector2(0, -0.028)] as Array[Vector2]), 0, Transform3D(Basis.IDENTITY, pan))
	return own

## A fish lying on its side, nose to -x, 0.3 with its tail; the eye goes into the dark surface.
static func _fish(st: SurfaceTool, eye: SurfaceTool, xf: Transform3D, size: float) -> void:
	const T := [0.0, 0.05, 0.14, 0.25, 0.29, 0.31, 0.45, 0.6, 0.76, 0.9, 1.0]; const H := [0.1, 0.4, 0.72, 0.95, 0.99, 0.93, 1.0, 0.86, 0.55, 0.26, 0.2]; const S := 14
	var one := J535._tool(); one.set_smooth_group(0)
	var at := func(i: int, s: int) -> Vector3:
		var a := TAU * (s % S) / S; var h: float = H[i] * 0.058; return Vector3(-0.125 + 0.23 * T[i], cos(a) * h * 0.58, sin(a) * h + 0.004 * sin(T[i] * PI))
	var out: bool = preload("res://scripts/level/g932/g932.gd").ON      # g932: they were wound inside out
	for i in T.size() - 1:
		for s in S:
			for c in ([[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]] if out else [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]): one.set_uv(Vector2(T[i + c[0]], float(s + c[1]) / S)); one.add_vertex(at.call(i + c[0], s + c[1]))
	one.set_smooth_group(-1)
	for s in S:
		for p: Vector3 in ([Vector3(-0.129, 0, 0), at.call(0, s), at.call(0, s + 1)] if out else [Vector3(-0.129, 0, 0), at.call(0, s + 1), at.call(0, s)]): one.set_uv(Vector2.ZERO); one.add_vertex(p)
	one.generate_normals(); one.index()
	# tail, back fin, belly fin, side fin: thin leaves, thicker at the root
	for f: Array in [[Vector3(0.098, 0, 0), Vector3(0.175, 0.004, -0.062), Vector3(0.142, 0.002, 0.0), Vector3(0.175, 0.004, 0.062)], [Vector3(-0.045, 0, -0.05), Vector3(-0.005, 0, -0.084), Vector3(0.045, 0, -0.068), Vector3(0.05, 0, -0.035)],
			[Vector3(0.0, 0, 0.05), Vector3(0.03, 0, 0.078), Vector3(0.052, 0, 0.066), Vector3(0.05, 0, 0.034)], [Vector3(-0.05, 0.031, 0.006), Vector3(-0.022, 0.044, 0.03), Vector3(0.012, 0.04, 0.024), Vector3(-0.012, 0.032, 0.006)]]:
		var mid: Vector3 = (f[0] + f[1] + f[2] + f[3]) * 0.25
		for up: float in [-1.0, 1.0]:
			for k in 4: J535._face(one, [mid + Vector3(0, up * 0.005, 0), f[k], f[(k + 1) % 4]], Vector3(0, up, 0))
	st.append_from(one.commit(), 0, xf * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
	for up: float in [-1.0, 1.0]: J535._bolt(eye, xf * (Vector3(-0.088, up * 0.021, -0.014) * size), 0.0085 * size, 0.004, xf.basis.y * up)

## Crushed ice heaped in a shallow tray.
static func _ice(st: SurfaceTool) -> void:
	for z: float in [-1.0, 1.0]: J535._box(st, Vector3(2.2, 0.1, 0.03), Vector3(0, 0.995, 0.05 + z * 0.385), 0.01)
	for x: float in [-1.0, 1.0]: J535._box(st, Vector3(0.03, 0.1, 0.8), Vector3(x * 1.085, 0.995, 0.05), 0.01)
	const X := 58; const Z := 20; var g := RandomNumberGenerator.new(); g.seed = 584; var pts := []
	for i in (X + 1) * (Z + 1):
		var u := float(i % (X + 1)) / X; var v := float(i / (X + 1)) / Z; var edge := minf(1.0, minf(minf(u, 1.0 - u) * 14.0, minf(v, 1.0 - v) * 6.0))
		pts.append(Vector3((u - 0.5) * 2.14 + g.randf_range(-0.012, 0.012) * edge, 1.0 + 0.03 * edge + g.randf_range(0.0, 0.034), 0.05 + (v - 0.5) * 0.74 + g.randf_range(-0.012, 0.012) * edge))
	var one := J535._tool()
	for z in Z:
		for x in X:
			var a: int = z * (X + 1) + x
			for t in ([[a, a + 1, a + X + 2], [a, a + X + 2, a + X + 1]] if (x + z) % 2 == 0 else [[a, a + 1, a + X + 1], [a + 1, a + X + 2, a + X + 1]]):
				var n: Vector3 = -(pts[t[1]] - pts[t[0]]).cross(pts[t[2]] - pts[t[0]]).normalized()
				for k: int in t: one.set_normal(n); one.set_uv(Vector2(pts[k].x, pts[k].z)); one.add_vertex(pts[k])
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

## One stripe of the awning: it bellies between the bars, puffs between its seams, and ends in a scallop.
static func _awning(st: SurfaceTool, x0: float) -> void:
	const N := 12; const W := 8; var one := J535._tool(); one.set_smooth_group(0)
	var at := func(i: int, k: int) -> Vector3:
		var s := (float(k) / W - 0.5) * 2.0; var x := x0 + s * 0.1565; var puff := 1.0 - s * s
		if i <= N:
			var u := float(i) / N; return Vector3(x, lerpf(2.335, 2.012, u) - 0.045 * sin(PI * u) + 0.012 * puff, lerpf(-0.59, 0.585, u))
		var d := float(i - N) / 5.0; return Vector3(x, 2.012 + 0.012 * puff - (0.05 + 0.075 * sqrt(maxf(0.0, puff))) * d, 0.585 + 0.018 * sin(d * PI * 0.5) + 0.01 * puff * d)
	for i in N + 5:
		for k in W:
			for c in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var p: Vector3 = at.call(i + c[0], k + c[1]); one.set_uv(Vector2(p.x, p.z - p.y)); one.add_vertex(p)
	one.generate_normals(); one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)
