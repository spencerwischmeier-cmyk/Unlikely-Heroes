extends RefCounted
## works557 (`--no-works557` leaves it out; PC only): the big machines on the routes (areas/w_routes.gd) up close. The Sorting
## Works' belt was a slab between two planks and its crusher five plain blocks with the ram hanging in the air; Checkpoint 7's
## boom gates were a box and a square stick, the stuck lift-bridge leaf two slabs, the barge's mooring a brass box. The belt
## has cleats, end drums and channel rails, the ram hangs on its pistons and has teeth, the leaf shows its ribs. Same nodes,
## materials, places and sizes; colliders, lights and texts untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-works557") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")
const J556 := preload("res://scripts/level/junk556/junk556.gd")

static func _keep(key: String, make: Callable) -> Mesh: return T550._keep("557" + key, make)

## The sorting line since `had`: belt, sixteen legs (north and south by turns), two rails.
static func belt(L: Node, had: int) -> void:
	if not ON: return
	var own := J556._since(L, had); var n := own.size()
	own[0].mesh = _keep("belt", _belt); own[n - 2].mesh = _keep("rail", _rail); own[n - 1].mesh = own[n - 2].mesh; own[n - 2].rotation.y = PI
	for i in range(1, n - 2): own[i].mesh = _keep("leg", _leg)

## The crusher since `had`: two posts, head, ram, hazard plate.
static func crusher(L: Node, had: int) -> void:
	if not ON: return
	var own := J556._since(L, had)
	for i in 2: own[i].mesh = _keep("post%d" % i, _post.bind(1.0 if i == 0 else -1.0))
	own[2].mesh = _keep("head", _head); own[3].mesh = _keep("ram", _ram); own[4].mesh = _keep("teeth", _teeth)

static func gate(post: MeshInstance3D, arm: MeshInstance3D) -> void:
	if ON: post.mesh = _keep("gate", _gate); arm.mesh = _keep("arm", _arm)

static func leaf(slab: MeshInstance3D, plate: MeshInstance3D) -> void:
	if ON: slab.mesh = _keep("leaf", _leaf); plate.mesh = _keep("plate", _plate)

static func mooring(block: MeshInstance3D) -> void:
	if ON: block.mesh = _keep("moor", _moor)

static func _belt(st: SurfaceTool) -> void:      # 22 x 0.3 x 2.4, walked on at +0.15
	J535._box(st, Vector3(21.7, 0.07, 2.3), Vector3(0, 0.11, 0), 0.01); J535._box(st, Vector3(21.7, 0.05, 2.3), Vector3(0, -0.12, 0), 0.01)
	for i in 36: J535._box(st, Vector3(0.05, 0.02, 2.1), Vector3(-10.5 + i * 0.6, 0.15, 0), 0.006)
	for s: float in [-1.0, 1.0]: st.append_from(K511.tube(0.146, 0.146, 2.3), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(s * 10.85, 0, 0)))
	for i in 17: st.append_from(K511.tube(0.075, 0.075, 2.36), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-10.0 + i * 1.25, 0, 0)))

## Channel rail, its open side out (+Z), with a bearing cap at every roller.
static func _rail(st: SurfaceTool) -> void:
	J535._box(st, Vector3(22, 0.35, 0.03), Vector3(0, 0, -0.03), 0.006)
	for y: float in [-0.155, 0.155]: J535._box(st, Vector3(22, 0.04, 0.12), Vector3(0, y, 0), 0.012)
	for i in 17: st.append_from(K511._lathe([Vector2(0, 0.045), Vector2(0.03, 0.045), Vector2(0.035, 0.02), Vector2(0.075, 0.018), Vector2(0.08, 0.0), Vector2(0, 0.0)]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-10.0 + i * 1.25, -0.03, -0.015)))
	for i in 8: J535._box(st, Vector3(0.05, 0.28, 0.07), Vector3(-9.3 + i * 2.7, 0, 0.01), 0.01)

