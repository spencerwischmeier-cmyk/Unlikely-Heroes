extends RefCounted
## post534 (`--no-post534` leaves it out; PC only): the street lamps built in code were an eight-sided pole with a glowing
## ball on top; they are now a cast post on a bolted foot, with a globe held between a cup and a cap. The brass cog on the
## porch workbench was a disc with ten boxes stuck round it; it is one cog with a hub and spokes. Same places, sizes,
## colours, lights and colliders.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-post534") and preload("res://scripts/device.gd").tier() == "pc"
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const C533 := preload("res://scripts/level/cele533/cele533.gd")
static var _post: ArrayMesh
static var _globe: SphereMesh
static var _gear: ArrayMesh

## `pole` is 3.2 m high and centred on its middle; `ball` (radius 0.2) sits 0.05 m over its top.
static func lamp(pole: MeshInstance3D, ball: MeshInstance3D) -> void:
	if not ON: return
	if _post == null:
		var st := _tool()
		_put(st, K511._lathe([Vector2(0, 1.52), Vector2(0.17, 1.52), Vector2(0.185, 1.505), Vector2(0.175, 1.47), Vector2(0.11, 1.43), Vector2(0.065, 1.38), Vector2(0.06, 1.3),
			Vector2(0.085, 1.285), Vector2(0.085, 1.25), Vector2(0.058, 1.235), Vector2(0.075, -0.7), Vector2(0.105, -0.73), Vector2(0.105, -0.79), Vector2(0.085, -0.82), Vector2(0.1, -1.3),
			Vector2(0.15, -1.4), Vector2(0.155, -1.5), Vector2(0.21, -1.53), Vector2(0.215, -1.6), Vector2(0, -1.6)]))
		_put(st, K511._lathe([Vector2(0, 1.985), Vector2(0.018, 1.975), Vector2(0.028, 1.95), Vector2(0.018, 1.925), Vector2(0.03, 1.905), Vector2(0.09, 1.885), Vector2(0.135, 1.845), Vector2(0.15, 1.8),
			Vector2(0.14, 1.795), Vector2(0, 1.81)]))
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0; var d := Vector3(cos(a), 0, sin(a))
			_put(st, K511.tube(0.022, 0.022, 0.03), d * 0.18 + Vector3(0, -1.52, 0))
			for k in 9:         # the stay from cup to cap, just off the glass
				var u := lerpf(-0.95, 0.95, k / 9.0); var v := lerpf(-0.95, 0.95, (k + 1) / 9.0)
				_rod(st, d * cos(u) * 0.215 + Vector3(0, 1.65 + sin(u) * 0.215, 0), d * cos(v) * 0.215 + Vector3(0, 1.65 + sin(v) * 0.215, 0), 0.007)
		_post = st.commit()
		_globe = SphereMesh.new(); _globe.radius = 0.2; _globe.height = 0.4; _globe.radial_segments = 32; _globe.rings = 16
	pole.mesh = _post; ball.mesh = _globe

## `disc` is the cog's middle, `teeth` the boxes round it.
static func gear(disc: MeshInstance3D, teeth: Array) -> void:
	if not ON: return
	if _gear == null:
		var st := _tool()
		_put(st, C533.cog(0.185, 0.305, 0.08, 10))
		_put(st, K511._lathe([Vector2(0, 0.034), Vector2(0.03, 0.034), Vector2(0.035, 0.05), Vector2(0.068, 0.05), Vector2(0.075, 0.043), Vector2(0.075, -0.043), Vector2(0.068, -0.05), Vector2(0, -0.05)]))
		for i in 5:
			var a := TAU * i / 5.0; var spoke: Mesh = preload("res://scripts/level/debris505/debris505.gd").box(Vector3(0.13, 0.045, 0.045))
			st.append_from(spoke, 0, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * 0.13))
		_gear = st.commit()
	disc.mesh = _gear
	for t in teeth: (t as MeshInstance3D).visible = false

static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, thick: float) -> void:
	var y := (b - a).normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.FORWARD).normalized()
	var c := CylinderMesh.new(); c.top_radius = thick; c.bottom_radius = thick; c.height = a.distance_to(b) + thick; c.radial_segments = 6; c.rings = 1
	st.append_from(c, 0, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _put(st: SurfaceTool, part: Mesh, at := Vector3.ZERO) -> void:
	st.append_from(part, 0, Transform3D(Basis.IDENTITY, at))
