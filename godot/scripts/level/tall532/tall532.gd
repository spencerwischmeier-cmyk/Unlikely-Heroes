extends RefCounted
## tall532: the kit's tall landmarks up close (PC tier only; `--no-tall532` = as before).
##  - gantry: its beam and legs were plain yellow boxes; the beam gets flanges, end plates and rivet rows, the legs bolted
##    head, foot and splice plates.
##  - water tower: a smooth blank drum and cone; three riveted plate courses with staggered joints, a standing-seam roof
##    with a drip edge, bolted feet.
##  - wind turbine: plank blades and an eight-sided foot; shaped, twisted blades with an orange tip, a round bolted foot,
##    bolts on the tower's two joints, a handle on the door.
## Same materials, colours, outer size, spin and colliders. Each mesh is baked once, on the first one placed.
const Device := preload("res://scripts/device.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-tall532")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

## called by Kit.place with the model it just made
static func dress(prop: String, model: Node) -> void:
	if not prop in ["gantry", "water_tower", "wind_turbine"] or not on(): return
	for part: String in (["rotor", "wind_turbine_body"] if prop == "wind_turbine" else [prop + "_body"]):
		var mi := model.find_child(part, true, false) as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		if not _made.has(part):
			_made[part] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("tall532 " + part, func() -> Mesh:     # load614: kept on disk
				var b := Build.new(mi.mesh)
				match part:
					"gantry_body": _gantry(b)
					"water_tower_body": _tower(b)
					"rotor": _rotor(b)
					"wind_turbine_body": _mill(b)
				return b.done(), preload("res://scripts/level/load614/load614_mesh.gd").mats(mi.mesh))
		mi.mesh = _made[part]
		mi.set_meta(&"tall532", true)      # cam254 still takes the finer tower for a prop the camera may see past

static func _gantry(b: Build) -> void:
	var dark := 0; var yellow := 1
	for y: float in [5.42, 6.065]: b.box(yellow, Vector3(0, y, 0), Vector3(8.04, 0.04, 1.4))
	for sx: float in [-1.0, 1.0]:
		b.box(dark, Vector3(sx * 4.01, 5.74, 0), Vector3(0.04, 0.5, 1.1))
		for z: float in [-0.42, -0.14, 0.14, 0.42]:
			for y: float in [5.58, 5.9]: b.bolt(dark, Vector3(sx * 4.03, y, z), Vector3(sx, 0, 0), 0.03)
		for sz: float in [-1.0, 1.0]:
			b.box(yellow, Vector3(sx * 3.75, 5.74, sz * 0.67), Vector3(0.06, 0.62, 0.05))
			var leg := Vector3(sx * 3.6, 0, sz * 0.5)
			for y: float in [0.23, 5.37]:
				b.box(dark, leg + Vector3(0, y, 0), Vector3(0.42, 0.05, 0.42))
				for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
					b.bolt(dark, leg + Vector3(c.x * 0.17, y + (0.025 if y < 1.0 else -0.025), c.y * 0.17), Vector3.UP if y < 1.0 else Vector3.DOWN, 0.026)
			for y: float in [1.9, 3.9]:
				b.box(yellow, leg + Vector3(0, y, 0), Vector3(0.3, 0.34, 0.3))
				for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
					for q: Vector2 in [Vector2(-0.08, -0.11), Vector2(0.08, -0.11), Vector2(-0.08, 0.11), Vector2(0.08, 0.11)]:
						b.bolt(dark, leg + Vector3(0, y + q.y, 0) + n * 0.15 + n.cross(Vector3.UP) * q.x, n, 0.022)
	for sz: float in [-1.0, 1.0]:
		for i in 29:
			for y: float in [5.53, 5.97]: b.bolt(dark, Vector3(-3.5 + i * 0.25, y, sz * 0.65), Vector3(0, 0, sz), 0.02)

