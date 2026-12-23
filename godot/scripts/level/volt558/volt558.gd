extends RefCounted
## volt558: the electrical props by the Signal Mast and the cargo props on the docks look made, not extruded (PC tier only;
## `--no-volt558` = as before). Up close they were smooth few-sided blocks: a cable drum of three plain discs, crates without
## boards, barrels with a flat lid, a rope of three square rings. Now: planked drums with wound cable, boarded crates, rolled
## barrels, twisted rope, and hinges, louvres, bolts and pipes on the cabinets and transformers.
## Same outer sizes, places, materials and marks; the props' colliders are separate and untouched. The kit loader
## (routes_look.gd) calls dress() once per model, so every copy shares one mesh.
const T := preload("res://scripts/level/tall532/tall532.gd")
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-volt558")

static func dress(path: String, mesh: Mesh) -> Mesh:
	if not ON or mesh == null or Device.tier() != "pc" or Device.lite(): return mesh
	if not path.get_file().get_basename() in ["ms_transformer", "ms_cable_drum", "ms_junction", "ms_insulator_pole", "dk_crates_a", "dk_crates_b", "dk_barrels", "dk_bollard", "dk_mooring_post"]: return mesh
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("volt558 " + path, func() -> Mesh: return _dress614(path, mesh), preload("res://scripts/level/load614/load614_mesh.gd").mats(mesh))   # load614: kept on disk
static func _dress614(path: String, mesh: Mesh) -> Mesh:
	var b: T.Build
	match path.get_file().get_basename():
		"ms_transformer": b = T.Build.new(mesh); _transformer(b)
		"ms_cable_drum": b = T.Build.new(mesh); _drum(b)
		"ms_junction": b = T.Build.new(mesh); _junction(b)
		"ms_insulator_pole": b = T.Build.new(mesh); _pole(b)
		"dk_crates_a", "dk_crates_b": b = T.Build.new(mesh); _crates(b)
		"dk_barrels": b = T.Build.new(mesh); _barrels(b)
		"dk_bollard": b = T.Build.new(mesh); _bollard(b)
		"dk_mooring_post": b = T.Build.new(mesh); _post(b)
		_: return mesh
	return b.done()

# ---- the props (surface numbers are the models' own order) ----

static func _transformer(b: T.Build) -> void:
	const METAL := 0; const PAINT := 1; const BRASS := 3; const DARK := 5; const TANK := 6
	for sz: float in [-1.0, 1.0]:
		for y: float in [0.42, 1.72]: _tube(b, PAINT, [Vector3(-0.74, y, sz * 0.72), Vector3(0.74, y, sz * 0.72)], 0.035, 12)
		for i in 8: b.bolt(DARK, Vector3(-0.77 + i * 0.22, 2.12, sz * 0.48), Vector3.UP, 0.024)
		for x: float in [-0.88, 0.88]:
			b.bolt(BRASS, Vector3(x, 0.2, sz * 0.58), Vector3.UP, 0.035)
			b.box(PAINT, Vector3(x * 0.98, 1.98, sz * 0.4), Vector3(0.1, 0.13, 0.035))        # lifting lugs
	for x: float in [-0.5, 0.0, 0.5]:
		b.lathe(BRASS, preload("res://scripts/level/g932/g932.gd").up([Vector2(0.0, 2.985), Vector2(0.05, 2.97), Vector2(0.065, 2.93), Vector2(0.065, 2.89), Vector2(0.04, 2.87)]), 16, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		b.lathe(DARK, [Vector2(0.15, 2.12), Vector2(0.15, 2.15), Vector2(0.11, 2.165)], 20, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
	var out := Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0, 1.5, 0))                       # y runs out along +x
	b.lathe(TANK, [Vector2(0.23, 1.1), Vector2(0.23, 1.14), Vector2(0.2, 1.14)], 28, out)
	b.lathe(TANK, [Vector2(0.2, 1.1), Vector2(0.23, 1.1)], 28, out)
	b.lathe(BRASS, [Vector2(0.1, 1.2), Vector2(0.1, 1.225), Vector2(0.085, 1.225), Vector2(0.08, 1.21), Vector2(0.0, 1.21)], 24, out)
	b.box(DARK, Vector3(1.214, 1.52, 0.012), Vector3(0.006, 0.07, 0.012), Basis(Vector3.RIGHT, -0.5))
	for i in 8: b.bolt(DARK, out * Vector3(sin(i * TAU / 8.0) * 0.165, 1.2, cos(i * TAU / 8.0) * 0.165), Vector3.RIGHT, 0.016)
	_tube(b, PAINT, _smooth([Vector3(1.0, 1.32, 0.0), Vector3(1.0, 1.0, 0.0), Vector3(0.96, 0.82, 0.0), Vector3(0.84, 0.76, 0.0)], 5), 0.03, 12)
	_tube(b, METAL, [Vector3(0.84, 0.36, 0.3), Vector3(0.99, 0.36, 0.3)], 0.035, 12)                 # drain tap
	_wheel(b, BRASS, Vector3(1.0, 0.36, 0.3), Vector3.RIGHT, 0.075)

