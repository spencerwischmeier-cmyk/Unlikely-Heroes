extends RefCounted
## clank537 (`--no-clank537` leaves it out; PC only): the LUCKY CLANK machine was square boxes under a cornered globe full
## of eight-sided balls; it has rounded panels, a real chute, a collar round the glass and two-tone prize balls. The two
## porch lanterns hid their light inside a solid black box; they are open cages with the light showing. The burning drum by
## the lane is hollow with rolled hoops, the mast's windsocks are smooth open socks, and its gulls have bodies and bent
## wings. Same places, sizes, colours, hits and motion.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-clank537") and preload("res://scripts/device.gd").tier() == "pc"
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const J535 := preload("res://scripts/level/jib535/jib535.gd")
static var _kept := {}

## A panel of the machine; the chute (the only one 0.06 deep) becomes a hooded opening with a tray.
static func panel(sz: Vector3) -> Mesh:
	if _kept.has(sz): return _kept[sz]
	var st := J535._tool()
	if sz.z < 0.1:
		for x in [-1.0, 1.0]: J535._box(st, Vector3(0.03, sz.y, 0.1), Vector3(x * (sz.x * 0.5 - 0.015), 0, 0.02), 0.008)
		J535._box(st, Vector3(sz.x, 0.035, 0.12), Vector3(0, sz.y * 0.5 - 0.017, 0.03), 0.01); J535._box(st, Vector3(sz.x, 0.035, 0.16), Vector3(0, -sz.y * 0.5 + 0.017, 0.05), 0.01)
		J535._box(st, Vector3(sz.x, 0.06, 0.02), Vector3(0, -sz.y * 0.5 + 0.04, 0.12), 0.008); J535._box(st, Vector3(sz.x - 0.04, sz.y - 0.04, 0.02), Vector3(0, 0, -0.015), 0.004)
	else: J535._box(st, sz, Vector3.ZERO, clampf(sz.y * 0.3, 0.015, 0.05))
	_kept[sz] = st.commit()
	return _kept[sz]

static func machine(globe: MeshInstance3D, cap: MeshInstance3D, brass: Material) -> void:
	if not ON: return
	if not _kept.has("globe"):
		var s := SphereMesh.new(); s.radius = 0.4; s.height = 0.78; s.radial_segments = 48; s.rings = 24; _kept["globe"] = s
		_kept["cap"] = K511._lathe([Vector2(0, 0.13), Vector2(0.022, 0.125), Vector2(0.034, 0.1), Vector2(0.024, 0.075), Vector2(0.04, 0.06), Vector2(0.11, 0.045), Vector2(0.17, 0.005), Vector2(0.195, -0.045), Vector2(0.21, -0.05), Vector2(0.21, -0.065), Vector2(0, -0.065)])
		_kept["collar"] = K511._lathe([Vector2(0.24, 0.05), Vector2(0.27, 0.05), Vector2(0.285, 0.035), Vector2(0.29, 0.0), Vector2(0.33, -0.015), Vector2(0.34, -0.035), Vector2(0.34, -0.05), Vector2(0.24, -0.05)])
	globe.mesh = _kept["globe"]; cap.mesh = _kept["cap"]
	var c := J535._mesh(globe.get_parent(), _kept["collar"], brass); c.position = Vector3(0, 1.04, 0)

## Prize balls: a colour cup and a pale lid with a seam, over the MultiMesh's own colours.
static func balls(mm: MultiMesh, mat: StandardMaterial3D) -> void:
	if not ON: return
	var s := SphereMesh.new(); s.radius = 0.08; s.height = 0.16; s.radial_segments = 24; s.rings = 12; mm.mesh = s
	var img := Image.create(4, 64, false, Image.FORMAT_RGB8)
	for y in 64: for x in 4: img.set_pixel(x, y, Color(0.4, 0.4, 0.42) if absi(y - 29) < 2 else (Color(1, 1, 1) if y > 29 else Color(0.82, 0.8, 0.78)))
	img.generate_mipmaps(); mat.albedo_texture = ImageTexture.create_from_image(img); mat.roughness = 0.18
	for i in mm.instance_count:      # each lies its own way
		var x := mm.get_instance_transform(i); x.basis = Basis.from_euler(Vector3(i * 1.7, i * 0.9, i * 2.3)); mm.set_instance_transform(i, x)

