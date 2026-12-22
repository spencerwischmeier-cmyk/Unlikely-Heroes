extends RefCounted
## pen551 (`--no-pen551` leaves it out; PC only): the Crane Yard's own machines up close (areas/yard.gd, yard_life.gd). The
## bot cages were sticks between two slabs, the overhead trolleys and the hook block plain boxes, the hanging container a
## red brick, the watch tower's roof a slab over a bucket of light, the foundry ladle a closed tub with a glowing lid. The
## cages have a ribbed roof, shoes and rails; the trolleys a winch drum, motor and wheels; the hook block cheek plates and a
## round magnet; the container ribs and corner blocks; the lamp a finned drum; the ladle a wall, a lip and metal inside it.
## Each piece keeps its node, material and place. Colliders, lights, motion and the drops are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pen551") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")

## `n`: floor, roof, stripe, four posts, then bars; `door`: nine bars, a cross rail, the lock.
static func cage(n: Node3D, door: Node3D, w: float, h: float, d: float) -> void:
	if not ON: return
	var own := T550._meshes(n); var gate := T550._meshes(door)
	own[0].mesh = T550._keep("ca_floor", _cage_floor.bind(w, d)); own[1].mesh = T550._keep("ca_roof", _cage_roof.bind(w + 0.2, d + 0.2)); own[2].mesh = T550._keep("ca_stripe", _cage_stripe.bind(w, d))
	for i in 4: own[3 + i].mesh = T550._keep("ca_post", _cage_post.bind(h))
	own[3].mesh = T550._keep("ca_rails", _cage_rails.bind(w, h, d))
	gate[9].mesh = T550._keep("ca_gate", _cage_gate.bind(w, h)); gate[10].mesh = T550._keep("ca_lock", _lock)

## An overhead trolley's body box and the slab on it.
static func trolley(body: MeshInstance3D, top: MeshInstance3D) -> void:
	if not ON: return
	var s: Vector3 = (body.mesh as BoxMesh).size; var t: Vector3 = (top.mesh as BoxMesh).size
	body.mesh = T550._keep("tr %s" % s, _trolley.bind(s)); top.mesh = T550._keep("tt %s" % t, _slab.bind(t))

static func hook(block: MeshInstance3D, magnet: MeshInstance3D) -> void:
	if not ON: return
	block.mesh = T550._keep("hk_block", _block); magnet.mesh = T550._keep("hk_magnet", _magnet)

## A round warning light lying along its own Y.
static func eye(glow: MeshInstance3D, r: float) -> void:
	if not ON: return
	glow.mesh = T550._keep("eye %.2f" % r, _eye.bind(r))

static func load_box(box: MeshInstance3D, bar: MeshInstance3D) -> void:
	if not ON: return
	box.mesh = T550._keep("lo_box", _container.bind((box.mesh as BoxMesh).size)); bar.mesh = T550._keep("lo_bar", _spreader)

## The watch tower's roof, and its lamp (drum, glass).
static func watch(roof: MeshInstance3D, lamp: Node3D) -> void:
	if not ON: return
	var own := T550._meshes(lamp)
	roof.mesh = T550._keep("wa_roof", _roof); own[0].mesh = T550._keep("wa_drum", _drum); own[1].mesh = T550._keep("wa_glass", _glass)

## tub, metal, cross bar, two arms
static func ladle(n: Node3D) -> void:
	if not ON: return
	var own := T550._meshes(n)
	own[0].mesh = T550._keep("la_tub", _tub); own[1].mesh = T550._keep("la_metal", _metal); own[2].mesh = T550._keep("la_beam", _beam)
	own[3].mesh = T550._keep("la_arm-", _arm.bind(-1.0)); own[4].mesh = T550._keep("la_arm+", _arm.bind(1.0))

## The ladle's rope ran on through the cross bar: it ends at the ring now.
static func rope(line: MeshInstance3D) -> void:
	if not ON: return
	line.mesh = K511.tube(0.06, 0.06, 2.65); line.position.y += 0.475

static func _bolts(st: SurfaceTool, at: Array, r: float, toward: Vector3) -> void:
	for p: Vector3 in at: D505._add_bolt(st, p, r, r * 0.6, toward)

