extends RefCounted
## tram600 (`--no-tram600` leaves it out; PC only): the two tram cars (models/chaos/tram_car): one lies on its side across
## the viaduct with its belly to the player, one stands dark at the Junkyard stop. They were smooth toy bodies on two flat
## slabs, with plain drums for wheels and two crossed sticks on the roof. Now: skirt panels, a door, window seals, lamp
## rings, bumpers and couplers, roof ribs and vents, a framed underside with sprung bogies and flanged wheels, a jointed
## pantograph. The rounded body, stripe, lamps and window panes (cab514 fills them) stay; same colours and materials.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-tram600") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const NEEDS := ["cx_dark", "cx_steel", "cx_tram_teal", "cx_tram_cream", "cx_cart_red", "cx_tramlamp", "cx_glass"]

static func dress(name_: String, old: ArrayMesh) -> ArrayMesh:
	if not ON or old == null or name_ != "tram_car": return old
	var at := {}
	for i in old.get_surface_count():
		if old.surface_get_material(i): at[old.surface_get_material(i).resource_name] = i
	for n: String in NEEDS: if not at.has(n): return old
	var out: ArrayMesh = preload("res://scripts/level/load614/load614_mesh.gd").mesh("tram600 " + name_, func() -> Mesh:     # load614: kept on disk
		var s := Parts.new(old.get_surface_count())
		for n: String in ["cx_tram_teal", "cx_tram_cream", "cx_cart_red"]: (s.solid[at[n]] as SurfaceTool).append_from(old, at[n], Transform3D.IDENTITY)
		# one side and one end, then the same turned round for the other; one bogie, then a copy
		var half := Parts.new(old.get_surface_count()); var truck := Parts.new(old.get_surface_count())
		_side(half.solid[at.cx_dark], half.solid[at.cx_steel], half.solid[at.cx_tram_teal], half.solid[at.cx_tram_cream])
		_end(half, at.cx_steel, half.solid[at.cx_dark], half.solid[at.cx_steel], half.solid[at.cx_cart_red])
		_bogie(truck.solid[at.cx_dark], truck.solid[at.cx_steel])
		s.add(half, Transform3D.IDENTITY); s.add(half, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		for z: float in [2.8, -2.8]: s.add(truck, Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
		_roof(s, at.cx_steel, s.solid[at.cx_dark], s.solid[at.cx_steel], s.solid[at.cx_tram_teal]); _belly(s, at.cx_steel, s.solid[at.cx_dark], s.solid[at.cx_steel])
		return s.mesh(old), preload("res://scripts/level/load614/load614_mesh.gd").mats(old))
	preload("res://scripts/level/g743/g743.gd").tram(out, at.cx_dark, at.cx_steel)      # g743: paint, rust and oil on the running gear
	_shadows(old, out)
	return out

static func _side(dark: SurfaceTool, steel: SurfaceTool, teal: SurfaceTool, cream: SurfaceTool) -> void:
	var k := 1.0
	for i in 5:
		var z := (i - 2) * 1.4; var door := i == 2
		# a rubber seal round each pane, proud of the wall
		for y: float in [1.808, 2.692]: J535._box(dark, Vector3(0.05, 0.034, 1.13), Vector3(k * 1.29, y, z), 0.01)
		for e: float in [-0.545, 0.545]: J535._box(dark, Vector3(0.05, 0.9, 0.034), Vector3(k * 1.29, 2.25, z + e), 0.01)
		if door:      # two leaves with a seal between them, grab rails and a step
			for e: float in [-0.29, 0.29]: J535._box(teal, Vector3(0.03, 0.86, 0.54), Vector3(k * 1.302, 0.97, z + e), 0.012)
			J535._box(dark, Vector3(0.045, 0.88, 0.03), Vector3(k * 1.3, 0.97, z), 0.006)
			for e: float in [-0.66, 0.66]:
				J535._rod(steel, Vector3(k * 1.36, 1.0, z + e), Vector3(k * 1.36, 2.3, z + e), 0.016)
				for y: float in [1.05, 2.25]: J535._rod(steel, Vector3(k * 1.27, y, z + e), Vector3(k * 1.36, y, z + e), 0.013)
			J535._box(dark, Vector3(0.2, 0.04, 1.2), Vector3(k * 1.3, 0.4, z), 0.012); J535._box(steel, Vector3(0.03, 0.05, 1.2), Vector3(k * 1.4, 0.405, z), 0.01)
		else:
			J535._box(teal, Vector3(0.024, 0.74, 1.2), Vector3(k * 1.302, 0.95, z), 0.012)
			for y: float in [0.64, 1.26]:
				for e: float in [-0.53, 0.53]: J535._rod(steel, Vector3(k * 1.31, y, z + e), Vector3(k * 1.322, y, z + e), 0.018)
			if i == 1 or i == 3:      # louvres over the gear behind the skirt
				for j in 6: J535._box(dark, Vector3(0.03, 0.022, 0.7), Vector3(k * 1.312, 0.78 + j * 0.07, z), 0.006)
	J535._box(cream, Vector3(0.05, 0.03, 7.2), Vector3(k * 1.285, 2.775, 0), 0.012)      # rain strip
	J535._box(steel, Vector3(0.03, 0.035, 7.3), Vector3(k * 1.3, 0.46, 0), 0.01)

static func _end(s, si: int, dark: SurfaceTool, steel: SurfaceTool, red: SurfaceTool) -> void:
	var k := 1.0
	var out := Basis(Vector3.RIGHT, k * PI / 2)      # a lathe's y looks out of this end
	for x: float in [-0.75, 0.75]:
		steel.append_from(_lathe([Vector2(0.155, 0.07), Vector2(0.175, 0.085), Vector2(0.2, 0.075), Vector2(0.215, 0.03), Vector2(0.22, -0.05), Vector2(0.15, -0.05)]), 0, Transform3D(out, Vector3(x, 1.15, k * 4.03)))
		red.append_from(_lathe([Vector2(0, 0.03), Vector2(0.05, 0.026), Vector2(0.062, 0.012), Vector2(0.062, -0.02), Vector2(0, -0.02)]), 0, Transform3D(out, Vector3(x * 1.1, 0.8, k * 4.0)))
	J535._box(dark, Vector3(2.1, 0.2, 0.16), Vector3(0, 0.56, k * 4.04), 0.05); J535._box(steel, Vector3(1.9, 0.035, 0.03), Vector3(0, 0.56, k * 4.12), 0.01)
	J535._box(dark, Vector3(0.22, 0.16, 0.36), Vector3(0, 0.4, k * 4.08), 0.03); J535._box(steel, Vector3(0.3, 0.2, 0.09), Vector3(0, 0.4, k * 4.28), 0.03)
	for y: float in [1.835, 2.765]: J535._box(dark, Vector3(2.08, 0.034, 0.05), Vector3(0, y, k * 3.87), 0.01)
	for x: float in [-1.02, 1.02]: J535._box(dark, Vector3(0.034, 0.95, 0.05), Vector3(x, 2.3, k * 3.87), 0.01)
	for x: float in [-0.5, 0.5]:      # wipers
		s.stem(si, [Vector3(x, 1.8, k * 3.89), Vector3(x + 0.1, 2.05, k * 3.925), Vector3(x + 0.24, 2.36, k * 3.91)], [0.013, 0.01, 0.008], 6); J535._rod(dark, Vector3(x + 0.13, 2.08, k * 3.903), Vector3(x + 0.31, 2.54, k * 3.903), 0.01)
	for x: float in [-1.12, 1.12]:      # corner grab rails
		J535._rod(steel, Vector3(x, 1.0, k * 4.05), Vector3(x, 1.8, k * 4.0), 0.014); J535._rod(steel, Vector3(x, 1.03, k * 3.85), Vector3(x, 1.03, k * 4.05), 0.012); J535._rod(steel, Vector3(x, 1.77, k * 3.7), Vector3(x, 1.77, k * 4.0), 0.012)

static func _roof(s, si: int, dark: SurfaceTool, steel: SurfaceTool, teal: SurfaceTool) -> void:
	for i in 12:      # ribs across, with room for the pantograph's base
		var z := -3.3 + i * 0.6
		if absf(z) > 0.55: J535._box(teal, Vector3(2.1, 0.03, 0.05), Vector3(0, 3.112, z), 0.012)
	for z: float in [-2.1, 2.1]:
		J535._box(teal, Vector3(0.95, 0.16, 0.95), Vector3(0, 3.18, z), 0.05); J535._box(dark, Vector3(0.8, 0.02, 0.8), Vector3(0, 3.262, z), 0.006)
		for j in 7: J535._box(teal, Vector3(0.78, 0.03, 0.045), Vector3(0, 3.272, z - 0.33 + j * 0.11), 0.01)
	J535._rod(steel, Vector3(0.75, 3.14, -3.3), Vector3(0.75, 3.14, 3.3), 0.025)
	# pantograph: a base frame on insulators, two arms each way with a knee, and the shoe that rides the wire
	for x: float in [-0.38, 0.38]:
		for z: float in [-0.36, 0.36]: dark.append_from(_lathe([Vector2(0, 0.1), Vector2(0.035, 0.1), Vector2(0.06, 0.08), Vector2(0.035, 0.065), Vector2(0.06, 0.045), Vector2(0.035, 0.03), Vector2(0.07, 0.0), Vector2(0, 0.0)]), 0, Transform3D(Basis.IDENTITY, Vector3(x, 3.1, z)))
		J535._box(steel, Vector3(0.06, 0.05, 0.9), Vector3(x, 3.22, 0), 0.012)
	for z: float in [-0.36, 0.36]: J535._box(steel, Vector3(0.9, 0.05, 0.06), Vector3(0, 3.22, z), 0.012)
	for k: float in [1.0, -1.0]:
		J535._rod(steel, Vector3(-0.42, 3.27, k * 0.1), Vector3(0.42, 3.27, k * 0.1), 0.024); J535._rod(steel, Vector3(-0.44, 3.66, k * 0.46), Vector3(0.44, 3.66, k * 0.46), 0.02)
		for x: float in [-0.36, 0.36]:
			J535._rod(steel, Vector3(x, 3.27, k * 0.1), Vector3(x * 1.1, 3.66, k * 0.46), 0.024); J535._rod(steel, Vector3(x * 1.1, 3.66, k * 0.46), Vector3(x * 0.8, 4.0, k * 0.07), 0.018)
		J535._rod(steel, Vector3(-0.36, 3.27, k * 0.1), Vector3(0.4, 3.66, k * 0.46), 0.01)
		s.stem(si, [Vector3(-0.66, 3.96, k * 0.07), Vector3(-0.6, 4.02, k * 0.07), Vector3(-0.48, 4.05, k * 0.07), Vector3(0.48, 4.05, k * 0.07), Vector3(0.6, 4.02, k * 0.07), Vector3(0.66, 3.96, k * 0.07)], [0.016, 0.022, 0.026, 0.026, 0.022, 0.016], 8)
	for x: float in [-0.29, 0.29]: J535._box(steel, Vector3(0.05, 0.03, 0.2), Vector3(x, 4.01, 0), 0.008)

## One four-wheeled bogie in the old slab's space.
static func _bogie(dark: SurfaceTool, steel: SurfaceTool) -> void:
	var z := 0.0
	var coil := [Vector2(0, 0.105)]
	for q in 5: coil.append_array([Vector2(0.036, 0.1 - q * 0.042), Vector2(0.05, 0.085 - q * 0.042), Vector2(0.036, 0.07 - q * 0.042)])
	coil.append(Vector2(0, -0.105)); var spring := _lathe(coil)
	J535._box(dark, Vector3(1.9, 0.12, 0.42), Vector3(0, 0.36, z), 0.03)      # bolster
	dark.append_from(_lathe([Vector2(0, 0.06), Vector2(0.24, 0.06), Vector2(0.28, 0.03), Vector2(0.28, -0.03), Vector2(0, -0.03)]), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.43, z)))
	for e: float in [-0.86, 0.86]: J535._box(dark, Vector3(1.96, 0.08, 0.08), Vector3(0, 0.34, z + e), 0.015)
	for k: float in [1.0, -1.0]:
		var x := k * 1.0; var one := J535._tool()
		J535._prism(one, [Vector2(-0.9, 0.42), Vector2(0.9, 0.42), Vector2(0.9, 0.32), Vector2(0.72, 0.3), Vector2(0.36, 0.3), Vector2(0.24, 0.2), Vector2(-0.24, 0.2), Vector2(-0.36, 0.3), Vector2(-0.72, 0.3), Vector2(-0.9, 0.32)], 0.05, 0.05); one.index()
		dark.append_from(one.commit(), 0, Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
		for w: float in [-0.55, 0.55]:
			var side := Basis(Vector3.BACK, -k * PI / 2)      # a lathe's y looks out to this side
			steel.append_from(_lathe([Vector2(0, 0.075), Vector2(0.06, 0.07), Vector2(0.075, 0.04), Vector2(0.09, 0.02), Vector2(0.18, 0.012), Vector2(0.205, 0.05), Vector2(0.235, 0.06), Vector2(0.24, -0.03), Vector2(0.262, -0.04), Vector2(0.262, -0.06), Vector2(0, -0.06)]), 0, Transform3D(side, Vector3(k * 0.8, 0.26, z + w)))
			J535._box(dark, Vector3(0.14, 0.2, 0.22), Vector3(k * 1.02, 0.27, z + w), 0.03)
			steel.append_from(_lathe([Vector2(0, 0.03), Vector2(0.05, 0.028), Vector2(0.07, 0.01), Vector2(0.07, -0.01), Vector2(0, -0.01)]), 0, Transform3D(side, Vector3(k * 1.09, 0.27, z + w)))
		for e: float in [-0.13, 0.0, 0.13]: steel.append_from(spring, 0, Transform3D(Basis.IDENTITY, Vector3(k * 1.075, 0.31, z + e)))
	for w: float in [-0.55, 0.55]: J535._rod(steel, Vector3(-0.8, 0.26, z + w), Vector3(0.8, 0.26, z + w), 0.045)
	dark.append_from(_lathe([Vector2(0, 0.3), Vector2(0.15, 0.3), Vector2(0.17, 0.27), Vector2(0.17, -0.27), Vector2(0.15, -0.3), Vector2(0, -0.3)]), 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.1, 0.27, z + 0.36)))      # motor

