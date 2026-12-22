extends RefCounted
## use501: the fight spaces' working pieces (hazards/kinds.gd, pylon_kinds.gd) hold up close. PC only; `--no-use501` = off.
## The breakable cover, the hanging cargo and its jib, the pylon's counterweight and the cable junction were bare sharp
## boxes. Every box in them now has rounded edges (same size), and each gets the parts such a thing has: plank seams,
## straps and corner caps on wood, ribs and bolts on steel, lifting loops on concrete, slings from the crate to its hook,
## a brace under the jib, a door with hinges and louvres on the junction.
## Looks only: collision, hit points, the warning lamps, rings and stripes, colours and timing are untouched.
## Meshes are built once per look and shared; the parts hang under the piece they belong to, so they break off with it.
const Device := preload("res://scripts/device.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
const Look := preload("res://scripts/level/hazards/look.gd")
const P589 := preload("res://scripts/level/pop589/pop589.gd")
const STEEL := "metal:#3a3f48"
const SEAM := "rubber:#1c1e22"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-use501") and Device.tier() == "pc"
static var _box := {}
static var _kits := {}

## hazards' boxes: the same box with rounded edges
static func box(size: Vector3) -> Mesh:
	if not ON: return Look.box(size)
	var k := str(size)
	if not _box.has(k):
		var s := J500.Shapes500.new()
		s.box("m", Vector3.ZERO, size, clampf(minf(size.x, minf(size.y, size.z)) * 0.14, 0.004, 0.045))
		_box[k] = s.meshes().m
	return _box[k]

static func _put(id: String, to: Node3D, make: Callable, at := Vector3.ZERO) -> void:
	if not ON: return
	if not _kits.has(id):
		var s := J500.Shapes500.new(); make.call(s); _kits[id] = s.meshes()
	for key in _kits[id]:
		var mi: MeshInstance3D = Look.piece(to, _kits[id][key], Look.mat(key), at, id.begins_with("jib"))      # small parts throw no shadow of their own
		if not id.begins_with("jib"):
			mi.visibility_range_end = 70.0      # a corner cap is about two pixels by then
			P589.soft(mi)      # the straps, ribs and rails are more: 8 to 18

static func _bolt(s, at: Vector3, face: Vector3, r := 0.02) -> void:
	var b := Basis(Quaternion(Vector3.UP, face)) if face.dot(Vector3.UP) > -0.99 else Basis(Vector3.RIGHT, PI)
	s.turn(STEEL, [[r, -0.004], [r, r * 0.45], [r * 0.7, r * 0.75], [0.0, r * 0.75]], Transform3D(b, at), 6)

## what a block of this material and size wears, round its own center
static func dress(to: Node3D, key: String, size: Vector3, at := Vector3.ZERO) -> void:
	_put("%s|%s" % [key, size], to, func(s): _dress(s, key, size), at)

static func _dress(s, key: String, z: Vector3) -> void:
	var h := z * 0.5
	match key.get_slice(":", 0):
		"wood":
			for i in 2:      # plank seams, all the way round
				s.box(SEAM, Vector3(0, -h.y + z.y * (i + 1) / 3.0, 0), Vector3(z.x + 0.004, 0.009, z.z + 0.004), 0.002, 1)
			for x in [-0.27, 0.27]:
				s.box(STEEL, Vector3(x * z.x, 0, 0), Vector3(0.06, z.y + 0.02, z.z + 0.02), 0.006, 1)
				for sz in [-1.0, 1.0]:
					for sy in [-0.3, 0.3]: _bolt(s, Vector3(x * z.x, sy * z.y, sz * (h.z + 0.01)), Vector3(0, 0, sz), 0.014)
			_caps(s, h)
		"cloth":             # a bale: two webbing straps with a buckle each
			for x in [-0.25, 0.25]:
				s.box(SEAM, Vector3(x * z.x, 0, 0), Vector3(0.05, z.y + 0.014, z.z + 0.014), 0.006, 1)
				for sz in [-1.0, 1.0]: s.box(STEEL, Vector3(x * z.x, z.y * 0.18, sz * (h.z + 0.012)), Vector3(0.075, 0.055, 0.016), 0.006, 1)
		"stone":             # cast concrete: a drip groove, bolt sockets, lifting loops
			s.box(SEAM, Vector3(0, -h.y + 0.1, 0), Vector3(z.x + 0.004, 0.014, z.z + 0.004), 0.002, 1)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]: _bolt(s, Vector3(sx * z.x * 0.36, z.y * 0.2, sz * h.z), Vector3(0, 0, sz), 0.03)
				var x: float = sx * z.x * 0.4
				s.tube(STEEL, [Vector3(x, h.y - 0.02, -0.07), Vector3(x, h.y + 0.05, -0.05), Vector3(x, h.y + 0.075, 0), Vector3(x, h.y + 0.05, 0.05), Vector3(x, h.y - 0.02, 0.07)], 0.013, 6)
		"hazard": pass       # stripes stay plain: they are the warning
		_:                   # steel: ribs in its own paint, a kick rail, bolts
			var n := maxi(2, int(z.x / 0.42))
			for i in n + 1:
				var x := lerpf(-h.x + 0.07, h.x - 0.07, float(i) / n)
				for sz in [-1.0, 1.0]:
					s.box(key, Vector3(x, 0, sz * (h.z + 0.004)), Vector3(0.055, z.y * 0.9, 0.03), 0.01, 1)
					for sy in [-0.36, 0.36]: _bolt(s, Vector3(x, sy * z.y, sz * (h.z + 0.019)), Vector3(0, 0, sz), 0.013)
			s.box(STEEL, Vector3(0, -h.y + 0.035, 0), Vector3(z.x + 0.03, 0.05, z.z + 0.03), 0.01, 1)