static func _drum(b: T.Build) -> void:
	const WOOD := 0; const CABLE := 1; const DARK := 2
	for s in 3: b.clear(s)
	b.add(M.kit("k_metal_4a535c")); var steel := 3
	var side := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.75, 0))                      # y runs along the axle (+z)
	for sg: float in [-1.0, 1.0]:
		_boards_round(b, WOOD, Vector3(0, 0.75, sg * 0.468), 0.75, 0.044, 7)
		b.lathe(DARK, [Vector2(0.0, -0.45), Vector2(0.735, -0.45), Vector2(0.735, -0.41), Vector2(0.0, -0.41)] if sg < 0 else [Vector2(0.0, 0.41), Vector2(0.735, 0.41), Vector2(0.735, 0.45), Vector2(0.0, 0.45)], 40, side)
		var plate := [Vector2(0.19, 0.488), Vector2(0.19, 0.5), Vector2(0.17, 0.512), Vector2(0.085, 0.512), Vector2(0.085, 0.493), Vector2(0.0, 0.493)]
		if sg < 0: plate = plate.map(func(p: Vector2) -> Vector2: return Vector2(p.x, -p.y)); plate.reverse()
		b.lathe(steel, plate, 28, side)
		for i in 6:
			var d := Vector3(sin(i * TAU / 6.0 + 0.3), cos(i * TAU / 6.0 + 0.3), 0)
			b.bolt(steel, Vector3(0, 0.75, sg * 0.489) + d * 0.43, Vector3(0, 0, sg), 0.026)
			b.bolt(steel, Vector3(0, 0.75, sg * 0.511) + d * 0.135, Vector3(0, 0, sg), 0.016)
	var prof: Array = []                                                                         # one round per turn of cable
	const TURNS := 15
	for i in TURNS:
		var z0 := -0.41 + i * 0.82 / TURNS
		for k in 4:
			var t := (k + 0.5) / 4.0
			prof.append(Vector2(0.52 + sin(t * PI) * 0.027, z0 + t * 0.82 / TURNS))
	_turned(b, CABLE, prof, 32, side)
	_tube(b, CABLE, _smooth([Vector3(-0.34, 0.34, 0.3), Vector3(0.0, 0.2, 0.32), Vector3(0.4, 0.09, 0.36), Vector3(0.7, 0.032, 0.44), Vector3(1.0, 0.032, 0.5), Vector3(1.21, 0.032, 0.61)], 6), 0.03, 12)

