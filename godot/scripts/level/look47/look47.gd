extends Node3D
## look47: the Signal Mast, the turbine piers and the sky routes made to feel like grand, built places (run by
## areas/w_zlook47.gd in final coordinates, after every other look pass). All visual, nothing collides, nothing
## touches walkable geometry (fascias sit just OUTSIDE deck edges, braces under the floors).
##   Mast: hazard-striped fascias with rivet rows on the gallery, the east catwalk and both relay pylon tops,
##         X-braced catwalk undersides, guy wires from the spire (swaying cables), red/white aviation posts with
##         blinking lamps, two spinning anemometers, drifting mist banks below the mast.
##   Turbine piers: weathered collars with hazard paint, red/white blade tips, a blinking nacelle lamp, an
##         idle turn on the rotors (the story still spins them up), braced support legs reaching down from
##         Piers B and C into the clouds.
##   Sky routes: blinking aviation lamps on the viaduct masts, the cableway haul tower, the barge pylon and
##         the dish rail pylons; sagging, swaying service lines between the dish rail pylons.
## Materials are cached shaders (look47_mats.gd): weathering, stripes, grating, blink, sway and mist all run
## on the GPU. Phone: fewer rivets and no mist.
##   --no-look47   leave all of it out

const T563 := preload("res://scripts/level/turb563/turb563.gd")
const RL := preload("res://scripts/level/routes/routes_look.gd")
const N558 := preload("res://scripts/level/norm558/norm558.gd")
const MT := preload("res://scripts/level/look47/look47_mats.gd")
const Device := preload("res://scripts/device.gd")

# Mast anchors (see mast/mast_build.gd)
const GAL := Rect2(5, -43, 18, 18)       # gallery, top 8
const C1 := Rect2(21.4, -30.9, 9.2, 2.4) # east catwalk, top 12.8
const P1 := Rect2(37.5, -57.0, 10.5, 10.5)
const P2 := Rect2(41.9, -55.5, 6.1, 6.2)
const SPIRE := Vector3(20.6, 0.0, -40.6)

var batches := {}      # "mesh|mat" -> Array[Transform3D]
var cables := SurfaceTool.new()
var n_cable := 0
var spinners: Array = []      # [Node3D, rad/s]
var n_parts := 0
var phone := false
var _box: BoxMesh
var _cyl: CylinderMesh
var _sph: SphereMesh

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-look47")

static func build(L: Node3D) -> void:
	if not on() or not L.islands.has("gallery"): return
	var t0 := Time.get_ticks_msec()
	var n: Node3D = load("res://scripts/level/look47/look47.gd").new()
	n.name = "Look47"
	L.add_child(n)
	n._build(L)
	print("[look47] %d parts, %d cables, built in %d ms" % [n.n_parts, n.n_cable, Time.get_ticks_msec() - t0])

func _process(dt: float) -> void:
	for s in spinners: (s[0] as Node3D).rotate_y(float(s[1]) * dt)

# ------------------------------------------------------------------ primitives
func _meshes() -> void:
	_box = BoxMesh.new(); _box.size = Vector3.ONE
	_cyl = CylinderMesh.new(); _cyl.top_radius = 0.5; _cyl.bottom_radius = 0.5; _cyl.height = 1.0
	_cyl.radial_segments = 8; _cyl.rings = 1; T563.units(_cyl)
	_sph = SphereMesh.new(); _sph.radius = 0.5; _sph.height = 1.0; _sph.radial_segments = 8; _sph.rings = 4

func _add(kind: String, mat: String, x: Transform3D) -> void:
	var k := kind + "|" + mat
	if not batches.has(k): batches[k] = []
	batches[k].append(x)
	n_parts += 1

func _mat(key: String) -> Material:
	if key == "avi": return MT.aviation()
	if key == "blink": return MT.blink()
	if key == "blink_w": return MT.blink(Color(1.0, 0.95, 0.85), 2.2)
	return MT.steel(key)

## a square-section beam from a to b, t thick
func beam(a: Vector3, b: Vector3, t: float, mat := "steel") -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01: return
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_add(T563.leg(t, mat), mat, Transform3D(Basis(x * t, y * l, z * t), (a + b) * 0.5))

func slab(c: Vector3, size: Vector3, mat := "steel") -> void:
	_add("box", mat, Transform3D(Basis().scaled(size), c))