static func _leg(st: SurfaceTool) -> void:      # 0.25 x 0.8 x 0.25
	J535._box(st, Vector3(0.05, 0.76, 0.2), Vector3.ZERO, 0.012)
	for x: float in [-0.09, 0.09]: J535._box(st, Vector3(0.035, 0.76, 0.22), Vector3(x, 0, 0), 0.01)
	J535._box(st, Vector3(0.36, 0.04, 0.36), Vector3(0, -0.38, 0), 0.012); J535._box(st, Vector3(0.3, 0.04, 0.26), Vector3(0, 0.38, 0), 0.01)
	for x: float in [-0.14, 0.14]: for z: float in [-0.14, 0.14]: D505._add_bolt(st, Vector3(x, -0.36, z), 0.02, 0.02, Vector3.UP)

## A crusher post, 1 x 6 x 0.8; `inner` is the side (on Z) the ram slides on.
static func _post(st: SurfaceTool, inner: float) -> void:
	J535._box(st, Vector3(0.8, 6.0, 0.6), Vector3.ZERO, 0.04)
	for x: float in [-0.44, 0.44]: J535._box(st, Vector3(0.12, 6.0, 0.8), Vector3(x, 0, 0), 0.03)
	J535._box(st, Vector3(0.24, 5.0, 0.1), Vector3(0, 0.2, inner * 0.35), 0.02); J535._box(st, Vector3(1.14, 0.3, 0.94), Vector3(0, -2.85, 0), 0.04)
	for i in 5: J535._box(st, Vector3(0.84, 0.08, 0.76), Vector3(0, -1.9 + i * 1.05, 0), 0.02)
	for x: float in [-0.5, 0.5]: for i in 9: for z: float in [-0.28, 0.28]: D505._add_bolt(st, Vector3(x, -2.3 + i * 0.55, z), 0.035, 0.03, Vector3(signf(x), 0, 0))

static func _head(st: SurfaceTool) -> void:      # 1.6 x 0.8 x 4.4
	J535._box(st, Vector3(1.3, 0.7, 4.2), Vector3.ZERO, 0.05)
	for y: float in [-0.35, 0.35]: J535._box(st, Vector3(1.6, 0.1, 4.4), Vector3(0, y, 0), 0.03)
	for i in 6: J535._box(st, Vector3(1.5, 0.62, 0.07), Vector3(0, 0, -1.95 + i * 0.78), 0.02)
	for z: float in [-0.75, 0.75]: J535._put(st, K511.tube(0.36, 0.4, 0.26), Vector3(0, -0.46, z)); J535._put(st, K511.tube(0.4, 0.42, 0.2), Vector3(0, 0.48, z))

## The ram, 2 x 1.6 x 2.6, on two pistons that reach the head 3 m above it.
static func _ram(st: SurfaceTool) -> void:
	J535._box(st, Vector3(1.8, 1.5, 2.4), Vector3.ZERO, 0.06)
	for y: float in [-0.7, 0.7]: J535._box(st, Vector3(2.0, 0.2, 2.6), Vector3(0, y, 0), 0.04)
	for s: float in [-1.0, 1.0]:
		for i in 4: J535._box(st, Vector3(0.1, 1.25, 0.1), Vector3(s * 0.93, 0, -0.9 + i * 0.6), 0.025)
		for i in 3: J535._box(st, Vector3(0.1, 1.25, 0.1), Vector3(-0.6 + i * 0.6, 0, s * 1.23), 0.025)
		J535._put(st, K511.tube(0.15, 0.15, 2.0), Vector3(0, 1.7, s * 0.75)); J535._put(st, K511.tube(0.24, 0.28, 0.2), Vector3(0, 0.88, s * 0.75))
		for i in 6: D505._add_bolt(st, Vector3(s * 1.0, 0.7, -1.1 + i * 0.44), 0.035, 0.03, Vector3(s, 0, 0))

static func _teeth(st: SurfaceTool) -> void:
	J535._box(st, Vector3(2.1, 0.1, 2.7), Vector3.ZERO, 0.02)
	for x in 5: for z in 6: J535._put(st, K511._lathe([Vector2(0, 0.0), Vector2(0.14, 0.0), Vector2(0.03, -0.16), Vector2(0, -0.17)]), Vector3(-0.8 + x * 0.4, -0.045, -1.1 + z * 0.44))