static func _junction(b: T.Build) -> void:
	const PAINT := 0; const DOOR := 1; const RUBBER := 3; const DARK := 4; const GLOW := 5
	for sx: float in [-1.0, 1.0]:
		for y: float in [0.45, 1.25]:                                                             # hinges
			b.lathe(DARK, [Vector2(0.0, y - 0.07), Vector2(0.018, y - 0.07), Vector2(0.018, y + 0.07), Vector2(0.0, y + 0.07)], 12, Transform3D(Basis.IDENTITY, Vector3(sx * 0.54, 0, 0.336)))
			b.box(DARK, Vector3(sx * 0.49, y, 0.328), Vector3(0.08, 0.1, 0.008))
		for i in 6: b.box(PAINT, Vector3(sx * 0.27, 0.36 + i * 0.05, 0.332), Vector3(0.3, 0.012, 0.03), Basis(Vector3.RIGHT, 0.6))   # louvres
		for z: float in [-0.24, 0.24]:
			b.box(DARK, Vector3(sx * 0.5, 0.055, z * 0.8), Vector3(0.1, 0.11, 0.09))
			b.bolt(DARK, Vector3(sx * 0.54, 1.68, z), Vector3.UP, 0.02)
		for i in 5: b.box(DOOR, Vector3(sx * 0.6, 1.15 + i * 0.06, 0), Vector3(0.03, 0.014, 0.34), Basis(Vector3.BACK, sx * -0.6))
	b.box(DARK, Vector3(0.09, 0.86, 0.333), Vector3(0.05, 0.2, 0.016))                               # the lock
	_tube(b, DARK, _smooth([Vector3(0.09, 0.93, 0.335), Vector3(0.09, 0.925, 0.375), Vector3(0.09, 0.8, 0.375), Vector3(0.09, 0.79, 0.35)], 4), 0.011, 8)
	for sx: float in [-0.455, -0.105]:
		for y: float in [1.075, 1.325]: b.bolt(DARK, Vector3(sx, y, 0.345), Vector3.BACK, 0.011)
	b.lathe(DARK, [Vector2(0.055, 1.69), Vector2(0.055, 1.71), Vector2(0.03, 1.74), Vector2(0.02, 1.74)], 16, Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0)))
	b.clear(GLOW); _ball(b, GLOW, Vector3(0.5, 2.16, 0), 0.07)
	b.lathe(DARK, [Vector2(0.045, 2.07), Vector2(0.058, 2.09), Vector2(0.058, 2.115), Vector2(0.05, 2.115)], 16, Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0)))

static func _pole(b: T.Build) -> void:
	const LOG := 0; const ARM := 1; const IRON := 2; const GLASS := 3
	b.clear(LOG); b.clear(GLASS)
	b.lathe(LOG, [Vector2(0.133, 0.0), Vector2(0.11, 5.46), Vector2(0.09, 5.5), Vector2(0.0, 5.5)], 20)
	for y: float in [0.5, 2.7, 4.72]:
		var r := lerpf(0.133, 0.11, y / 5.46) + 0.006
		b.lathe(IRON, [Vector2(r - 0.01, y - 0.03), Vector2(r, y - 0.03), Vector2(r, y + 0.03), Vector2(r - 0.01, y + 0.03)], 20)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.62, 4.95, 0.078); var c := Vector3(s * 0.05, 4.42, 0.12)
		_flat(b, IRON, a, c, 0.045, 0.012); _flat(b, IRON, a * Vector3(1, 1, -1), c * Vector3(1, 1, -1), 0.045, 0.012)
		b.bolt(IRON, a + Vector3(0, 0, 0.005), Vector3.BACK, 0.018); b.bolt(IRON, a * Vector3(1, 1, -1) - Vector3(0, 0, 0.005), Vector3.FORWARD, 0.018)
		b.box(IRON, Vector3(s * 0.955, 5.0, 0), Vector3(0.035, 0.15, 0.15))                         # end straps
		b.lathe(GLASS, [Vector2(0.03, 5.22), Vector2(0.08, 5.225), Vector2(0.086, 5.26), Vector2(0.055, 5.285), Vector2(0.055, 5.3), Vector2(0.075, 5.31), Vector2(0.078, 5.335), Vector2(0.045, 5.36), Vector2(0.045, 5.375), Vector2(0.05, 5.385), Vector2(0.04, 5.41), Vector2(0.0, 5.415)], 20, Transform3D(Basis.IDENTITY, Vector3(s * 0.8, 0, 0)))
	b.bolt(IRON, Vector3(0, 5.0, 0.115), Vector3.BACK, 0.03); b.bolt(IRON, Vector3(0, 5.0, -0.115), Vector3.FORWARD, 0.03)
	b.box(IRON, Vector3(0, 1.75, 0.127), Vector3(0.12, 0.16, 0.008))                                # maker's plate, blank

