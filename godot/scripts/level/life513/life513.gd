extends RefCounted
## life513 (`--no-life513` = off, PC only): the small things in the street-life scenes, seen up close (life43 / life70: bun cart,
## awning, ladder, broom, fishing rod, bucket, plank, hoist, forklift, flagpoles, the pet).
## life_props.gd describes each as a list of boxes, 8-sided cylinders and 10-sided balls. This builds the same list finer: boxes with
## bevelled edges, round cylinders and balls, a dark line of shade towards the bottom of each part, and real shapes for the pieces
## that read wrong (cart and forklift wheels, buns, broom bristles, the pet's face and paws).
## The plaza's barrel organ (plaza_polish) and the garden's wheelbarrow (garden_kit) take their wheels from here too. Same places, sizes and colours, still one
## mesh with vertex colours on life_props' one material, so there are no extra draws.
const Device := preload("res://scripts/device.gd")
const O638 := preload("res://scripts/level/o638/o638.gd")
const G743 := preload("res://scripts/level/g743/g743.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-life513")
static var _meshes := {}
static var _own: StandardMaterial3D
static var _lin := false        # this mesh is drawn with life_props' own material

static func on() -> bool:
	return ON and not Device.lite()

static var _v: PackedVector3Array
static var _n: PackedVector3Array
static var _c: PackedColorArray

static func mesh(key: String, parts: Array) -> ArrayMesh:
	if _meshes.has(key): return _meshes[key]
	if O638.listing: O638.noted[key] = parts; return null      # o638: made ahead, a part a frame
	open(key)
	for k in parts.size(): part(key, k, parts[k])
	return close(key)

## (mesh() in three steps, so o638 can spread one over several frames)
static func open(key: String) -> void:
	_v = PackedVector3Array(); _n = PackedVector3Array(); _c = PackedColorArray()
	_lin = not (key.begins_with("wheel_") or key.begins_with("pipe_"))

static func part(key: String, k: int, p: Array) -> void:
	if key == "ladder" and G743.ON: return      # g743: a whole new ladder, built in close()
	var sz: Vector3 = p[1]; var xf: Transform3D = p[2]; var col: Color = p[3]
	match p[0]:
		"box":
			if key == "broom" and k == 1: _bristles(sz, xf, col)
			else: _box(sz, xf, col)
		"wheel": _wheel(sz.x, sz.y, xf, col, false)
		"pipe":
			_cyl(sz.x, sz.y, xf * Transform3D(Basis.IDENTITY, Vector3(0, sz.y * 0.5, 0)), col)
			_box(Vector3(sz.x * 1.1, sz.x * 0.7, sz.x * 0.3), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.07, sz.x * 0.92)), Color(0.1, 0.08, 0.06))
			_cyl(sz.x * 1.14, 0.012, xf * Transform3D(Basis.IDENTITY, Vector3(0, sz.y - 0.006, 0)), col.lightened(0.2))
		"cyl":
			if sz.x > 0.22 and sz.y < sz.x: _wheel(sz.x, sz.y, xf, col, key == "forklift70")
			elif key == "bucket": _bucket(sz.x, sz.y, xf, col)
			elif key == "pet": _ball(Vector3(sz.x * 1.25, sz.y * 0.85, sz.x * 1.5), xf, col)
			else: _cyl(sz.x, sz.y, xf, col)
		_:
			if key == "cart": _bun(sz.x, xf, col)
			elif key == "pet": _pet_ball(k, sz.x, xf, col)
			else: _ball(Vector3.ONE * sz.x, xf, col)

static func close(key: String) -> ArrayMesh:
	if key == "ladder":
		if G743.ON: G743.ladder(_box, _cyl)
		else: _ladder_extra()
	if key == "cart": _cart_extra()
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v; a[Mesh.ARRAY_NORMAL] = _n; a[Mesh.ARRAY_COLOR] = _c
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_v = PackedVector3Array(); _n = PackedVector3Array(); _c = PackedColorArray()
	_meshes[key] = m
	return m