func pole(base: Vector3, h: float, r: float, mat := "steel") -> void:
	_add("cyl", mat, Transform3D(Basis().scaled(Vector3(r * 2, h, r * 2)), base + Vector3(0, h * 0.5, 0)))

func bead(p: Vector3, r: float, mat: String) -> void:
	_add(T563.lamp(r), mat, Transform3D(Basis().scaled(Vector3.ONE * r * 2.0), p))

## red/white aviation post with a blinking lamp on top
func avi_post(base: Vector3, h := 2.4, white := false) -> void:
	pole(base, h, 0.07, "avi")
	_add(T563.foot(), "dark", Transform3D(Basis().scaled(Vector3(0.34, 0.1, 0.34)), base + Vector3(0, 0.12, 0)))
	bead(base + Vector3(0, h + 0.1, 0), 0.15, "blink_w" if white else "blink")

## a sagging cable that sways in the wind (all cables share one mesh and one shader)
func cable(a: Vector3, b: Vector3, sag: float, r := 0.04, phase := -1.0) -> void:
	var ph := phase if phase >= 0.0 else fmod(float(n_cable) * 0.37, 1.0)
	n_cable += 1
	var seg := 10; var sides := 5
	var pts: Array = []
	for i in seg + 1:
		var u := float(i) / seg
		pts.append(a.lerp(b, u) + Vector3(0, -sag * 4.0 * u * (1.0 - u), 0))
	for i in seg:
		var p0: Vector3 = pts[i]; var p1: Vector3 = pts[i + 1]
		var d := (p1 - p0).normalized()
		var s := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var uu := s.cross(d)
		var u0 := float(i) / seg; var u1 := float(i + 1) / seg
		for k in sides:
			var a0 := TAU * k / sides; var a1 := TAU * (k + 1) / sides
			var o0 := (s * cos(a0) + uu * sin(a0)) * r; var o1 := (s * cos(a1) + uu * sin(a1)) * r
			for v in ([[p0 + o0, o0, u0], [p1 + o1, o1, u1], [p1 + o0, o0, u1], [p0 + o0, o0, u0], [p0 + o1, o1, u0], [p1 + o1, o1, u1]] if N558.ON
					else [[p0 + o0, o0, u0], [p1 + o0, o0, u1], [p1 + o1, o1, u1], [p0 + o0, o0, u0], [p1 + o1, o1, u1], [p0 + o1, o1, u0]]):
				cables.set_normal((v[1] as Vector3).normalized()); cables.set_uv(Vector2(v[2], ph)); cables.add_vertex(v[0])

## hazard / steel fascia just outside a deck's edges (top y_top, h tall) with rivet rows; sides = "nsew"
func fascia(r: Rect2, y_top: float, h: float, sides := "nsew", seg := 2.4, rivets := true) -> void:
	var o := 0.06
	var yc := y_top - h * 0.5
	for s in sides:
		var along_x := s == "n" or s == "s"
		var len := r.size.x if along_x else r.size.y
		var n := maxi(1, roundi(len / seg))
		var sl := len / n
		for i in n:
			var c0 := (r.position.x if along_x else r.position.y) + sl * (i + 0.5)
			var edge: float
			match s:
				"n": edge = r.position.y - o * 0.5
				"s": edge = r.end.y + o * 0.5
				"w": edge = r.position.x - o * 0.5
				_: edge = r.end.x + o * 0.5
			var mat := "haz" if i % 2 == 0 else "dark"
			if along_x: slab(Vector3(c0, yc, edge), Vector3(sl * 0.995, h, o), mat)
			else: slab(Vector3(edge, yc, c0), Vector3(o, h, sl * 0.995), mat)
		if rivets:
			var step := 1.3 if phone else 0.65
			var m := maxi(2, int(len / step))
			for k in m:
				var u := (k + 0.5) / m * len
				var q: Vector3
				match s:
					"n": q = Vector3(r.position.x + u, y_top - h * 0.18, r.position.y - o)
					"s": q = Vector3(r.position.x + u, y_top - h * 0.18, r.end.y + o)
					"w": q = Vector3(r.position.x - o, y_top - h * 0.18, r.position.y + u)
					_: q = Vector3(r.end.x + o, y_top - h * 0.18, r.position.y + u)
				bead(q, 0.05, "rusty")

