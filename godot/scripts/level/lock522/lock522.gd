extends RefCounted
## lock522 (`--no-lock522` leaves it out; PC only): the big padlock and hasp on a door for a later gadget (the bank vault
## on the plaza) were scaled bare boxes with a glyph of square-ended sticks and a ten-sided light. The parts now have rounded
## edges, the padlock's body has a front plate with screws, a rim round its screen and a ring round its light, and the
## hasp's bolts are bolt heads. The wind breakers' floor rings and cable lamps are round. Same places, sizes, colours,
## lights and rules; nothing here can be stood on.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-lock522") and preload("res://scripts/device.gd").tier() == "pc"
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")

## `mi` shows a unit box scaled to `size`: the same box with rounded edges.
static func soften(mi: MeshInstance3D, size: Vector3) -> void:
	if ON: mi.mesh = D505.box(size); mi.scale = Vector3.ONE

## One stroke of the glyph, `a` to `b`: round ends instead of square ones, so strokes meet cleanly.
static func stroke(at: Node3D, mi: MeshInstance3D, a: Vector2, b: Vector2, w: float) -> void:
	if not ON: return
	mi.scale.x = a.distance_to(b)
	for p in [a, b]: _part(at, K511.tube(w * 0.5, w * 0.5, 0.012), mi.material_override, Vector3(p.x, p.y, 0), Vector3(PI / 2, 0, 0))

## A square bolt block of the hasp, as a round bolt head on a washer.
static func bolt(parent: Node3D, at: Vector3, size: Vector3, m: Material) -> void:
	for d in [[0.5, 0.35], [0.36, 1.0]]:
		_part(parent, K511.tube(size.x * d[0], size.x * d[0], size.z * d[1]), m, at - Vector3(0, 0, size.z * 0.5 * (1.0 - d[1])), Vector3(PI / 2, 0, 0))

## The extra pieces on the padlock: front plate screws, screen rim, light ring. `steel`, `dark`, `chrome`: the lock's own.
static func face(pad: Node3D, dark: Material, chrome: Material) -> void:
	if not ON: return
	for y in [-1.0, 1.0]:
		_part(pad, D505.box(Vector3(0.62, 0.035, 0.035)), dark, Vector3(0, -0.05 + y * 0.235, 0.217))
		_part(pad, D505.box(Vector3(0.035, 0.5, 0.035)), dark, Vector3(y * 0.295, -0.05, 0.217))
		_part(pad, K511.tube(0.022, 0.022, 0.02), chrome, Vector3(y * 0.345, -0.345, 0.214), Vector3(PI / 2, 0, 0))
	_part(pad, K511.tube(0.022, 0.022, 0.02), chrome, Vector3(-0.345, 0.225, 0.214), Vector3(PI / 2, 0, 0))
	_part(pad, K511.tube(0.075, 0.08, 0.04), dark, Vector3(0.27, 0.2, 0.222), Vector3(PI / 2, 0, 0))
	for x in [-1.0, 1.0]: _part(pad, K511.tube(0.07, 0.075, 0.05), chrome, Vector3(x * 0.245, 0.305, 0.02))      # where the shackle goes in

static func round_ring(t: TorusMesh, sides: int) -> void:
	if ON: t.rings = 64; t.ring_segments = sides

static func round_ball(s: SphereMesh) -> void:
	if ON: s.radial_segments = 20; s.rings = 10

static func _part(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.position = at; mi.rotation = rot
	parent.add_child(mi)
