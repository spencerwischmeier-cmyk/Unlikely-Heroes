extends RefCounted
## story570: what the story beats show Vesk holds up close (areas/y_story30.gd). PC only; `--no-story570` = the old boxes.
##   pile    the OUTBOUND pallets at the Crane Yard: the straps were solid orange walls round the load, the planter stood
##           inside a plain white cube with the lamp posts stuck through it, and the benches were loose boards. Now two
##           slatted pallets, two benches stacked seat to seat, a street clock and a bundle of lamps on chocks, and a planter
##           in shrink film, held by bands that run over the load.
##   board   the Foreman's work-site notices: posts with feet and caps, a framed ply back, clips
##   lunch   the crew bots' lunch box: a tin with a domed lid, a seam, latches and a wire handle
## The same things in the same places and colours; colliders, notices, tags and the tea house sign's lettering are untouched.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const Props := preload("res://scripts/cutscene/props.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-story570") and preload("res://scripts/device.gd").tier() == "pc"

static func _t(at: Vector3, rot := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(rot), at)

# ------------------------------------------------------------------ the outbound pile
static func pile(n: Node3D) -> void:
	var k := P532.Kit532.new(); _pallet(k, -1.3)
	var bench := _bench(); k.add(bench, _t(Vector3(-1.3, 0.16, 0)))
	k.add(bench, _t(Vector3(-1.3, 1.11, 0), Vector3(PI, 0, 0)))      # the second one upside down on the first
	k.add(_clock(), _t(Vector3(-0.3, 1.19, 0), Vector3(0, 0, PI / 2)))
	for x in [-1.8, -0.8]: _band(k, x, [Vector2(1.08, 0.12), Vector2(0.36, 1.12), Vector2(0.1, 1.28), Vector2(-0.1, 1.28), Vector2(-0.36, 1.12), Vector2(-1.08, 0.12)])
	for x in [-1.66, -0.94]: k.box("wood", Vector3(x, 0.72, 1.06), Vector3(0.07, 1.2, 0.05), 0.008)      # stakes for the shipping tag's board
	k.box("wood", Vector3(-1.3, 0.95, 1.11), Vector3(0.86, 0.54, 0.025), 0.006)
	_put(n, k)      # a pallet at a time: the camera's see-through hides whole meshes
	k = P532.Kit532.new(); _pallet(k, 1.3)
	# three street lamps: two on chocks, one in the groove between them
	var lamp := _lamp()
	for l in [[0.27, 0.33], [0.27, 0.63], [0.45, 0.48]]: k.add(lamp, _t(Vector3(-0.02, l[0], l[1]), Vector3(-PI / 2, 0, -PI / 2)))
	for x in [0.45, 2.0]: k.box("wood", Vector3(x, 0.17, 0.48), Vector3(0.1, 0.05, 0.62), 0.008)
	_planter(k, Vector3(1.9, 0.16, -0.45))
	_band(k, 0.75, [Vector2(1.08, 0.12), Vector2(0.72, 0.42), Vector2(0.56, 0.53), Vector2(0.4, 0.53), Vector2(0.16, 0.36), Vector2(0.06, 0.13)])
	_band(k, 1.6, [Vector2(0.07, 0.12), Vector2(0.075, 0.7), Vector2(0.06, 1.33), Vector2(0.0, 1.385), Vector2(-0.9, 1.385), Vector2(-0.96, 1.33), Vector2(-0.975, 0.7), Vector2(-0.97, 0.12)])
	# stakes the tea house sign leans on
	for x in [0.8, 2.0]:
		k.boxt("wood", _t(Vector3(x, 0.52, 0.98), Vector3(-0.18, 0, 0)), Vector3(0.07, 0.98, 0.05), 0.008)
	k.tube("iron", [Vector3(0.55, 0.935, 0.94), Vector3(1.4, 0.935, 0.94), Vector3(2.25, 0.935, 0.94)], 0.028, 12)
	_put(n, k)

