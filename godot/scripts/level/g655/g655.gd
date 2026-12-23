extends RefCounted
## g655: the loading bays of Depot 7 hold up close (docks/depot.gd). PC only; `--no-g655` = off. dock545 did the shutters
## themselves, the conveyors and the crane towers; this is what stands round them:
##   bays    the striped frame round each shutter gets guide rails the door runs in (they line the opening, where the wall and the
##           stripes flickered through each other), corner plates, bolted shoes and seams, and a steel sill under the door; the
##           wall's trim posts that ran down through the doorways now end on the lintel
##   edges   the piers' deck edges get bolts along the striped lip, corner shoes, and stiffeners and a bottom flange below the light strip
##   crane   the slewing crane's drum was a blurry, dented skin: a clean turned one goes over it, with ribs, flange bolts and a slewing
##           ring; the lattice dock crane's legs get corner angles, splice plates and anchor bolts
## Same places, sizes, colours, colliders and motion; the added steel stands a few centimetres proud and can't be touched.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const G634 := preload("res://scripts/level/g634/g634.gd")
const M := preload("res://scripts/mats.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g655") and preload("res://scripts/device.gd").tier() == "pc"
const NEAR := 40.0
const FAR := 110.0
## g844 (`--no-g844` = off): the drum went at FAR (176 m on a PC) and left a hole between the crane's tower and its jib, and the deck edges
## with it. They stay for longer now, and have far versions.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var G844: bool = not OS.get_cmdline_user_args().has("--no-g844")
static var DRUM_FAR := 185.0 if G844 else FAR
static var EDGE_FAR := 160.0 if G844 else FAR
const I := Transform3D.IDENTITY
static var _cache := {}

static func _keep(key: String, make: Callable) -> Mesh:
	if not _cache.has(key):
		var k := P532.Kit532.new(); make.call(k); _cache[key] = k.meshes().a
		if G844: L511.far(_cache[key])
	return _cache[key]

static func _add(parent: Node3D, mesh: Mesh, mat: Material, xf: Transform3D, far: float) -> void:
	var mi := MeshInstance3D.new(); mi.name = "G655"; mi.mesh = mesh; mi.material_override = mat; mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far; mi.visibility_range_end_margin = far * 0.1; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mi)

static func _pl(k, at: Vector3, size: Vector3, r := 0.01) -> void: k.box("a", at, size, r, 1)

# ------------------------------------------------------------------ loading bays
## the frame of a bay `w` wide in a wall along z (`east` = the open deck is on its +x side): posts 0.9 deep and 0.4 wide either side, the lintel's underside at 5.2
static func bay(L: Node3D, at: Vector3, w: float, east: bool, dark: Material) -> void:
	if not ON: return
	var xf := Transform3D(Basis(Vector3.UP, PI if east else 0.0), at)
	_add(L, _keep("bay%.1f" % w, _bay.bind(w)), dark, xf, FAR)
	_add(L, _keep("bayb%.1f" % w, _bay_bolts.bind(w)), dark, xf, NEAR)

static func _bay(k, w: float) -> void:
	var h := 5.2; var a := w / 2
	for s: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			_pl(k, Vector3(x * 0.33, h / 2 + 0.02, s * (a - 0.008)), Vector3(0.26, h - 0.04, 0.03))      # the lining
			_pl(k, Vector3(x * 0.2, h / 2 + 0.02, s * (a - 0.04)), Vector3(0.028, h - 0.04, 0.09), 0.008)      # the guide the door's edge runs in
			_pl(k, Vector3(x * 0.33, h - 0.008, s * a / 2), Vector3(0.24, 0.03, a - 0.04))      # under the lintel, either side of the door
			# foot shoe round the post, corner plate at the top, a seam plate halfway
			_pl(k, Vector3(x * 0.455, 0.17, s * (a + 0.2)), Vector3(0.03, 0.34, 0.44)); _pl(k, Vector3(x * 0.455, 2.72, s * (a + 0.2)), Vector3(0.02, 0.2, 0.41), 0.006)
			G634._run(k, Transform3D(Basis(Vector3.UP, x * PI / 2), Vector3(x * 0.457, h, s * (a + 0.2))), _corner(x * s), 0.016)
			for z: float in [-w / 6, w / 6]: _pl(k, Vector3(x * 0.455, h + 0.25, z), Vector3(0.02, 0.49, 0.16), 0.006)
		_pl(k, Vector3(0, h / 2 + 0.02, s * (a - 0.004)), Vector3(0.42, h - 0.04, 0.03))
		_pl(k, Vector3(0, 0.05, s * (a + 0.2)), Vector3(1.0, 0.1, 0.5), 0.015)
	_pl(k, Vector3(0.16, 0.036, 0), Vector3(0.6, 0.02, w - 0.04), 0.008)      # the sill, inside the deck's striped lip
	for x: float in [-0.08, -0.03, 0.35, 0.4]: _pl(k, Vector3(x, 0.047, 0), Vector3(0.03, 0.012, w - 0.3), 0.005)