## an X-braced truss under a deck strip (x range, fixed z), between y_lo and the deck underside
func x_truss(x0: float, x1: float, z: float, y_lo: float, y_hi: float, bays: int) -> void:
	var w := (x1 - x0) / bays
	beam(Vector3(x0, y_lo, z), Vector3(x1, y_lo, z), 0.12, "steel")
	beam(Vector3(x0, y_hi, z), Vector3(x1, y_hi, z), 0.1, "steel")
	for i in bays + 1: beam(Vector3(x0 + w * i, y_lo, z), Vector3(x0 + w * i, y_hi, z), 0.09, "steel")
	for i in bays:
		beam(Vector3(x0 + w * i, y_lo, z), Vector3(x0 + w * (i + 1), y_hi, z), 0.07, "dark")
		beam(Vector3(x0 + w * i, y_hi, z), Vector3(x0 + w * (i + 1), y_lo, z), 0.07, "dark")

# ------------------------------------------------------------------ flush
func flush() -> void:
	for k in batches:
		var parts: PackedStringArray = k.split("|")
		var mesh: Mesh = {"box": _box, "cyl": _cyl, "sph": _sph}.get(parts[0], T563.mesh(parts[0]))   # turb563
		var xfs: Array = batches[k]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh; mm.instance_count = xfs.size()
		for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _mat(parts[1])
		mi.name = "L47_%s_%s" % [parts[0], parts[1]]
		if not phone: mi.set_meta("xf669", xfs)      # f669: the Crew Chief's camera hides a deck's edge pieces with the deck
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 220.0
		add_child(mi)
	batches.clear()
	if n_cable > 0:
		var mi := MeshInstance3D.new(); mi.mesh = cables.commit(); mi.name = "L47_cables"
		if preload("res://scripts/level/mem616/mem616.gd").ON: cables.clear()      # mem616: the mesh has it all now
		mi.material_override = MT.cable(0.14)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 200.0
		mi.extra_cull_margin = 2.0
		add_child(mi)

# ------------------------------------------------------------------ build
func _build(L: Node3D) -> void:
	phone = Device.phone()
	_meshes()
	cables.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mast(L)
	_turbines(L)
	_piers(L)
	_routes(L)
	flush()
	if not phone: _mist(L)

# ---- the Signal Mast
func _mast(L: Node3D) -> void:
	# the mast group was shifted by the Spread pass: take its offset from the gallery's final rect
	var g: Rect2 = L.islands["gallery"]
	var off := Vector3(g.position.x - GAL.position.x, 0.0, g.position.y - GAL.position.y)
	var gal := _sh(GAL, off); var c1 := _sh(C1, off); var p1 := _sh(P1, off); var p2 := _sh(P2, off)
	var spire := SPIRE + off
	# hazard fascias with rivets: the gallery (not the north side: the office), the east catwalk, both pylon tops
	fascia(gal, 8.0, 0.55, "sew")
	fascia(c1, 12.8, 0.5, "ns", 2.3)
	fascia(p1, 13.0, 0.6, "nsew", 2.6)
	fascia(p2, 23.0, 0.6, "nsew", 2.0)
	# X-braced undersides of the east catwalk (above head height of the gallery below)
	for z in [c1.position.y + 0.12, c1.end.y - 0.12]:
		x_truss(c1.position.x + 0.2, c1.end.x - 0.2, z, 10.6, 12.2, 6)
	# corner aviation posts on the two relay pylon tops (just outside the edges)
	for c: Vector2 in [Vector2(p1.position.x - 0.3, p1.position.y - 0.3), Vector2(p1.end.x + 0.3, p1.position.y - 0.3),
			Vector2(p1.end.x + 0.3, p1.end.y + 0.3), Vector2(p1.position.x - 0.3, p1.end.y + 0.3)]:
		avi_post(Vector3(c.x, 12.2, c.y), 2.4)
	var p2c := [Vector2(p2.position.x - 0.3, p2.position.y - 0.3), Vector2(p2.end.x + 0.3, p2.position.y - 0.3),
			Vector2(p2.position.x - 0.3, p2.end.y + 0.3), Vector2(p2.end.x + 0.3, p2.end.y + 0.3)]
	for c in p2c: avi_post(Vector3(c.x, 22.2, c.y), 2.4, true)
	# swaying cable between the two pylons' posts and guy wires from the spire to the gallery's rim posts
	cable(Vector3(p1.position.x - 0.3, 14.4, p1.end.y + 0.3), Vector3(p2.position.x - 0.3, 24.4, p2.end.y + 0.3), 1.6, 0.03)
	cable(Vector3(p1.end.x + 0.3, 14.4, p1.position.y - 0.3), Vector3(p2.end.x + 0.3, 24.4, p2.position.y - 0.3), 1.4, 0.03)
	for a: Vector3 in [Vector3(gal.position.x - 0.3, 8.0, gal.end.y + 0.3), Vector3(gal.end.x + 0.3, 8.0, gal.end.y + 0.3),
			Vector3(gal.position.x - 0.3, 8.0, gal.position.y + 0.3)]:
		slab(a + Vector3(0, 0.9, 0), Vector3(0.22, 1.8, 0.22), "haz")
		slab(a + Vector3(0, 0.0, 0), Vector3(0.5, 0.3, 0.5), "dark")
		var top := a + Vector3(0, 1.8, 0)
		var up := Vector3(spire.x, 41.0, spire.z)
		cable(top, up, 0.5, 0.025)
		bead(top.lerp(up, 0.3) + Vector3(0, -0.15, 0), 0.1, "blink_w")
	# anemometers on two pylon posts: three cups on a spinning cross
	for sp in [[Vector3(p2.end.x + 0.3, 24.75, p2.end.y + 0.3), 3.4], [Vector3(p1.position.x - 0.3, 14.75, p1.end.y + 0.3), -2.6]]:
		_anemometer(sp[0], sp[1])

