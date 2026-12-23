extends RefCounted
## pick505: the things Vesk collects hold up close. PC only; `--no-pick505` = off.
##  sprockets  one real cog (bore, hub, web, rim, eight teeth) for the docks, gardens, terrace and mast trails and the crate
##             badges, at the size each had (they were four different piles of boxes and discs)
##  nuts       the drops are chamfered hex nuts; the Lucky Washer is a flat stamped washer (it was a squashed ring)
##  page       the Pink Slip page is a sheet with a slight curl, a heading and lines on both sides
##  ammo/cell  the canister has brass end caps and a handle (its cap was hidden inside the box), the repair cell rounded corners and two dark bands
##  gate       the force-field posts have a foot, a cap and collars; the docks floor buttons a bevelled cap in a collar
## Looks only: size, place, spin, glow, colours, pick-up reach and values are untouched. Meshes are built once and shared.
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
const G847 := preload("res://scripts/level/g847/g847.gd")      # g847: round parts shaded round
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pick505") and Device.tier() == "pc"
static var _m := {}

static func _once(k: String, make: Callable) -> Resource:
	if not _m.has(k): _m[k] = make.call()
	return _m[k]

static func dark() -> Material: return _once("dark", func(): return M.std(Color(0.13, 0.15, 0.18), 0.5, 0.5))

## a flat part in the XY plane: `prof` = [radius, half thickness] from the bore out; `rim` = the outline's radius at an
## angle, joined on after the last profile ring with a bevel of `bv`; `ang` = the angles the outline is cut at
static func _plate(prof: Array, rim: Callable, ang: PackedFloat32Array, half: float, bv: float, disc := false) -> ArrayMesh:
	var vs := PackedVector3Array(); var ns := PackedVector3Array()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
		for t in [[a, b, c], [a, c, d]]:
			var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0])
			if n.length_squared() < 1e-16: continue
			n = n.normalized()
			var ok := n.dot(out) >= 0.0
			for p in (t if ok else [t[0], t[2], t[1]]): vs.append(p); ns.append(n if ok else -n)
	# g847: a band of a ring: its corners' normals turn with the ring (`n0` at the first angle, `n1` at the second)
	var band := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n0: Vector3, n1: Vector3) -> void:
		var ok := (c - a).cross(b - a).dot(n0 + n1) >= 0.0
		for k in ([0, 1, 2, 0, 2, 3] if ok else [2, 1, 0, 3, 2, 0]):
			vs.append([a, b, c, d][k]); ns.append((n0 if k == 0 or k == 3 else n1).normalized())
	for i in ang.size():
		var a0 := ang[i]; var a1: float = ang[(i + 1) % ang.size()] + (TAU if i == ang.size() - 1 else 0.0)
		var d0 := Vector3(cos(a0), sin(a0), 0); var d1 := Vector3(cos(a1), sin(a1), 0); var mid := (d0 + d1).normalized()
		var r0: float = rim.call(a0); var r1: float = rim.call(a1)
		for s in [-1.0, 1.0]:
			var z := Vector3(0, 0, s)
			for k in prof.size() - 1:
				var p: Array = prof[k]; var q: Array = prof[k + 1]
				if G847.ON and q[0] > p[0]:
					var up := z * float(q[0] - p[0]); var tilt := float(p[1] - q[1])
					band.call(d0 * p[0] + z * p[1], d1 * p[0] + z * p[1], d1 * q[0] + z * q[1], d0 * q[0] + z * q[1], up + d0 * tilt, up + d1 * tilt)
					continue
				quad.call(d0 * p[0] + z * p[1], d1 * p[0] + z * p[1], d1 * q[0] + z * q[1], d0 * q[0] + z * q[1], z)
			var l: Array = prof[-1]
			quad.call(d0 * l[0] + z * l[1], d1 * l[0] + z * l[1], d1 * (r1 - bv) + z * half, d0 * (r0 - bv) + z * half, z)
			if G847.ON and disc:
				band.call(d0 * (r0 - bv) + z * half, d1 * (r1 - bv) + z * half, d1 * r1 + z * (half - bv), d0 * r0 + z * (half - bv), z + d0, z + d1)
				continue
			quad.call(d0 * (r0 - bv) + z * half, d1 * (r1 - bv) + z * half, d1 * r1 + z * (half - bv), d0 * r0 + z * (half - bv), z + mid)
		if G847.ON and disc: band.call(d0 * r0 + Vector3(0, 0, half - bv), d1 * r1 + Vector3(0, 0, half - bv), d1 * r1 - Vector3(0, 0, half - bv), d0 * r0 - Vector3(0, 0, half - bv), d0, d1)
		else: quad.call(d0 * r0 + Vector3(0, 0, half - bv), d1 * r1 + Vector3(0, 0, half - bv), d1 * r1 - Vector3(0, 0, half - bv), d0 * r0 - Vector3(0, 0, half - bv), mid)
		if prof[0][0] > 0.0:
			if G847.ON: band.call(d0 * prof[0][0] + Vector3(0, 0, prof[0][1]), d1 * prof[0][0] + Vector3(0, 0, prof[0][1]), d1 * prof[0][0] - Vector3(0, 0, prof[0][1]), d0 * prof[0][0] - Vector3(0, 0, prof[0][1]), -d0, -d1)
			else: quad.call(d0 * prof[0][0] + Vector3(0, 0, prof[0][1]), d1 * prof[0][0] + Vector3(0, 0, prof[0][1]), d1 * prof[0][0] - Vector3(0, 0, prof[0][1]), d0 * prof[0][0] - Vector3(0, 0, prof[0][1]), -mid)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = vs; a[Mesh.ARRAY_NORMAL] = ns
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return am