## The underframe: two sills, cross members, gear boxes, an air tank and pipes.
static func _belly(s, si: int, dark: SurfaceTool, steel: SurfaceTool) -> void:
	J535._box(dark, Vector3(2.3, 0.03, 7.5), Vector3(0, 0.395, 0), 0.008)
	for x: float in [-0.62, 0.62]: J535._box(dark, Vector3(0.1, 0.12, 7.6), Vector3(x, 0.36, 0), 0.015)
	for i in 11: J535._box(dark, Vector3(2.35, 0.07, 0.07), Vector3(0, 0.36, -3.75 + i * 0.75), 0.012)
	J535._box(dark, Vector3(0.62, 0.26, 1.0), Vector3(-0.72, 0.25, 0.35), 0.03); J535._box(dark, Vector3(0.5, 0.22, 0.7), Vector3(-0.72, 0.27, -0.75), 0.03)
	for j in 5: J535._box(steel, Vector3(0.46, 0.012, 0.05), Vector3(-0.72, 0.118, 0.05 + j * 0.15), 0.004)
	steel.append_from(_lathe([Vector2(0, 0.62), Vector2(0.08, 0.6), Vector2(0.14, 0.55), Vector2(0.16, 0.46), Vector2(0.16, -0.46), Vector2(0.14, -0.55), Vector2(0.08, -0.6), Vector2(0, -0.62)]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.78, 0.25, 0.1)))
	for z: float in [-0.25, 0.45]: J535._box(dark, Vector3(0.36, 0.2, 0.05), Vector3(0.78, 0.3, z), 0.01)
	for x: float in [0.3, 0.38]: s.stem(si, [Vector3(x, 0.3, -3.6), Vector3(x, 0.3, -1.4), Vector3(x + 0.05, 0.26, -1.0), Vector3(x + 0.05, 0.26, 1.2), Vector3(x, 0.3, 1.6), Vector3(x, 0.3, 3.6)], [0.02, 0.02, 0.02, 0.02, 0.02, 0.02], 6)

