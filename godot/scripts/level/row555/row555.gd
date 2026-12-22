extends RefCounted
## row555 (`--no-row555` leaves it out; PC only): Container Row's dressing (yard/row_look52.gd) up close. Open door leaves
## were flat slabs, lock bars square sticks, the cargo plain blocks, the gantry's ladders, feet and lamps boxes, its cables
## square. The leaves are ribbed and framed, the lock bars round with cams and handles, the cargo framed crates with a
## strap, the ladders round, the lamps finned hoods. Same places, sizes, colours and lights; nothing here can be touched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-row555") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")
const S554 := preload("res://scripts/level/stage554/stage554.gd")

## `S` is the batch of unit boxes just before it is drawn, `steel` arena_look's steel_mat.
static func dress(S, steel: Callable) -> void:
	if not ON: return
	for key: String in S.xfs.keys():
		var all: Array = S.xfs[key]
		if key.begins_with("leaf|"): _swap(S, key, _keep("leaf", _leaf), Vector3(1.18, 2.3, 0.07))
		elif key.begins_with("cargo|"): _swap(S, key, _keep("crate", _crate), Vector3(0.75, 0.8, 0.24))
		elif key == "lockbar":      # on a closed door the bar is 0.06 deep across the door and 0.05 along it; on an open leaf it is square
			var closed := all.filter(func(tf: Transform3D) -> bool: return absf(tf.basis.x.length() - tf.basis.z.length()) > 0.005)
			S.xfs[key] = all.filter(func(tf: Transform3D) -> bool: return absf(tf.basis.x.length() - tf.basis.z.length()) <= 0.005)
			_swap(S, key, _keep("bar", _bar.bind(false)), Vector3(0.05, 2.1, 0.05))
			for tf: Transform3D in closed:
				var turn := Basis(Vector3.UP, PI / 2) if tf.basis.x.length() > tf.basis.z.length() else Basis.IDENTITY
				S.add("lockbar_door", _keep("bar_door", _bar.bind(true)), S.mats[key], Transform3D(turn * Basis.from_scale(Vector3(1, tf.basis.y.length() / 2.1, 1)), tf.origin))
		elif key == "cable": S554.round_cables(S)
		elif key == "bulb": S.meshes[key] = S554.bulb()
		elif key == "g_yel": S.xfs[key] = T550.angles(all, 0.19)
		elif key == "g_haz": _swap(S, key, _keep("foot", _foot), Vector3(0.74, 0.8, 0.74)); S.mats[key] = steel.call("hazard", false)
		elif key == "g_dark":      # ladder rails and rungs are long and thin, the lamp housings are not
			var thin := []; var boxes := []
			for tf: Transform3D in all: (boxes if tf.basis.get_scale().z > 0.45 and tf.basis.get_scale().y > 0.2 else thin).append(tf)
			S.xfs[key] = thin; S.meshes[key] = S554.cable(); S.mats[key] = steel.call("dark", false); S554.along(S, key)
			for tf: Transform3D in boxes: S.add("g_lamp", _keep("lamp", _lamp), steel.call("dark", false), Transform3D(Basis.IDENTITY, tf.origin))
		elif key == "l_pole": S.meshes[key] = S554.cable()
		elif key == "l_foot": _swap(S, key, _keep("lfoot", _lamp_foot), Vector3(0.5, 0.12, 0.5))
		elif key == "l_head": _swap(S, key, _keep("lhead", _lamp_head), Vector3(0.7, 0.4, 0.3))

static func _keep(key: String, make: Callable) -> Mesh: return T550._keep("555" + key, make)

## Puts `mesh`, made in metres at the size `made` with its thin side along Z, where the unit box of each piece was.
static func _swap(S, key: String, mesh: Mesh, made: Vector3) -> void:
	S.meshes[key] = mesh
	for i in S.xfs[key].size():
		var tf: Transform3D = S.xfs[key][i]; var b := tf.basis
		if b.x.length() < b.z.length() - 0.001: b = Basis(-b.z, b.y, b.x)
		S.xfs[key][i] = Transform3D(Basis(b.x / made.x, b.y / made.y, b.z / made.z), tf.origin)

## Both faces the same, since a leaf swings to either side.
static func _leaf(st: SurfaceTool) -> void:
	J535._box(st, Vector3(1.1, 2.2, 0.03), Vector3.ZERO, 0.008)
	for x: float in [-0.55, 0.55]: J535._box(st, Vector3(0.08, 2.3, 0.07), Vector3(x, 0, 0), 0.015)
	for y: float in [-1.1, 1.1]: J535._box(st, Vector3(1.18, 0.1, 0.07), Vector3(0, y, 0), 0.015)
	for i in 5: J535._box(st, Vector3(0.11, 2.02, 0.056), Vector3(-0.4 + i * 0.2, 0, 0), 0.014)
	for x: float in [-0.62, 0.62]: for i in 4: J535._put(st, K511.tube(0.025, 0.025, 0.14), Vector3(x * 0.96, -0.9 + i * 0.6, 0))