## a corner plate's outline: over the post (0.4 wide) and the end of the lintel; `m` = which way the lintel runs
static func _corner(m: float) -> Array:
	var p := [Vector2(-0.2, -0.45), Vector2(0.18, -0.45), Vector2(0.22, 0.02), Vector2(0.62, 0.06), Vector2(0.62, 0.48), Vector2(-0.2, 0.48)]
	if m > 0.0: return p
	var o := []
	for i in range(p.size() - 1, -1, -1): o.append(Vector2(-p[i].x, p[i].y))
	return o

static func _bay_bolts(k, w: float) -> void:
	var a := w / 2; var h := 5.2
	for s: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			var out := Vector3(x, 0, 0)
			for y: float in [0.1, 0.26]:
				for z: float in [-0.14, 0.14]: G634._bolt(k, I, Vector3(x * 0.47, y, s * (a + 0.2) + z), out, 0.024)
			for y: float in [2.66, 2.78]:
				for z: float in [-0.13, 0.13]: G634._bolt(k, I, Vector3(x * 0.464, y, s * (a + 0.2) + z), out, 0.018)
			for q: Vector2 in [Vector2(0.12, -0.36), Vector2(-0.1, -0.36), Vector2(0.12, -0.1), Vector2(-0.1, -0.1), Vector2(-0.1, 0.36), Vector2(0.12, 0.36), Vector2(-0.33, 0.36), Vector2(-0.33, 0.14), Vector2(-0.1, 0.14)]:
				G634._bolt(k, I, Vector3(x * 0.464, h + q.y, s * (a + 0.2 + q.x)), out, 0.022)
			for y in 8: G634._bolt(k, I, Vector3(x * 0.34, 0.45 + y * 0.62, s * (a - 0.022)), Vector3(0, 0, -s), 0.018)
			for z: float in [0.05, -0.05]:
				for y: float in [0.1, 0.4]: G634._bolt(k, I, Vector3(x * 0.464, h + y, s * w / 6 + z), out, 0.016)
		for i in 4: G634._csk(k, I, Vector3(0.26 if i % 2 else 0.06, 0.046, s * (a - 0.4 - i * 0.55)), 0.026)

## where the wall's trim post at `z` starts: on the ground, or on the lintel when it would stand in a bay's opening [z0, z1]
static func over_bay(z: float, bays: Array) -> float:
	for b in bays: if ON and z > b[0] and z < b[1]: return 5.7
	return 0.0

# ------------------------------------------------------------------ deck edges
## the lip of a deck `r` at height y: [side n/s/w/e, from, to] along the world's x or z
static func edges(L: Node3D, r: Rect2, y: float, sides: Array, dark: Material) -> void:
	if not ON: return
	var c := r.get_center()
	for e in sides:
		var a: float = e[1]; var b: float = e[2]; var mid := (a + b) / 2; var len := b - a
		var yaw: float = { n = PI, s = 0.0, e = PI / 2, w = -PI / 2 }[e[0]]
		var at: Vector3 = { n = Vector3(mid, y, r.position.y), s = Vector3(mid, y, r.end.y), e = Vector3(r.end.x, y, mid), w = Vector3(r.position.x, y, mid) }[e[0]]
		var xf := Transform3D(Basis(Vector3.UP, yaw), at)
		_add(L, _keep("edge%.1f" % len, _edge.bind(len)), dark, xf, EDGE_FAR); _add(L, _keep("edgeb%.1f" % len, _edge_bolts.bind(len)), dark, xf, NEAR)
	for x: float in [r.position.x, r.end.x]:
		for z: float in [r.position.y, r.end.y]:
			if sides.any(func(e): return (e[0] == "n" and z == r.position.y or e[0] == "s" and z == r.end.y) and (absf(e[1] - x) < 0.1 or absf(e[2] - x) < 0.1)):
				_add(L, _keep("shoe", _shoe), dark, Transform3D(Basis.IDENTITY, Vector3(x, y, z)), EDGE_FAR)

