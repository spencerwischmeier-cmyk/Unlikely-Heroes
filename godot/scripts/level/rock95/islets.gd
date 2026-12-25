extends RefCounted
## rock95: the distant floating islets of below84 (positions come from below84.gd `_rocks`; `--no-rock95` = old look).
## PC/web only; the phone keeps below84's 5 plain rocks.
## Each islet is a craggy upside-down rock built from one of 3 shared variant meshes (flat-shaded, ledged strata rings,
## chunks pushed out of the profile, a recessed rock under a scalloped grassy lip that overhangs it) plus a few drifting
## pebbles, hanging vines, the odd waterfall streak, and on some: cottages, a little windmill (its sails spin in the vertex
## shader), a moored balloon. Everything is a MultiMesh with ONE shared ShaderMaterial (shaders/rock95_islet.gdshader);
## multimesh colour/custom data only, no instance uniforms, no lights, nothing collides. 10 draws in all.

const ISLET := preload("res://shaders/rock95_islet.gdshader")

# ---------------------------------------------------------------- tiny mesh kit (flat shaded, vertex colours)

class MeshKit95:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray()
	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, ref: Vector3) -> void:
		var nn := (b - a).cross(d - a)
		if nn.length() < 0.000001: return
		nn = nn.normalized()
		var out := ((a + b + d) / 3.0 - ref)
		# Godot front faces are clockwise: make the geometric normal (b-a)x(d-a) point INWARD, report outward
		if nn.dot(out) > 0.0:
			var t := b; b = d; d = t; nn = -nn
		var on := -nn
		v.append(a); v.append(b); v.append(d)
		n.append(on); n.append(on); n.append(on)
		c.append(col); c.append(col); c.append(col)
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, ref: Vector3) -> void:
		tri(a, b, d, col, ref); tri(a, d, e, col, ref)
	func box(ctr: Vector3, s: Vector3, col: Color) -> void:
		var h := s * 0.5
		var p := []
		for i in 8: p.append(ctr + Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
		for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
			quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], col, ctr)
	func seg(a: Vector3, b: Vector3, ra: float, rb: float, sides: int, col: Color, caps := true) -> void:
		var ax := (b - a).normalized()
		var u := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.UP).normalized(); var w := ax.cross(u)
		var mid := (a + b) * 0.5
		for i in sides:
			var a0 := TAU * float(i) / sides; var a1 := TAU * float(i + 1) / sides
			var d0 := u * cos(a0) + w * sin(a0); var d1 := u * cos(a1) + w * sin(a1)
			if rb > 0.001: quad(a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb, col, mid)
			else: tri(a + d0 * ra, a + d1 * ra, b, col, mid)
			if caps and ra > 0.001: tri(a, a + d0 * ra, a + d1 * ra, col * 0.8, mid)
			if caps and rb > 0.001: tri(b, b + d0 * rb, b + d1 * rb, col, mid)
	func mesh() -> ArrayMesh:
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

# cap height (in body-local units, top of the rock = 0) at u = radius / R
static func cap_y(u: float) -> float:
	return 0.05 - 0.04 * u * u

