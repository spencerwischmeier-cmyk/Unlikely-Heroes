extends RefCounted
## sharp182: a clean low-poly cargo container in the Meshy container.glb's own mesh space (half size HALF, centred),
## so it drops onto the same MeshInstance3D and transform: trapezoid-corrugated long sides and front end, a flat door
## end (+x, the door details are painted by container_crisp.gdshader), a roof, frame rails, corner posts and corner
## castings. ~1.1k triangles, one surface, one shared mesh for every container.
const HALF := Vector3(0.952, 0.53, 0.515)
const F := 0.05          # frame thickness
const RIB := 0.014       # corrugation depth
const SIDE_RIBS := 16
const END_RIBS := 7

static var _mesh: ArrayMesh
const G633 := preload("res://scripts/level/g633/g633.gd")      # g633: shaped doors, castings and ribs on PC

static func get_mesh() -> ArrayMesh:
	if _mesh: return _mesh
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var H := HALF
	# corrugated long sides (+z, -z): profile along x, between the corner posts and the top/bottom rails
	for s in [-1.0, 1.0]:
		_corrugated(st, Vector3(0, 0, s), Vector3(1, 0, 0), Vector3(0, 1, 0), H.z - RIB, H.x - F, H.y - F, SIDE_RIBS)
	# front end (-x) corrugated along z; door end (+x) flat, just inside the frame
	_corrugated(st, Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), H.x - RIB, H.z - F, H.y - F, END_RIBS)
	_quad_on(st, Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), H.x - 0.006, -(H.z - F), H.z - F, -(H.y - F), H.y - F)
	# roof and floor, inside the top/bottom rails
	_quad_on(st, Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), H.y - 0.008, -(H.x - F), H.x - F, -(H.z - F), H.z - F)
	_quad_on(st, Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), H.y - 0.004, -(H.x - F), H.x - F, -(H.z - F), H.z - F)
	# frame: rails along x (4), rails along z (4), posts along y (4)
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(st, Vector3(0, sy * (H.y - F * 0.5), sz * (H.z - F * 0.5)), Vector3(H.x - F * 1.2, F * 0.5, F * 0.5))
		for sx in [-1.0, 1.0]:
			_box(st, Vector3(sx * (H.x - F * 0.5), sy * (H.y - F * 0.5), 0), Vector3(F * 0.5, F * 0.5, H.z - F * 1.2))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(st, Vector3(sx * (H.x - F * 0.5), 0, sz * (H.z - F * 0.5)), Vector3(F * 0.5, H.y - F * 1.2, F * 0.5))
			for sy in [-1.0, 1.0]:   # corner castings
				_box(st, Vector3(sx * (H.x - F * 0.6), sy * (H.y - F * 0.6), sz * (H.z - F * 0.6)), Vector3(F * 0.6, F * 0.6, F * 0.6))
	_mesh = st.commit()
	if G633.ON: _mesh = G633.make(HALF, _mesh)
	return _mesh

## a quad facing n at distance d along n, spanning a0..a1 on axis a and b0..b1 on axis b
static func _quad_on(st: SurfaceTool, n: Vector3, a: Vector3, b: Vector3, d: float, a0: float, a1: float, b0: float, b1: float) -> void:
	var o := n * d
	_quad(st, o + a * a0 + b * b0, o + a * a1 + b * b0, o + a * a1 + b * b1, o + a * a0 + b * b1, n)

## a trapezoid-corrugated panel: outward normal n, ribs run along b, the profile repeats along a (+-ha), height +-hb
static func _corrugated(st: SurfaceTool, n: Vector3, a: Vector3, b: Vector3, d: float, ha: float, hb: float, ribs: int) -> void:
	var p := ha * 2.0 / ribs
	# profile points (fraction of the period, out 0/1): outer flat, slope in, inner flat, slope out
	var prof := [[0.0, 1.0], [0.34, 1.0], [0.5, 0.0], [0.84, 0.0], [1.0, 1.0]]
	for i in ribs:
		for k in 4:
			var u0: float = -ha + (i + float(prof[k][0])) * p
			var u1: float = -ha + (i + float(prof[k + 1][0])) * p
			var d0: float = d + float(prof[k][1]) * RIB
			var d1: float = d + float(prof[k + 1][1]) * RIB
			var p0 := n * d0 + a * u0; var p1 := n * d1 + a * u1
			var q0 := p0 - b * hb; var q1 := p1 - b * hb; var q2 := p1 + b * hb; var q3 := p0 + b * hb
			var nn := (q1 - q0).cross(q3 - q0).normalized()
			if nn.dot(n) < 0.0: nn = -nn
			_quad(st, q0, q1, q2, q3, nn)

static func _box(st: SurfaceTool, c: Vector3, h: Vector3) -> void:
	for ax in 3:
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[ax] = s
			var a := Vector3.ZERO; a[(ax + 1) % 3] = 1.0
			var b := Vector3.ZERO; b[(ax + 2) % 3] = 1.0
			var o := c + n * h[ax]
			var ha: float = h[(ax + 1) % 3]; var hb: float = h[(ax + 2) % 3]
			_quad(st, o - a * ha - b * hb, o + a * ha - b * hb, o + a * ha + b * hb, o - a * ha + b * hb, n)

## two triangles, wound to face n (Godot: clockwise front faces)
static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3) -> void:
	var tri := [p0, p1, p2, p0, p2, p3]
	if (p1 - p0).cross(p2 - p0).dot(n) > 0.0: tri = [p0, p2, p1, p0, p3, p2]
	for v in tri:
		st.set_normal(n); st.add_vertex(v)