static func _tower(b: Build) -> void:
	var dark := 0; var tank := 3; var roof := 4
	b.clear(tank); b.clear(roof)
	var ys := [3.4, 4.1, 4.8, 5.46]
	for i in 3:
		var r := 1.2 if i != 1 else 1.185
		b.lathe(tank, [Vector2(r, ys[i]), Vector2(r, ys[i + 1])], 64)
		for k in 8:                                         # the plates' upright joints, staggered course by course
			var a := (k + 0.5 * (i % 2)) * TAU / 8.0 + 0.2
			var n := Vector3(sin(a), 0, cos(a))
			if n.z > 0.0 and absf(n.x) < 0.42 and i > 0: continue      # not through the painted roundel
			b.box(tank, n * r + Vector3(0, (ys[i] + ys[i + 1]) * 0.5, 0), Vector3(0.09, ys[i + 1] - ys[i] - 0.02, 0.022), Basis(Vector3.UP, a))
			for j in 5:
				for s: float in [-1.0, 1.0]:
					b.bolt(tank, n * (r + 0.01) + n.cross(Vector3.UP) * 0.028 * s + Vector3(0, lerpf(ys[i], ys[i + 1], (j + 0.5) / 5.0), 0), n, 0.011)
	for y: float in [4.1, 4.8]:
		b.lathe(tank, [Vector2(1.18, y - 0.045), Vector2(1.21, y - 0.045), Vector2(1.21, y + 0.045), Vector2(1.18, y + 0.045)], 64)
		for k in 56:
			var a := k * TAU / 56.0
			var n := Vector3(sin(a), 0, cos(a))
			if n.z > 0.0 and absf(n.x) < 0.4: continue
			b.bolt(tank, n * 1.21 + Vector3(0, y, 0), n, 0.013)
	b.lathe(roof, [Vector2(1.19, 5.44), Vector2(1.344, 5.41), Vector2(1.352, 5.41), Vector2(1.352, 5.465), Vector2(1.3, 5.485), Vector2(0.06, 6.25)], 64)
	var up := Vector2(1.24, 0.765).normalized()             # along the slope, foot to top
	for k in 18:
		var a := (k + 0.5) * TAU / 18.0
		var out := Vector3(sin(a), 0, cos(a))
		var along := -out * up.x + Vector3.UP * up.y
		var nrm := out * up.y + Vector3.UP * up.x
		var mid := out * 0.72 + Vector3(0, 5.485 + (1.3 - 0.72) * 0.765 / 1.24, 0)
		b.box(roof, mid, Vector3(0.028, 0.05, 1.36), Basis(nrm.cross(along), nrm, along))
	for sx: float in [-1.2, 1.2]:
		for sz: float in [-1.2, 1.2]:
			for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				b.bolt(dark, Vector3(sx + c.x * 0.13, 0.14, sz + c.y * 0.13), Vector3.UP, 0.022)

static func _rotor(b: Build) -> void:
	var brass := 0; var sail := 1; var tip := 2
	b.keep(brass, func(p: Vector3) -> bool: return Vector2(p.x, p.y).length() < 0.4)      # the bare spars go, the hub stays
	b.clear(sail); b.clear(tip)
	for i in 3:
		var turn := Basis(Vector3.BACK, i * TAU / 3.0)
		b.lathe(brass, [Vector2(0.075, 0.18), Vector2(0.075, 0.33), Vector2(0.055, 0.35), Vector2(0.0, 0.35)], 20, Transform3D(turn, Vector3.ZERO))
		b.blade(sail, turn, 0.3, 1.24, 14, false)
		b.blade(tip, turn, 1.24, 1.5, 5, true)

static func _mill(b: Build) -> void:
	var dark := 0; var brass := 1; var white := 2; var teal := 3
	b.keep(dark, func(p: Vector3) -> bool: return p.y > 0.4)
	b.clear(brass)
	b.lathe(dark, [Vector2(0.88, 0.0), Vector2(0.88, 0.29), Vector2(0.84, 0.34), Vector2(0.8, 0.35), Vector2(0.5, 0.35)], 56)
	b.lathe(brass, [Vector2(0.67, 0.35), Vector2(0.67, 0.5), Vector2(0.62, 0.55), Vector2(0.38, 0.55)], 56)
	for k in 16:
		var n := Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0))
		b.bolt(brass, n * 0.755 + Vector3(0, 0.35, 0), Vector3.UP, 0.034)
	for j: Vector2 in [Vector2(2.0, 0.378), Vector2(4.6, 0.302)]:
		for k in 20:
			var n := Vector3(sin((k + 0.5) * TAU / 20.0), 0, cos((k + 0.5) * TAU / 20.0))
			b.bolt(teal, n * (j.y - 0.002) + Vector3(0, j.x, 0), n, 0.018)
	b.lathe(white, [Vector2(0.33, 3.265), Vector2(0.346, 3.275), Vector2(0.346, 3.325), Vector2(0.33, 3.335)], 48)      # the weld between the two joints
	for y: float in [0.8, 1.2]: b.box(brass, Vector3(-0.165, y, 0.435), Vector3(0.05, 0.09, 0.03))
	b.box(brass, Vector3(0.12, 1.0, 0.45), Vector3(0.025, 0.16, 0.03))