static func _even(n: int) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for i in n: o.append(TAU * i / n)
	return o

## a cog facing Z, `r` to the tips of its teeth, `half` half as thick
static func cog(r: float, half: float) -> Mesh:
	return _once("cog%.3f|%.3f" % [r, half], func():
		var ang := PackedFloat32Array(); var rad := {}
		for k in 8:
			for e in [[0.0, 0.8], [0.13, 0.8], [0.27, 0.985], [0.36, 1.0], [0.5, 1.0], [0.59, 0.985], [0.73, 0.8], [0.865, 0.8]]:
				ang.append(TAU * (k + e[0] - 0.43) / 8.0 + TAU / 16.0); rad[ang.size() - 1] = e[1] * r
		var at := func(a: float) -> float:
			for i in ang.size(): if absf(wrapf(ang[i] - a, -PI, PI)) < 0.0005: return rad[i]
			return r
		return _plate([[r * 0.2, half * 0.9], [r * 0.23, half * 1.15], [r * 0.36, half * 1.15], [r * 0.4, half * 0.5], [r * 0.6, half * 0.5], [r * 0.64, half]], at, ang, half, minf(half * 0.3, r * 0.04)))

static func nut() -> Mesh:
	return _once("nut", func():
		var ang := _even(24)
		var hexr := func(a: float) -> float: return 0.147 / cos(wrapf(a, -PI / 6.0, PI / 6.0))
		return _plate([[0.07, 0.045], [0.08, 0.054], [0.114, 0.054], [0.12, 0.048]] if G847.ON else [[0.07, 0.045], [0.082, 0.058], [0.13, 0.058]], hexr, ang, 0.048, 0.008))

static func washer() -> Mesh:
	return _once("washer", func():
		var ang := _even(48)
		return _plate([[0.16, 0.044], [0.172, 0.056], [0.205, 0.056], [0.215, 0.042], [0.34, 0.042], [0.365, 0.056]], func(_a: float) -> float: return 0.42, ang, 0.056, 0.014, true))

static func _bend(x: float, y: float) -> Vector3: return Vector3(x, y, 0.05 * sin(y * 4.4 + 0.5) + 0.16 * maxf(0.0, x + y - 0.36) - 0.012)

static func page(page_mat: Material, ink: Material) -> Mesh:      # (built once per level: it holds that level's materials)
	var am := ArrayMesh.new()
	var strip := func(x0: float, x1: float, y0: float, y1: float, nx: int, ny: int, off: float, st: SurfaceTool) -> void:
		for i in nx:
			for j in ny:
				var c := []
				for e in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var x := lerpf(x0, x1, float(i + e[0]) / nx); var y := lerpf(y0, y1, float(j + e[1]) / ny)
					var n := (_bend(x + 0.01, y) - _bend(x - 0.01, y)).cross(_bend(x, y + 0.01) - _bend(x, y - 0.01)).normalized()
					c.append([_bend(x, y) + n * off, n * (1.0 if off >= 0.0 else -1.0)])
				for k in ([0, 2, 1, 0, 3, 2] if off >= 0.0 else [0, 1, 2, 0, 2, 3]): st.set_normal(c[k][1]); st.add_vertex(c[k][0])
	var sheet := SurfaceTool.new(); sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	strip.call(-0.275, 0.275, -0.375, 0.375, 10, 12, 0.0, sheet); sheet.set_material(page_mat); sheet.commit(am)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [0.003, -0.003]:
		strip.call(-0.2, 0.06, 0.24, 0.3, 4, 1, s, st)
		for k in 6: strip.call(-0.2, 0.2 if k % 3 != 2 else 0.05, 0.155 - k * 0.075, 0.177 - k * 0.075, 6, 1, s, st)
		strip.call(0.02, 0.2, -0.32, -0.308, 3, 1, s, st)      # where one signs
	st.set_material(ink); st.commit(am)
	return am