static func _put(n: Node3D, k) -> void:
	P532._put(n, k.meshes(), {
		pallet = Props._mat("s30pallet", Color(0.6, 0.46, 0.28), 0.0, 0.9), strap = Props._mat("s30strap", Color(0.9, 0.5, 0.12), 0.0, 0.6),
		film = Props._mat("s30film", Color(0.85, 0.88, 0.9), 0.0, 0.3), wood = Props._mat("wood", Color(0.55, 0.34, 0.2), 0.0, 0.8),
		iron = Props._mat("iron", Color(0.16, 0.2, 0.22), 0.6, 0.45), brass = Props._mat("brass", Color(0.82, 0.62, 0.28), 0.85, 0.35),
		face = Props._mat("clockface", Color(0.96, 0.94, 0.86), 0.0, 0.5), glass = Props._mat("lampglass", Color(1, 0.92, 0.7), 0.0, 0.2),
		pot = Props._mat("pot", Color(0.7, 0.36, 0.24), 0.0, 0.8), leaf = Props._mat("leaf", Color(0.3, 0.55, 0.28), 0.0, 0.9),
		leaf2 = Props._mat("leaf2", Color(0.38, 0.64, 0.32), 0.0, 0.9) })

## 2.4 x 0.16 x 2.2: boards on three runners
static func _pallet(k, px: float) -> void:
	for i in 9: k.box("pallet", Vector3(px, 0.147, lerpf(-1.0, 1.0, i / 8.0)), Vector3(2.4, 0.026, 0.19), 0.005, 1)
	for x in [-1.12, 0.0, 1.12]: k.box("pallet", Vector3(px + x, 0.08, 0), Vector3(0.1, 0.108, 2.16), 0.006, 1)
	for z in [-1.0, 0.0, 1.0]: k.box("pallet", Vector3(px, 0.013, z), Vector3(2.36, 0.026, 0.16), 0.005, 1)
	for x in [-1.12, 0.0, 1.12]:
		for i in [0, 4, 8]: k.turn("iron", [[0.009, 0.0], [0.007, 0.003], [0.0, 0.003]], _t(Vector3(px + x, 0.16, lerpf(-1.0, 1.0, i / 8.0))), 8)

## cutscene/props.gd's "bench", at the same size: rounded slats on cast ends with feet, arms and a raked back
static func _bench() -> RefCounted:
	var b := P532.Kit532.new()
	for i in 3: b.box("wood", Vector3(0, 0.45, -0.14 + i * 0.14), Vector3(1.5, 0.05, 0.12), 0.014, 3)
	for i in 2: b.box("wood", Vector3(0, 0.66 + i * 0.16, -0.24), Vector3(1.5, 0.12, 0.04), 0.012, 3)
	for x in [-0.65, 0.65]:
		b.tube("iron", [Vector3(x, 0.02, 0.17), Vector3(x, 0.16, 0.12), Vector3(x, 0.32, 0.15), Vector3(x, 0.41, 0.17)], 0.022, 10)
		b.tube("iron", [Vector3(x, 0.02, -0.25), Vector3(x, 0.18, -0.19), Vector3(x, 0.41, -0.21), Vector3(x, 0.66, -0.275), Vector3(x, 0.9, -0.285)], 0.022, 10)
		b.tube("iron", [Vector3(x, 0.4, -0.21), Vector3(x, 0.4, 0.0), Vector3(x, 0.4, 0.19)], 0.02, 10)
		b.tube("iron", [Vector3(x, 0.12, 0.13), Vector3(x, 0.2, -0.03), Vector3(x, 0.12, -0.2)], 0.013, 8)
		for z in [0.17, -0.25]: b.turn("iron", [[0.04, 0.0], [0.04, 0.012], [0.024, 0.03], [0.0, 0.03]], _t(Vector3(x, 0, z)), 14)
		for i in 3: b.turn("iron", [[0.014, 0.0], [0.01, 0.007], [0.0, 0.009]], _t(Vector3(x, 0.474, -0.14 + i * 0.14)), 10)
	return b

