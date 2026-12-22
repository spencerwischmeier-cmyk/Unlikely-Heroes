extends RefCounted
## kit565 (PC only, `--no-kit565` leaves it out): the props of the later env kits (env396, env402, env422), hooked where
## wall564 is: env361_kit's batch swaps the stretched box, rod or ball for a unit shape by the piece's name.
##  - far rooftop districts: houses get corner stones, a plinth and cornice, tiled roofs with a ridge and eaves; water tanks
##    get staves, hoops and four legs; chimneys a cap and pots; trees a lumpy crown.
##  - up close: planked street crates, ribbed bins with domed lids, the press's control box and gauge, the warning
##    lamp's ribbed glass, woven hanging baskets, the standpipe's spoked valve wheel.
## Same places, sizes and colours (darker parts are the piece's own colour times a vertex colour).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-kit565") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")

static var _kept := {}

static func shape(key: String, mesh: Mesh) -> Mesh:
	if not ON: return mesh
	match key:
		"h_trim": return _unit(key, _trim, Vector3(7, 6.5, 5.8))
		"h_pots": return _unit(key, _pots, Vector3(0.7, 1, 0.7))
		"h_roof": return _unit(key, _roof, Vector3(7, 2.6, 6))
		"h_tank": return _unit(key, _tank, Vector3(1.6, 1.8, 1.6))
		"h_tank_cap": return _unit(key, _tank_cap, Vector3(1.7, 0.6, 1.7))
		"h_tank_legs": return _unit(key, _tank_legs, Vector3(1.2, 1.1, 1.2))
		"t_crown": return _unit(key, _crown, Vector3.ONE)
		"crate": return _unit(key, _crate, Vector3.ONE * 0.6)
		"bin": return _unit(key, _bin, Vector3(0.6, 0.82, 0.6))
		"bin_lid": return _unit(key, _bin_lid, Vector3(0.645, 0.07, 0.645))
		"cbox": return _unit(key, _cbox, Vector3(0.45, 0.6, 0.18))
		"wl_glass": return _unit(key, _lens, Vector3(0.2, 0.24, 0.2))
		"gauge_rim": return _unit(key, _bezel, Vector3(0.34, 0.06, 0.34))
		"basket": return _unit(key, _basket, Vector3(0.3, 0.165, 0.3))
		"sp_wheel": return _unit(key, _wheel, Vector3(0.22, 0.03, 0.22))
	return mesh