func _sh(r: Rect2, o: Vector3) -> Rect2:
	return Rect2(r.position.x + o.x, r.position.y + o.z, r.size.x, r.size.y)

func _anemometer(at: Vector3, w: float) -> void:
	var n := Node3D.new(); n.position = at; add_child(n)
	var st := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.03; cm.bottom_radius = 0.03; cm.height = 0.3; st.mesh = cm; st.position.y = -0.15
	st.material_override = MT.steel("dark"); n.add_child(st)
	var rot := Node3D.new(); n.add_child(rot)
	var mat := MT.steel("cream")
	for i in 3:
		var a := TAU * i / 3.0
		var arm := MeshInstance3D.new(); arm.mesh = _box; arm.scale = Vector3(0.36, 0.03, 0.03)
		arm.position = Vector3(cos(a) * 0.18, 0, sin(a) * 0.18); arm.rotation.y = -a
		arm.material_override = MT.steel("dark"); rot.add_child(arm)
		var cup := MeshInstance3D.new(); cup.mesh = _sph; cup.scale = Vector3(0.14, 0.12, 0.14)
		cup.position = Vector3(cos(a) * 0.36, 0, sin(a) * 0.36); cup.material_override = mat; rot.add_child(cup); T563.cup(cup, a)
	spinners.append([rot, w])

# ---- the turbine piers
func _turbines(L: Node3D) -> void:
	var tbs: Array = L.get("turbines")
	for tb in tbs:
		var n: Node3D = tb.node
		var rotor: Node3D = tb.rotor
		if float(tb.spin) < 1.0: tb.spin = 0.45   # an idle turn; the story still spins them up to 9
		var base := n.global_position
		# a weathered collar with hazard paint round the tower foot
		var col := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = 0.95; cm.bottom_radius = 1.05; cm.height = 0.7; cm.radial_segments = 12; cm.rings = 1
		col.mesh = cm; col.material_override = preload("res://scripts/level/g1164/g1164.gd").foot(MT.steel("haz")); col.position = Vector3(0, 0.35, 0)
		col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(col); T563.collar(col)
		# red/white tips on the three blades, turning with the rotor
		for i in 3:
			var tip := MeshInstance3D.new(); tip.mesh = _box; tip.scale = Vector3(0.44, 0.9, 0.1)
			var a := i * TAU / 3.0
			tip.position = Vector3(sin(a) * -2.9, cos(a) * 2.9, 0.0); tip.rotation.z = a
			tip.material_override = MT.aviation(); tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rotor.add_child(tip); T563.blade(rotor, tip, a)
		# a blinking lamp on the nacelle
		var lamp := MeshInstance3D.new(); lamp.mesh = _sph; lamp.scale = Vector3.ONE * 0.3
		lamp.material_override = MT.blink(); lamp.position = Vector3(0, 0.5, -0.4) + rotor.position * Vector3(0, 1, 0) + Vector3(0, 0, 0)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(lamp)
		print("[look47] turbine at ", base, " rotor ", rotor.position, " name ", rotor.name)

