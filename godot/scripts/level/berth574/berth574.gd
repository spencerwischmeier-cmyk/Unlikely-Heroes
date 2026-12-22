extends RefCounted
## berth574: the Sky Berth and Depot 7's frame hold up close (docks/depot.gd _berth, _moored_blimp, _warehouse). PC only; `--no-berth574` = off.
## The freighter's cradle stood on plain square pillars with one plain beam across, and the boarding ramp was a bare slab.
##   column   a rolled steel H column: flanges and web, a bolted foot with gussets, a cap plate
##   beam     two squared timbers side by side, chamfered, with iron straps, tie bolts and end plates
##   ramp     the walkway slab stays (the floor pass and the footsteps know it); round it go channel sides, cleats to climb
##            by, ribs underneath, a hinge at the head and a rubber-edged toe plate
##   girder   Depot 7's roof beams and the crane beam: rolled I beams with stiffeners; trolley: the hoist that runs on it
## Same places, sizes, colours and colliders; the cleats are 2.5 cm high and have no collider.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const M := preload("res://scripts/mats.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-berth574") and preload("res://scripts/device.gd").tier() == "pc"
static var _cache := {}

static func _t(at: Vector3, rot := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(rot), at)

static func _bolt(k, m: String, at: Vector3, out: Vector3, r := 0.03) -> void:
	k.turn(m, [[r, 0.0], [r, r * 0.65], [r * 0.8, r * 0.85], [0.0, r * 0.85]], Transform3D(Basis(Quaternion(Vector3.UP, out)), at), 6)

## the pillar `mi` (a box w x h x w, standing) gets its shape in place; web across x, flanges facing x
static func column(mi: MeshInstance3D, w: float, h: float) -> void:
	if not ON or h < w * 2.0: return
	var key := "c%.2f_%.2f" % [w, h]
	if not _cache.has(key):
		var k := P532.Kit532.new(); var t := w * 0.09; var s := w * 0.82; var y0 := -h / 2.0
		var foot := minf(0.05, w * 0.1)
		k.box("a", Vector3(0, y0 + foot / 2, 0), Vector3(w * 1.2, foot, w * 1.2), 0.01, 1)
		k.box("a", Vector3(0, h / 2 - foot / 2, 0), Vector3(w, foot, w), 0.01, 1)
		for x in [-1.0, 1.0]: k.box("a", Vector3(x * (s - t) / 2, 0, 0), Vector3(t, h - foot * 2, s), 0.008, 1)
		k.box("a", Vector3.ZERO, Vector3(s - t, h - foot * 2, t * 0.8), 0.004, 1)
		for y in [y0 + h * 0.36, y0 + h * 0.7]:      # stiffeners between the flanges
			for z in [-1.0, 1.0]: k.box("a", Vector3(0, y, z * s * 0.25), Vector3(s - t, t * 0.6, s * 0.5 - t), 0.004, 1)
		for z in [-1.0, 1.0]:      # gussets on the web side of the foot, and one outside each flange
			_gusset(k, _t(Vector3(0, y0 + foot, z * t * 0.4), Vector3(0, 0 if z > 0 else PI, 0)), s * 0.44, w * 0.5, t * 0.5)
			_gusset(k, _t(Vector3(z * s / 2, y0 + foot, 0), Vector3(0, PI / 2 * z, 0)), w * 0.17, w * 0.34, t * 0.5)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				_bolt(k, "a", Vector3(x * w * 0.5, y0 + foot, z * w * 0.5), Vector3.UP, w * 0.05)
				for i in 2: _bolt(k, "a", Vector3(x * s / 2, h / 2 - foot - w * (0.14 + i * 0.2), z * s * 0.3), Vector3(x, 0, 0), w * 0.035)
		_cache[key] = k.meshes().a
	var b := mi.mesh as BoxMesh; mi.mesh = _cache[key]
	mi.position.y -= (b.size.y - h) / 2.0      # the foot stays on the deck when the top stops under the beam