## along x, the drop toward +z; the striped lip is 0.3 x 0.22 round (y -0.08), the light strip under it at -0.28
static func _edge(k, len: float) -> void:
	var n := maxi(1, roundi(len / 1.5))
	k.boxt("a", Transform3D(Basis.IDENTITY, Vector3(0, -1.15, 0.045)), Vector3(len, 0.1, 0.11), 0.012)
	k.boxt("a", Transform3D(Basis.IDENTITY, Vector3(0, -0.4, 0.03)), Vector3(len, 0.07, 0.08), 0.01)
	for i in n + 1:
		var x := lerpf(-len / 2 + 0.2, len / 2 - 0.2, float(i) / n)
		k.boxt("a", Transform3D(Basis.IDENTITY, Vector3(x, -0.77, 0.04)), Vector3(0.05, 0.68, 0.1), 0.01)
		k.boxt("a", Transform3D(Basis.IDENTITY, Vector3(x, -0.77, 0.095)), Vector3(0.16, 0.68, 0.018), 0.006)

static func _edge_bolts(k, len: float) -> void:
	var n := maxi(1, roundi((len - 1.0) / 0.75))
	for i in n + 1:
		var x := lerpf(-len / 2 + 0.5, len / 2 - 0.5, float(i) / n)
		G634._bolt(k, I, Vector3(x, 0.03, 0.03), Vector3.UP, 0.024); G634._bolt(k, I, Vector3(x, -0.08, 0.15), Vector3(0, 0, 1), 0.024)
	n = maxi(1, roundi(len / 1.5))
	for i in n + 1:
		var x := lerpf(-len / 2 + 0.2, len / 2 - 0.2, float(i) / n)
		for y: float in [-1.02, -0.52]:
			for d: float in [-0.05, 0.05]: G634._bolt(k, I, Vector3(x + d, y, 0.104), Vector3(0, 0, 1), 0.018)

static func _shoe(k) -> void:
	_pl(k, Vector3(0, -0.08, 0), Vector3(0.33, 0.25, 0.33), 0.016)
	for x: float in [-1.0, 1.0]: _pl(k, Vector3(x * 0.2, -0.08, 0), Vector3(0.12, 0.236, 0.318), 0.012); _pl(k, Vector3(0, -0.08, x * 0.2), Vector3(0.318, 0.236, 0.12), 0.012)
	G634._bolt(k, I, Vector3(0, 0.044, 0), Vector3.UP, 0.03)

# ------------------------------------------------------------------ the slewing crane's drum
## `piv` turns with the crane; the model is `height` tall and stands `s` times its own size, its drum off centre
static func drum(piv: Node3D, height: float, s: float, dark: Material) -> void:
	if not ON: return
	var xf := Transform3D(Basis.from_scale(Vector3.ONE * (height / 12.0)), Vector3((0.3027 - 0.33) * s, 0, 0))
	var navy := M.paint(Color(0.17, 0.19, 0.24)); var white := M.paint(Color(0.83, 0.85, 0.87)); var orange := M.paint(Color(0.8, 0.33, 0.06))
	_add(piv, _keep("drum_navy", _navy), navy, xf, DRUM_FAR); _add(piv, _keep("drum_white", _white), white, xf, DRUM_FAR)
	_add(piv, _keep("drum_orange", func(k): k.turn("a", [[3.2, 2.17], [3.235, 2.18], [3.235, 2.7], [3.2, 2.71]], I, 64)), orange, xf, DRUM_FAR)
	_add(piv, _keep("drum_ring", _ring), dark, xf, DRUM_FAR); _add(piv, _keep("drum_bolts", _drum_bolts), dark, xf, NEAR)

static func _navy(k) -> void:
	k.turn("a", [[3.26, 0.0], [3.3, 0.02], [3.3, 0.18], [3.27, 0.21], [3.12, 0.22], [3.12, 0.97], [3.19, 0.99], [3.19, 1.17], [3.12, 1.19], [3.12, 1.97]], I, 64)
	for i in 24:      # ribs between the hoops
		var b := Basis(Vector3.UP, TAU * i / 24)
		for q: Vector2 in [Vector2(0.595, 0.73), Vector2(1.58, 0.76)]: k.boxt("a", Transform3D(b, b * Vector3(0, q.x, 3.13)), Vector3(0.045, q.y, 0.12), 0.01)

static func _white(k) -> void:
	k.turn("a", [[3.12, 1.96], [3.35, 1.97], [3.375, 1.99], [3.375, 2.13], [3.35, 2.155], [3.2, 2.165]], I, 64)
	k.turn("a", [[3.2, 2.715], [3.255, 2.725], [3.255, 2.79], [3.215, 2.81], [3.21, 2.98], [3.17, 3.1], [3.1, 3.22], [2.98, 3.34], [2.82, 3.45], [2.62, 3.56], [2.4, 3.66], [2.15, 3.76], [1.96, 3.82], [1.82, 3.865]], I, 64)