## One inverted craggy islet. `p` = taper exponent, `ledge` = strata step, `skew` = how far the tip is off the axis.
static func body_mesh(seed_: int, p: float, ledge: float, skew: float, chunk: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var K := MeshKit95.new()
	var N := 12
	var ts := [0.12, 0.26, 0.42, 0.58, 0.74, 0.88]
	var rings := []   # ring k: Array of N Vector3
	var cols := []
	for k in ts.size():
		var t: float = ts[k]
		var r := pow(1.0 - t, p) * 0.94
		if k % 2 == 1: r *= 1.0 + ledge          # strata ledge: every other ring steps out
		var ring := []
		for i in N:
			var a := TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / N
			var rr := r * (1.0 + rng.randf_range(-0.1, 0.1))
			ring.append(Vector3(cos(a) * rr + skew * t * t, -t + rng.randf_range(-0.025, 0.025), sin(a) * rr))
		rings.append(ring)
	# a few chunks / facets: push a vertex pair out and down
	for j in 4:
		var k := rng.randi_range(1, ts.size() - 2); var i := rng.randi_range(0, N - 1)
		for d in [0, 1]:
			var q: Vector3 = rings[k][(i + d) % N]
			rings[k][(i + d) % N] = Vector3(q.x * (1.0 + chunk), q.y - 0.03, q.z * (1.0 + chunk))
	var tip := Vector3(skew, -1.0, 0.0)
	var rock := Color(0.58, 0.53, 0.52)
	var dark := Color(0.40, 0.38, 0.42)
	var mid := Vector3(0, -0.5, 0)
	# lip: rim ring (grass) at y .02 r 1, drip ring below it; per sector some drips hang lower
	var lip_top := []; var lip_bot := []
	for i in N:
		var a := TAU * float(i) / N
		var wob := 1.0 + rng.randf_range(-0.05, 0.05)
		lip_top.append(Vector3(cos(a) * wob, 0.02, sin(a) * wob))
		var drop := -0.05 - (rng.randf_range(0.03, 0.09) if rng.randf() < 0.4 else 0.0)
		lip_bot.append(Vector3(cos(a) * 1.04 * wob, drop, sin(a) * 1.04 * wob))
	var grass := Color(0.43, 0.65, 0.37)
	var grass_d := Color(0.30, 0.5, 0.30)
	for i in N:
		var j := (i + 1) % N
		K.quad(lip_top[i], lip_top[j], lip_bot[j], lip_bot[i], grass, Vector3(0, -0.03, 0))
		# underside of the overhang meets the recessed rock ring 0
		K.quad(lip_bot[i], lip_bot[j], rings[0][j], rings[0][i], grass_d, Vector3(0, 5, 0))
		# cap
		var c0: Vector3 = lip_top[i]; var c1: Vector3 = lip_top[j]
		var i0 := Vector3(c0.x * 0.58, cap_y(0.58), c0.z * 0.58); var i1 := Vector3(c1.x * 0.58, cap_y(0.58), c1.z * 0.58)
		K.quad(c0, c1, i1, i0, grass.lerp(Color(0.6, 0.72, 0.4), 0.15), Vector3(0, -9, 0))
		K.tri(i0, i1, Vector3(0, 0.05, 0), grass.lerp(Color(0.6, 0.74, 0.42), 0.35), Vector3(0, -9, 0))
	# the rock itself
	for k in ts.size() - 1:
		for i in N:
			var j := (i + 1) % N
			var shade := rock.lerp(dark, float(k) / ts.size()) * rng.randf_range(0.88, 1.08)
			K.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], shade, mid)
	var last: Array = rings[ts.size() - 1]
	for i in N:
		K.tri(last[i], last[(i + 1) % N], tip, dark * rng.randf_range(0.9, 1.05), mid)
	return K.mesh()

static func cottage_mesh() -> ArrayMesh:
	var K := MeshKit95.new()
	K.box(Vector3(0, 0.33, 0), Vector3(1.0, 0.66, 1.3), Color(0.96, 0.9, 0.78))
	var rf := Color(0.82, 0.4, 0.32)
	var a := Vector3(-0.66, 0.62, -0.82); var b := Vector3(0.66, 0.62, -0.82); var t0 := Vector3(0, 1.12, -0.82)
	var a2 := Vector3(-0.66, 0.62, 0.82); var b2 := Vector3(0.66, 0.62, 0.82); var t1 := Vector3(0, 1.12, 0.82)
	var rc := Vector3(0, 0.8, 0)
	K.quad(a, t0, t1, a2, rf, rc); K.quad(b, t0, t1, b2, rf * 0.9, rc)
	K.tri(a, b, t0, rf * 0.8, rc); K.tri(a2, b2, t1, rf * 0.8, rc)
	K.box(Vector3(0.25, 1.1, -0.3), Vector3(0.18, 0.5, 0.18), Color(0.62, 0.5, 0.45))
	K.box(Vector3(0, 0.22, 0.655), Vector3(0.24, 0.44, 0.04), Color(0.4, 0.28, 0.2))
	K.box(Vector3(-0.3, 0.4, 0.655), Vector3(0.2, 0.2, 0.04), Color(0.5, 0.75, 0.9))
	return K.mesh()

static func windmill_mesh() -> ArrayMesh:
	var K := MeshKit95.new()
	K.seg(Vector3(0, 0, 0), Vector3(0, 1.0, 0), 0.4, 0.24, 8, Color(0.94, 0.9, 0.82))
	K.seg(Vector3(0, 0.98, 0), Vector3(0, 1.4, 0), 0.32, 0.0, 8, Color(0.62, 0.36, 0.3))
	K.box(Vector3(0, 0.15, 0.4), Vector3(0.2, 0.3, 0.04), Color(0.4, 0.28, 0.2))
	K.seg(Vector3(0, 1.0, 0.18), Vector3(0, 1.0, 0.45), 0.07, 0.07, 6, Color(0.5, 0.4, 0.34))
	var sail := Color(0.98, 0.95, 0.88, 0.5)   # alpha < .75 = spins about the hub
	var hz := 0.47
	K.box(Vector3(0, 1.0, hz), Vector3(2.0, 0.1, 0.03), Color(0.55, 0.42, 0.34, 0.5))
	K.box(Vector3(0, 1.0, hz), Vector3(0.1, 2.0, 0.03), Color(0.55, 0.42, 0.34, 0.5))
	for s in [Vector3(0.62, 1.0, hz), Vector3(-0.62, 1.0, hz)]:
		K.box(s + Vector3(0, 0.15, 0.02), Vector3(0.62, 0.22, 0.02), sail)
	for s in [Vector3(0, 1.62, hz), Vector3(0, 0.38, hz)]:
		K.box(s + Vector3(0.15, 0, 0.02), Vector3(0.22, 0.62, 0.02), sail)
	return K.mesh()

