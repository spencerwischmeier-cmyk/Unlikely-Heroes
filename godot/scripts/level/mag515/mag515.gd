extends RefCounted
## mag515 (`--no-mag515` leaves it out; PC only): the two yard magnets in the Crane Bot's arena (crane_finale.gd) were an
## 8 m plain box with a box arm, a box to hit and a flat drum. Same places, sizes, colours, lights, hit boxes and rules,
## now built like machines: a riveted column on a bolted foot, a ribbed arm with a tube brace, a cabinet with a door, a
## caged lamp and a cable up the post, and a turned magnet with a lip, cooling fins and coil rings on its face.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-mag515") and preload("res://scripts/device.gd").tier() == "pc"
const Look := preload("res://scripts/level/hazards/look.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
static var _meshes := {}      # "part side" -> [[mesh, material key], ...]

## Draws the post `m` (post foot at `post`, control box at `cb`) and hands it its magnet head, face and lamp.
static func build(m: Node3D, post: Vector3, cb: Vector3, side: float) -> void:
	for p in _part("post", side, func(b): _post(b, post, cb, side)): Look.piece(m, p[0], Look.mat(p[1]))
	Look.piece(m, D505.box(Vector3(0.05, 0.32, 0.55)), Look.mat("glow:#3fa8ff:3"), cb + Vector3(-0.31 * side, 0.75, 0), false)
	m.lamp = Look.piece(m, Look.ball(0.115), Look.mat("glow:#4cff6a:5"), cb + Vector3(0, 1.28, 0), false)
	m.head = Node3D.new(); m.head.position = Vector3(0, 6.4, 0); m.add_child(m.head)
	for p in _part("head", 0.0, _head): Look.piece(m.head, p[0], Look.mat(p[1]))
	m.face = Look.piece(m.head, _coil(), Look.mat("glow:#3a6fb0:1.2"), Vector3(0, -0.23, 0), false)

static func _part(id: String, side: float, fill: Callable) -> Array:
	var key := "%s %.0f" % [id, side]
	if not _meshes.has(key):
		var by := {}      # material key -> SurfaceTool
		fill.call(by)
		var out := []
		for k in by: out.append([by[k].commit(), k])
		_meshes[key] = out
	return _meshes[key]

const YELLOW := "paint:#e2b12c"
const RED := "paint:#c8463c"
const DARK := "metal:#3a3f48"
const BLACK := "metal:#20242a"
const BRIGHT := "metal:#9aa2ab"

static func _post(b: Dictionary, post: Vector3, cb: Vector3, side: float) -> void:
	# column: a core with an angle iron on each corner, joint plates between the hazard bands
	_put(b, YELLOW, D505.box(Vector3(0.42, 8.0, 0.42)), post + Vector3(0, 4.15, 0))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]: _put(b, YELLOW, D505.box(Vector3(0.11, 8.0, 0.11)), post + Vector3(x * 0.2, 4.15, z * 0.2))
	for k in 3:
		_put(b, "hazard", D505.box(Vector3(0.53, 0.3, 0.53)), post + Vector3(0, 1.2 + k * 2.2, 0))
		var y := 2.3 + k * 2.2
		_put(b, DARK, D505.box(Vector3(0.54, 0.34, 0.54)), post + Vector3(0, y, 0))
		for q in 4:
			var a := q * PI / 2
			for u in [-0.17, 0.17]:
				for v in [-0.1, 0.1]: _put(b, BRIGHT, K511.tube(0.028, 0.028, 0.03), post + Vector3(0, y + v, 0) + Vector3(u, 0, 0.275).rotated(Vector3.UP, a), Vector3(PI / 2, a, 0))
	# foot: plate, gussets, bolts
	_put(b, DARK, D505.box(Vector3(0.9, 0.12, 0.9)), post + Vector3(0, 0.06, 0))
	for q in 4:
		var a := q * PI / 2
		_put(b, YELLOW, D505.box(Vector3(0.07, 0.42, 0.16)), post + Vector3(0, 0.32, 0) + Vector3(0, 0, 0.32).rotated(Vector3.UP, a), Vector3(0, a, 0))
		_put(b, BRIGHT, K511.tube(0.05, 0.05, 0.07), post + Vector3(0, 0.15, 0) + Vector3(0.35, 0, 0.35).rotated(Vector3.UP, a))
	# arm: two flanges and a web with ribs, an end plate, a cap on the column
	var ax := 1.55 * side
	for y in [-0.15, 0.15]: _put(b, YELLOW, D505.box(Vector3(3.9, 0.07, 0.36)), Vector3(ax, 8.0 + y, 0))
	_put(b, YELLOW, D505.box(Vector3(3.86, 0.26, 0.08)), Vector3(ax, 8.0, 0))
	for k in 4: _put(b, YELLOW, D505.box(Vector3(0.09, 0.25, 0.3)), Vector3(ax - 1.5 + k * 1.0, 8.0, 0))
	_put(b, RED, D505.box(Vector3(0.09, 0.42, 0.42)), Vector3(ax - 1.95 * side, 8.0, 0))
	_put(b, DARK, D505.box(Vector3(0.6, 0.14, 0.6)), post + Vector3(0, 8.24, 0))
	# brace: a tube between two clevis plates
	_put(b, YELLOW, K511.tube(0.085, 0.085, 2.4), post + Vector3(-0.8 * side, 7.1, 0), Vector3(0, 0, 0.62 * side))
	for e in [-1.0, 1.0]:
		var at := post + Vector3(-0.8 * side, 7.1, 0) + Vector3(0, e * 1.1, 0).rotated(Vector3(0, 0, 1), 0.62 * side)
		_put(b, DARK, D505.box(Vector3(0.24, 0.24, 0.24)), at, Vector3(0, 0, 0.62 * side))
		_put(b, BRIGHT, K511.tube(0.045, 0.045, 0.3), at, Vector3(PI / 2, 0, 0))
	# the box to hit: cabinet, roof, door frame round the lit plate, hinges, handle, vents, feet
	var f := -side      # the way it faces
	_put(b, DARK, D505.box(Vector3(0.52, 1.0, 0.8)), cb + Vector3(0, 0.6, 0))
	_put(b, YELLOW, D505.box(Vector3(0.62, 0.09, 0.88)), cb + Vector3(0, 1.13, 0))
	_put(b, BLACK, D505.box(Vector3(0.5, 0.12, 0.74)), cb + Vector3(0, 0.06, 0))
	_put(b, YELLOW, D505.box(Vector3(0.05, 0.86, 0.68)), cb + Vector3(f * 0.265, 0.62, 0))
	for y in [-1.0, 1.0]: _put(b, BLACK, D505.box(Vector3(0.06, 0.06, 0.66)), cb + Vector3(f * 0.3, 0.75 + y * 0.19, 0))
	for z in [-1.0, 1.0]: _put(b, BLACK, D505.box(Vector3(0.06, 0.44, 0.06)), cb + Vector3(f * 0.3, 0.75, z * 0.31))
	for k in 3: _put(b, BLACK, D505.box(Vector3(0.03, 0.03, 0.4)), cb + Vector3(f * 0.29, 0.28 + k * 0.08, 0))
	_put(b, BRIGHT, K511.tube(0.025, 0.025, 0.2), cb + Vector3(f * 0.33, 0.38, 0.27))
	# lamp: a socket and three cage hoops
	_put(b, BLACK, K511.tube(0.12, 0.15, 0.08), cb + Vector3(0, 1.2, 0))
	for k in 2: _put(b, BLACK, _hoop(0.135, 0.012), cb + Vector3(0, 1.28, 0), Vector3(PI / 2, k * PI / 2, 0))
	_put(b, BLACK, _hoop(0.135, 0.012), cb + Vector3(0, 1.28, 0))
	# cable: out of the cabinet's back and up the column, clipped every metre or so, then along the arm
	_put(b, BLACK, K511.tube(0.045, 0.045, 0.34), cb + Vector3(-f * 0.35, 0.95, 0.12), Vector3(0, 0, PI / 2))
	_put(b, BLACK, K511.tube(0.045, 0.045, 6.9), post + Vector3(f * 0.3, 4.4, 0.12))
	for k in 6: _put(b, BRIGHT, D505.box(Vector3(0.1, 0.06, 0.16)), post + Vector3(f * 0.29, 1.7 + k * 1.1, 0.12))
	# the magnet's hoist: rope and a sheave block under the arm
	_put(b, DARK, D505.box(Vector3(0.34, 0.26, 0.3)), Vector3(0, 7.72, 0))
	_put(b, BRIGHT, K511.tube(0.13, 0.13, 0.36), Vector3(0, 7.7, 0), Vector3(PI / 2, 0, 0))
	for z in [-0.06, 0.06]: _put(b, BLACK, K511.tube(0.022, 0.022, 1.3), Vector3(0, 7.2, z))

