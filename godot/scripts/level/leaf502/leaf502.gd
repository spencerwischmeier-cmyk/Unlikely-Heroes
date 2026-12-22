extends RefCounted
## leaf502: the greenery on walls, window boxes and hanging pots has leaves (PC tier only; `--no-leaf502` = as before).
## env361's ivy, trellises, planters, window boxes and hanging vines and look46's house ivy and hanging pots were built from
## stretched low-poly balls, which read as smooth green pebbles stuck to the wall. The balls keep their place, size and
## colour; only the mesh in them changes. All meshes fit the unit ball (radius 0.5) they replace, x along the wall, y up,
## z out of it, so every existing transform still fits. The house ivy also stays on its wall: clumps past the edge of a
## post used to hang in the air (look46 _ivy). No colliders, no new textures or shaders; the shade is painted on.
##   pad   a patch of overlapping ivy leaves hanging down over a dark core (seen from the front and sides)
##   dome  the same, growing up and outwards: planters, window boxes, pots
##   leaf  one leaf, for the trailing vines
##   bloom a flower head: two rings of petals
const Device := preload("res://scripts/device.gd")
const I688 := preload("res://scripts/level/ivy688/ivy688.gd")      # curved leaves (--no-ivy688)
const VARIANTS := 3

static var ON := not OS.get_cmdline_user_args().has("--no-leaf502")
static var LOG := OS.get_cmdline_user_args().has("--leaf502-log")     # prints where each piece of greenery is
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

static func note(what: String, p: Vector3, n: Vector3) -> void:
	if LOG: print("[leaf502] %s %.1f,%.1f,%.1f az %d" % [what, p.x, p.y, p.z, int(rad_to_deg(atan2(n.x, n.z)))])