static func tree_mesh() -> ArrayMesh:
	var K := MeshKit95.new()
	K.seg(Vector3(0, 0, 0), Vector3(0, 0.45, 0), 0.1, 0.07, 5, Color(0.5, 0.38, 0.28), false)
	K.seg(Vector3(0, 0.3, 0), Vector3(0, 0.95, 0), 0.46, 0.2, 7, Color(0.32, 0.55, 0.34))
	K.seg(Vector3(0, 0.8, 0), Vector3(0, 1.5, 0), 0.34, 0.0, 7, Color(0.42, 0.65, 0.36))
	return K.mesh()

static func balloon_mesh() -> ArrayMesh:
	var K := MeshKit95.new()
	K.seg(Vector3(0, 0, 0), Vector3(0, 0.55, 0), 0.07, 0.07, 5, Color(0.5, 0.38, 0.28))
	K.box(Vector3(0.9, 1.6, 0), Vector3(0.34, 0.26, 0.34), Color(0.6, 0.45, 0.3))
	var cr := Vector3(0.9, 3.3, 0)
	var lon := 8; var lat := 5
	for i in lon:
		var col := Color(0.88, 0.32, 0.3) if i % 2 == 0 else Color(0.97, 0.88, 0.62)
		for j in lat:
			var t0 := PI * float(j) / lat; var t1 := PI * float(j + 1) / lat
			var a0 := TAU * float(i) / lon; var a1 := TAU * float(i + 1) / lon
			var P := func(t: float, a: float) -> Vector3: return cr + Vector3(sin(t) * cos(a) * 0.95, cos(t) * 1.15, sin(t) * sin(a) * 0.95)
			K.quad(P.call(t0, a0), P.call(t0, a1), P.call(t1, a1), P.call(t1, a0), col, cr)
	K.seg(Vector3(0, 0.5, 0), Vector3(0.9, 1.75, 0), 0.025, 0.025, 4, Color(0.8, 0.75, 0.6), false)
	K.seg(Vector3(0.9, 1.72, 0), Vector3(0.9, 2.2, 0), 0.03, 0.03, 4, Color(0.8, 0.75, 0.6), false)
	return K.mesh()

static func tapered_mesh(sides: int, col: Color) -> ArrayMesh:   # (0,0,0) down to (0,-1,0), wide at the top
	var K := MeshKit95.new()
	K.seg(Vector3(0, 0, 0), Vector3(0, -1, 0), 0.5, 0.2, sides, col, false)
	return K.mesh()

# ---------------------------------------------------------------- build

static func _mm(parent: Node3D, mesh: Mesh, mat: Material, items: Array, nm: String) -> void:
	if items.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = mesh; mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0]); mm.set_instance_color(i, items[i][1]); mm.set_instance_custom_data(i, items[i][2])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.name = nm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 40.0
	parent.add_child(mi)