static func _shape(k: String, make: Callable) -> Mesh:
	return _once(k, func():
		var s := J500.Shapes500.new(); make.call(s); return s.meshes().m)

static func ammo() -> Mesh: return _shape("ammo", func(s): s.box("m", Vector3.ZERO, Vector3(0.3, 0.19, 0.19), 0.03))
static func ammo_caps() -> Mesh:
	return _shape("ammocaps", func(s):
		for x in [-1.0, 1.0]:
			s.box("m", Vector3(x * 0.145, 0, 0), Vector3(0.05, 0.22, 0.22), 0.02)
			s.box("m", Vector3(x * 0.045, 0, 0), Vector3(0.018, 0.2, 0.2), 0.008, 1)
		s.tube("m", [Vector3(-0.09, 0.1, 0), Vector3(-0.075, 0.14, 0), Vector3(0.075, 0.14, 0), Vector3(0.09, 0.1, 0)], 0.011, 6))

static func _tri(r: float) -> Callable:      # a triangle, apex up, corners rounded off
	return func(a: float) -> float: return minf(r / cos(wrapf(a + PI / 2.0, -PI / 3.0, PI / 3.0)), r * 1.72)

static func cell() -> Mesh:
	return _once("cell", func(): return _plate([[0.0, 0.155], [0.05, 0.155]], _tri(0.1), _even(36), 0.155, 0.012))
static func cell_frame(mi: MeshInstance3D) -> void:
	var f := MeshInstance3D.new(); f.material_override = dark(); f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.mesh = _once("cellframe", func():
		var st := SurfaceTool.new()
		for z in [-0.1, 0.1]:      # two thin bands round its sides: the end faces stay green
			st.append_from(_plate([[0.0, 0.016], [0.08, 0.016]], _tri(0.107), _even(36), 0.016, 0.005), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
		return st.commit())
	mi.add_child(f)

## fittings on a force-field gate's post (0.5 square, `h` high, its foot at `at`)
static func post(L, n: Node3D, at: Vector3, h: float) -> void:
	if not ON: return
	var mi: MeshInstance3D = L.mesh_at(_shape("post%.2f" % h, func(s):
		s.box("m", Vector3(0, 0.05, 0), Vector3(0.68, 0.1, 0.68), 0.02)
		s.box("m", Vector3(0, h - 0.03, 0), Vector3(0.6, 0.12, 0.6), 0.03)
		s.turn("m", [[0.2, h + 0.02], [0.2, h + 0.07], [0.15, h + 0.1], [0.12, h + 0.1]], Transform3D.IDENTITY, 20)
		for y in [0.32, 0.68]: s.box("m", Vector3(0, h * y, 0), Vector3(0.54, 0.09, 0.54), 0.02)
		for sx in [-0.29, 0.29]:
			for sz in [-0.29, 0.29]: s.turn("m", [[0.03, 0.09], [0.03, 0.115], [0.02, 0.125], [0.0, 0.125]], Transform3D(Basis.IDENTITY, Vector3(sx, 0, sz)), 6)), _once("postm", func(): return M.std(Color(0.4, 0.43, 0.47), 0.65, 0.42)), at, n)
	mi.name = "Pick505Post"

static func button_cap() -> Mesh:
	return _shape("btn", func(s): s.turn("m", [[0.75, -0.125], [0.72, 0.075], [0.705, 0.105], [0.67, 0.125], [0.0, 0.125]], Transform3D.IDENTITY, 40))
static func button_collar(L, n: Node3D) -> void:
	if ON: L.mesh_at(_shape("btnc", func(s):
		s.turn("m", [[0.9, 0.195], [0.89, 0.235], [0.86, 0.25], [0.79, 0.25], [0.77, 0.235], [0.77, 0.195]], Transform3D.IDENTITY, 40)), dark(), Vector3.ZERO, n)