static func _crates(b: T.Build) -> void:
	const WOOD := 0
	var boxes: Array = _solids(b, WOOD)
	b.clear(WOOD)
	b.add(M.kit("k_wood_6e4a2e")); var dark := b.v.size() - 1
	b.add(M.kit("k_metal_2e3a40")); var iron := dark + 1
	var rng := RandomNumberGenerator.new(); rng.seed = 5580
	for o: Array in boxes:
		var f: Transform3D = o[0]; var z: Vector3 = o[1]
		b.box(dark, f.origin, z - Vector3(0.05, 0.04, 0.05), f.basis)
		var rows := maxi(3, roundi(z.y / 0.19)); var h := z.y / rows
		for side in 4:
			var turn := f.basis * Basis(Vector3.UP, side * PI / 2)
			var w := z.x if side % 2 == 0 else z.z; var d := (z.z if side % 2 == 0 else z.x) * 0.5
			for i in rows:
				b.box(WOOD, f.origin + turn * Vector3(0, -z.y * 0.5 + h * (i + 0.5), d - 0.016 - rng.randf() * 0.006), Vector3(w - 0.012, h - 0.014, 0.03), turn)
			for sx: float in [-1.0, 1.0]:                                                      # nails where the boards end
				for i in rows: b.bolt(iron, f.origin + turn * Vector3(sx * (w * 0.5 - 0.05), -z.y * 0.5 + h * (i + 0.5), d - 0.003), turn.z, 0.009)
		var n := maxi(3, roundi(z.x / 0.2)); var bw := z.x / n
		for i in n:
			b.box(WOOD, f.origin + f.basis * Vector3(-z.x * 0.5 + bw * (i + 0.5), z.y * 0.5 - 0.013 - rng.randf() * 0.004, 0), Vector3(bw - 0.012, 0.03, z.z), f.basis)

static func _barrels(b: T.Build) -> void:
	const DARK := 1
	var at := { 0: Transform3D.IDENTITY, 2: Transform3D(Basis.IDENTITY, Vector3(0.65, 0, 0.2)), 3: Transform3D(Basis.IDENTITY, Vector3(0.3, 0, -0.6)), 4: Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-0.35, 0.3, 0.3)) }
	b.clear(DARK)
	for s: int in at:
		var f: Transform3D = at[s]
		b.clear(s)
		b.lathe(s, [Vector2(0.0, 0.03), Vector2(0.275, 0.03), Vector2(0.275, 0.0), Vector2(0.295, 0.0), Vector2(0.3, 0.012), Vector2(0.296, 0.03), Vector2(0.285, 0.036),
			Vector2(0.285, 0.29), Vector2(0.293, 0.297), Vector2(0.3, 0.31), Vector2(0.293, 0.323), Vector2(0.285, 0.33),
			Vector2(0.285, 0.57), Vector2(0.293, 0.577), Vector2(0.3, 0.59), Vector2(0.293, 0.603), Vector2(0.285, 0.61), Vector2(0.285, 0.85)], 32, f)
		b.lathe(DARK, [Vector2(0.285, 0.838), Vector2(0.304, 0.842), Vector2(0.308, 0.865), Vector2(0.3, 0.895), Vector2(0.28, 0.9), Vector2(0.272, 0.885), Vector2(0.27, 0.866), Vector2(0.0, 0.866)], 32, f)
		b.lathe(DARK, [Vector2(0.05, 0.866), Vector2(0.05, 0.886), Vector2(0.0, 0.886)], 16, f * Transform3D(Basis.IDENTITY, Vector3(0.15, 0, 0.06)))
		b.lathe(DARK, [Vector2(0.03, 0.866), Vector2(0.03, 0.88), Vector2(0.0, 0.88)], 12, f * Transform3D(Basis.IDENTITY, Vector3(-0.16, 0, -0.08)))
		b.box(DARK, f * Vector3(0.0, 0.866, 0.315), Vector3(0.07, 0.03, 0.03), f.basis)                 # the clamp ring's bolt