static func _gate(st: SurfaceTool) -> void:      # 0.5 x 1.2 x 0.5
	J535._box(st, Vector3(0.44, 1.06, 0.44), Vector3(0, -0.02, 0), 0.03); J535._box(st, Vector3(0.62, 0.05, 0.62), Vector3(0, -0.575, 0), 0.015); J535._box(st, Vector3(0.5, 0.09, 0.5), Vector3(0, 0.54, 0), 0.03)
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(0.34, 0.74, 0.02), Vector3(0, -0.1, s * 0.225), 0.008); J535._box(st, Vector3(0.03, 0.12, 0.03), Vector3(0.12, -0.05, s * 0.24), 0.008)
		for i in 3: J535._box(st, Vector3(0.22, 0.015, 0.02), Vector3(0, -0.36 + i * 0.045, s * 0.236), 0.004)
		st.append_from(K511.tube(0.13, 0.13, 0.08), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.5, s * 0.26)))
		for x: float in [-0.25, 0.25]: D505._add_bolt(st, Vector3(x, -0.55, s * 0.25), 0.028, 0.025, Vector3.UP)

## The barrier arm, 6.4 long round its middle, thinner to the tip; the counterweight hangs behind the post.
static func _arm(st: SurfaceTool) -> void:
	J535._box(st, Vector3(3.3, 0.18, 0.12), Vector3(-1.55, 0, 0), 0.03); J535._box(st, Vector3(3.2, 0.13, 0.09), Vector3(1.6, 0, 0), 0.025); J535._box(st, Vector3(0.12, 0.2, 0.15), Vector3(0.08, 0, 0), 0.02)
	J535._box(st, Vector3(0.7, 0.12, 0.08), Vector3(-3.5, 0, 0), 0.02); J535._box(st, Vector3(0.28, 0.34, 0.3), Vector3(-3.78, -0.04, 0), 0.04); J535._box(st, Vector3(0.05, 0.17, 0.13), Vector3(3.18, 0, 0), 0.015)

## The lift bridge's leaf, 0.6 x 8 x 7 on edge: the road side is -X, the ribs show on +X.
static func _leaf(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.2, 8.0, 7.0), Vector3(-0.2, 0, 0), 0.03)
	for z: float in [-3.4, 0.0, 3.4]: J535._box(st, Vector3(0.36, 8.0, 0.12), Vector3(0.06, 0, z), 0.03); J535._box(st, Vector3(0.07, 8.0, 0.4), Vector3(0.265, 0, z), 0.02)
	for i in 7: J535._box(st, Vector3(0.3, 0.1, 6.8), Vector3(0.02, -3.9 + i * 1.3, 0), 0.02)
	for i in 6:
		for s: float in [-1.0, 1.0]:
			var one := J535._tool(); J535._box(one, Vector3(0.05, 0.12, 3.4), Vector3.ZERO, 0.015)
			st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.RIGHT, s * (1.0 if i % 2 == 0 else -1.0) * 0.36), Vector3(0.12, -3.25 + i * 1.3, s * 1.7)))
	J535._box(st, Vector3(0.66, 0.14, 7.1), Vector3(0, 3.95, 0), 0.03)

static func _plate(st: SurfaceTool) -> void:
	for i in 4: J535._box(st, Vector3(0.05, 1.86, 6.6), Vector3(0, -2.85 + i * 1.9, 0), 0.015)
	for i in 4: for z: float in [-3.15, -1.05, 1.05, 3.15]: for s: float in [-0.82, 0.82]: D505._add_bolt(st, Vector3(-0.025, -2.85 + i * 1.9 + s, z), 0.04, 0.02, Vector3.LEFT)

static func _moor(st: SurfaceTool) -> void:      # 0.6 x 0.8 x 0.6
	J535._box(st, Vector3(0.6, 0.08, 0.6), Vector3(0, -0.36, 0), 0.02)
	J535._put(st, K511._lathe([Vector2(0, 0.4), Vector2(0.16, 0.39), Vector2(0.24, 0.35), Vector2(0.26, 0.29), Vector2(0.23, 0.24), Vector2(0.17, 0.2), Vector2(0.15, 0.1), Vector2(0.15, -0.16), Vector2(0.19, -0.27), Vector2(0.24, -0.32), Vector2(0, -0.33)]))
	st.append_from(K511.tube(0.055, 0.055, 0.6), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.05, 0)))
	for x: float in [-0.23, 0.23]: for z: float in [-0.23, 0.23]: D505._add_bolt(st, Vector3(x, -0.32, z), 0.03, 0.025, Vector3.UP)