## the "clock": a fluted post, a brass case with a bezel, hour marks and tapered hands (still at nine o'clock)
static func _clock() -> RefCounted:
	var b := P532.Kit532.new()
	b.turn("iron", [[0.13, 0.0], [0.13, 0.05], [0.09, 0.09], [0.07, 0.14], [0.055, 0.2], [0.05, 1.5], [0.07, 1.53], [0.07, 1.57], [0.05, 1.6], [0.045, 1.7]], _t(Vector3.ZERO), 20)
	for s in [0.0, PI]:
		var xf := _t(Vector3(0, 2.1, 0), Vector3(0, s, 0)) * _t(Vector3.ZERO, Vector3(PI / 2, 0, 0))      # +y = out of the dial
		b.turn("brass", [[0.4, 0.0], [0.42, 0.02], [0.42, 0.07], [0.41, 0.092], [0.385, 0.1], [0.365, 0.092], [0.358, 0.075]], xf, 48)
		b.turn("face", [[0.362, 0.078], [0.0, 0.082]], xf, 48)
		for i in 12:
			var big := i % 3 == 0
			b.boxt("iron", xf * _t(Vector3.ZERO, Vector3(0, TAU * i / 12.0, 0)) * _t(Vector3(0, 0.081, 0.305)), Vector3(0.022 if big else 0.012, 0.006, 0.07 if big else 0.045), 0.002)
		b.boxt("iron", xf * _t(Vector3(0, 0.09, -0.11)), Vector3(0.022, 0.006, 0.27), 0.003)
		b.boxt("iron", xf * _t(Vector3(-0.075, 0.095, 0)), Vector3(0.2, 0.006, 0.03), 0.003)
		b.turn("brass", [[0.028, 0.082], [0.026, 0.104], [0.0, 0.108]], xf, 16)
	b.turn("iron", [[0.05, 0.0], [0.03, 0.04], [0.035, 0.06], [0.0, 0.1]], _t(Vector3(0, 2.51, 0)), 16)
	return b

## the "lamp": a turned post with a stepped foot, a curved arm and a globe in a collar
static func _lamp() -> RefCounted:
	var b := P532.Kit532.new()
	b.turn("iron", [[0.0, 0.0], [0.16, 0.0], [0.16, 0.05], [0.13, 0.08], [0.12, 0.2], [0.09, 0.24], [0.075, 0.3], [0.06, 2.0], [0.075, 2.02], [0.075, 2.06], [0.055, 2.08], [0.045, 2.56], [0.03, 2.6], [0.0, 2.61]], _t(Vector3.ZERO), 20)
	b.tube("iron", [Vector3(0, 2.36, 0), Vector3(0.12, 2.5, 0), Vector3(0.3, 2.55, 0), Vector3(0.42, 2.52, 0), Vector3(0.44, 2.46, 0)], 0.02, 10)
	b.turn("iron", [[0.0, 0.03], [0.03, 0.03], [0.05, 0.0], [0.1, -0.03], [0.1, -0.055], [0.06, -0.055]], _t(Vector3(0.44, 2.47, 0)), 20)
	var ball := []
	for i in 13: ball.append([cos(-PI / 2 + PI * i / 12.0) * 0.15, sin(-PI / 2 + PI * i / 12.0) * 0.15])
	b.turn("glass", ball, _t(Vector3(0.44, 2.3, 0)), 24)
	return b

## the potted bush in shrink film: the film is pulled in round the pot and the bush sticks out of the top
static func _planter(k, at: Vector3) -> void:
	var cols := 65; var prof := [[0.47, 0.0], [0.485, 0.05], [0.47, 0.35], [0.475, 0.7], [0.485, 1.0], [0.47, 1.14], [0.43, 1.2], [0.36, 1.215], [0.3, 1.19]]
	var ring := func(r: float, y: float, c: int) -> Vector3:
		var a := TAU * c / (cols - 1); var ca := cos(a); var sa := sin(a)
		var sq := pow(pow(absf(ca), 5.0) + pow(absf(sa), 5.0), -0.2)      # a square with round corners
		var pull := sin(a * 3.0 + y * 5.0) * 0.5 + sin(a * 7.0 - y * 9.0) * 0.3 + sin(a * 12.0 + y * 3.0) * 0.2
		return Vector3(ca * sq * r, y, sa * sq * r) + Vector3(ca, 0, sa) * pull * 0.014
	var vs := PackedVector3Array(); var ns := PackedVector3Array(); var rows := []
	for i in prof.size() - 1:
		for s in 4: rows.append([lerpf(prof[i][0], prof[i + 1][0], s / 4.0), lerpf(prof[i][1], prof[i + 1][1], s / 4.0)])
	rows.append(prof[-1])
	for i in rows.size():
		var a: Array = rows[maxi(i - 1, 0)]; var b: Array = rows[mini(i + 1, rows.size() - 1)]
		for c in cols:
			vs.append(at + ring.call(rows[i][0], rows[i][1], c))
			var up: Vector3 = ring.call(b[0], b[1], c) - ring.call(a[0], a[1], c); var round: Vector3 = ring.call(rows[i][0], rows[i][1], c + 1) - ring.call(rows[i][0], rows[i][1], c - 1)
			ns.append(up.cross(round).normalized())
	k._grid("film", vs, ns, cols)
	k.turn("pot", [[0.32, 0.95], [0.4, 1.12], [0.42, 1.12], [0.42, 1.18], [0.37, 1.18], [0.36, 1.13], [0.0, 1.13]], _t(at), 28)
	var rng := RandomNumberGenerator.new(); rng.seed = 570
	for e in [["leaf", Vector3(0, 1.2, 0), 0.36, 150], ["leaf2", Vector3(0.12, 1.42, 0.05), 0.25, 100]]:
		var c: Vector3 = at + e[1]
		for i in e[3]:
			var d := Vector3(rng.randfn(), absf(rng.randfn()) * 0.9 - 0.05, rng.randfn()).normalized()
			_leaf(k, e[0], c + d * float(e[2]) * rng.randf_range(0.55, 0.95), (d + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.1, 0.7), rng.randf_range(-0.5, 0.5))).normalized(), rng.randf_range(0.13, 0.2), d)