## a spoked wheel on its own (about local y, like a CylinderMesh), for carts built elsewhere: the plaza's barrel organ, the garden barrow
static func wheel(r: float, w: float) -> ArrayMesh:
	return mesh("wheel_%.2f_%.2f" % [r, w], [["wheel", Vector3(r, w, 0), Transform3D.IDENTITY, Color.WHITE]])

## the barrel organ's front pipes: round, with a mouth cut near the foot. `h` high, standing on y = 0
static func organ_pipe(r: float, h: float) -> ArrayMesh:
	return mesh("pipe_%.3f_%.2f" % [r, h], [["pipe", Vector3(r, h, 0), Transform3D.IDENTITY, Color(0.86, 0.66, 0.28)]])

static func dress(mi: MeshInstance3D, m: ArrayMesh) -> void:
	# these stand among textured props, so their colours must come out as written on Forward+ too (life_props' own material reads them as linear light, paler)
	if _own == null: _own = load("res://scripts/level/life/life_props.gd").mat().duplicate(); _own.vertex_color_is_srgb = true
	mi.mesh = m; mi.material_override = _own

static func _tri(xf: Transform3D, p: Array, n: Array, c: Array) -> void:
	for i in 3:
		_v.append(xf * (p[i] as Vector3)); _n.append((xf.basis * (n[i] as Vector3)).normalized()); _c.append(c[i])

static func _quad(xf: Transform3D, p: Array, n: Array, c: Array) -> void:      # corners clockwise seen from outside
	_tri(xf, [p[0], p[1], p[2]], [n[0], n[1], n[2]], [c[0], c[1], c[2]])
	_tri(xf, [p[0], p[2], p[3]], [n[0], n[2], n[3]], [c[0], c[2], c[3]])

## a turned shape: `prof` = [radius, height, normal's radius part, normal's height part, colour] from bottom to top, about local +y
static func _lathe(prof: Array, xf: Transform3D, seg: int) -> void:
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		for k in prof.size() - 1:
			var p: Array = prof[k]; var q: Array = prof[k + 1]
			var up := Vector3.UP
			var pa: Vector3 = d0 * p[0] + up * p[1]; var pb: Vector3 = d0 * q[0] + up * q[1]
			var pc: Vector3 = d1 * q[0] + up * q[1]; var pd: Vector3 = d1 * p[0] + up * p[1]
			var na: Vector3 = d0 * p[2] + up * p[3]; var nb: Vector3 = d0 * q[2] + up * q[3]
			var nc: Vector3 = d1 * q[2] + up * q[3]; var nd: Vector3 = d1 * p[2] + up * p[3]
			if q[0] > 0.0: _tri(xf, [pa, pc, pb], [na, nc, nb], [p[4], q[4], q[4]])
			if p[0] > 0.0: _tri(xf, [pa, pd, pc], [na, nd, nc], [p[4], p[4], q[4]])

## a box with a bevel all round; its sides darken a little towards the bottom
static func _box(s: Vector3, xf: Transform3D, col: Color) -> void:
	var h := s * 0.5
	var b := clampf(minf(s.x, minf(s.y, s.z)) * 0.18, 0.003, 0.025)
	var q := h - Vector3.ONE * b
	var up := (xf.basis.inverse() * Vector3.UP).normalized()
	var shade := func(p: Vector3) -> Color:
		var t := clampf(p.dot(up) / maxf(absf(h.x * up.x) + absf(h.y * up.y) + absf(h.z * up.z), 0.001) * 0.5 + 0.5, 0.0, 1.0)
		return Color(col.r, col.g, col.b).darkened((1.0 - t) * 0.14)
	var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for i in 3:
		var u: Vector3 = ax[(i + 1) % 3]; var w: Vector3 = ax[(i + 2) % 3]
		var hu := q.dot(u); var hw := q.dot(w)
		for sg in [-1.0, 1.0]:
			var n: Vector3 = ax[i] * sg
			var o: Vector3 = ax[i] * sg * h[i]
			var c := [o - u * hu - w * hw, o + u * hu - w * hw, o + u * hu + w * hw, o - u * hu + w * hw]
			if sg > 0.0: c.reverse()
			_quad(xf, c, [n, n, n, n], c.map(shade))
			# the bevel along +u and -u of this face (each edge once), lit as a rounded edge
			for su in [-1.0, 1.0]:
				var nu: Vector3 = u * su
				var o2: Vector3 = u * su * h[(i + 1) % 3]
				var e := [o + nu * hu - w * hw, o + nu * hu + w * hw, o2 + ax[i] * sg * q[i] + w * hw, o2 + ax[i] * sg * q[i] - w * hw]
				var en := [n, n, nu, nu]
				if (e[1] - e[0]).cross(e[2] - e[0]).dot(n + nu) > 0.0: e.reverse(); en.reverse()
				_quad(xf, e, en, e.map(func(p): return (shade.call(p) as Color).lightened(0.08)))
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var g := Vector3(sx, sy, sz)
				var c := [Vector3(h.x, q.y, q.z) * g, Vector3(q.x, h.y, q.z) * g, Vector3(q.x, q.y, h.z) * g]
				var cn := [Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)]
				if (c[1] - c[0]).cross(c[2] - c[0]).dot(g) > 0.0: c.reverse(); cn.reverse()
				_tri(xf, c, cn, c.map(shade))