## a triangle plate: d deep along +z, h high, t thick, its corner at xf's origin
static func _gusset(k, xf: Transform3D, d: float, h: float, t: float) -> void:
	var a := Vector3.ZERO; var b := Vector3(0, 0, d); var c := Vector3(0, h, 0); var x := Vector3(t / 2, 0, 0)
	for s in [-1.0, 1.0]:
		var n: Vector3 = xf.basis * Vector3(s, 0, 0)
		k._grid("a", PackedVector3Array([xf * (a + x * s), xf * (b + x * s), xf * (c + x * s), xf * (c + x * s)]), PackedVector3Array([n, n, n, n]), 2)
	var o: Vector3 = xf.basis * Vector3(0, d, h).normalized()
	k._grid("a", PackedVector3Array([xf * (b - x), xf * (b + x), xf * (c - x), xf * (c + x)]), PackedVector3Array([o, o, o, o]), 2)

## the bolster `mi` (len x 0.4 x 0.8, along x)
static func beam(mi: MeshInstance3D, len: float, dark: Material) -> void:
	if not ON: return
	var k := P532.Kit532.new()
	for z in [-1.0, 1.0]: k.box("wood", Vector3(0, 0, z * 0.2), Vector3(len, 0.4, 0.392), 0.022, 1)
	for x in [-1.0, 1.0]:
		k.box("iron", Vector3(x * (len / 2 + 0.004), 0, 0), Vector3(0.016, 0.34, 0.74), 0.006, 1)
		for z in [-0.26, 0.26]:
			for y in [-0.09, 0.09]: _bolt(k, "iron", Vector3(x * (len / 2 + 0.012), y, z), Vector3(x, 0, 0), 0.026)
	var n := maxi(3, roundi(len / 2.6))
	for i in n:
		var x := lerpf(-len / 2 + 0.55, len / 2 - 0.55, float(i) / (n - 1))
		for y in [-1.0, 1.0]: k.box("iron", Vector3(x, y * 0.204, 0), Vector3(0.12, 0.012, 0.824), 0.004, 1)
		for z in [-1.0, 1.0]:
			k.box("iron", Vector3(x, 0, z * 0.406), Vector3(0.12, 0.42, 0.012), 0.004, 1)
			for y in [-0.12, 0.12]: _bolt(k, "iron", Vector3(x, y, z * 0.412), Vector3(0, 0, z), 0.024)
	var ms := k.meshes()
	mi.mesh = ms.wood; mi.material_override = M.wood(Color(0.75, 0.55, 0.4))      # what the floor pass gave the plain beam
	var ir := MeshInstance3D.new(); ir.name = "B574"; ir.mesh = ms.iron; ir.material_override = dark; mi.add_child(ir)

## round the walkway slab `mi` (len along its own x, `thick`, `width` across z), its head at +x (or along z: turn = PI / 2)
static func ramp(mi: MeshInstance3D, len: float, thick: float, width: float, dark: Material, turn := 0.0) -> void:
	if not ON: return
	var k := P532.Kit532.new(); var top := thick / 2
	for z in [-1.0, 1.0]:
		k.box("a", Vector3(0, -0.05, z * (width / 2 + 0.012)), Vector3(len, thick + 0.12, 0.024), 0.006, 1)
		k.box("a", Vector3(0, top + 0.012, z * (width / 2 - 0.02)), Vector3(len, 0.022, 0.09), 0.006, 1)
		k.box("a", Vector3(0, -thick / 2 - 0.1, z * (width / 2 - 0.03)), Vector3(len, 0.022, 0.11), 0.006, 1)
		var m := maxi(4, roundi(len / 0.8))
		for i in m: _bolt(k, "a", Vector3(lerpf(-len / 2 + 0.3, len / 2 - 0.3, float(i) / (m - 1)), -0.02, z * (width / 2 + 0.024)), Vector3(0, 0, z), 0.024)
	var c := roundi(len / 0.62)
	for i in c: k.box("a", Vector3(lerpf(-len / 2 + 0.55, len / 2 - 0.35, float(i) / (c - 1)), top + 0.008, 0), Vector3(0.045, 0.034, width - 0.3), 0.01, 1)
	var r := maxi(3, roundi(len / 1.3))
	for i in r: k.box("a", Vector3(lerpf(-len / 2 + 0.9, len / 2 - 0.3, float(i) / (r - 1)), -top - 0.05, 0), Vector3(0.07, 0.1, width - 0.05), 0.008, 1)
	k.tube("a", [Vector3(len / 2 - 0.03, top - 0.05, -width / 2 - 0.07), Vector3(len / 2 - 0.03, top - 0.05, 0), Vector3(len / 2 - 0.03, top - 0.05, width / 2 + 0.07)], 0.05, 14)
	k.boxt("a", _t(Vector3(-len / 2 + 0.24, top + 0.006, 0)), Vector3(0.36, 0.014, width - 0.12), 0.005)
	var f := MeshInstance3D.new(); f.name = "B574"; f.mesh = k.meshes().a; f.material_override = dark; f.rotation.y = turn; mi.add_child(f)