static func _head(b: Dictionary) -> void:
	_put(b, RED, K511._lathe([Vector2(0, 0.24), Vector2(0.42, 0.24), Vector2(0.5, 0.2), Vector2(0.98, 0.14), Vector2(1.08, 0.08), Vector2(1.1, 0.0), Vector2(1.1, -0.06),
		Vector2(1.19, -0.08), Vector2(1.2, -0.12), Vector2(1.2, -0.19), Vector2(1.17, -0.22), Vector2(0.97, -0.22), Vector2(0.96, -0.16), Vector2(0, -0.16)] as Array[Vector2]), Vector3.ZERO)
	for k in 12:
		var a := k * TAU / 12
		_put(b, DARK, D505.box(Vector3(0.06, 0.12, 0.44)), Vector3(sin(a) * 0.74, 0.2, cos(a) * 0.74), Vector3(0, a, 0))
		_put(b, BRIGHT, K511.tube(0.032, 0.032, 0.03), Vector3(sin(a + 0.26) * 1.0, 0.145, cos(a + 0.26) * 1.0))
	for r in [0.42, 0.68]: _put(b, BLACK, _hoop(r, 0.022), Vector3(0, -0.258, 0))      # between the coil rings
	_put(b, DARK, K511.tube(0.26, 0.34, 0.16), Vector3(0, 0.3, 0))
	for x in [-0.1, 0.1]: _put(b, DARK, D505.box(Vector3(0.06, 0.32, 0.24)), Vector3(x, 0.46, 0))
	_put(b, BRIGHT, K511.tube(0.045, 0.045, 0.34), Vector3(0, 0.53, 0), Vector3(0, 0, PI / 2))

## The lit underside: three coil rings round a centre pole, in the old disc's space.
static func _coil() -> Mesh:
	if not _meshes.has("coil"):
		_meshes["coil"] = K511._lathe([Vector2(0, 0.025), Vector2(0.95, 0.025), Vector2(0.95, -0.015), Vector2(0.9, -0.03), Vector2(0.72, -0.03), Vector2(0.68, 0.0), Vector2(0.64, -0.03),
			Vector2(0.46, -0.03), Vector2(0.42, 0.0), Vector2(0.38, -0.03), Vector2(0, -0.03)] as Array[Vector2])
	return _meshes["coil"]

static func _hoop(r: float, thick: float) -> Mesh:
	var t := TorusMesh.new(); t.inner_radius = r - thick; t.outer_radius = r + thick; t.rings = 20; t.ring_segments = 6
	return t

static func _put(b: Dictionary, mat: String, part: Mesh, at: Vector3, rot := Vector3.ZERO) -> void:
	if not b.has(mat):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); b[mat] = st
	b[mat].append_from(part, 0, Transform3D(Basis.from_euler(rot), at))