## Built at real size, then shrunk to the unit the kit stretches.
static func _unit(key: String, make: Callable, size: Vector3) -> Mesh:     # load614: kept on disk between launches
	if not _kept.has(key): _kept[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("k565 %s " % key + preload("res://scripts/level/load614/load614_mesh.gd").hex([size]), func() -> Mesh: return _unit614(key, make, size))
	return _kept[key]
static func _unit614(key: String, make: Callable, size: Vector3) -> Mesh:
	if not _kept.has(key):
		var parts: Array = make.call()               # [[mesh, colour], ...]
		var st := J535._tool()
		for p: Array in parts: _tint(st, p[0], p[1], Transform3D(Basis.from_scale(Vector3.ONE / size), Vector3.ZERO))
		st.index(); _kept[key] = st.commit()
	return _kept[key]

static func _tint(st: SurfaceTool, m: Mesh, c: Color, x: Transform3D) -> void:
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	for k in (idx.size() if idx.size() > 0 else v.size()):
		var i: int = idx[k] if idx.size() > 0 else k
		st.set_color(c); st.set_uv(Vector2.ZERO); st.set_normal((x.basis * n[i]).normalized()); st.add_vertex(x * v[i])

static func _part(make: Callable) -> Mesh:
	var st := J535._tool(); make.call(st); return st.commit()

const W := Color.WHITE
const DARK := Color(0.55, 0.5, 0.48)

# ---------------------------------------------------------------- the far roofs
## The wall box and the chimney box stay as they are: atmos496 finds the houses (its windows and balconies) and atmos495
## the chimneys (its smoke) by those plain boxes. Their trim is a piece of its own, added by env402's house().
static func trim(B, bs: Basis, p: Vector3, size: Vector3, m: Material, box: Mesh) -> void:
	if ON: B.add("h_trim", box, m, Transform3D(bs.scaled_local(size), p + Vector3.UP * size.y * 0.5))
static func pots(B, bs: Basis, top: Vector3, m: Material, box: Mesh) -> void:
	if ON: B.add("h_pots", box, m, Transform3D(bs.scaled_local(Vector3(0.7, 1, 0.7)), top))
static func _trim() -> Array:
	return [[_part(func(st: SurfaceTool):
		_plain(st, Vector3(7.2, 0.45, 6.0), Vector3(0, -3.03, 0))
		_plain(st, Vector3(7.2, 0.3, 6.0), Vector3(0, 3.05, 0))
		for sx in [-1.0, 1.0]: for sz in [-1.0, 1.0]: _plain(st, Vector3(0.5, 6.4, 0.5), Vector3(3.3 * sx, 0, 2.7 * sz))), W]]

## Ridge along Z at the top, as the prism had it: five courses of tiles a side, gable boards, a ridge cap.
static func _roof() -> Array:
	const N := 5
	var tiles := _part(func(st: SurfaceTool):
		for s in [-1.0, 1.0]:
			for i in N:
				var t0 := float(i) / N; var t1 := float(i + 1) / N + 0.02
				var p0 := Vector3(3.5 * s * t0, 1.3 - 2.6 * t0, 0); var p1 := Vector3(3.5 * s * t1, 1.3 - 2.6 * t1, 0)
				var up := Vector3(2.6 * s, 3.5, 0).normalized()
				var a := p0; var b := p1 + up * 0.1
				J535._face(st, [a + Vector3(0, 0, -3), a + Vector3(0, 0, 3), b + Vector3(0, 0, 3), b + Vector3(0, 0, -3)], up)
				J535._face(st, [b + Vector3(0, 0, -3), b + Vector3(0, 0, 3), p1 + Vector3(0, 0, 3), p1 + Vector3(0, 0, -3)], Vector3(s, -0.6, 0).normalized())
				for z in [-3.0, 3.0]: J535._face(st, [a + Vector3(0, 0, z), b + Vector3(0, 0, z), p1 + Vector3(0, 0, z), p1 + Vector3(0, 0, z)], Vector3(0, 0, signf(z)))
			J535._face(st, [Vector3(0, 1.28, -3), Vector3(0, 1.28, 3), Vector3(3.5 * s, -1.32, 3), Vector3(3.5 * s, -1.32, -3)], Vector3(-2.6 * s, -3.5, 0).normalized())
		J535._rod(st, Vector3(0, 1.32, -3.05), Vector3(0, 1.32, 3.05), 0.16))
	var gable := _part(func(st: SurfaceTool):
		for z in [-2.75, 2.75]: J535._face(st, [Vector3(-3.4, -1.3, z), Vector3(3.4, -1.3, z), Vector3(0, 1.25, z), Vector3(0, 1.25, z)], Vector3(0, 0, signf(z)))
		J535._face(st, [Vector3(-3.5, -1.3, -3), Vector3(3.5, -1.3, -3), Vector3(3.5, -1.3, 3), Vector3(-3.5, -1.3, 3)], Vector3.DOWN))
	return [[tiles, W], [gable, Color(0.72, 0.7, 0.68)]]

## A box of twelve triangles: these stand 120 m and more away, a rounded edge would be lost.
static func _plain(st: SurfaceTool, size: Vector3, at: Vector3) -> void:
	var b := BoxMesh.new(); b.size = size; J535._put(st, b, at)

static func _tank() -> Array:
	var tub := _part(func(st: SurfaceTool):
		J535._put(st, K511._lathe([Vector2(0, 0.9), Vector2(0.76, 0.9), Vector2(0.78, 0.86), Vector2(0.8, 0.0), Vector2(0.79, -0.86), Vector2(0.76, -0.9), Vector2(0, -0.9)])))
	var hoops := _part(func(st: SurfaceTool):
		for y: float in [-0.7, -0.25, 0.25, 0.7]: J535._put(st, K511.tube(0.83, 0.83, 0.09), Vector3(0, y, 0)))
	return [[tub, W], [hoops, DARK]]

static func _tank_cap() -> Array:
	return [[_part(func(st: SurfaceTool):
		J535._put(st, K511._lathe([Vector2(0, 0.42), Vector2(0.06, 0.4), Vector2(0.09, 0.3), Vector2(0.9, -0.24), Vector2(0.92, -0.3), Vector2(0.8, -0.3), Vector2(0, -0.3)]))), W]]

static func _tank_legs() -> Array:
	return [[_part(func(st: SurfaceTool):
		for s in [-1.0, 1.0]:
			for t in [-1.0, 1.0]: _plain(st, Vector3(0.16, 1.1, 0.16), Vector3(0.5 * s, 0, 0.5 * t))
			J535._rod(st, Vector3(0.5 * s, -0.5, -0.5), Vector3(0.5 * s, 0.5, 0.5), 0.05); J535._rod(st, Vector3(-0.5, -0.5, 0.5 * s), Vector3(0.5, 0.5, 0.5 * s), 0.05)
		_plain(st, Vector3(1.3, 0.1, 1.3), Vector3(0, 0.5, 0))), W]]

static func _pots() -> Array:
	return [[_part(func(st: SurfaceTool): _plain(st, Vector3(0.9, 0.2, 0.9), Vector3(0, -0.1, 0))), W],
		[_part(func(st: SurfaceTool):
			for s in [-1.0, 1.0]: J535._put(st, K511.tube(0.12, 0.15, 0.4), Vector3(0.18 * s, 0.17, 0))), Color(0.8, 0.7, 0.66)]]

static func _crown() -> Array:
	var out := []
	for l: Array in [[Vector3(0, 0.08, 0), 0.4, 1.0], [Vector3(0.24, -0.1, 0.08), 0.27, 0.93], [Vector3(-0.22, -0.08, 0.14), 0.28, 0.96], [Vector3(-0.04, -0.12, -0.25), 0.26, 0.9], [Vector3(0.1, 0.24, 0.1), 0.24, 1.08], [Vector3(-0.14, 0.2, -0.1), 0.23, 1.04]]:
		var s := SphereMesh.new(); s.radius = l[1]; s.height = l[1] * 2.0; s.radial_segments = 12; s.rings = 6
		out.append([_part(func(st: SurfaceTool): J535._put(st, s, l[0])), Color(l[2], l[2], l[2])])
	return out

# ---------------------------------------------------------------- up close
static func _crate() -> Array:
	var planks := _part(func(st: SurfaceTool):
		for ax in 3:
			for s in [-1.0, 1.0]:
				for i in 4:
					var at := Vector3.ZERO; var sz := Vector3.ONE * 0.52
					var across := (ax + 1) % 3 if ax != 0 else 1
					at[ax] = 0.268 * s; sz[ax] = 0.03; at[across] = (i - 1.5) * 0.132; sz[across] = 0.126
					J535._box(st, sz, at, 0.005))
	var frame := _part(func(st: SurfaceTool):
		for ax in 3:
			for s in [-1.0, 1.0]:
				for t in [-1.0, 1.0]:
					var at := Vector3.ZERO; var sz := Vector3.ONE * 0.065
					at[(ax + 1) % 3] = 0.2675 * s; at[(ax + 2) % 3] = 0.2675 * t; sz[ax] = 0.6
					J535._box(st, sz, at, 0.008))
	return [[planks, Color(0.92, 0.9, 0.88)], [frame, W]]

static func _bin() -> Array:
	return [[_part(func(st: SurfaceTool):
		J535._put(st, K511._lathe([Vector2(0, 0.41), Vector2(0.3, 0.41), Vector2(0.305, 0.39), Vector2(0.295, 0.375), Vector2(0.292, 0.2), Vector2(0.302, 0.19), Vector2(0.302, 0.165), Vector2(0.29, 0.155), Vector2(0.28, -0.12), Vector2(0.29, -0.13), Vector2(0.29, -0.155), Vector2(0.278, -0.165), Vector2(0.268, -0.35), Vector2(0.285, -0.37), Vector2(0.285, -0.41), Vector2(0, -0.41)]))
		for i in 16:
			var a := TAU * i / 16; J535._rod(st, Vector3(cos(a) * 0.268, -0.33, sin(a) * 0.268), Vector3(cos(a) * 0.29, 0.37, sin(a) * 0.29), 0.008)), W]]

static func _bin_lid() -> Array:
	return [[_part(func(st: SurfaceTool):
		J535._put(st, K511._lathe([Vector2(0, 0.075), Vector2(0.08, 0.072), Vector2(0.2, 0.05), Vector2(0.29, 0.015), Vector2(0.318, -0.005), Vector2(0.322, -0.02), Vector2(0.322, -0.035), Vector2(0, -0.035)]))
		J535._rod(st, Vector3(-0.07, 0.06, 0), Vector3(-0.055, 0.11, 0), 0.01); J535._rod(st, Vector3(0.07, 0.06, 0), Vector3(0.055, 0.11, 0), 0.01); J535._rod(st, Vector3(-0.06, 0.11, 0), Vector3(0.06, 0.11, 0), 0.01)), W]]

static func _cbox() -> Array:
	var body := _part(func(st: SurfaceTool):
		J535._box(st, Vector3(0.45, 0.6, 0.15), Vector3(0, 0, -0.015), 0.012)
		J535._box(st, Vector3(0.4, 0.54, 0.02), Vector3(0, -0.005, 0.066), 0.008)
		for x: float in [-0.18, 0.18]: for y: float in [-0.25, 0.24]: J535._bolt(st, Vector3(x, y, 0.076), 0.012, 0.01)
		J535._rod(st, Vector3(-0.1, -0.3, 0), Vector3(-0.1, -0.36, 0), 0.03); J535._rod(st, Vector3(0.1, -0.3, 0), Vector3(0.1, -0.36, 0), 0.03))
	var dark := _part(func(st: SurfaceTool):
		for y: float in [-0.18, 0.18]: J535._box(st, Vector3(0.02, 0.07, 0.03), Vector3(-0.21, y, 0.065), 0.004)
		J535._box(st, Vector3(0.03, 0.08, 0.02), Vector3(0.17, -0.02, 0.085), 0.005))
	return [[body, W], [dark, DARK]]

static func _lens() -> Array:
	var line: Array[Vector2] = [Vector2(0, 0.12), Vector2(0.06, 0.115), Vector2(0.088, 0.095)]
	for i in 6: line.append(Vector2(0.1, 0.075 - i * 0.034)); line.append(Vector2(0.09, 0.058 - i * 0.034))
	line.append(Vector2(0.098, -0.12)); line.append(Vector2(0, -0.12))
	return [[_part(func(st: SurfaceTool): J535._put(st, K511._lathe(line))), W]]

static func _bezel() -> Array:
	return [[_part(func(st: SurfaceTool):
		J535._put(st, K511._lathe([Vector2(0, 0.02), Vector2(0.142, 0.02), Vector2(0.146, 0.05), Vector2(0.155, 0.056), Vector2(0.166, 0.05), Vector2(0.172, 0.036), Vector2(0.172, -0.03), Vector2(0, -0.03)]))), W]]

static func _basket() -> Array:
	var line: Array[Vector2] = [Vector2(0, -0.055), Vector2(0.125, -0.055), Vector2(0.142, 0.082)]
	for i in 7:
		var y := 0.075 - i * 0.022; var r := lerpf(0.15, 0.118, i / 6.0)
		line.append(Vector2(r, y)); line.append(Vector2(r + 0.005, y - 0.007)); line.append(Vector2(r, y - 0.014)); line.append(Vector2(r - 0.006, y - 0.018))
	line.append(Vector2(0.1, -0.082)); line.append(Vector2(0, -0.082))
	return [[_part(func(st: SurfaceTool): J535._put(st, K511._lathe(line))), W]]

static func _wheel() -> Array:
	return [[_part(func(st: SurfaceTool):
		var t := TorusMesh.new(); t.inner_radius = 0.09; t.outer_radius = 0.114; t.rings = 28; t.ring_segments = 10
		J535._put(st, t); J535._put(st, K511.tube(0.024, 0.028, 0.04))
		for i in 5:
			var a := TAU * i / 5; J535._rod(st, Vector3(cos(a) * 0.02, 0, sin(a) * 0.02), Vector3(cos(a) * 0.1, 0, sin(a) * 0.1), 0.007)), W]]
