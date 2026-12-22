extends RefCounted
## g634: the Signal Mast's decks and the Relay Pylon's hold up close (mast/mast_build.gd). PC only; `--no-g634` = off.
## Every deck, ring and step was one plain box with a printed plate pattern and a sharp striped block along its edge.
##   steel    rolled joists and an edge channel under each deck, bolted at the ends, so its underside is built like one
##   plates   bolted straps over the plate joints, countersunk bolts, bolts and corner shoes on the striped kerbs
##   grating  the places that hang in the wind (the ring, the spiral's steps, the lookout, the catwalk's middle) are open
##            bar grating: one flat sheet whose shader works out bars, depth and the pan below, and evens out to one tone far off
## Only adds pieces: every box, collider, colour and light stays as it was, so walking, floor styles, marks and the camera
## rules see the same decks. Small parts stop at NEAR m, the steel at FAR m; none cast shadows (the decks do).
const P532 := preload("res://scripts/level/plot532/plot532.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g634") and preload("res://scripts/device.gd").tier() == "pc"
const NEAR := 38.0
const FAR := 90.0
const LIFT := 0.008                 # the grating sheet over the deck's top
static var _grate: ShaderMaterial

# outlines (x, y), anticlockwise, y up
static func _i(w: float, h: float, tw := 0.022, tf := 0.028) -> Array:
	var a := w / 2; var b := h / 2; var t := tw / 2
	return [Vector2(-a, -b), Vector2(a, -b), Vector2(a, -b + tf), Vector2(t, -b + tf), Vector2(t, b - tf), Vector2(a, b - tf),
		Vector2(a, b), Vector2(-a, b), Vector2(-a, b - tf), Vector2(-t, b - tf), Vector2(-t, -b + tf), Vector2(-a, -b + tf)]
## a channel, its back toward +x
static func _c(w: float, h: float, t := 0.026) -> Array:
	var a := w / 2; var b := h / 2; var c := 0.012
	return [Vector2(-a, -b), Vector2(a - c, -b), Vector2(a, -b + c), Vector2(a, b - c), Vector2(a - c, b), Vector2(-a, b),
		Vector2(-a, b - t), Vector2(a - t, b - t), Vector2(a - t, -b + t), Vector2(-a, -b + t)]
## a flat bar with its top edges taken off
static func _flat(w: float, h: float) -> Array:
	var a := w / 2; var c := minf(h * 0.6, 0.012)
	return [Vector2(-a, 0), Vector2(a, 0), Vector2(a, h - c), Vector2(a - c, h), Vector2(-a + c, h), Vector2(-a, h - c)]

## an outline drawn out `len` m along xf's z, middle at its origin
static func _run(k, xf: Transform3D, pts: Array, len: float, caps := true) -> void:
	var n := pts.size(); var h := len / 2
	for i in n:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[(i + 1) % n]; var d := (b - a).normalized()
		var nn := (xf.basis * Vector3(d.y, -d.x, 0)).normalized()
		k._grid("a", PackedVector3Array([xf * Vector3(a.x, a.y, -h), xf * Vector3(b.x, b.y, -h), xf * Vector3(a.x, a.y, h), xf * Vector3(b.x, b.y, h)]),
			PackedVector3Array([nn, nn, nn, nn]), 2)
	if not caps: return
	var tr := Geometry2D.triangulate_polygon(PackedVector2Array(pts))
	for s: float in [-1.0, 1.0]:
		var u := (xf.basis * Vector3(0, 0, s)).normalized()
		for i in range(0, tr.size(), 3):
			var q := []
			for j in 3: q.append(xf * Vector3(pts[tr[i + j]].x, pts[tr[i + j]].y, h * s))
			k._grid("a", PackedVector3Array([q[0], q[1], q[2], q[2]]), PackedVector3Array([u, u, u, u]), 2)

## a bolt on a face: a washer and a domed head standing along `up`
static func _bolt(k, xf: Transform3D, at: Vector3, up: Vector3, r := 0.032) -> void:
	k.turn("a", [[r, 0.0], [r, r * 0.35], [r * 0.62, r * 0.85], [0.0, r * 0.95]], xf * Transform3D(Basis(Quaternion(Vector3.UP, up)), at), 6)