static func _caps(s, h: Vector3) -> void:
	var c := minf(0.13, minf(h.x, minf(h.y, h.z)) * 0.5)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]: s.box(STEEL, Vector3(sx, sy, sz) * (h - Vector3.ONE * (c * 0.5 - 0.012)), Vector3.ONE * c, 0.014)

## the hanging cargo: its crate's fittings and slings on `crate`, the jib's on `host`
static func cargo(host: Node3D, crate: Node3D, key: String, side: Vector3, arm_y: float, post_key: String) -> void:
	if not ON: return
	dress(crate, key, Vector3(1.4, 1.2, 1.4), Vector3(0, 0.6, 0))
	_put("sling", crate, func(s):
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				s.tube(STEEL, [Vector3(sx * 0.6, 1.17, sz * 0.6), Vector3(sx * 0.3, 1.36, sz * 0.3), Vector3(0, 1.45, 0)], 0.016, 6)
				s.turn(STEEL, [[0.045, 1.19], [0.045, 1.225], [0.025, 1.24], [0.0, 1.24]], Transform3D(Basis.IDENTITY, Vector3(sx * 0.6, 0, sz * 0.6)), 10)
		s.turn(STEEL, [[0.0, 1.4], [0.05, 1.41], [0.06, 1.45], [0.04, 1.5], [0.0, 1.51]], Transform3D.IDENTITY, 12))
	_put("jib|%s|%s|%.2f" % [post_key, side, arm_y], host, func(s):
		var p := side * 2.6
		var o := Vector3(-side.z, 0, side.x)
		s.tube(post_key, [p + Vector3(0, arm_y - 1.15, 0), p.lerp(side * 1.45, 0.5) + Vector3(0, arm_y - 0.62, 0), side * 1.45 + Vector3(0, arm_y - 0.09, 0)], 0.055, 8)
		for a in [side, -side, o, -o]:
			s.box(STEEL, p + a * 0.19 + Vector3(0, 0.22, 0), Vector3(0.035, 0.2, 0.035) + (a as Vector3).abs() * 0.05, 0.01, 1)
		for sx in [-0.36, 0.36]:
			for sz in [-0.36, 0.36]: _bolt(s, p + Vector3(sx, 0.14, sz), Vector3.UP, 0.035)
		for y in [0.9, arm_y - 1.2]: s.box(STEEL, p + Vector3(0, y, 0), Vector3(0.36, 0.09, 0.36), 0.012, 1))

## the pylon's cable junction: door, hinges, handle, louvres, feet
static func junction(host: Node3D) -> void:
	_put("junction", host, func(s):
		for sz in [-1.0, 1.0]:
			s.box(STEEL, Vector3(0, 0.6, sz * 0.352), Vector3(0.8, 0.84, 0.02), 0.008, 1)
			for y in [0.32, 0.88]: s.turn("metal:#20242a", [[0.0, -0.045], [0.018, -0.045], [0.018, 0.045], [0.0, 0.045]], Transform3D(Basis.IDENTITY, Vector3(-0.405, y, sz * 0.362)), 8)
			s.tube("metal:#20242a", [Vector3(0.33, 0.5, sz * 0.36), Vector3(0.33, 0.52, sz * 0.395), Vector3(0.33, 0.8, sz * 0.395), Vector3(0.33, 0.82, sz * 0.36)], 0.012, 6)
		for sx in [-1.0, 1.0]:
			for i in 5: s.box("metal:#20242a", Vector3(sx * 0.452, 0.42 + i * 0.075, 0), Vector3(0.018, 0.03, 0.42), 0.007, 1)
			for sz in [-0.4, 0.4]: _bolt(s, Vector3(sx * 0.5, 0.12, sz), Vector3.UP, 0.024))