static func _bollard(b: T.Build) -> void:
	const IRON := 0; const PIN := 1; const ROPE := 2
	for s in 3: b.clear(s)
	_turned(b, IRON, [Vector2(0.255, 0.0), Vector2(0.255, 0.07), Vector2(0.25, 0.095), Vector2(0.225, 0.11), Vector2(0.195, 0.125), Vector2(0.178, 0.16), Vector2(0.17, 0.25), Vector2(0.165, 0.45), Vector2(0.17, 0.55), Vector2(0.19, 0.595), Vector2(0.235, 0.625), Vector2(0.253, 0.655), Vector2(0.253, 0.71), Vector2(0.235, 0.755), Vector2(0.19, 0.785), Vector2(0.1, 0.798), Vector2(0.0, 0.8)], 36)
	for i in 6: b.bolt(IRON, Vector3(sin(i * TAU / 6.0) * 0.222, 0.1, cos(i * TAU / 6.0) * 0.222), Vector3.UP, 0.02)
	b.lathe(PIN, [Vector2(0.0, -0.31), Vector2(0.052, -0.305), Vector2(0.06, -0.29), Vector2(0.06, -0.265), Vector2(0.045, -0.255), Vector2(0.045, 0.255), Vector2(0.06, 0.265), Vector2(0.06, 0.29), Vector2(0.052, 0.305), Vector2(0.0, 0.31)], 18, Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0, 0.54, 0)))
	var pts: Array = []
	for i in 97:                                                                                  # the coil on the deck, from the bottom up
		var t := i / 96.0; var a := t * TAU * 4.0 + 0.6
		var r := 0.345 - 0.035 * floorf(t * 4.0) - 0.035 * smoothstep(0.8, 1.0, fposmod(t * 4.0, 1.0))
		pts.append(Vector3(0.55 + cos(a) * r, 0.036 + 0.062 * t * 4.0 * 0.85, 0.15 + sin(a) * r))
	var last: Vector3 = pts[-1]
	pts.append_array(_smooth([last, last + Vector3(-0.12, 0.05, 0.1), Vector3(0.42, 0.33, 0.36), Vector3(0.2, 0.36, 0.17)], 6).slice(1))
	for i in 40:                                                                                 # twice round the post
		var a := 0.7 + i * TAU * 2.2 / 39.0
		pts.append(Vector3(cos(a) * 0.206, 0.36 - i * 0.0034 + 0.0, sin(a) * 0.206))
	_rope(b, ROPE, pts, 0.036)

static func _post(b: T.Build) -> void:
	const IRON := 4; const ROPE := 6
	b.lathe(IRON, [Vector2(0.27, 0.3), Vector2(0.27, 0.325), Vector2(0.19, 0.335), Vector2(0.185, 0.42), Vector2(0.16, 0.42)], 28)
	for i in 6: b.bolt(IRON, Vector3(sin(i * TAU / 6.0) * 0.23, 0.325, cos(i * TAU / 6.0) * 0.23), Vector3.UP, 0.022)
	b.clear(ROPE)
	var pts: Array = []; var a := Vector3(0, 6.1, 0.15); var c := Vector3(0, 0.4, 3.42)
	for i in 49:
		var t := i / 48.0
		pts.append(a.lerp(c, t) + Vector3(0, -1.1, -0.35) * 4.0 * t * (1.0 - t) * 0.6)
	_rope(b, ROPE, pts, 0.034)

# ---- shapes ----

