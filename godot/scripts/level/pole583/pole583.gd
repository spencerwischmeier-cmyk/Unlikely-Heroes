extends RefCounted
## pole583: small steel round the docks holds up close (docks/depot.gd _piers_abc and _fuel_line). PC only; `--no-pole583` = off.
##   pole    the power poles that light up as the turbines restart: a stepped foot, bands, climbing pegs, a braced cross arm
##   glass   their insulators: three skirts instead of a plain cylinder
##   post    the red and green signal lamps' posts at the pier corners: a bolted foot, a collar, a cup under the lamp
##   ends    the fuel lines were cut off open: they now turn down into the deck through a flange
## Same places, sizes and colours; wires, lamps and their timing are untouched; no colliders.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pole583") and preload("res://scripts/device.gd").tier() == "pc"
static var _cache := {}

static func _t(at: Vector3, rot := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(rot), at)

static func _once(key: String, fill: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("p583 " + key, func() -> Mesh: var k := P532.Kit532.new(); fill.call(k); return k.meshes().a)   # load614: kept on disk
	return _cache[key]

static func _bolts(k, at: Vector3, r: float, n: int, s: float) -> void:
	for i in n:
		var a := TAU * (i + 0.5) / n
		k.turn("a", [[s, 0.0], [s, s * 0.7], [s * 0.8, s * 0.9], [0.0, s * 0.9]], _t(at + Vector3(cos(a) * r, 0, sin(a) * r)), 6)

## `mi` is the 0.12 to 0.2 m tapered rod, h tall; `arm` the cross arm 0.3 m below its top
static func pole(mi: MeshInstance3D, h: float, arm: MeshInstance3D, dark: Material) -> void:
	if not ON: return
	mi.mesh = _once("pole%.1f" % h, func(k):
		var b := -h / 2.0
		var r := func(y: float) -> float: return lerpf(0.2, 0.12, y / h)
		var prof := [[0.0, b], [0.34, b], [0.34, b + 0.04], [0.25, b + 0.05], [0.24, b + 0.4], [r.call(0.5), b + 0.46]]
		for u in [0.3, 0.55, 0.8]:      # bands where the lengths of tube are sleeved together
			var y: float = h * u; var q: float = r.call(y)
			prof.append_array([[q, b + y - 0.08], [q + 0.018, b + y - 0.07], [q + 0.018, b + y + 0.07], [q - 0.004, b + y + 0.08]])
		prof.append_array([[0.12, h / 2 - 0.03], [0.1, h / 2 + 0.01], [0.05, h / 2 + 0.04], [0.0, h / 2 + 0.045]])
		k.turn("a", prof, Transform3D.IDENTITY, 20)
		_bolts(k, Vector3(0, b + 0.04, 0), 0.295, 6, 0.026)
		var y := 2.6; var s := 1.0
		while y < h - 1.2:      # pegs to climb by, left and right in turn, from above head height
			var q: float = r.call(y)
			k.tube("a", [Vector3(0, b + y, s * (q - 0.02)), Vector3(0, b + y, s * (q + 0.1)), Vector3(0, b + y, s * (q + 0.17)), Vector3(0, b + y + 0.035, s * (q + 0.19))], 0.013, 6)
			y += 0.42; s = -s)
	arm.mesh = _once("arm", func(k):
		k.box("a", Vector3.ZERO, Vector3(1.6, 0.18, 0.18), 0.025, 1)
		for x in [-1.0, 1.0]: k.box("a", Vector3(x * 0.79, 0, 0), Vector3(0.04, 0.21, 0.21), 0.012, 1))
	var br := MeshInstance3D.new(); br.name = "P583"; br.material_override = dark
	br.mesh = _once("brace", func(k):
		for x in [-1.0, 1.0]:
			for z in [-0.1, 0.1]: k.tube("a", [Vector3(x * 0.55, -0.02, z), Vector3(x * 0.34, -0.3, z), Vector3(x * 0.11, -0.6, z)], 0.017, 8)
			k.turn("a", [[0.03, -0.13], [0.03, 0.13], [0.0, 0.13]], _t(Vector3(x * 0.55, -0.02, 0), Vector3(PI / 2, 0, 0)), 8)
		k.turn("a", [[0.13, -0.66], [0.15, -0.65], [0.15, -0.56], [0.13, -0.55]], Transform3D.IDENTITY, 20)
		k.box("a", Vector3(0, 0, 0), Vector3(0.3, 0.24, 0.24), 0.02, 1))
	arm.add_child(br)

static func glass(mi: MeshInstance3D) -> void:
	if not ON: return
	mi.mesh = _once("glass", func(k):
		var prof := [[0.0, -0.15], [0.045, -0.15]]
		for i in 3:
			var y := -0.11 + i * 0.08; var r := 0.085 - i * 0.012
			prof.append_array([[0.045, y - 0.012], [r, y - 0.02], [r, y - 0.005], [r * 0.7, y + 0.03], [0.045, y + 0.045]])
		prof.append_array([[0.04, 0.13], [0.03, 0.15], [0.0, 0.155]])
		k.turn("a", prof, Transform3D.IDENTITY, 18))

## a signal lamp's post, 1.2 m; the lamp's own cup sits on it
static func post(mi: MeshInstance3D) -> void:
	if not ON: return
	mi.mesh = _once("post", func(k):
		k.turn("a", [[0.0, -0.6], [0.16, -0.6], [0.16, -0.575], [0.09, -0.565], [0.075, -0.5], [0.07, -0.05], [0.085, -0.04], [0.085, 0.04], [0.066, 0.05], [0.06, 0.5], [0.1, 0.56], [0.1, 0.6], [0.0, 0.6]], Transform3D.IDENTITY, 20)
		_bolts(k, Vector3(0, -0.575, 0), 0.125, 4, 0.016))

## a fuel line's open end at `p`, running out along `out` (level): an elbow down to the deck and its flange
static func fuel_end(L: Node3D, p: Vector3, out: Vector3, floor_y: float, paint: Material, brass: Material) -> void:
	if not ON: return
	var d := p.y - floor_y; var key := "%.2f" % d
	var n := Node3D.new(); n.name = "P583"; L.add_child(n); n.position = p; n.rotation.y = atan2(out.x, out.z)      # +z = out
	for e in [["elbow", paint], ["foot", brass]]:
		var mi := MeshInstance3D.new(); mi.material_override = e[1]
		mi.mesh = _once(e[0] + key, _elbow.bind(d) if e[0] == "elbow" else _foot.bind(d)); n.add_child(mi)

static func _elbow(k, d: float) -> void:
	var r := 0.24; var pts := [Vector3(0, 0, -0.03)]
	for i in 7: pts.append(Vector3(0, -r + cos(PI / 2 * i / 6.0) * r, 0.03 + sin(PI / 2 * i / 6.0) * r))
	pts.append(Vector3(0, -d - 0.02, 0.03 + r))
	k.tube("a", pts, 0.16, 20)

static func _foot(k, d: float) -> void:
	k.turn("a", [[0.16, 0.0], [0.27, 0.0], [0.27, 0.035], [0.2, 0.045], [0.18, 0.08], [0.16, 0.08]], _t(Vector3(0, -d, 0.27)), 24)
	_bolts(k, Vector3(0, -d + 0.035, 0.27), 0.235, 6, 0.018)