static func _cage_floor(st: SurfaceTool, w: float, d: float) -> void:
	J535._box(st, Vector3(w, 0.14, d), Vector3(0, -0.03, 0), 0.02)
	for s: float in [-1.0, 1.0]: J535._box(st, Vector3(w + 0.06, 0.2, 0.1), Vector3(0, 0, s * d * 0.5), 0.02); J535._box(st, Vector3(0.1, 0.2, d + 0.06), Vector3(s * w * 0.5, 0, 0), 0.02)
	for i in 7: J535._box(st, Vector3(0.05, 0.03, d - 0.1), Vector3((i - 3) * w / 7.5, 0.05, 0), 0.01)

static func _cage_roof(st: SurfaceTool, w: float, d: float) -> void:
	J535._box(st, Vector3(w - 0.1, 0.12, d - 0.1), Vector3(0, 0.03, 0), 0.02)
	for s: float in [-1.0, 1.0]: J535._box(st, Vector3(w, 0.2, 0.12), Vector3(0, 0, s * (d * 0.5 - 0.06)), 0.025); J535._box(st, Vector3(0.12, 0.2, d), Vector3(s * (w * 0.5 - 0.06), 0, 0), 0.025)
	for i in 5: J535._box(st, Vector3(0.09, 0.06, d - 0.2), Vector3((i - 2) * w / 5.2, 0.11, 0), 0.02)
	for x: float in [-0.36, 0.36]:      # lifting eyes
		var t := TorusMesh.new(); t.inner_radius = 0.07; t.outer_radius = 0.13; t.rings = 20; t.ring_segments = 8
		st.append_from(t, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x * w, 0.2, 0)))

## Two striped bands along the roof's long edges, where the stripe covered all of it.
static func _cage_stripe(st: SurfaceTool, w: float, d: float) -> void:
	for s: float in [-1.0, 1.0]: J535._box(st, Vector3(w - 0.1, 0.05, 0.3), Vector3(0, 0.03, s * (d * 0.5 - 0.25)), 0.01)

static func _cage_post(st: SurfaceTool, h: float) -> void:
	J535._box(st, Vector3(0.18, h, 0.18), Vector3.ZERO, 0.03); J535._box(st, Vector3(0.3, 0.12, 0.3), Vector3(0, -h * 0.5 + 0.25, 0), 0.02); J535._box(st, Vector3(0.26, 0.1, 0.26), Vector3(0, h * 0.5 - 0.15, 0), 0.02)

## The first post (back left) also carries the rails that tie the back and side bars together.
static func _cage_rails(st: SurfaceTool, w: float, h: float, d: float) -> void:
	_cage_post(st, h)
	for y: float in [-0.35, 0.55]:
		for s: float in [-1.0, 1.0]: J535._box(st, Vector3(w, 0.07, 0.03), Vector3(w * 0.5, y, s * 0.05), 0.008); J535._box(st, Vector3(0.03, 0.07, d), Vector3(s * 0.05, y, d * 0.5), 0.008); J535._box(st, Vector3(0.03, 0.07, d), Vector3(w + s * 0.05, y, d * 0.5), 0.008)

static func _cage_gate(st: SurfaceTool, w: float, h: float) -> void:
	J535._box(st, Vector3(w - 0.4, 0.12, 0.05), Vector3(0, 0, 0.03), 0.015); J535._box(st, Vector3(w - 0.4, 0.12, 0.03), Vector3(0, 0, -0.105), 0.01)
	for y: float in [-h * 0.5 + 0.25, h * 0.5 - 0.3]: J535._box(st, Vector3(w - 0.4, 0.09, 0.05), Vector3(0, y, 0.03), 0.015)
	J535._box(st, Vector3(0.5, 0.56, 0.07), Vector3(0, -0.3, 0.03), 0.025)
	_bolts(st, [Vector3(-0.2, -0.08, 0.065), Vector3(0.2, -0.08, 0.065), Vector3(-0.2, -0.52, 0.065), Vector3(0.2, -0.52, 0.065)], 0.022, Vector3.BACK)
	for i in 9: J535._box(st, Vector3(0.12, 0.17, 0.03), Vector3(-w * 0.5 + 0.45 + i * (w - 0.9) / 8.0, 0, 0.065), 0.01)

static func _lock(st: SurfaceTool) -> void:
	st.append_from(K511._lathe([Vector2(0, 0.07), Vector2(0.06, 0.062), Vector2(0.105, 0.04), Vector2(0.115, 0.015), Vector2(0.13, 0.015), Vector2(0.14, 0.0), Vector2(0.14, -0.05), Vector2(0, -0.05)]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))