## a rolled I beam in place of the box `mi` (len x h x w along x; along z with `along_z`): flanges, web, stiffeners
static func girder(mi: MeshInstance3D, len: float, h: float, w: float, along_z := false) -> void:
	if not ON: return
	var key := "g%.2f_%.2f_%s" % [len, h, along_z]
	if _cache.has(key): mi.mesh = _cache[key]; return
	var k := P532.Kit532.new(); var t := h * 0.12
	for y in [-1.0, 1.0]: k.box("a", Vector3(0, y * (h - t) / 2, 0), Vector3(len, t, w), 0.008, 1)
	k.box("a", Vector3.ZERO, Vector3(len, h - t * 2, w * 0.16), 0.004, 1)
	var n := maxi(2, roundi(len / 2.6))
	for i in n + 1:
		var x := lerpf(-len / 2 + 0.06, len / 2 - 0.06, float(i) / n)
		for z in [-1.0, 1.0]: k.box("a", Vector3(x, 0, z * w * 0.28), Vector3(0.02, h - t * 2, w * 0.4), 0.004, 1)
	var xf := _t(Vector3.ZERO, Vector3(0, PI / 2 if along_z else 0.0, 0)); var o := P532.Kit532.new(); o.add(k, xf)
	_cache[key] = o.meshes().a; mi.mesh = _cache[key]

## the bridge trolley under the crane beam (1.2 x 0.6 x 1.0): side plates, four flanged wheels, a drum with its cable
static func trolley(mi: MeshInstance3D) -> void:
	if not ON: return
	var k := P532.Kit532.new()
	for z in [-1.0, 1.0]:
		k.box("a", Vector3(0, 0.02, z * 0.44), Vector3(1.2, 0.36, 0.05), 0.02, 1)
		for x in [-0.38, 0.38]:
			k.turn("a", [[0.0, -0.05], [0.15, -0.05], [0.15, -0.03], [0.12, -0.02], [0.12, 0.04], [0.05, 0.05], [0.0, 0.05]], _t(Vector3(x, 0.16, z * 0.36), Vector3(PI / 2 * -z, 0, 0)), 20)
			_bolt(k, "a", Vector3(x, 0.1, z * 0.465), Vector3(0, 0, z), 0.04)
	for x in [-0.54, 0.54]: k.box("a", Vector3(x, 0.0, 0), Vector3(0.06, 0.2, 0.88), 0.015, 1)
	var prof := [[0.0, -0.4], [0.2, -0.4], [0.2, -0.36], [0.14, -0.35]]
	for i in 18: prof.append([0.14 + (0.016 if i % 2 else 0.0), lerpf(-0.33, 0.33, i / 17.0)])
	prof.append_array([[0.14, 0.35], [0.2, 0.36], [0.2, 0.4], [0.0, 0.4]])
	k.turn("a", prof, _t(Vector3(0, -0.12, 0), Vector3(PI / 2, 0, 0)), 24)
	mi.mesh = k.meshes().a