## islets: Array of [centre Vector3 (top of the grass), R]
static func build(parent: Node3D, islets: Array) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 9595
	var mat := ShaderMaterial.new(); mat.shader = ISLET
	var f100 := not OS.get_cmdline_user_args().has("--no-fog100")   # fog100: brighter, wider waterfall ribbons
	mat.set_shader_parameter("fall_boost", 1.0 if f100 else 0.0)
	var variants := [
		[body_mesh(951, 0.85, 0.10, 0.05, 0.16), 1.15],
		[body_mesh(952, 1.35, 0.07, -0.12, 0.2), 1.9],
		[body_mesh(953, 0.65, 0.13, 0.2, 0.12), 1.35],
	]
	var bodies := [[], [], []]
	var pebbles := []; var houses := []; var mills := []; var trees := []; var balloons := []; var falls := []; var vines := []
	var tints := [Color(1.0, 0.96, 1.0), Color(1.04, 0.96, 0.94), Color(0.92, 0.96, 1.04)]
	for k in islets.size():
		var c: Vector3 = islets[k][0]; var R: float = islets[k][1]
		var vi := k % 3 if k < 3 else rng.randi_range(0, 2)
		var hh: float = R * (variants[vi][1] as float) * rng.randf_range(0.85, 1.15)
		var yaw := rng.randf() * TAU
		if OS.get_cmdline_user_args().has("--below84-dump"): print("[r95islet] ", k, " ", c, " R=", R, " hh=", hh, " v=", vi)
		var id := float(k) / 17.0 + 0.05
		var cust := Color(id, 1.0, 0, 0); var plain := Color(id, 0.0, 0, 0)
		bodies[vi].append([Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(R, hh, R)), c), tints[k % 3] * rng.randf_range(0.92, 1.08), cust])
		var cap := func(u: float) -> float: return c.y + hh * cap_y(u) - 0.12
		var ang := rng.randf() * TAU
		var step := 2.4
		# trees (more where there are no cottages)
		var has_house := k % 2 == 0 or k % 5 == 3
		for j in (rng.randi_range(2, 3) if has_house else rng.randi_range(3, 5)):
			ang += step; var u := rng.randf_range(0.25, 0.8)
			var th := rng.randf_range(2.2, 4.0) * (R / 8.0 + 0.5)
			trees.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(th * 0.55, th, th * 0.55)), Vector3(c.x + cos(ang) * u * R, cap.call(u), c.z + sin(ang) * u * R)), Color(0.85, 0.9, 0.85).lerp(Color(1.1, 1.05, 0.9), rng.randf()), plain])
		if has_house:
			for j in rng.randi_range(1, 2):
				ang += step; var u := rng.randf_range(0.3, 0.55)
				var w := rng.randf_range(2.0, 2.8) * (R / 8.0 + 0.6)
				var tc: Color = [Color(1, 1, 1), Color(0.85, 0.95, 1.05), Color(1.05, 0.88, 0.85)][rng.randi() % 3]
				houses.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, w, w)), Vector3(c.x + cos(ang) * u * R, cap.call(u), c.z + sin(ang) * u * R)), tc, plain])
		if k in [2, 9, 14]:
			ang += step; var u := 0.5
			var w := 4.2 + R * 0.25
			mills.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, w, w)), Vector3(c.x + cos(ang) * u * R, cap.call(u), c.z + sin(ang) * u * R)), Color.WHITE, Color(id, 0.0, 0, 0)])
		if k in [4, 7, 12, 16]:
			ang += step; var u := 0.62
			var w := 2.4 + R * 0.12
			balloons.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, w, w)), Vector3(c.x + cos(ang) * u * R, cap.call(u), c.z + sin(ang) * u * R)), Color.WHITE, plain])
		# waterfall streak down the cliff on some
		if k % 3 == 1:
			var a := rng.randf() * TAU
			var rad := Vector3(cos(a), 0, sin(a)); var tan := Vector3(-sin(a), 0, cos(a))
			var p0 := Vector3(c.x, c.y + hh * 0.0, c.z) + rad * R * 1.07
			var p1 := Vector3(c.x, c.y - hh * 0.62, c.z) + rad * R * 0.8
			var wd := maxf(0.9, R * 0.12) * (1.4 if f100 else 1.0)
			falls.append([Transform3D(Basis(tan * wd, p0 - p1, rad * wd * 0.6), p0 + rad * 0.05 - Vector3(0, 0.15, 0)), Color.WHITE, Color(id, 2.0, 0, 0)])
		# vines hang from the lip
		for j in rng.randi_range(3, 6):
			var a := rng.randf() * TAU
			var len := rng.randf_range(0.12, 0.3) * hh
			var rad := Vector3(cos(a), 0, sin(a))
			vines.append([Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.5, len, 0.5)), c + rad * R * 1.0 + Vector3(0, hh * -0.04, 0)), Color(0.55, 0.85, 0.5).lerp(Color(0.8, 1.0, 0.5), rng.randf()), plain])
		# pebbles drifting near it
		for j in rng.randi_range(1, 3):
			var a := rng.randf() * TAU; var d := R * rng.randf_range(1.15, 1.7)
			var pr := R * rng.randf_range(0.1, 0.22)
			var pid := fmod(id + 0.31 * (j + 1), 1.0)
			pebbles.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(pr, pr * 1.6, pr)), c + Vector3(cos(a) * d, rng.randf_range(-hh * 0.7, -hh * 0.1), sin(a) * d)), tints[(k + j) % 3] * 0.95, Color(pid, 1.0, 0, 0)])
	for i in 3: _mm(parent, variants[i][0], mat, bodies[i], "Islet%d" % i)
	_mm(parent, variants[2][0], mat, pebbles, "IsletPebbles")
	_mm(parent, cottage_mesh(), mat, houses, "IsletCottages")
	_mm(parent, windmill_mesh(), mat, mills, "IsletMills")
	_mm(parent, tree_mesh(), mat, trees, "IsletTrees")
	_mm(parent, balloon_mesh(), mat, balloons, "IsletBalloons")
	_mm(parent, preload("res://scripts/level/g1117/g1117.gd").turn(tapered_mesh(4, Color.WHITE), "falls", true), mat, falls, "IsletFalls")
	_mm(parent, tapered_mesh(4, Color(0.4, 0.62, 0.34)), mat, vines, "IsletVines")