## Two side frames on wheels, a winch drum between them, the motor and gearbox, all inside the old box.
static func _trolley(st: SurfaceTool, s: Vector3) -> void:
	J535._box(st, Vector3(s.x * 0.9, s.y * 0.3, s.z * 0.86), Vector3(0, -s.y * 0.3, 0), 0.04)
	for e: float in [-1.0, 1.0]:
		J535._box(st, Vector3(s.x, s.y * 0.55, s.z * 0.1), Vector3(0, -s.y * 0.2, e * s.z * 0.44), 0.03)
		for i in 5: J535._box(st, Vector3(s.x * 0.03, s.y * 0.5, s.z * 0.04), Vector3((i - 2) * s.x * 0.22, -s.y * 0.2, e * s.z * 0.49), 0.01)
		J535._box(st, Vector3(s.x * 0.05, s.y * 0.95, s.z * 0.7), Vector3(e * s.x * 0.36, 0, 0), 0.02)
		J535._wheel(st, Vector3(e * s.x * 0.31, s.y * 0.12, 0), s.y * 0.36, s.x * 0.04)
	J535._wheel(st, Vector3(0, s.y * 0.12, 0), s.y * 0.25, s.x * 0.62)
	for i in 14: J535._wheel(st, Vector3((i - 6.5) * s.x * 0.041, s.y * 0.12, 0), s.y * 0.275, s.x * 0.026)      # rope on the drum
	J535._wheel(st, Vector3(s.x * 0.2, s.y * 0.05, s.z * 0.33), s.y * 0.16, s.x * 0.34); J535._box(st, Vector3(s.x * 0.12, s.y * 0.4, s.z * 0.24), Vector3(s.x * 0.43, s.y * 0.05, s.z * 0.27), 0.03)
	for i in 6: J535._wheel(st, Vector3(s.x * (0.08 + i * 0.045), s.y * 0.05, s.z * 0.33), s.y * 0.185, s.x * 0.012)
	J535._box(st, Vector3(s.x * 0.5, s.y * 0.42, s.z * 0.12), Vector3(-s.x * 0.12, s.y * 0.1, -s.z * 0.4), 0.03)

static func _slab(st: SurfaceTool, s: Vector3) -> void:
	J535._box(st, Vector3(s.x * 0.96, s.y * 0.5, s.z * 0.96), Vector3.ZERO, 0.02)
	for e: float in [-1.0, 1.0]: J535._box(st, Vector3(s.x, s.y, 0.1), Vector3(0, 0, e * (s.z * 0.5 - 0.05)), 0.025); J535._box(st, Vector3(0.1, s.y, s.z), Vector3(e * (s.x * 0.5 - 0.05), 0, 0), 0.025)

static func _eye(st: SurfaceTool, r: float) -> void:
	var line: Array[Vector2] = [Vector2(0, 0.42), Vector2(0.3, 0.4), Vector2(0.55, 0.33)]
	for i in 3: line.append_array([Vector2(0.6 + i * 0.13, 0.3 - i * 0.07), Vector2(0.66 + i * 0.13, 0.2 - i * 0.07)])
	line.append_array([Vector2(0.98, 0.0), Vector2(1.0, -0.1), Vector2(0, -0.1)])
	for i in line.size(): line[i] *= r
	J535._put(st, K511._lathe(line))

static func _block(st: SurfaceTool) -> void:
	for e: float in [-1.0, 1.0]:
		J535._box(st, Vector3(1.0, 0.8, 0.08), Vector3(0, 0, e * 0.33), 0.03); J535._box(st, Vector3(0.7, 0.5, 0.05), Vector3(0, 0.04, e * 0.38), 0.02)
		_bolts(st, [Vector3(-0.42, 0.3, e * 0.375), Vector3(0.42, 0.3, e * 0.375), Vector3(-0.42, -0.3, e * 0.375), Vector3(0.42, -0.3, e * 0.375)], 0.04, Vector3(0, 0, e))
	for x: float in [-0.3, 0.3]:      # the two pulleys the cables come down to
		for z: float in [-0.12, 0.12]: st.append_from(K511._lathe([Vector2(0, 0.08), Vector2(0.3, 0.08), Vector2(0.33, 0.06), Vector2(0.27, 0.0), Vector2(0.33, -0.06), Vector2(0.3, -0.08), Vector2(0, -0.08)]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, 0.14, z)))
	J535._box(st, Vector3(1.2, 0.16, 0.7), Vector3(0, -0.32, 0), 0.03); J535._put(st, K511.tube(0.14, 0.2, 0.2), Vector3(0, -0.42, 0))