## Adds plain shapes to a copy of a mesh, surface by surface (the kit's materials map by position, so no UVs are needed).
class Build:
	var v: Array[PackedVector3Array] = []
	var n: Array[PackedVector3Array] = []
	var x: Array[PackedInt32Array] = []
	var mats: Array[Material] = []
	var raw := {}                # surfaces with UVs or colours of their own (front503's window rooms): handed on untouched

	func _init(old: Mesh) -> void:
		for s in old.get_surface_count():
			var a := old.surface_get_arrays(s)
			if a[Mesh.ARRAY_TEX_UV] != null or a[Mesh.ARRAY_COLOR] != null: raw[s] = a
			v.append((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate())      # not the one in `raw`: corners added here would grow that one too
			n.append(a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array())
			x.append(a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v[s].size())))
			mats.append(old.surface_get_material(s))

	## a new empty surface; its number is the surfaces' count before
	func add(m: Material) -> void:
		v.append(PackedVector3Array()); n.append(PackedVector3Array()); x.append(PackedInt32Array()); mats.append(m)

	func clear(s: int) -> void:
		v[s] = PackedVector3Array(); n[s] = PackedVector3Array(); x[s] = PackedInt32Array()

	## drop the triangles with a corner that fails the test
	func keep(s: int, test: Callable) -> void:
		var out := PackedInt32Array(); var vs := v[s]; var xs := x[s]
		for t in range(0, xs.size(), 3):
			if test.call(vs[xs[t]]) and test.call(vs[xs[t + 1]]) and test.call(vs[xs[t + 2]]):
				out.append(xs[t]); out.append(xs[t + 1]); out.append(xs[t + 2])
		x[s] = out

	## a triangle, turned so that its front is the side its normals point to
	func tri(s: int, i: int, j: int, k: int) -> void:
		var g := (v[s][k] - v[s][i]).cross(v[s][j] - v[s][i])
		var front := g.dot(n[s][i] + n[s][j] + n[s][k]) >= 0.0
		x[s].append(i); x[s].append(j if front else k); x[s].append(k if front else j)

	func vert(s: int, p: Vector3, nr: Vector3) -> int:
		v[s].append(p); n[s].append(nr)
		return v[s].size() - 1

	func quad(s: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nr: Vector3) -> void:
		var i := vert(s, a, nr)
		vert(s, b, nr); vert(s, c, nr); vert(s, d, nr)
		tri(s, i, i + 1, i + 2); tri(s, i, i + 2, i + 3)

	func box(s: int, at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
		for ax in 3:
			var u := Vector3.ZERO; u[(ax + 1) % 3] = size[(ax + 1) % 3] * 0.5
			var w := Vector3.ZERO; w[(ax + 2) % 3] = size[(ax + 2) % 3] * 0.5
			for sg: float in [-1.0, 1.0]:
				var f := Vector3.ZERO; f[ax] = sg
				var o := f * size[ax] * 0.5
				quad(s, at + turn * (o - u - w), at + turn * (o + u - w), at + turn * (o + u + w), at + turn * (o - u + w), turn * f)

	## a hex bolt head standing out along `out`
	func bolt(s: int, at: Vector3, out: Vector3, r: float) -> void:
		var a := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := out.cross(a)
		var top := vert(s, at + out * r * 0.8, out)
		for i in 6:
			var d := a * cos(i * TAU / 6.0) + b * sin(i * TAU / 6.0)
			vert(s, at + d * r, (d + out * 0.15).normalized()); vert(s, at + d * r * 0.92 + out * r * 0.7, (d + out).normalized())
		for i in 6:
			var p := top + 1 + i * 2; var q := top + 1 + ((i + 1) % 6) * 2
			tri(s, p, q, q + 1); tri(s, p, q + 1, p + 1); tri(s, top, p + 1, q + 1)

	## a turned shape: `prof` is (radius, height) from one end to the other, sharp at each step, round about y
	func lathe(s: int, prof: Array, seg: int, xf := Transform3D.IDENTITY) -> void:
		for i in prof.size() - 1:
			var p: Vector2 = prof[i]; var q: Vector2 = prof[i + 1]
			var d := (q - p).normalized()
			var base := v[s].size()
			for k in seg + 1:
				var o := Vector3(sin(k * TAU / seg), 0, cos(k * TAU / seg))
				var nr := xf.basis * (o * d.y - Vector3.UP * d.x)
				vert(s, xf * (o * p.x + Vector3.UP * p.y), nr); vert(s, xf * (o * q.x + Vector3.UP * q.y), nr)
			for k in seg:
				var c := base + k * 2
				if p.x > 0.0: tri(s, c, c + 2, c + 3 if q.x > 0.0 else c + 1)
				if q.x > 0.0: tri(s, c, c + 3, c + 1)

	## a wire ring lying flat, `r` across and `t` thick (radii)
	func hoop(s: int, at: Vector3, r: float, t: float, seg: int) -> void:
		var base := v[s].size()
		for k in seg + 1:
			var o := Vector3(sin(k * TAU / seg), 0, cos(k * TAU / seg))
			for q in 6:
				var nr := o * cos(q * TAU / 6.0) + Vector3.UP * sin(q * TAU / 6.0)
				vert(s, at + o * r + nr * t, nr)
		for k in seg:
			for q in 6:
				var a := base + k * 6 + q; var c := base + k * 6 + (q + 1) % 6
				tri(s, a, a + 6, c + 6); tri(s, a, c + 6, c)

	## part of a turbine blade, from radius r0 to r1 along local y: an aerofoil that narrows and untwists towards the tip
	func blade(s: int, turn: Basis, r0: float, r1: float, steps: int, cap: bool) -> void:
		const N := 20
		var base := v[s].size()
		for i in steps + 1:
			var r := lerpf(r0, r1, float(i) / steps)
			var t := (r - 0.3) / 1.2
			var chord := lerpf(0.13, 0.42, smoothstep(0.0, 0.2, t)) * lerpf(1.0, 0.45, smoothstep(0.15, 1.0, t))
			if cap: chord *= sqrt(maxf(1.0 - pow((r - r0) / (r1 - r0), 6.0), 0.02))
			var thick := chord * lerpf(0.22, 0.1, smoothstep(0.0, 0.5, t))
			if t < 0.2: thick = maxf(thick, lerpf(0.1, 0.07, t / 0.2))
			var tw := Basis(Vector3.UP, deg_to_rad(lerpf(38.0, 8.0, t)))
			for k in N:
				var a := k * TAU / N
				var cx := cos(a)                                  # 1 = rounded leading edge, -1 = thin trailing edge
				var taper := 0.25 + 0.75 * smoothstep(-1.0, 0.45, cx)
				var p := tw * Vector3(cx * chord * 0.5, 0, sin(a) * thick * 0.5 * taper)
				var nr := tw * Vector3(cx * thick * (1.0 if cx > 0.0 else 0.4), 0, sin(a) * chord).normalized()
				vert(s, turn * (p + Vector3.UP * r), turn * nr)
		for i in steps:
			for k in N:
				var a := base + i * N + k; var b := base + i * N + (k + 1) % N
				tri(s, a, b, b + N); tri(s, a, b + N, a + N)
		if cap:
			var top := vert(s, turn * (Vector3.UP * (r1 + 0.004)), turn * Vector3.UP)
			for k in N: tri(s, top, base + steps * N + k, base + steps * N + (k + 1) % N)

	func done() -> Mesh:
		var im := ImporterMesh.new()
		for s in v.size():
			var a := []; a.resize(Mesh.ARRAY_MAX)
			if raw.has(s) and v[s].size() == (raw[s][Mesh.ARRAY_VERTEX] as PackedVector3Array).size(): a = raw[s]; a[Mesh.ARRAY_INDEX] = x[s]
			else: a[Mesh.ARRAY_VERTEX] = v[s]; a[Mesh.ARRAY_NORMAL] = n[s]; a[Mesh.ARRAY_INDEX] = x[s]
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mats[s])
		im.generate_lods(60.0, 0.0, [])
		return im.get_mesh()