## one leaf, folded along its rib, curling down at the tip; both faces
static func _leaf(k, m: String, at: Vector3, dir: Vector3, l: float, out: Vector3) -> void:
	var side := dir.cross(out)
	if side.length() < 0.05: side = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.UP)
	side = side.normalized(); var up := side.cross(dir).normalized()
	if up.dot(out) < 0.0: up = -up
	for f in [1.0, -1.0]:
		var vs := PackedVector3Array(); var ns := PackedVector3Array()
		for s in [[0.0, 0.02, 0.0], [0.35, 0.24, 0.05], [0.7, 0.2, 0.02], [1.0, 0.01, -0.12]]:
			for w in [-1.0, 0.0, 1.0]:
				vs.append(at + dir * s[0] * l + side * w * s[1] * l + up * (s[2] + absf(w) * s[1] * 0.35) * l)
				ns.append(((up * f + side * -w * 0.3 * f) * 0.6 + out * 0.6).normalized() if f > 0.0 else (-up + out * 0.3).normalized())
		k._grid(m, vs, ns, 3)

## a flat band 5 cm wide over the load along `path` (z, y), with a buckle on its first run
static func _band(k, x: float, path: Array) -> void:
	for face in [1.0, -1.0]:
		var vs := PackedVector3Array(); var ns := PackedVector3Array()
		for i in path.size():
			var t: Vector2 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var o := Vector3(0, -t.x, t.y)      # walks from +z up over to -z: left of the way is out
			for sx in [-0.026, 0.026]: vs.append(Vector3(x + sx, path[i].y, path[i].x) + o * (0.004 if face > 0.0 else 0.0)); ns.append(o * face)
		k._grid("strap", vs, ns, 2)
	var a: Vector2 = path[0]; var b: Vector2 = path[1]; var d := (b - a).normalized(); var mid := a.lerp(b, 0.42)
	var xf := Transform3D(Basis(Vector3.RIGHT, Vector3(0, d.y, d.x), Vector3.RIGHT.cross(Vector3(0, d.y, d.x))), Vector3(x, mid.y, mid.x))
	k.boxt("iron", xf, Vector3(0.075, 0.09, 0.022), 0.006)
	k.boxt("iron", xf * _t(Vector3(0, 0.03, 0.018)), Vector3(0.05, 0.075, 0.012), 0.005)