static func _magnet(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.2), Vector2(0.3, 0.2), Vector2(0.34, 0.12), Vector2(0.78, 0.08), Vector2(0.9, 0.02), Vector2(0.92, -0.02), Vector2(0.92, -0.17), Vector2(0.89, -0.2), Vector2(0.72, -0.2),
		Vector2(0.7, -0.15), Vector2(0.42, -0.15), Vector2(0.4, -0.2), Vector2(0, -0.2)]))
	for i in 8:
		var one := J535._tool(); J535._box(one, Vector3(0.05, 0.1, 0.5), Vector3(0, 0.12, 0.58), 0.015); st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, i * TAU / 8), Vector3.ZERO))

## A cargo container: ribbed walls between corner posts, corner blocks, two doors at one end.
static func _container(st: SurfaceTool, s: Vector3) -> void:
	J535._box(st, Vector3(s.x - 0.12, s.y - 0.1, s.z - 0.12), Vector3.ZERO, 0.01)
	for e: float in [-1.0, 1.0]:
		for i in 19: J535._box(st, Vector3(0.13, s.y - 0.3, 0.06), Vector3((i - 9) * 0.25, 0, e * (s.z * 0.5 - 0.055)), 0.022)
		for i in 9: J535._box(st, Vector3(0.13, 0.05, s.z - 0.3), Vector3((i - 4) * 0.52, e * (s.y * 0.5 - 0.045), 0), 0.018)
		J535._box(st, Vector3(0.04, s.y - 0.36, s.z * 0.44), Vector3(s.x * 0.5 - 0.05, 0, e * s.z * 0.23), 0.012)
		for z: float in [0.12, 0.38]: J535._rod(st, Vector3(s.x * 0.5 - 0.01, -s.y * 0.5 + 0.12, e * z * s.z), Vector3(s.x * 0.5 - 0.01, s.y * 0.5 - 0.12, e * z * s.z), 0.022)
		for i in 7: J535._box(st, Vector3(0.05, s.y - 0.3, 0.16), Vector3(-s.x * 0.5 + 0.05, 0, (i - 3) * 0.3), 0.02)
		for f: float in [-1.0, 1.0]:
			J535._box(st, Vector3(s.x, 0.14, 0.1), Vector3(0, f * (s.y * 0.5 - 0.07), e * (s.z * 0.5 - 0.05)), 0.02); J535._box(st, Vector3(0.12, s.y, 0.12), Vector3(f * (s.x * 0.5 - 0.06), 0, e * (s.z * 0.5 - 0.06)), 0.02)
			J535._box(st, Vector3(0.1, 0.14, s.z), Vector3(f * (s.x * 0.5 - 0.05), e * (s.y * 0.5 - 0.07), 0), 0.02)
			for g: float in [-1.0, 1.0]: J535._box(st, Vector3(0.22, 0.18, 0.2), Vector3(f * (s.x * 0.5 - 0.1), g * (s.y * 0.5 - 0.08), e * (s.z * 0.5 - 0.09)), 0.02)

static func _spreader(st: SurfaceTool) -> void:
	J535._box(st, Vector3(1.6, 0.1, 0.36), Vector3(0, 0.05, 0), 0.02); J535._box(st, Vector3(1.6, 0.22, 0.08), Vector3(0, 0, 0), 0.02)
	for e: float in [-1.0, 1.0]: J535._box(st, Vector3(0.2, 0.26, 0.42), Vector3(e * 0.7, 0, 0), 0.03); J535._put(st, K511.tube(0.09, 0.09, 0.16), Vector3(e * 0.6, 0.14, 0))

## Four sloped sheets over the watch tower, 2.9 wide, with an eaves board and a cap.
static func _roof(st: SurfaceTool) -> void:
	var c := [Vector3(-1.5, -0.1, -1.5), Vector3(1.5, -0.1, -1.5), Vector3(1.5, -0.1, 1.5), Vector3(-1.5, -0.1, 1.5)]; var top := Vector3(0, 0.55, 0)
	for i in 4:
		var a: Vector3 = c[i]; var b: Vector3 = c[(i + 1) % 4]; var n := ((a + b) * 0.5).normalized(); n.y = 0.0; n = (n.normalized() * 0.4 + Vector3.UP).normalized()
		J535._face(st, [a, b, top], n); J535._face(st, [a - Vector3(0, 0.04, 0), b - Vector3(0, 0.04, 0), top - Vector3(0, 0.04, 0)], -n)
		J535._rod(st, a, top, 0.045); J535._rod(st, a, b, 0.05)
		for k: float in [0.25, 0.5, 0.75]:
			var p := a.lerp(b, k); var up := 1.0 - absf(k - 0.5) * 2.0; var mid := (a + b) * 0.5
			J535._rod(st, p + n * 0.01, p + (top - mid) * up + n * 0.01, 0.022)
	J535._put(st, K511.tube(0.08, 0.16, 0.2), Vector3(0, 0.6, 0))

