extends RefCounted
## g1058 (PC only, `--no-g1058` = off): the Signal Mast and its pylon up close. Same places, no collider touched.
##   sock    a windsock's four lengths were turned end for end, each one's narrow end toward the pole: a stack of cups. Now one tapering sleeve
##   seat    warning lamps that hung 7-11 cm over what carries them (lift frame, pylon crown, storm perch, cable anchors) stand on it
##   stair   the spiral stair's handrails were 18 straight pieces, each set out from its own step: gaps of 30 cm. They meet at the corners now
##   foot    the flag and windsock poles stood bare on the decks: a flange with four bolts
##   ropes   the lift's two ropes ended in the air just over its deck: they run through collars on the deck and carry a weight underneath
const K511 := preload("res://scripts/level/kit511/kit511.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1058") and preload("res://scripts/device.gd").tier() == "pc"
static var _foot: ArrayMesh
static var _collar: ArrayMesh
static var _weight: ArrayMesh

## how a length of windsock lies along its pivot's +z
static func sock_turn() -> float: return -PI / 2 if ON else PI / 2

## which way a stair rail's end stands out from the spire at angle `a` (`rad` = its step's own way out)
static func corner(a: float, rad: Vector3) -> Vector3: return Vector3(cos(a), 0, sin(a)) * 0.97 if ON else rad

## the height of a lamp of radius r that stands on `top` (`was` with the piece off). lamp531's guard ends 1.3 r under the lamp's middle
static func seat(was: float, top: float, r: float) -> float: return top + r * 1.3 - 0.004 if ON else was

static func foot(parent: Node3D, base: Vector3, mat: Material) -> void:
	if not ON: return
	if _foot == null:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(K511._lathe([Vector2(0.0, 0.17), Vector2(0.088, 0.17), Vector2(0.096, 0.162), Vector2(0.096, 0.08), Vector2(0.108, 0.058), Vector2(0.178, 0.052), Vector2(0.185, 0.045), Vector2(0.185, 0.0)]), 0, Transform3D.IDENTITY)
		var bolt := K511._lathe([Vector2(0.0, 0.024), Vector2(0.012, 0.022), Vector2(0.019, 0.014), Vector2(0.021, 0.0)])
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			st.append_from(bolt, 0, Transform3D(Basis.IDENTITY, base_ring(a, 0.146) + Vector3(0, 0.052, 0)))
		_foot = st.commit()
	_put(parent, _foot, base, mat)

static func base_ring(a: float, r: float) -> Vector3: return Vector3(sin(a) * r, 0, cos(a) * r)

## how far the lift's ropes run on under its lower stop
static func rope_more() -> float: return 1.7 if ON else 0.0

static func ropes(root: Node3D, lift: AnimatableBody3D, at: Vector3, xs: Array, deck: float, steel: Material, brass: Material) -> void:
	if not ON: return
	if _collar == null:
		_collar = K511._lathe([Vector2(0.027, 0.075), Vector2(0.05, 0.075), Vector2(0.058, 0.067), Vector2(0.058, 0.03), Vector2(0.066, 0.022), Vector2(0.115, 0.018), Vector2(0.12, 0.012), Vector2(0.12, 0.0)])
		_weight = K511._lathe([Vector2(0.0, 0.3), Vector2(0.03, 0.3), Vector2(0.036, 0.26), Vector2(0.11, 0.24), Vector2(0.13, 0.22), Vector2(0.13, -0.22), Vector2(0.11, -0.24), Vector2(0.0, -0.24)])
	for x: float in xs:
		_put(lift, _collar, Vector3(x, 0.3, 0), brass)
		_put(root, _weight, Vector3(at.x + x, deck - rope_more(), at.z), steel)

static func _put(parent: Node3D, m: Mesh, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = at; parent.add_child(mi)