## the separate solid blocks in a surface, each as [frame turned to its sides, size]
static func _solids(b: T.Build, s: int) -> Array:
	var vs := b.v[s]; var ns := b.n[s]; var xs := b.x[s]
	if xs.is_empty():
		xs = PackedInt32Array(range(vs.size()))
	var up := {}; var root := func(k: Vector3i) -> Vector3i:
		while up[k] != k: k = up[k]
		return k
	var key := func(i: int) -> Vector3i: return Vector3i((vs[i] * 5000.0).round())
	for i in vs.size(): up[key.call(i)] = key.call(i)
	for t in range(0, xs.size(), 3):
		for k in [1, 2]:
			var p: Vector3i = root.call(key.call(xs[t])); var q: Vector3i = root.call(key.call(xs[t + k]))
			if p != q: up[p] = q
	var parts := {}
	for i in vs.size():
		var r: Vector3i = root.call(key.call(i))
		if not parts.has(r): parts[r] = []
		parts[r].append(i)
	var out: Array = []
	for r in parts:
		var turn := Basis.IDENTITY
		for i: int in parts[r]:                                                                 # a flat side facing nearest +z
			if absf(ns[i].y) < 0.01 and ns[i].z >= 0.7072: turn = Basis(Vector3.UP, atan2(ns[i].x, ns[i].z)); break
		var lo := Vector3.INF; var hi := -Vector3.INF
		for i: int in parts[r]:
			var p := turn.inverse() * vs[i]; lo = lo.min(p); hi = hi.max(p)
		out.append([Transform3D(turn, turn * ((lo + hi) * 0.5)), hi - lo])
	return out

## a turned shape that is smooth all the way along (T.Build.lathe is sharp at every step)
static func _turned(b: T.Build, s: int, prof: Array, seg: int, xf := Transform3D.IDENTITY) -> void:
	var base := b.v[s].size(); var n := prof.size()
	for i in n:
		var d: Vector2 = ((prof[mini(i + 1, n - 1)] as Vector2) - (prof[maxi(i - 1, 0)] as Vector2)).normalized()
		for k in seg + 1:
			var o := Vector3(sin(k * TAU / seg), 0, cos(k * TAU / seg))
			b.vert(s, xf * (o * prof[i].x + Vector3.UP * prof[i].y), xf.basis * (o * d.y - Vector3.UP * d.x))
	for i in n - 1:
		for k in seg:
			var c := base + i * (seg + 1) + k; var e := c + seg + 1
			if prof[i].x > 0.0: b.tri(s, c, c + 1, e + 1 if prof[i + 1].x > 0.0 else e)
			if prof[i + 1].x > 0.0: b.tri(s, c, e + 1, e)

static func _ball(b: T.Build, s: int, at: Vector3, r: float) -> void:
	var prof: Array = []
	for i in 11: prof.append(Vector2(maxf(sin(i * PI / 10.0), 0.0) * r if i % 10 != 0 else 0.0, -cos(i * PI / 10.0) * r))
	_turned(b, s, prof, 18, Transform3D(Basis.IDENTITY, at))

## points of a smooth curve through `p`, `n` per stretch
static func _smooth(p: Array, n: int) -> Array:
	var out: Array = []
	for i in p.size() - 1:
		for k in n: out.append((p[i] as Vector3).cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], float(k) / n))
	out.append(p[-1])
	return out

static func _tube(b: T.Build, s: int, pts: Array, r: float, seg: int) -> void: _wind(b, s, pts, r, seg, 0.0)
static func _rope(b: T.Build, s: int, pts: Array, r: float) -> void: _wind(b, s, pts, r, 9, 4.2 / (r * TAU))

## a tube along `pts`; with `lay` (radians of twist per metre) it is a three-strand rope
static func _wind(b: T.Build, s: int, pts: Array, r: float, seg: int, lay: float) -> void:
	if lay > 0.0:                                                                                # short even steps, so the strands stay round
		var even: Array = [pts[0]]; var step := r * 1.1; var left := step
		for i in pts.size() - 1:
			var p: Vector3 = pts[i]; var q: Vector3 = pts[i + 1]; var l := p.distance_to(q); var u := left
			while u <= l: even.append(p.lerp(q, u / l)); u += step
			left = u - l
		pts = even
	var base := b.v[s].size(); var n := pts.size(); var side := Vector3.ZERO; var run := 0.0
	for i in n:
		var d: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		if i == 0: side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			side = (side - d * side.dot(d)).normalized(); run += (pts[i] as Vector3).distance_to(pts[i - 1])
		var up := d.cross(side)
		for k in seg + 1:
			var a := k * TAU / seg; var rr := r; var lean := 0.0
			if lay > 0.0:
				var w := (a - run * lay) * 1.5
				rr = r * (0.76 + 0.24 * absf(cos(w))); lean = 0.55 * sin(w) * signf(cos(w))
			var o := side * cos(a) + up * sin(a); var o2 := side * -sin(a) + up * cos(a)
			b.vert(s, (pts[i] as Vector3) + o * rr, (o + o2 * lean).normalized())
	for i in n - 1:
		for k in seg:
			var c := base + i * (seg + 1) + k; var e := c + seg + 1
			b.tri(s, c, c + 1, e + 1); b.tri(s, c, e + 1, e)
	for e: int in [0, n - 1]:                                                                     # the cut ends
		var d: Vector3 = ((pts[1] as Vector3) - (pts[0] as Vector3)).normalized() * -1.0 if e == 0 else ((pts[n - 1] as Vector3) - (pts[n - 2] as Vector3)).normalized()
		var mid := b.vert(s, pts[e], d); var ring := base + e * (seg + 1)
		for k in seg: b.vert(s, b.v[s][ring + k], d)
		for k in seg: b.tri(s, mid, mid + 1 + k, mid + 1 + (k + 1) % seg)