static func _ring(k) -> void:
	k.turn("a", [[1.84, 3.855], [1.84, 4.0], [1.8, 4.03], [1.62, 4.05], [1.6, 4.07], [1.6, 4.14], [1.545, 4.17], [1.545, 4.28], [1.51, 4.3], [1.51, 4.34], [1.545, 4.36], [1.545, 4.5], [1.5, 4.53], [1.1, 4.55]], I, 64)

static func _drum_bolts(k) -> void:
	for i in 32:
		var d := Vector3(sin(TAU * i / 32), 0, cos(TAU * i / 32))
		G634._bolt(k, I, d * 3.29 + Vector3(0, 1.97, 0), Vector3.DOWN, 0.035); G634._bolt(k, I, d * 3.29 + Vector3(0, 2.155, 0), Vector3.UP, 0.035)
		G634._bolt(k, I, d * 1.71 + Vector3(0, 4.035, 0), Vector3.UP, 0.035)
		if i % 2 == 0: G634._bolt(k, I, d * 3.253 + Vector3(0, 2.757, 0), d, 0.024); G634._bolt(k, I, d * 3.19 + Vector3(0, 1.08, 0), d, 0.028)

# ------------------------------------------------------------------ the lattice dock crane's legs
## beside the model (another pass splits the model itself to turn its top); 13 m tall, legs leaning in as they rise
static func legs(L: Node3D, at: Vector3, yaw: float) -> void:
	if not ON: return
	var xf := Transform3D(Basis(Vector3.UP, yaw), at); var yellow := M.paint(Color(1.0, 0.74, 0.12))
	_add(L, _keep("legs", _legs), yellow, xf, FAR); _add(L, _keep("legs_bolts", _legs_bolts), M.paint(Color(0.2, 0.2, 0.22)), xf, NEAR)

## each leg: its foot's middle and how far it leans in per metre
const LEGS := [[Vector3(1.977, 0.8, 1.149), Vector2(-0.0613, -0.116), Vector2(1, 1)], [Vector3(1.977, 0.8, -1.149), Vector2(-0.0613, 0.116), Vector2(1, -1)],
	[Vector3(-0.73, 0.8, 1.135), Vector2(0.05, -0.113), Vector2(-1, 1)], [Vector3(-0.73, 0.8, -1.135), Vector2(0.05, 0.113), Vector2(-1, -1)]]

static func _leg(l: Array, y: float) -> Transform3D:
	var up := Vector3(l[1].x, 1.0, l[1].y).normalized()
	var x := (Vector3.RIGHT - up * up.x).normalized()
	return Transform3D(Basis(x, up, x.cross(up)), l[0] + Vector3(l[1].x, 1.0, l[1].y) * (y - 0.8))

static func _legs(k) -> void:
	for l in LEGS:
		var o: Vector2 = l[2]; var hx := 0.155; var hz := 0.17
		var m := _leg(l, 2.15); var len := 3.0
		k.boxt("a", m * Transform3D(Basis.IDENTITY, Vector3(o.x * (hx + 0.006), 0, o.y * (hz - 0.045))), Vector3(0.016, len, 0.11), 0.005)      # the outer corner's angle
		k.boxt("a", m * Transform3D(Basis.IDENTITY, Vector3(o.x * (hx - 0.045), 0, o.y * (hz + 0.006))), Vector3(0.11, len, 0.016), 0.005)
		var p := _leg(l, 1.35)      # a splice below the first beam
		k.boxt("a", p * Transform3D(Basis.IDENTITY, Vector3(o.x * (hx + 0.014), 0, 0)), Vector3(0.018, 0.42, hz * 1.9), 0.006)
		k.boxt("a", p * Transform3D(Basis.IDENTITY, Vector3(0, 0, o.y * (hz + 0.014))), Vector3(hx * 1.9, 0.42, 0.018), 0.006)

static func _legs_bolts(k) -> void:
	for l in LEGS:
		var o: Vector2 = l[2]; var p := _leg(l, 1.35)
		for y: float in [-0.15, -0.05, 0.05, 0.15]:
			for u: float in [-0.1, 0.1]:
				G634._bolt(k, I, p * Vector3(o.x * 0.178, y, u), p.basis.x * o.x, 0.018); G634._bolt(k, I, p * Vector3(u, y, o.y * 0.193), p.basis.z * o.y, 0.018)
		var foot := Vector3(l[0].x - l[1].x * 0.8 + 0.01 * o.x, 0.05, l[0].z - l[1].y * 0.8 + 0.01 * o.y)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]: G634._bolt(k, I, foot + Vector3(x * 0.25, 0, z * 0.24), Vector3.UP, 0.03)
