extends RefCounted
## wing527: the Roof Gardens' small life holds up close. PC only; `--no-wing527` = off.
## garden_life.gd's butterflies were two plain squares, its koi a stretched ball with a square for a tail, and its pollinator
## drones a ball with two rings and square wings. The butterflies get fore and hind wings with a dark edge, veins and spots;
## the koi a fish's body with patches, fins and a forked tail; the drones insect wings, feelers, an eye rim, legs and a pollen
## basket. Paths, speeds, counts, colours and the drones' lights are garden_life's; it still moves the same nodes.
const Device := preload("res://scripts/device.gd")
const B513 := preload("res://scripts/level/bird513/bird513.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
const M := preload("res://scripts/mats.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-wing527") and Device.tier() == "pc"
static var _cache := {}
static var _thin: StandardMaterial3D
static var _koi: StandardMaterial3D
static var _glass: StandardMaterial3D

static func _hide(n: Node, keep: Array = []) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and not (c in keep): c.visible = false

static func _put(to: Node3D, m: Mesh, mat: Material, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = "W527"; mi.mesh = m; mi.material_override = mat
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi); return mi

## vertex-coloured, seen from both sides, a little light coming through
static func _thin_mat() -> StandardMaterial3D:
	if _thin == null:
		_thin = StandardMaterial3D.new(); _thin.vertex_color_use_as_albedo = true; _thin.vertex_color_is_srgb = true
		_thin.cull_mode = BaseMaterial3D.CULL_DISABLED; _thin.roughness = 0.6
		_thin.backlight_enabled = true; _thin.backlight = Color(0.45, 0.45, 0.45)
	return _thin

## a wing fanned out from its root on side sd: reach(a) is how far it goes at angle a (radians from straight out, minus =
## forward), paint(a01, u) its colour
static func _fan(s, sd: float, a0: float, a1: float, reach: Callable, paint: Callable, y: float, na := 28, nr := 9) -> void:
	var rows := []; var cols := []
	for i in na + 1:
		var a01 := float(i) / na; var a := lerpf(a0, a1, a01); var R: float = reach.call(a01)
		var r := []; var k := []
		for j in nr + 1:
			var u := float(j) / nr
			r.append(Vector3(cos(a) * R * u * sd, y + 0.05 * R * sin(PI * u), sin(a) * R * u)); k.append(paint.call(a01, u, i))
		rows.append(r); cols.append(k)
	if sd < 0.0: rows.reverse(); cols.reverse()
	s.sheet(rows, cols, false)

static func _butterfly_wing(col: Color, sd: float) -> Mesh:
	var key := "bw%s%s" % [col.to_html(), sd]
	if _cache.has(key): return _cache[key]
	var s := B513.Hide513.new()
	var edge := Color(0.09, 0.07, 0.08); var pale := col.lerp(Color(1, 0.97, 0.88), 0.45)
	var paint := func(a01: float, u: float, i: int) -> Color:
		if u > 0.95: return edge
		if u > 0.8: return Color(0.97, 0.95, 0.88) if i % 4 == 2 and u < 0.93 else edge
		var c := pale.lerp(col, smoothstep(0.1, 0.55, u))
		return c.lerp(edge, 0.5) if i % 7 == 3 and u > 0.25 else c
	_fan(s, sd, -1.15, 0.22, func(a): return 0.13 + 0.115 * pow(sin(PI * clampf(a * 0.72 + 0.16, 0.0, 1.0)), 1.4), paint, 0.004)
	_fan(s, sd, 0.1, 1.35, func(a): return 0.1 + 0.075 * pow(sin(PI * clampf(a * 0.9 + 0.08, 0.0, 1.0)), 0.8) + 0.006 * cos(a * 26.0), paint, 0.0)
	var m: Mesh = s.mesh(); _cache[key] = m; return m

static func butterfly(b: Dictionary, mat: Material) -> void:
	if not ON: return
	var col: Color = (mat as StandardMaterial3D).albedo_color
	_hide(b.n)
	for i in 2:
		_hide(b.wings[i]); _put(b.wings[i], _butterfly_wing(col, -1.0 if i == 0 else 1.0), _thin_mat())
	_put(b.n, body(), B513.mat())

static func body() -> Mesh:
	if not _cache.has("bb"):
		var s := B513.Hide513.new(); var dk := Color(0.16, 0.12, 0.1)
		s.loft([[Vector3(0, 0, 0.1), 0.0, 0.0], [Vector3(0, 0, 0.09), 0.008, 0.008], [Vector3(0, 0.002, 0.045), 0.014, 0.013], [Vector3(0, 0.004, 0.01), 0.009, 0.009], [Vector3(0, 0.006, -0.02), 0.018, 0.017], [Vector3(0, 0.006, -0.045), 0.01, 0.01],
			[Vector3(0, 0.008, -0.058), 0.015, 0.014], [Vector3(0, 0.008, -0.074), 0.0, 0.0]], func(i, _t): return dk.lerp(Color(0.6, 0.5, 0.35), 0.35 if i == 4 else 0.0), 10)
		for sd in [-1.0, 1.0]:
			s.loft([[Vector3(sd * 0.005, 0.016, -0.066), 0.0016, 0.0016], [Vector3(sd * 0.02, 0.034, -0.1), 0.0013, 0.0013], [Vector3(sd * 0.034, 0.042, -0.125), 0.0012, 0.0012], [Vector3(sd * 0.037, 0.043, -0.131), 0.0036, 0.0036], [Vector3(sd * 0.04, 0.043, -0.136), 0.0, 0.0]], func(_i, _t): return dk, 5)
		_cache.bb = s.mesh()
	return _cache.bb

static func _blot(p: Vector3, seed_: float) -> float:      # soft patches, the same every launch
	return sin(p.x * 19.0 + seed_ * 3.1) * 0.35 + sin(p.z * 13.0 + seed_ * 5.7) + sin(p.z * 23.0 + p.x * 11.0 + seed_) * 0.45

static func koi(k: Dictionary, col: Color, spot: Color, i: int) -> void:
	if not ON: return
	_hide(k.n); _hide(k.tail)
	var v := i % 4; var key := "koi%s%d" % [col.to_html(), v]
	if not _cache.has(key):
		var s := B513.Hide513.new(); var belly := col.lerp(Color(1, 0.98, 0.94), 0.6)
		var line := [[Vector3(0, 0, 0.3), 0.0, 0.0], [Vector3(0, 0, 0.29), 0.014, 0.03], [Vector3(0, 0, 0.22), 0.026, 0.036], [Vector3(0, 0, 0.14), 0.052, 0.054], [Vector3(0, 0, 0.05), 0.078, 0.07], [Vector3(0, 0, -0.04), 0.09, 0.075],
			[Vector3(0, 0, -0.12), 0.084, 0.068], [Vector3(0, -0.002, -0.19), 0.066, 0.054], [Vector3(0, -0.006, -0.24), 0.044, 0.036], [Vector3(0, -0.01, -0.268), 0.022, 0.02], [Vector3(0, -0.012, -0.275), 0.0, 0.0]]
		# finer rings, so the patches have a shape
		var fine := []
		for q in line.size() - 1:
			for e in 3:
				var f := e / 3.0
				fine.append([(line[q][0] as Vector3).lerp(line[q + 1][0], f), lerpf(line[q][1], line[q + 1][1], f), lerpf(line[q][2], line[q + 1][2], f)])
		fine.append(line[-1])
		s.loft(fine, func(r, t): 
			var p := Vector3(sin(t) * float(fine[r][1]), 0, (fine[r][0] as Vector3).z)
			return (col.lerp(spot, smoothstep(0.35, 0.6, _blot(p, v * 1.7)))).lerp(belly, smoothstep(1.7, 2.3, t)), 18)
		for sd in [-1.0, 1.0]:
			var ey := Vector3(sd * 0.055, 0.014, -0.2)
			var o := Vector3(sd * 0.85, 0.45, -0.2).normalized()
			s.loft([[ey, 0.012, 0.012], [ey + o * 0.006, 0.009, 0.009], [ey + o * 0.009, 0.0, 0.0]], func(_i, _t): return Color(0.05, 0.05, 0.06), 8)
			s.loft([[Vector3(sd * 0.02, -0.018, -0.262), 0.003, 0.003], [Vector3(sd * 0.04, -0.03, -0.285), 0.002, 0.002], [Vector3(sd * 0.05, -0.04, -0.28), 0.0, 0.0]], func(_i, _t): return belly, 5)
		_cache[key] = s.mesh()
		# fins and tail, see-through at the ends by going pale
		var g := B513.Hide513.new(); var fin := func(_a: float, u: float, w: int) -> Color: return col.lerp(Color(1, 0.96, 0.92), smoothstep(0.2, 1.0, u) * 0.75 + (0.1 if w % 3 == 0 else 0.0))
		for sd in [-1.0, 1.0]:
			_shift(g, func(z): _fan(z, sd, 0.0, 1.2, func(a): return 0.1 + 0.035 * sin(PI * a), fin, 0.0, 14, 5), Vector3(sd * 0.06, -0.025, -0.13))
			_shift(g, func(z): _fan(z, sd, 0.4, 1.25, func(a): return 0.06 + 0.02 * sin(PI * a), fin, 0.0, 10, 4), Vector3(sd * 0.04, -0.03, 0.08))
		var rows := []; var cols := []
		for q in 11:
			var u := q / 10.0; var r := []; var c := []
			for j in 5: r.append(Vector3(0, 0.058 + j / 4.0 * 0.034 * pow(sin(PI * pow(u, 0.6)), 0.7), lerpf(-0.09, 0.13, u) + j * 0.008)); c.append(fin.call(0.0, j / 4.0, q))
			rows.append(r); cols.append(c)
		g.sheet(rows, cols, false)
		_cache[key + "f"] = g.mesh()
		var h := B513.Hide513.new()
		for sd in [-1.0, 1.0]:      # two lobes, splayed so the fork shows from above
			var rw := []; var cl := []
			for q in 13:
				var a := q / 12.0; var L := 0.1 + 0.09 * pow(a, 1.5); var ang := a * 0.85
				var r := []; var c := []
				for j in 7:
					var u := j / 6.0
					r.append(Vector3(sd * sin(ang) * L * u * 0.7, sin(ang) * L * u * (0.5 if sd > 0.0 else -0.5), cos(ang) * L * u - 0.01)); c.append(fin.call(a, u, q))
				rw.append(r); cl.append(c)
			h.sheet(rw, cl, false)
		_cache[key + "t"] = h.mesh()
	if _koi == null:
		_koi = B513.mat().duplicate(); _koi.roughness = 0.28; _koi.metallic_specular = 0.6
	_put(k.n, _cache[key], _koi, true); _put(k.n, _cache[key + "f"], _thin_mat()); _put(k.tail, _cache[key + "t"], _thin_mat())

static func _shift(s, f: Callable, by: Vector3) -> void:
	var b: int = s.v.size(); f.call(s)
	for i in range(b, s.v.size()): s.v[i] += by

static func drone(d: Dictionary, keep: Array) -> void:
	if not ON: return
	for w in d.wings: _hide(w)
	if not _cache.has("dw"):
		for sd in [-1.0, 1.0]:
			var s := B513.Hide513.new()
			var c := func(_a: float, u: float, i: int) -> Color: return Color(0.25, 0.3, 0.36, 0.95) if u > 0.93 or i % 5 == 0 and u > 0.1 else Color(0.86, 0.95, 1.0, 0.42)
			_fan(s, sd, -0.42, 0.22, func(a): return 0.24 + 0.12 * pow(sin(PI * a), 0.7), c, 0.004, 20, 12)
			_fan(s, sd, 0.2, 0.85, func(a): return 0.16 + 0.07 * pow(sin(PI * a), 0.7), c, 0.0, 15, 10)
			_cache["dw" if sd < 0.0 else "dw+"] = s.mesh()
		var j := J500.Shapes500.new()
		var fwd := Basis(Vector3.RIGHT, -PI / 2.0)      # Y turned to -Z
		var ring := []
		for i in 11: ring.append([0.092 + cos(TAU * i / 10.0) * 0.016, sin(TAU * i / 10.0) * 0.022])
		ring.reverse()
		j.turn("dark", ring, Transform3D(fwd, Vector3(0, 0.04, -0.262)), 24)
		j.turn("dark", [[0.07, 0.0], [0.05, 0.03], [0.02, 0.075], [0.0, 0.09]], Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.255)), 16)
		for sd in [-1.0, 1.0]:
			j.tube("dark", [Vector3(sd * 0.05, 0.15, -0.17), Vector3(sd * 0.075, 0.25, -0.24), Vector3(sd * 0.09, 0.28, -0.33)], 0.009, 7)
			j.turn("brass", [[0.0, -0.022], [0.016, -0.014], [0.022, 0.0], [0.016, 0.014], [0.0, 0.022]], Transform3D(Basis.IDENTITY, Vector3(sd * 0.091, 0.281, -0.34)), 12)
			for z in [-0.1, 0.02, 0.14]: j.tube("dark", [Vector3(sd * 0.11, -0.13, z), Vector3(sd * 0.17, -0.2, z), Vector3(sd * 0.13, -0.27, z + 0.02)], 0.01, 7)
			j.turn("brass", [[0.045, -0.012], [0.045, 0.02], [0.03, 0.03], [0.0, 0.03]], Transform3D(Basis.IDENTITY, Vector3(sd * 0.115, 0.145, 0)), 14)      # wing roots
			j.tube("brass", [Vector3(sd * 0.075, -0.17, 0), Vector3(sd * 0.09, -0.22, 0), Vector3(sd * 0.055, -0.27, 0), Vector3(0, -0.285, 0)], 0.008, 7)      # the basket's hoops
			j.tube("brass", [Vector3(0, -0.17, sd * 0.075), Vector3(0, -0.22, sd * 0.09), Vector3(0, -0.27, sd * 0.055), Vector3(0, -0.285, 0)], 0.008, 7)
		_cache.dk = j.meshes()
	if _glass == null:
		_glass = StandardMaterial3D.new(); _glass.vertex_color_use_as_albedo = true; _glass.vertex_color_is_srgb = true
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _glass.cull_mode = BaseMaterial3D.CULL_DISABLED; _glass.roughness = 0.15
	_put(d.wings[0], _cache["dw"], _glass); _put(d.wings[1], _cache["dw+"], _glass)
	for k in _cache.dk: _put(d.n, _cache.dk[k], M.std(Color(0.12, 0.12, 0.14), 0.5, 0.4) if k == "dark" else M.std(Color(0.95, 0.72, 0.28), 0.9, 0.3), true)
	for b in keep: (b.mesh as TorusMesh).rings = 40; (b.mesh as TorusMesh).ring_segments = 14