static func _lathe(line: Array) -> ArrayMesh:
	var typed: Array[Vector2] = []; typed.assign(line); return K511._lathe(typed)

## With draw506 in, a prop's corners are kept to draw all shadows in one go: the new mesh takes the old one's place there.
static func _shadows(old: Mesh, new: Mesh) -> void:
	var path := "res://scripts/level/draw506/draw506.gd"
	if not ResourceLoader.exists(path): return
	var D = load(path)
	if not D._kept.has(old): return
	D._kept.erase(old); D._kept[new] = []
	for i in new.get_surface_count(): D.keep_more(new, new.surface_get_arrays(i), new.surface_get_material(i))

## One mesh in the making, a tool per surface; a surface nothing was added to keeps its old corners.
class Parts:
	var solid := []
	func _init(count: int) -> void:
		for i in count: solid.append(J535._tool())
	func add(from: Parts, at: Transform3D) -> void:
		for i in solid.size():
			var part := (from.solid[i] as SurfaceTool).commit()
			if part.get_surface_count() > 0: (solid[i] as SurfaceTool).append_from(part, 0, at)
	func mesh(old: Mesh) -> ArrayMesh:
		var out := ArrayMesh.new()
		for i in solid.size():
			var st: SurfaceTool = solid[i]
			var got = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]
			if got != null and got.size() > 0: st.generate_tangents(); st.commit(out)
			else: out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, old.surface_get_arrays(i))
			out.surface_set_material(i, old.surface_get_material(i))
		return out
	## A round stem through `pts` with a radius at each, `sides` flat sides, smooth to the light.
	func stem(s: int, pts: Array, rad: Array, sides: int) -> void:
		var one := J535._tool(); var rings := []; var x := Vector3.ZERO
		for i in pts.size():
			var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			x = (x - d * x.dot(d)) if i > 0 else d.cross(Vector3.FORWARD if absf(d.z) < 0.8 else Vector3.RIGHT)
			x = x.normalized(); var z := x.cross(d); var ring := []
			for k in sides: ring.append(x * cos(TAU * k / sides) + z * sin(TAU * k / sides))
			rings.append(ring)
		for i in pts.size() - 1:
			for k in sides:
				for v in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
					var o: Vector3 = rings[i + v[0]][(k + v[1]) % sides]
					one.set_normal(o); one.set_uv(Vector2(float(k + v[1]) / sides, i + v[0])); one.add_vertex(pts[i + v[0]] + o * float(rad[i + v[0]]))
		one.index(); (solid[s] as SurfaceTool).append_from(one.commit(), 0, Transform3D.IDENTITY)