static func _bar(st: SurfaceTool, handle: bool) -> void:
	J535._put(st, K511.tube(0.022, 0.022, 2.1))
	for y: float in [-1.0, 1.0]: J535._box(st, Vector3(0.09, 0.07, 0.06), Vector3(0, y, 0), 0.012)
	for y: float in [-0.62, 0.0, 0.62]: J535._box(st, Vector3(0.1, 0.05, 0.06), Vector3(0, y, 0), 0.01)
	if handle: J535._box(st, Vector3(0.24, 0.035, 0.07), Vector3(0.11, -0.25, 0), 0.008)
	J535._box(st, Vector3(0.06, 0.07, 0.05), Vector3(0, -0.25, 0.0), 0.01)

static func _crate(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.71, 0.76, 0.19), Vector3.ZERO, 0.012)
	for x: float in [-0.335, 0.335]: J535._box(st, Vector3(0.08, 0.8, 0.24), Vector3(x, 0, 0), 0.014)
	for y: float in [-0.36, 0.36]: J535._box(st, Vector3(0.6, 0.08, 0.235), Vector3(0, y, 0), 0.014)
	for i in 3: J535._box(st, Vector3(0.6, 0.008, 0.2), Vector3(0, -0.18 + i * 0.18, 0), 0.003)
	for s: float in [-1.0, 1.0]:
		var one := J535._tool(); J535._box(one, Vector3(0.07, 0.86, 0.02), Vector3.ZERO, 0.005); st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.BACK, 0.75), Vector3(0, 0, s * 0.103)))
	for x: float in [-0.335, 0.335]: for y: float in [-0.36, 0.36]: J535._bolt(st, Vector3(x, y, 0.12), 0.014, 0.01, Vector3.BACK)

## A gantry leg's band, bolted on all four sides.
static func _foot(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.74, 0.8, 0.74), Vector3.ZERO, 0.03)
	for i in 4:
		var one := J535._tool()
		for x: float in [-0.27, 0.27]: for y: float in [-0.29, 0.29]: D505._add_bolt(one, Vector3(x, y, 0.37), 0.035, 0.025, Vector3.BACK)
		one.index()
		st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3.ZERO))

## The lamp housing on a gantry post, 0.45 x 0.4 x 0.5; its light plate sits on +X or -X, so both ends carry a hood.
static func _lamp(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.42, 0.34, 0.44), Vector3.ZERO, 0.04)
	for i in 5: J535._box(st, Vector3(0.018, 0.4, 0.5), Vector3((i - 2) * 0.075, 0, 0), 0.005)
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(0.12, 0.03, 0.5), Vector3(s * 0.255, 0.185, 0), 0.01); J535._box(st, Vector3(0.05, 0.4, 0.03), Vector3(s * 0.225, 0, 0.225), 0.01); J535._box(st, Vector3(0.05, 0.4, 0.03), Vector3(s * 0.225, 0, -0.225), 0.01)

static func _lamp_foot(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.5, 0.06, 0.5), Vector3(0, -0.03, 0), 0.02); J535._put(st, K511.tube(0.07, 0.11, 0.12), Vector3(0, 0.03, 0))
	for x: float in [-0.19, 0.19]: for z: float in [-0.19, 0.19]: J535._bolt(st, Vector3(x, 0.0, z), 0.025, 0.02, Vector3.UP)

## The roof lamp's head, its light plate 0.17 in front (+Z).
static func _lamp_head(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.66, 0.36, 0.2), Vector3(0, 0, 0.03), 0.03)
	for i in 6: J535._box(st, Vector3(0.02, 0.32, 0.1), Vector3(-0.25 + i * 0.1, 0, -0.1), 0.006)
	for y: float in [-0.185, 0.185]: J535._box(st, Vector3(0.7, 0.03, 0.12), Vector3(0, y, 0.12), 0.01)
	for x: float in [-0.335, 0.335]: J535._box(st, Vector3(0.03, 0.4, 0.12), Vector3(x, 0, 0.12), 0.01); J535._box(st, Vector3(0.025, 0.3, 0.05), Vector3(x * 1.1, -0.1, 0), 0.008); J535._wheel(st, Vector3(x * 1.1, 0, 0), 0.04, 0.05)
	J535._box(st, Vector3(0.76, 0.03, 0.05), Vector3(0, -0.245, 0), 0.008)