static func lantern(cage: MeshInstance3D, core: MeshInstance3D, hat: MeshInstance3D) -> void:
	if not ON: return
	if not _kept.has("cage"):
		var st := J535._tool()
		for y in [-0.18, 0.18]: J535._box(st, Vector3(0.3, 0.035, 0.3), Vector3(0, y, 0), 0.01)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]: J535._box(st, Vector3(0.028, 0.34, 0.028), Vector3(x * 0.128, 0, z * 0.128), 0.006); J535._put(st, K511.tube(0.014, 0.014, 0.03), Vector3(x * 0.1, -0.205, z * 0.1))
			for y in [-0.06, 0.06]: J535._rod(st, Vector3(x * 0.128, y, -0.128), Vector3(x * 0.128, y, 0.128), 0.006); J535._rod(st, Vector3(-0.128, y, x * 0.128), Vector3(0.128, y, x * 0.128), 0.006)
		J535._put(st, K511.tube(0.05, 0.07, 0.05), Vector3(0, -0.145, 0))
		_kept["cage"] = st.commit()
		_kept["core"] = K511._lathe([Vector2(0, 0.14), Vector2(0.035, 0.13), Vector2(0.05, 0.09), Vector2(0.075, 0.03), Vector2(0.085, -0.03), Vector2(0.07, -0.09), Vector2(0.045, -0.125), Vector2(0, -0.125)])
		_kept["hat"] = K511._lathe([Vector2(0, 0.08), Vector2(0.025, 0.08), Vector2(0.03, 0.05), Vector2(0.07, 0.035), Vector2(0.08, 0.005), Vector2(0.13, -0.02), Vector2(0.22, -0.055), Vector2(0.24, -0.065), Vector2(0.24, -0.08), Vector2(0, -0.075)])
	cage.mesh = _kept["cage"]; core.mesh = _kept["core"]; hat.mesh = _kept["hat"]

static func drum(d: MeshInstance3D) -> void:
	if not ON: return
	d.mesh = K511._lathe([Vector2(0, -0.2), Vector2(0.37, -0.2), Vector2(0.395, 0.45), Vector2(0.4, 0.475), Vector2(0.425, 0.48), Vector2(0.432, 0.465), Vector2(0.42, 0.45), Vector2(0.412, 0.2), Vector2(0.405, 0.05), Vector2(0.4, -0.1), Vector2(0.385, -0.44), Vector2(0.4, -0.455), Vector2(0.395, -0.475), Vector2(0, -0.475)])

static func hoop(b: MeshInstance3D) -> void:
	if not ON: return
	b.mesh = K511._lathe([Vector2(0.38, 0.03), Vector2(0.415, 0.028), Vector2(0.43, 0.014), Vector2(0.434, 0.0), Vector2(0.43, -0.014), Vector2(0.415, -0.028), Vector2(0.38, -0.03)])

## Part `k` of a windsock, from its ring out along the cone's -Y (as the plain cones ran).
static func sock(k: int, old: Mesh) -> Mesh:
	if not ON: return old
	var key := "sock%d" % k
	if not _kept.has(key):
		var a := 0.26 - k * 0.045; var b := 0.26 - (k + 1) * 0.045
		var line: Array[Vector2] = []
		for i in 7:      # inside, from the far end back to the mouth
			line.append(Vector2(lerpf(b, a, i / 6.0) - 0.006 + sin(i / 6.0 * PI) * 0.012, lerpf(-0.21, 0.21, i / 6.0)))
		for i in range(6, -1, -1): line.append(Vector2(lerpf(b, a, i / 6.0) + 0.004 + sin(i / 6.0 * PI) * 0.012, lerpf(-0.21, 0.21, i / 6.0)))
		_kept[key] = K511._lathe(line)
	return _kept[key]

static func gull(body: MeshInstance3D, wings: Array) -> void:
	if not ON: return
	var beak := MeshInstance3D.new(); J535.gull(body, beak, wings); beak.free()
	body.scale = Vector3.ONE * 0.52
	for w in wings: (w as MeshInstance3D).scale = Vector3(0.455, 0.55, 0.45)