## Searchlight, its mouth down its own +Y.
static func _drum(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0.31, 0.3), Vector2(0.35, 0.3), Vector2(0.37, 0.28), Vector2(0.37, 0.22), Vector2(0.34, 0.2), Vector2(0.34, -0.1), Vector2(0.3, -0.12), Vector2(0.3, -0.15), Vector2(0.33, -0.16), Vector2(0.33, -0.19), Vector2(0.27, -0.2),
		Vector2(0.27, -0.23), Vector2(0.3, -0.24), Vector2(0.3, -0.27), Vector2(0.18, -0.32), Vector2(0, -0.34)]))
	J535._put(st, K511._lathe([Vector2(0, 0.1), Vector2(0.3, 0.12), Vector2(0.31, 0.3)]))
	for e: float in [-1.0, 1.0]: J535._wheel(st, Vector3(e * 0.38, 0, 0), 0.07, 0.1); J535._rod(st, Vector3(e * 0.42, 0, 0), Vector3(e * 0.42, 0, 0.62), 0.035)      # its fork, down to the deck (+Z here)
	J535._rod(st, Vector3(-0.42, 0, 0.6), Vector3(0.42, 0, 0.6), 0.045)
	for i in 3: J535._rod(st, Vector3((i - 1) * 0.2, 0.31, -0.33 if i == 1 else -0.26), Vector3((i - 1) * 0.2, 0.31, 0.33 if i == 1 else 0.26), 0.012)

static func _glass(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, -0.045), Vector2(0.2, -0.05), Vector2(0.3, -0.07), Vector2(0.3, -0.1), Vector2(0, -0.1)]))

## Ladle: 2.0 at the lip, 1.6 at the foot, 2.6 high, open, with two bands and the arms' pins.
static func _tub(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(1.78, 0.5), Vector2(1.84, 1.3), Vector2(2.06, 1.34), Vector2(2.08, 1.24), Vector2(1.98, 1.18), Vector2(1.93, 0.6), Vector2(2.02, 0.56), Vector2(2.0, 0.28), Vector2(1.89, 0.25), Vector2(1.77, -0.6),
		Vector2(1.86, -0.63), Vector2(1.83, -0.9), Vector2(1.71, -0.93), Vector2(1.62, -1.22), Vector2(1.5, -1.3), Vector2(0, -1.3)]))
	for i in 12:
		var one := J535._tool(); J535._box(one, Vector3(0.09, 1.0, 0.12), Vector3(0, -0.2, 1.87), 0.02); st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, (i + 0.5) * TAU / 12), Vector3.ZERO))
	for e: float in [-1.0, 1.0]: J535._wheel(st, Vector3(e * 2.12, 0.45, 0), 0.3, 0.3)

## Metal in it, a hand under the lip (its node sat on top of the closed tub).
static func _metal(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, -0.25), Vector2(1.2, -0.25), Vector2(1.83, -0.23), Vector2(1.83, -0.3), Vector2(0, -0.3)]))

static func _beam(st: SurfaceTool) -> void:
	for e: float in [-1.0, 1.0]: J535._box(st, Vector3(4.7, 0.09, 0.34), Vector3(0, e * 0.15, 0), 0.02); J535._box(st, Vector3(0.36, 0.42, 0.42), Vector3(e * 2.2, 0, 0), 0.04)
	J535._box(st, Vector3(4.6, 0.3, 0.1), Vector3.ZERO, 0.01)
	for i in 5: J535._box(st, Vector3(0.06, 0.26, 0.3), Vector3((i - 2) * 0.75, 0, 0), 0.01)
	var t := TorusMesh.new(); t.inner_radius = 0.16; t.outer_radius = 0.3; t.rings = 24; t.ring_segments = 10; st.append_from(t, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.36, 0)))

## An arm from the beam to the tub's pin, which lies 1.15 under its middle.
static func _arm(st: SurfaceTool, e: float) -> void:
	J535._box(st, Vector3(0.12, 2.1, 0.32), Vector3(e * 0.03, -0.05, 0), 0.03); J535._wheel(st, Vector3(e * 0.03, -1.15, 0), 0.4, 0.14); J535._wheel(st, Vector3(e * 0.1, -1.15, 0), 0.17, 0.14)