## a flat bar from p to q
static func _flat(b: T.Build, s: int, p: Vector3, q: Vector3, w: float, t: float) -> void:
	var d := (q - p).normalized(); var z := (Vector3.BACK - d * d.z).normalized()
	b.box(s, (p + q) * 0.5, Vector3(p.distance_to(q), w, t), Basis(d, z.cross(d), z))

## a small tap wheel, facing `out`
static func _wheel(b: T.Build, s: int, at: Vector3, out: Vector3, r: float) -> void:
	var f := Transform3D(Basis(Quaternion(Vector3.UP, out)), at)
	var ring: Array = []
	for i in 21: ring.append(f * Vector3(cos(i * TAU / 20.0) * r, 0.02, sin(i * TAU / 20.0) * r))
	_tube(b, s, ring, 0.011, 8)
	for i in 2: b.box(s, f * Vector3(0, 0.02, 0), Vector3(r * 2.0, 0.012, 0.014), f.basis * Basis(Vector3.UP, i * PI / 2))
	b.bolt(s, f * Vector3(0, 0.022, 0), out, 0.018)

## a round disc sawn from `n` planks, facing along z
static func _boards_round(b: T.Build, s: int, at: Vector3, r: float, t: float, n: int) -> void:
	const STEPS := 6
	for i in n:
		var y0 := -r + 2.0 * r * i / n + 0.006; var y1 := -r + 2.0 * r * (i + 1) / n - 0.006
		var ys: Array = []
		for k in STEPS + 1:                                                                    # closer steps where the edge is steep
			ys.append(r * sin(lerpf(asin(clampf(y0 / r, -1, 1)), asin(clampf(y1 / r, -1, 1)), float(k) / STEPS)))
		for k in STEPS:
			var a: float = ys[k]; var c: float = ys[k + 1]
			var wa := sqrt(maxf(r * r - a * a, 0.0)); var wc := sqrt(maxf(r * r - c * c, 0.0))
			for z: float in [-1.0, 1.0]:
				var o := at + Vector3(0, 0, z * t * 0.5)
				b.quad(s, o + Vector3(-wa, a, 0), o + Vector3(wa, a, 0), o + Vector3(wc, c, 0), o + Vector3(-wc, c, 0), Vector3(0, 0, z))
			for x: float in [-1.0, 1.0]:
				var p := at + Vector3(x * wa, a, 0); var q := at + Vector3(x * wc, c, 0); var h := Vector3(0, 0, t * 0.5)
				b.quad(s, p - h, p + h, q + h, q - h, Vector3(x * (wa + wc), a + c, 0).normalized())
		for e: Array in [[ys[0], -1.0], [ys[STEPS], 1.0]]:
			var w := sqrt(maxf(r * r - e[0] * e[0], 0.0)); var h := Vector3(0, 0, t * 0.5); var o := at + Vector3(0, e[0], 0)
			b.quad(s, o + Vector3(-w, 0, 0) - h, o + Vector3(w, 0, 0) - h, o + Vector3(w, 0, 0) + h, o + Vector3(-w, 0, 0) + h, Vector3(0, e[1], 0))