## one set flush: only its low dome shows
static func _csk(k, xf: Transform3D, at: Vector3, r := 0.026) -> void:
	k.turn("a", [[r, 0.0], [r * 0.6, r * 0.3], [0.0, r * 0.4]], xf * Transform3D(Basis.IDENTITY, at), 7)

static var _near: P532.Kit532
static var _under: P532.Kit532
static var _sh := []                # grating sheets: [v, n, uv, tangent, index]

## what deck() gathered since the last flush, as at most three nodes under `parent`
static func flush(parent: Node3D, steel: Material) -> void:
	if not ON or _near == null: return
	_put(parent, _under, steel, FAR, "G634Steel"); _put(parent, _near, steel, NEAR, "G634Bolts")
	if not _sh.is_empty():
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _sh[0]; a[Mesh.ARRAY_NORMAL] = _sh[1]; a[Mesh.ARRAY_TEX_UV] = _sh[2]; a[Mesh.ARRAY_TANGENT] = _sh[3]; a[Mesh.ARRAY_INDEX] = _sh[4]
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_node(parent, am, grating(), FAR, "G634Grate")
	_near = null; _under = null; _sh = []

static func _put(parent: Node3D, k, mat: Material, far: float, nm: String) -> void:
	if not k.p.has("a"): return
	_node(parent, k.meshes().a, mat, far, nm)

static func _node(parent: Node3D, m: Mesh, mat: Material, far: float, nm: String) -> void:
	var mi := MeshInstance3D.new(); mi.name = nm; mi.mesh = m; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far; mi.visibility_range_end_margin = far * 0.1; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mi)