# ---- support legs under Piers B and C, braced and warning-painted, down into the clouds
func _piers(L: Node3D) -> void:
	for nm in ["pier_b", "pier_c"]:
		if not L.islands.has(nm): continue
		var r: Rect2 = L.islands[nm]; var y: float = L.heights[nm]
		fascia(r, y - 1.2, 0.5, "nsew", 2.0)
		for cx in [r.position.x + 1.4, r.end.x - 1.4]:
			for cz in [r.position.y + 1.4, r.end.y - 1.4]:
				var top := Vector3(cx, y - 2.2, cz)
				var bot := Vector3(cx + (cx - r.get_center().x) * 0.12, -26.0, cz + (cz - r.get_center().y) * 0.12)
				beam(top, bot, 0.35, "steel")
				# a hazard-painted collar under the deck and a rusty one lower down
				beam(top, top.lerp(bot, 0.1), 0.42, "haz")
				var mid := top.lerp(bot, 0.55)
				slab(mid, Vector3(0.7, 0.35, 0.7), "rusty")
		# cross-bracing between the legs on the two long faces
		for fz in [r.position.y + 1.4, r.end.y - 1.4]:
			var xa := r.position.x + 1.4; var xb := r.end.x - 1.4
			var drop := (y + 26.0)
			for lv in 3:
				var y0 := y - 2.2 - drop * (0.15 + lv * 0.2); var y1 := y - 2.2 - drop * (0.35 + lv * 0.2)
				beam(Vector3(xa, y0, fz), Vector3(xb, y1, fz), 0.1, "dark")
				beam(Vector3(xa, y1, fz), Vector3(xb, y0, fz), 0.1, "dark")
				beam(Vector3(xa, y0, fz), Vector3(xb, y0, fz), 0.13, "steel")
		# sagging, swaying lines from the corners
		cable(Vector3(r.position.x + 1.4, y - 2.0, r.position.y + 1.4), Vector3(r.end.x - 1.4, y - 2.0, r.position.y + 1.4), 1.0, 0.04)
		cable(Vector3(r.position.x + 1.4, y - 2.0, r.end.y - 1.4), Vector3(r.end.x - 1.4, y - 2.0, r.end.y - 1.4), 1.0, 0.04)

# ---- the sky routes
func _routes(L: Node3D) -> void:
	if not RL.on(): return
	# viaduct masts: a blinking lamp over every second lantern head
	var k := 0
	for m in RL.masts:
		if k % 2 == 0:
			var foot: Vector3 = m[0]
			bead(foot + Vector3(0, float(m[1]) + 1.15, 0), 0.14, "blink")
		k += 1
	# dish rail pylons: a lamp on every other pylon and service lines between them
	var c := RL._rail_curve(L.R_YARD)
	if c != null:
		var len := c.get_baked_length()
		var u := 6.0; var i := 0
		var prev := Vector3.INF
		while u < len - 3.0:
			var p := c.sample_baked(u)
			if not RL._over_island(p):
				var top := p + Vector3(0, -0.1, 0.9)
				if prev != Vector3.INF and prev.distance_to(top) < 16.0:
					cable(prev, top, 0.9, 0.035)
				if i % 2 == 0: bead(p + Vector3(0.9, 0.5, 0.9), 0.14, "blink_w" if i % 4 == 0 else "blink")
				prev = top; i += 1
			else: prev = Vector3.INF
			u += 10.0
	# the cableway haul tower and the barge's pylon
	var hp := Vector3(-24.5, 11.5, -42.0).lerp(Vector3(4.5, 11.0, -55.0), 0.776)
	avi_post(Vector3(hp.x, hp.y + 0.7, hp.z - 1.7), 1.6)
	if L.islands.has("pier_barge"): avi_post(Vector3(37.4, 7.3, -46.6), 1.4, true)

# ---- mist banks drifting below the mast and the piers (PC only)
func _mist(L: Node3D) -> void:
	for sp in [[Vector3(26, -3.0, -48), 46.0, 0.5], [Vector3(26, -11.0, -46), 70.0, 0.42], [Vector3(66, -6.0, -18), 52.0, 0.42],
			[Vector3(20, -6.0, 60), 40.0, 0.3]]:
		var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2.ONE * sp[1] * 2.0
		mi.mesh = pm; mi.material_override = MT.mist(sp[1], sp[2]); mi.position = sp[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = "L47_mist"
		add_child(mi)