static func _cyl(r: float, h: float, xf: Transform3D, col: Color) -> void:
	var b := minf(r * 0.3, 0.012); var y := h * 0.5; var lo := col.darkened(0.12)
	_lathe([[0.0, -y, 0.0, -1.0, lo], [r - b, -y, 0.0, -1.0, lo], [r, -y + b, 1.0, 0.0, lo], [r, y - b, 1.0, 0.0, col], [r - b, y, 0.0, 1.0, col], [0.0, y, 0.0, 1.0, col]],
		xf, 10 if r < 0.03 else 20)

static func _ball(r: Vector3, xf: Transform3D, col: Color) -> void:
	var big := maxf(r.x, maxf(r.y, r.z)) > 0.05
	var rings := 12 if big else 6
	var prof := []
	for k in rings + 1:
		var a := PI * k / rings - PI * 0.5
		prof.append([maxf(cos(a), 0.0) if k > 0 and k < rings else 0.0, sin(a), cos(a), sin(a), col.darkened(0.16 * (0.5 - 0.5 * sin(a)))])
	var from := _n.size()
	_lathe(prof, Transform3D.IDENTITY, 20 if big else 8)
	for i in range(from, _v.size()):                # squash it afterwards, with the right normals
		_v[i] = xf * (_v[i] * r); _n[i] = (xf.basis * (_n[i] / r)).normalized()

## a wheel about local y: tyre with rounded shoulders, a rim, six spokes and a hub cap (cart), or a dished steel disc (forklift)
static func _wheel(r: float, w: float, xf: Transform3D, col: Color, solid: bool) -> void:
	var tyre := Color(0.13, 0.12, 0.13); var y := w * 0.5; var ri := r * (0.62 if solid else 0.8)
	if _lin and RenderingServer.get_current_rendering_method() == "forward_plus": tyre = tyre.srgb_to_linear()       # black rubber, not grey
	var prof := []
	for k in 9:                                    # round the outside of the tyre, from its lower inner edge to its upper one
		var a := -PI * 0.5 + PI * k / 8.0
		prof.append([lerpf(ri, r, pow(maxf(cos(a), 0.0), 0.6)), sin(a) * y, cos(a), sin(a), tyre])
	prof.append([ri, y, -1.0, 0.0, tyre.darkened(0.3)]); prof.push_front([ri, -y, -1.0, 0.0, tyre.darkened(0.3)])
	_lathe(prof, xf, 28)
	var rim := Color(0.86, 0.68, 0.32) if not solid else Color(0.9, 0.62, 0.2)
	if solid:
		_lathe([[0.0, -y * 0.55, 0.0, -1.0, rim], [ri * 0.45, -y * 0.55, 0.0, -1.0, rim], [ri, -y * 0.9, -0.3, -1.0, rim.darkened(0.2)],
			[ri, y * 0.9, -0.3, 1.0, rim.darkened(0.2)], [ri * 0.45, y * 0.55, 0.0, 1.0, rim], [0.0, y * 0.55, 0.0, 1.0, rim]], xf, 28)
	else:
		var t := r * 0.07
		_lathe([[ri - t, -y * 0.8, 0.0, -1.0, rim], [ri, -y * 0.8, 0.0, -1.0, rim]], xf, 28)
		_lathe([[ri, y * 0.8, 0.0, 1.0, rim], [ri - t, y * 0.8, 0.0, 1.0, rim]], xf, 28)
		_lathe([[ri - t, y * 0.8, -1.0, 0.0, rim.darkened(0.15)], [ri - t, -y * 0.8, -1.0, 0.0, rim.darkened(0.15)]], xf, 28)
		for i in 6:
			var b := Basis(Vector3.UP, TAU * i / 6.0)
			_box(Vector3(ri - t * 0.5, w * 0.4, r * 0.11), xf * Transform3D(b, b * Vector3((ri - t * 0.5) * 0.5, 0, 0)), rim)
	_cyl(r * 0.2, w * 1.12, xf, rim.darkened(0.25))
	_cyl(r * 0.08, w * 1.2, xf, Color(0.5, 0.5, 0.52))