## a deck of w x d m, th thick, the middle of its top at xf's origin (xf in the parent's space). o:
##   joists  m between joists (0 = none)      kerb  width of its striped kerb (0 = none)
##   plate   m between plate joints (0 = none)      grate  [Rect2 in x, z]: open grating sheets
##   beam    joist height
static func deck(xf: Transform3D, w: float, d: float, th: float, o := {}) -> void:
	if not ON: return
	if _near == null: _near = P532.Kit532.new(); _under = P532.Kit532.new()
	var near := _near; var under := _under
	var hw := w / 2; var hd := d / 2; var kb: float = o.get("kerb", 0.0); var bh: float = o.get("beam", 0.2)
	var turned := Basis(Vector3.UP, PI / 2)            # draws along x instead of z
	var js: float = o.get("joists", 0.0)
	if js > 0.0:
		var inset := 0.1; var y := -th - bh / 2
		for s: float in [-1.0, 1.0]:      # the edge channels, backs outward
			_run(under, xf * Transform3D(Basis.IDENTITY if s > 0 else Basis(Vector3.UP, PI), Vector3(s * (hw - inset), y, 0)), _c(0.1, bh), d - 0.1)
			_run(under, xf * Transform3D(Basis(Vector3.UP, -PI / 2 * s), Vector3(0, y, s * (hd - inset))), _c(0.1, bh), w - 0.1)
		var along_x := w <= d                          # joists span the short way
		var span := (w if along_x else d) - 0.3; var long := (d if along_x else w)
		var n := maxi(1, roundi(long / js) - 1)
		for i in n:
			var p := -long / 2 + long * (i + 1) / (n + 1)
			var at := Vector3(0, y, p) if along_x else Vector3(p, y, 0)
			_run(under, xf * Transform3D(turned if along_x else Basis.IDENTITY, at), _i(0.12, bh - 0.02), span, false)
			for s: float in [-1.0, 1.0]:               # two bolts through the edge channel at each joist
				for g: float in [-0.04, 0.04]:
					if along_x: _bolt(near, xf, Vector3(s * (hw - inset + 0.05), y + g, p), Vector3(s, 0, 0), 0.02)
					else: _bolt(near, xf, Vector3(p, y + g, s * (hd - inset + 0.05)), Vector3(0, 0, s), 0.02)
	if kb > 0.0 and o.has("rim"):                      # kerbs on some sides only: [along x (0) or z (1), side -1 / 1, length]
		for q in o.rim:
			var len: float = q[2]; var n := maxi(1, roundi((len - 0.3) / 0.75)); var sd: float = q[1]
			for i in n + 1:
				var u := lerpf(-len / 2 + 0.15, len / 2 - 0.15, float(i) / n)
				var out := Vector3(0, 0, sd) if q[0] == 0 else Vector3(sd, 0, 0)
				var a := (Vector3(u, 0, 0) if q[0] == 0 else Vector3(0, 0, u)) + out * (hd if q[0] == 0 else hw)
				_bolt(near, xf, a + Vector3(0, float(o.rim_y), 0), Vector3.UP, 0.026)
				_bolt(near, xf, a + out * kb / 2 + Vector3(0, float(o.rim_y) - 0.11, 0), out, 0.024)
	elif kb > 0.0:                                     # the striped kerb: top 3 cm over the deck, kb wide, centred on its edge
		for s: float in [-1.0, 1.0]:
			for q in [[w, 0], [d, 1]]:
				var len: float = q[0]; var n := maxi(1, roundi((len - 0.5) / 0.75))
				for i in n + 1:
					var u := lerpf(-len / 2 + 0.36, len / 2 - 0.36, float(i) / n)
					var a := Vector3(u, 0.03, s * hd) if q[1] == 0 else Vector3(s * hw, 0.03, u)
					var out := Vector3(0, 0, s) if q[1] == 0 else Vector3(s, 0, 0)
					_bolt(near, xf, a, Vector3.UP, 0.03)
					_bolt(near, xf, a + out * kb / 2 - Vector3(0, 0.11, 0), out, 0.026)
		for sx: float in [-1.0, 1.0]:                  # a shoe over each corner
			for sz: float in [-1.0, 1.0]:
				var c := Vector3(sx * hw, -0.08, sz * hd); var t := 0.012
				near.boxt("a", xf * Transform3D(Basis.IDENTITY, c), Vector3(kb + t * 2, 0.22 + t * 2, kb + t * 2), 0.014)
				for ax in 2:                           # its arms along both sides
					var ar := Vector3(-sx, 0, 0) if ax == 0 else Vector3(0, 0, -sz)
					var sz3 := Vector3(0.12, 0.22 + t * 1.6, kb + t * 1.6) if ax == 0 else Vector3(kb + t * 1.6, 0.22 + t * 1.6, 0.12)
					near.boxt("a", xf * Transform3D(Basis.IDENTITY, c + ar * (kb / 2 + 0.045)), sz3, 0.01)
					_bolt(near, xf, c + ar * (kb / 2 + 0.05) + Vector3(0, 0.12, 0), Vector3.UP, 0.024)
	var ps: float = o.get("plate", 0.0)
	if ps > 0.0:
		var e := kb / 2 + 0.01
		var nx := maxi(1, roundi(w / ps)); var nz := maxi(1, roundi(d / ps))
		for i in range(1, nz): _strap(near, xf, Vector3(0, 0, -hd + d * i / nz), true, w - e * 2)
		for i in range(1, nx):
			for j in nz:                               # between the long straps
				var z0 := -hd + d * j / nz + (e if j == 0 else 0.05); var z1 := -hd + d * (j + 1) / nz - (e if j == nz - 1 else 0.05)
				_strap(near, xf, Vector3(-hw + w * i / nx, 0, (z0 + z1) / 2), false, z1 - z0)
	for r: Rect2 in o.get("grate", []): _sheet(near, xf, r)

## a flat strap over a plate joint, bolted either side of the joint
static func _strap(k, xf: Transform3D, at: Vector3, along_x: bool, len: float) -> void:
	_run(k, xf * Transform3D(Basis(Vector3.UP, PI / 2) if along_x else Basis.IDENTITY, at), _flat(0.09, 0.006), len)
	var n := maxi(1, roundi((len - 0.2) / 0.32))
	for i in n + 1:
		var u := lerpf(-len / 2 + 0.1, len / 2 - 0.1, float(i) / n)
		_csk(k, xf, at + (Vector3(u, 0.006, 0) if along_x else Vector3(0, 0.006, u)), 0.022)