static func _h(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

## one leaf: four triangles around a raised midrib, so its two halves catch the light apart. `t` points to the tip, `o` out.
static func _leaf(st: SurfaceTool, root: Vector3, t: Vector3, o: Vector3, ln: float, hw: float, shade: float, vol: Vector3) -> void:
	if I688.ON: I688.leaf(root, t, o, ln, hw, shade, vol); return
	var b := o.cross(t).normalized()
	var up := t.cross(b).normalized()
	var mid := root + t * ln * 0.4 + up * ln * 0.13
	var l := root + t * ln * 0.3 - b * hw; var r := root + t * ln * 0.3 + b * hw
	var tip := root + t * ln - up * ln * 0.1
	for f in [[root, mid, l, -1.0], [l, mid, tip, -1.0], [root, r, mid, 1.0], [mid, r, tip, 1.0]]:
		var a: Vector3 = f[0]; var c: Vector3 = f[1]; var d: Vector3 = f[2]
		var nr := (up + b * float(f[3]) * 0.45 + vol * 0.9).normalized()
		if (d - a).cross(c - a).dot(up) < 0.0: var s := c; c = d; d = s      # Godot fronts are clockwise
		for v: Vector3 in [a, c, d]:
			var g := shade * (0.62 if v == root else (1.0 if v != mid else 0.9))
			st.set_color(Color(g, g, g)); st.set_normal(nr); st.add_vertex(v)

## the dark inside, so nothing shows through the gaps
static func _core(st: SurfaceTool, r: Vector3, shade: float) -> void:
	var seg := 7; var rings := 4
	var at := func(i: int, j: int) -> Vector3:
		var th := PI * j / rings; var ph := TAU * i / seg
		return Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
	for j in rings:
		for i in seg:
			var a: Vector3 = at.call(i, j); var b: Vector3 = at.call(i + 1, j); var c: Vector3 = at.call(i + 1, j + 1); var d: Vector3 = at.call(i, j + 1)
			for v: Vector3 in ([a, c, b, a, d, c] if j > 0 and j < rings - 1 else ([a, d, c] if j == 0 else [a, c, b])):
				var g := shade * (0.85 + 0.15 * v.y)
				st.set_color(Color(g, g, g)); st.set_normal(v); st.add_vertex(v * r)

## `n` leaves spread evenly over the unit ball wherever keep(dir) is true
static func _cover(key: String, n: int, ln: float, hang: float, v: int, core: Vector3, keep: Callable) -> ArrayMesh:
	if _made.has(key): return _made[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_core(st, core, 0.55)
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n; var rr := sqrt(1.0 - y * y)
		var ph := i * 2.39996 + v * 1.9 + _h(i, v + 1.0) * 0.6
		var o := Vector3(rr * cos(ph), y, rr * sin(ph))
		if not keep.call(o): continue
		# along the surface, pulled down (ivy) or up (a pot plant), each a bit off true
		var side := o.cross(Vector3.UP if absf(o.y) < 0.95 else Vector3.RIGHT).normalized()
		var down := (Vector3.UP * -hang - o * o.dot(Vector3.UP * -hang))
		var t := (down + side * (_h(i, v + 2.0) - 0.5) * 1.7).normalized()
		t = (t + o * (0.25 + 0.45 * _h(i, v + 3.0))).normalized()
		var l := ln * (0.75 + 0.5 * _h(i, v + 4.0))
		var root := o * core * 0.96 - t * l * 0.25
		var tip := root + t * l
		if tip.length() > 0.56: root -= tip - tip.normalized() * 0.56
		var shade := (0.98 + 0.42 * _h(i, v + 5.0)) * (0.86 + 0.14 * o.y)
		_leaf(st, root, t, o, l, l * 0.36, shade, o)
	st.index()
	var m := I688.mesh(st) if I688.ON else st.commit()
	m.resource_name = "leaf502_" + key
	_made[key] = m
	return m

static func pad(v: int) -> ArrayMesh:
	v = absi(v) % VARIANTS
	I688.kind = I688.IVY
	return _cover("pad%d" % v, I688.IVY_LEAVES if I688.ON else 54, I688.IVY_LONG if I688.ON else 0.36, 1.0, v, Vector3(0.36, 0.36, 0.3), func(o: Vector3) -> bool: return o.z > -0.3)

static func dome(v: int) -> ArrayMesh:
	v = absi(v) % VARIANTS
	I688.kind = I688.POT
	return _cover("dome%d" % v, I688.POT_LEAVES if I688.ON else 48, I688.POT_LONG if I688.ON else 0.38, -0.8, v, Vector3(0.33, 0.33, 0.33), func(o: Vector3) -> bool: return o.y > -0.45)

## a single leaf hanging down and out, filling the unit ball's front (the vines squash it nearly flat)
static func leaf(v: int) -> ArrayMesh:
	v = absi(v) % 2
	var key := "leaf%d" % v
	if _made.has(key): return _made[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	I688.kind = I688.IVY
	var sd := -1.0 if v == 0 else 1.0       # which side of the stem it hangs on
	_leaf(st, Vector3(-0.42 * sd, 0.36, 0.0), Vector3(0.75 * sd, -0.62, 0.12).normalized(), Vector3(0, 0, 1), 1.05, 0.34, 1.05, Vector3(0, 0.25, 0.6))
	var m := I688.mesh(st) if I688.ON else st.commit()
	_made[key] = m
	return m

static func bloom() -> ArrayMesh:
	if _made.has("bloom"): return _made.bloom
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	I688.kind = I688.BLOOM
	var ax := Vector3(0, 0.55, 0.83).normalized()      # it faces out and a little up
	var u := Vector3.RIGHT; var w := ax.cross(u)
	for ring in 2:
		var n := 6 if ring == 0 else 4
		for k in n:
			var a := TAU * (k + ring * 0.4) / n
			var d := u * cos(a) + w * sin(a)
			var t := (d + ax * (0.25 if ring == 0 else 0.9)).normalized()
			_leaf(st, ax * (-0.12 + ring * 0.1), t, (ax - d * 0.2).normalized(), 0.56 if ring == 0 else 0.36, 0.23 if ring == 0 else 0.15, 1.0 if ring == 0 else 0.86, ax * 0.6)
	var back := Vector3.ZERO - ax * 0.2                 # a small dark calyx, for when it is seen from behind or below
	for k in 5:
		var a := TAU * k / 5.0; var b := TAU * (k + 1) / 5.0
		var p := (u * cos(a) + w * sin(a)) * 0.24; var q := (u * cos(b) + w * sin(b)) * 0.24
		for v: Vector3 in [back, p, q] if (q - back).cross(p - back).dot(-ax) > 0.0 else [back, q, p]:
			st.set_color(Color(0.55, 0.55, 0.55)); st.set_normal(-ax); st.add_vertex(v)
	var m := I688.mesh(st) if I688.ON else st.commit()
	_made["bloom"] = m
	return m

## the piece's own material, also reading the shade painted on the leaves
static func shaded(m: Material) -> Material:
	var key := m.get_instance_id()
	if _made.has(key): return _made[key]
	var c := m.duplicate() as StandardMaterial3D
	if c == null: return m
	c.vertex_color_use_as_albedo = true; c.vertex_color_is_srgb = true; c.rim_enabled = false
	_made[key] = c
	return c