## a bun: flat underneath, domed, baked darker on top, with a dab of icing
static func _bun(r: float, xf: Transform3D, col: Color) -> void:
	var top := col.lerp(Color(0.72, 0.4, 0.16), 0.55)
	var prof := [[0.0, -0.62, 0.0, -1.0, col.lightened(0.2)], [0.78, -0.62, 0.3, -1.0, col.lightened(0.2)], [0.98, -0.4, 1.0, -0.3, col.lightened(0.25)]]
	for k in range(1, 9):
		var a := PI * 0.5 * k / 8.0
		prof.append([cos(a) if k < 8 else 0.0, -0.3 + sin(a) * 1.02, cos(a), sin(a), col.lightened(0.15).lerp(top, minf(1.0, k / 4.0))])
	var f := xf * Transform3D(Basis.from_scale(Vector3.ONE * r), Vector3.ZERO)
	_lathe(prof, f, 22)
	var ice := Color(1.0, 0.96, 0.9)
	_lathe([[0.62, 0.42, 0.9, 0.3, ice.darkened(0.1)], [0.6, 0.55, 0.6, 0.8, ice], [0.4, 0.70, 0.35, 0.95, ice], [0.0, 0.79, 0.0, 1.0, ice]], f, 22)

static func _bristles(s: Vector3, xf: Transform3D, col: Color) -> void:
	_box(Vector3(s.x * 0.98, s.y * 0.35, s.z * 0.9), xf * Transform3D(Basis.IDENTITY, Vector3(0, s.y * 0.32, 0)), col.darkened(0.25))
	for i in 9:
		for j in 3:
			var x := (i / 8.0 - 0.5); var z := (j / 2.0 - 0.5)
			var b := Basis.from_euler(Vector3(z * -0.35, 0, x * 0.3))
			_box(Vector3(s.x / 10.5, s.y * 0.95, s.z / 3.6), xf * Transform3D(b, Vector3(x * s.x * 0.86, -s.y * 0.04, z * s.z * 0.62)), col.darkened(0.16 * ((i * 2 + j * 5) % 3)))