# ------------------------------------------------------------------ the notice boards
static func board(n: Node3D) -> void:
	var k := P532.Kit532.new()
	for x in [-0.62, 0.62]:
		k.box("post", Vector3(x, 1.15, -0.08), Vector3(0.09, 2.3, 0.09), 0.014, 3)
		k.box("post", Vector3(x, 0.012, -0.08), Vector3(0.22, 0.024, 0.22), 0.007)
		k.prism("post", 4, 0.085, [[1.0, 0.0], [1.0, 0.014], [0.55, 0.045], [0.02, 0.055]], Vector3(x, 2.295, -0.08), PI / 4)
		for b in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: k.prism("post", 6, 0.016, [[1.0, 0.0], [1.0, 0.012], [0.8, 0.016], [0.02, 0.016]], Vector3(x + b.x * 0.082, 0.024, -0.08 + b.y * 0.082))
	k.box("ply", Vector3(0, 1.35, -0.058), Vector3(1.36, 1.7, 0.05), 0.008)
	for y in [0.53, 2.17]: k.box("post", Vector3(0, y, -0.04), Vector3(1.16, 0.045, 0.05), 0.01)
	k.box("yellow", Vector3(0, 0.3, -0.06), Vector3(1.4, 0.16, 0.12), 0.022, 3)
	k.box("yellow", Vector3(0, 2.26, -0.06), Vector3(1.4, 0.08, 0.14), 0.022, 3)
	for x in [-0.62, 0.62]: k.turn("post", [[0.026, 0.0], [0.026, 0.01], [0.018, 0.018], [0.0, 0.02]], _t(Vector3(x, 0.3, 0.0), Vector3(PI / 2, 0, 0)), 14)
	P532._put(n, k.meshes(), { post = Props._mat("s30post", Color(0.22, 0.22, 0.24), 0.5, 0.5), ply = Props._mat("s30ply", Color(0.62, 0.5, 0.34), 0.0, 0.85), yellow = Props._mat("s30yel", Color(0.95, 0.72, 0.12), 0.1, 0.5) })

# ------------------------------------------------------------------ the lunch box, 0.36 x 0.27 x 0.22
static func lunch(n: Node3D) -> void:
	var k := P532.Kit532.new()
	k.box("tin", Vector3(0, 0.076, 0), Vector3(0.36, 0.152, 0.22), 0.02, 3)
	var vs := PackedVector3Array(); var ns := PackedVector3Array()      # the lid: half a barrel
	for i in 17:
		var a := PI * i / 16.0; var o := Vector3(0, sin(a) * 1.25, cos(a)).normalized()
		for x in [-0.18, 0.18]: vs.append(Vector3(x, 0.152 + sin(a) * 0.088, cos(a) * 0.11)); ns.append(o)
	k._grid("tin", vs, ns, 2)
	for x in [-1.0, 1.0]:
		vs = PackedVector3Array(); ns = PackedVector3Array()
		for i in 17:
			var a := PI * i / 16.0
			vs.append(Vector3(x * 0.18, 0.152, cos(a) * 0.11)); vs.append(Vector3(x * 0.18, 0.152 + sin(a) * 0.088, cos(a) * 0.11)); ns.append(Vector3(x, 0, 0)); ns.append(Vector3(x, 0, 0))
		k._grid("tin", vs, ns, 2)
		var rim := []
		for i in 13: rim.append(Vector3(x * 0.178, 0.152 + sin(PI * i / 12.0) * 0.087, cos(PI * i / 12.0) * 0.109))
		k.tube("tin", rim, 0.005, 8)
		k.box("post", Vector3(x * 0.1, 0.155, 0.113), Vector3(0.036, 0.05, 0.01), 0.003)      # latches
		k.tube("post", [Vector3(x * 0.1 - 0.014, 0.172, 0.12), Vector3(x * 0.1, 0.176, 0.123), Vector3(x * 0.1 + 0.014, 0.172, 0.12)], 0.0035, 8)
		k.box("post", Vector3(x * 0.075, 0.241, 0), Vector3(0.03, 0.01, 0.03), 0.004)
	k.box("post", Vector3(0, 0.152, 0), Vector3(0.366, 0.007, 0.226), 0.003)      # the seam
	k.tube("post", [Vector3(-0.075, 0.243, 0), Vector3(-0.07, 0.27, 0), Vector3(-0.045, 0.283, 0), Vector3(0.045, 0.283, 0), Vector3(0.07, 0.27, 0), Vector3(0.075, 0.243, 0)], 0.005, 10)
	k.tube("post", [Vector3(-0.045, 0.283, 0), Vector3(0, 0.284, 0), Vector3(0.045, 0.283, 0)], 0.011, 12)
	P532._put(n, k.meshes(), { tin = Props._mat("s30tin", Color(0.75, 0.2, 0.15), 0.4, 0.4), post = Props._mat("s30post", Color(0.22, 0.22, 0.24), 0.5, 0.5) })