## one grating panel lying on the deck: the sheet, and a flat bar frame round it with a bolt at every corner
static func _sheet(k, xf: Transform3D, r: Rect2) -> void:
	var c := r.get_center(); var x0 := r.position.x; var x1 := r.end.x; var z0 := r.position.y; var z1 := r.end.y
	if _sh.is_empty(): _sh = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedFloat32Array(), PackedInt32Array()]
	var swap := r.size.x < r.size.y                    # the bars run the short way
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var tg := PackedFloat32Array()
	var up := xf.basis.y.normalized(); var t := (xf.basis.z if swap else xf.basis.x).normalized()
	var bi := (xf.basis.x if swap else xf.basis.z).normalized(); var sg := signf(up.cross(t).dot(bi))
	for q in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
		v.append(xf * Vector3(q.x, LIFT, q.y)); n.append(up)
		var l: Vector2 = q - r.position
		uv.append(Vector2(l.y, l.x) if swap else l)
		tg.append_array(PackedFloat32Array([t.x, t.y, t.z, sg]))
	var base: int = _sh[0].size()
	for i in ([0, 2, 1, 0, 3, 2] if (v[2] - v[0]).cross(v[1] - v[0]).dot(up) < 0.0 else [0, 1, 2, 0, 2, 3]): _sh[4].append(base + i)
	_sh[0].append_array(v); _sh[1].append_array(n); _sh[2].append_array(uv); _sh[3].append_array(tg)
	for s: float in [-1.0, 1.0]:
		_run(k, xf * Transform3D(Basis.IDENTITY, Vector3(c.x + s * (r.size.x / 2 - 0.02), 0, c.y)), _flat(0.05, LIFT + 0.006), r.size.y)
		_run(k, xf * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(c.x, 0, c.y + s * (r.size.y / 2 - 0.02))), _flat(0.05, LIFT + 0.005), r.size.x)
		for g: float in [-1.0, 1.0]: _csk(k, xf, Vector3(c.x + s * (r.size.x / 2 - 0.1), LIFT, c.y + g * (r.size.y / 2 - 0.1)), 0.034)

static func grating() -> ShaderMaterial:
	if _grate == null:
		_grate = ShaderMaterial.new(); _grate.shader = load("res://scripts/level/g634/grating.gdshader")
	return _grate

## the maintenance ring round the tower: four slabs, o = the middle of the ring at floor height
static func ring(parent: Node3D, o: Vector3, w_in: float, w_out: float, steel: Material) -> void:
	if not ON: return
	var m := (w_in + w_out) * 0.5; var b := w_out - w_in; var h := w_out - 0.06
	for s: float in [-1.0, 1.0]:
		deck(Transform3D(Basis.IDENTITY, o + Vector3(0, 0, s * m)), w_out * 2, b, 0.3, { joists = 1.1, beam = 0.16,
			grate = [Rect2(-h, -b / 2 + 0.06, h - 0.02, b - 0.12), Rect2(0.02, -b / 2 + 0.06, h - 0.02, b - 0.12)] })
		deck(Transform3D(Basis.IDENTITY, o + Vector3(s * m, 0, 0)), b, w_in * 2, 0.3, { joists = 1.3, beam = 0.16, grate = [Rect2(-b / 2 + 0.06, -w_in + 0.03, b - 0.12, w_in * 2 - 0.06)] })
	flush(parent, steel)

## one step of the spiral (basis as obox takes it), `top` = the middle of its top
static func step(b: Basis, top: Vector3, w: float, len: float, th := 0.16) -> void:
	if not ON: return
	if b.determinant() < 0.0: b.x = -b.x
	deck(Transform3D(b, top), w, len, th, { joists = 0.6, beam = 0.1, grate = [Rect2(-w / 2 + 0.03, -len / 2 + 0.03, w - 0.06, len - 0.06)] })