## an open tin bucket with a rolled lip and water in it, a handle over the top
static func _bucket(r: float, h: float, xf: Transform3D, col: Color) -> void:
	var y := h * 0.5; var lo := r * 0.8; var inn := col.darkened(0.45); var wat := Color(0.16, 0.34, 0.42)
	_lathe([[0.0, -y, 0.0, -1.0, inn], [lo, -y, 0.0, -1.0, inn], [lo, -y, 1.0, -0.12, col.darkened(0.2)], [r * 0.97, y - 0.02, 1.0, -0.12, col], [r * 1.05, y - 0.01, 1.0, 0.0, col.lightened(0.25)],
		[r * 1.0, y + 0.005, 0.0, 1.0, col.lightened(0.25)], [r * 0.93, y - 0.01, -1.0, 0.2, inn], [r * 0.9, y * 0.45, -1.0, 0.1, inn]], xf, 26)
	_lathe([[r * 0.9, y * 0.45, 0.0, 1.0, wat], [0.0, y * 0.45, 0.0, 1.0, wat.lightened(0.1)]], xf, 26)
	for i in 14:                                   # the handle, laid down to the back
		var a0 := PI * i / 14.0; var a1 := PI * (i + 1) / 14.0
		var p0 := Vector3(cos(a0) * r, y - 0.03 + sin(a0) * r * 0.25, -sin(a0) * r * 1.05); var p1 := Vector3(cos(a1) * r, y - 0.03 + sin(a1) * r * 0.25, -sin(a1) * r * 1.05)
		var d := p1 - p0
		_cyl(0.008, d.length() * 1.1, xf * Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (p0 + p1) * 0.5), Color(0.55, 0.56, 0.58))

## the pet's balls in life_props' order: body, head, nose
static func _pet_ball(k: int, r: float, xf: Transform3D, col: Color) -> void:
	var cream := Color(0.98, 0.86, 0.66)
	match k:
		0:
			_ball(Vector3(r * 0.88, r * 0.84, r * 1.2), xf, col)
			_ball(Vector3(r * 0.62, r * 0.6, r * 0.7), xf * Transform3D(Basis.IDENTITY, Vector3(0, -r * 0.2, r * 0.56)), cream)       # chest
		1:
			_ball(Vector3(r * 0.98, r * 0.92, r * 0.95), xf, col)
			_ball(Vector3(r * 0.52, r * 0.4, r * 0.58), xf * Transform3D(Basis.IDENTITY, Vector3(0, -r * 0.28, r * 0.72)), cream)     # muzzle
			for s in [-1.0, 1.0]:
				_ball(Vector3.ONE * r * 0.15, xf * Transform3D(Basis.IDENTITY, Vector3(s * r * 0.42, r * 0.2, r * 0.76)), Color(0.08, 0.05, 0.05))
				_ball(Vector3.ONE * r * 0.05, xf * Transform3D(Basis.IDENTITY, Vector3(s * r * 0.40, r * 0.27, r * 0.89)), Color(1, 1, 1))
			for i in 16:                                                                                                       # collar
				var a := TAU * i / 16.0
				_ball(Vector3.ONE * r * 0.17, xf * Transform3D(Basis.IDENTITY, Vector3(cos(a) * r * 0.68, -r * 0.62 + sin(a) * r * 0.28, -r * 0.42 + sin(a) * r * 0.62)), Color(0.2, 0.55, 0.62))
		_: _ball(Vector3(r * 0.8, r * 0.6, r * 0.6), xf * Transform3D(Basis.IDENTITY, Vector3(0, r * 0.1, 0.03)), col)

static func _ladder_extra() -> void:
	for x in [-0.32, 0.32]:                         # the spreader straps that keep the two halves apart
		_box(Vector3(0.03, 0.03, 0.5), Transform3D(Basis.IDENTITY, Vector3(x, 0.98, 0)), Color(0.45, 0.46, 0.5))

static func _cart_extra() -> void:
	var red := Color(0.82, 0.3, 0.26); var cream := Color(1.0, 0.93, 0.78)
	for z in [-0.452, 0.452]:                       # boarded sides: raised cream frame and slats
		for i in 5: _box(Vector3(0.3, 0.46, 0.02), Transform3D(Basis.IDENTITY, Vector3(-0.68 + i * 0.34, 0.43, z)), red.lightened(0.06 if i % 2 == 0 else 0.0))
		for y in [0.17, 0.69]: _box(Vector3(1.8, 0.05, 0.035), Transform3D(Basis.IDENTITY, Vector3(0, y, z)), cream)
	_box(Vector3(1.55, 0.03, 0.5), Transform3D(Basis.IDENTITY, Vector3(0.02, 0.853, 0.12)), Color(0.72, 0.74, 0.76))      # the tray under the buns
	_cyl(0.035, 1.9, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.34, 0)), Color(0.4, 0.4, 0.43))      # the axle
