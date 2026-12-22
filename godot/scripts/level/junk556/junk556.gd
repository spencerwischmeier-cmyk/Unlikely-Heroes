extends RefCounted
## junk556 (`--no-junk556` leaves it out; PC only): the Junkyard's hand-made landmarks (areas/junkyard.gd) up close. The car
## on blocks was three boxes, Vesk's radio a box, the scarecrow and the scrap Dodger boxes on a stick, the windmill four
## planks, the telescope a plain cone, the engine a drum with four discs, the oil tank's ladder and hoops flat. Each piece
## gets its real shape in the same node, material, place and size; colliders, lights, texts and motion are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-junk556") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")

static func _keep(key: String, make: Callable) -> Mesh: return T550._keep("556" + key, make)
static func _own(n: Node) -> Array[MeshInstance3D]: return T550._meshes(n)

## The bare meshes `n` was given since it had `had` children.
static func _since(n: Node, had: int) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for i in range(had, n.get_child_count()): if n.get_child(i) is MeshInstance3D: out.append(n.get_child(i))
	return out

## Every thin pole since `had`: round, with a lip, a foot collar and a cap.
static func poles(n: Node, had: int) -> void:
	if not ON: return
	for mi in _since(n, had):
		var c := mi.mesh as CylinderMesh
		if c == null or c.height < 0.9 or maxf(c.top_radius, c.bottom_radius) > 0.15: continue
		mi.mesh = _keep("pole %.3f %.3f %.3f" % [c.top_radius, c.bottom_radius, c.height], _pole.bind(c.top_radius, c.bottom_radius, c.height))

static func _pole(st: SurfaceTool, rt: float, rb: float, h: float) -> void:
	J535._put(st, K511.tube(rt, rb, h)); J535._put(st, K511.tube(rb * 1.35, rb * 1.5, rb * 1.6), Vector3(0, -h * 0.5 + rb * 0.8, 0)); J535._put(st, K511.tube(rt * 1.3, rt * 1.3, rt * 1.2), Vector3(0, h * 0.5 - rt * 0.6, 0))

## `n` holds body, cabin, windscreen, three tyres and the block under the fourth corner; the front looks down -Z.
static func car(n: Node3D) -> void:
	if not ON: return
	var own := _own(n)
	own[0].mesh = _keep("body", _car_body); own[1].mesh = _keep("cabin", _car_cabin); own[2].mesh = _keep("glass", _car_glass); own[2].mesh.remove_meta("made556");      # glass does not rust
	own[6].mesh = _keep("trim", _car_trim)

static func _car_body(st: SurfaceTool) -> void:      # round (0, 0.75, 0)
	J535._prism(st, [Vector2(-1.72, -0.28), Vector2(-1.8, -0.1), Vector2(-1.78, 0.12), Vector2(-1.66, 0.22), Vector2(-0.8, 0.36), Vector2(1.1, 0.38), Vector2(1.68, 0.28), Vector2(1.8, 0.1), Vector2(1.78, -0.2), Vector2(1.7, -0.3)], 0.86, 0.8)
	J535._box(st, Vector3(1.5, 0.12, 3.3), Vector3(0, -0.34, 0), 0.03)
	J535._prism(st, [Vector2(-1.6, 0.2), Vector2(-1.5, 0.27), Vector2(-0.85, 0.4), Vector2(-0.8, 0.3)], 0.5, 0.42)      # bonnet bulge
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.1, 1.1]: _arch(st, Vector3(s * 0.87, -0.37, z), 0.47)
		J535._box(st, Vector3(0.05, 0.09, 1.25), Vector3(s * 0.885, -0.24, 0), 0.02)      # sill
		J535._box(st, Vector3(0.016, 0.5, 0.92), Vector3(s * 0.853, 0.03, 0.12), 0.006); J535._box(st, Vector3(0.035, 0.03, 0.16), Vector3(s * 0.87, 0.17, 0.44), 0.01)      # door and its handle
		J535._put(st, K511._lathe([Vector2(0, 0.02), Vector2(0.1, 0.02), Vector2(0.13, 0.0), Vector2(0.13, -0.06), Vector2(0, -0.06)]), Vector3(s * 0.52, 0.27, -1.35))      # lamp housings on the wings

## A wheel arch: eleven short bars over the tyre.
static func _arch(st: SurfaceTool, at: Vector3, r: float) -> void:
	for i in 11:
		var a := PI * i / 10.0; var one := J535._tool(); J535._box(one, Vector3(0.14, 0.05, 0.17), Vector3.ZERO, 0.015)
		st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2 - a), at + Vector3(0, sin(a), cos(a)) * r))

static func _car_cabin(st: SurfaceTool) -> void:      # round (0, 1.4, 0.2)
	var low := [Vector2(-0.9, -0.3), Vector2(0.88, -0.3), Vector2(0.8, -0.22), Vector2(-0.85, -0.22)]
	J535._prism(st, low, 0.8, 0.79)
	J535._prism(st, [Vector2(-0.52, 0.24), Vector2(-0.44, 0.3), Vector2(0.42, 0.3), Vector2(0.52, 0.24)], 0.7, 0.64)
	for s: float in [-1.0, 1.0]:
		J535._rod(st, Vector3(s * 0.77, -0.26, -0.86), Vector3(s * 0.68, 0.26, -0.48), 0.035); J535._rod(st, Vector3(s * 0.77, -0.26, 0.82), Vector3(s * 0.68, 0.26, 0.48), 0.05); J535._rod(st, Vector3(s * 0.775, -0.26, 0.06), Vector3(s * 0.69, 0.26, 0.04), 0.035)
	J535._box(st, Vector3(0.9, 0.03, 0.05), Vector3(0, 0.33, -0.2), 0.01); J535._box(st, Vector3(0.9, 0.03, 0.05), Vector3(0, 0.33, 0.2), 0.01)      # roof rack
	for s: float in [-0.42, 0.42]: J535._box(st, Vector3(0.04, 0.05, 0.75), Vector3(s, 0.325, 0), 0.01)

## The glass, round the old windscreen's place: 0.91 in front of the cabin's middle.
static func _car_glass(st: SurfaceTool) -> void:
	J535._prism(st, [Vector2(0.09, -0.24), Vector2(0.46, 0.25), Vector2(1.36, 0.25), Vector2(1.7, -0.24)], 0.755, 0.665)

## Round the block under the missing wheel (0.6, 0.1, -1.6): the block, bumpers, grille, lamps' glass, hubs, the bare axle.
static func _car_trim(st: SurfaceTool) -> void:
	var o := Vector3(-0.6, -0.1, 1.6)
	J535._box(st, Vector3(0.5, 0.2, 0.5), Vector3.ZERO, 0.03)
	J535._box(st, Vector3(1.6, 0.1, 0.08), o + Vector3(0, 0.52, -1.84), 0.025); J535._box(st, Vector3(1.6, 0.1, 0.08), o + Vector3(0, 0.52, 1.84), 0.025)
	for i in 5: J535._box(st, Vector3(0.9, 0.022, 0.03), o + Vector3(0, 0.66 + i * 0.05, -1.795), 0.006)
	for x: float in [-0.62, 0.62]:
		st.append_from(K511._lathe([Vector2(0, 0.05), Vector2(0.06, 0.045), Vector2(0.1, 0.03), Vector2(0.125, 0.03), Vector2(0.125, -0.03), Vector2(0, -0.03)]), 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), o + Vector3(x, 0.79, -1.79)))
		J535._box(st, Vector3(0.05, 0.12, 0.1), o + Vector3(x * 0.6, 0.5, -1.79), 0.01); J535._box(st, Vector3(0.2, 0.09, 0.03), o + Vector3(x, 0.82, 1.79), 0.01)
	for p: Vector3 in [Vector3(-0.99, 0.38, 1.1), Vector3(0.99, 0.38, 1.1), Vector3(-0.99, 0.38, -1.1), Vector3(0.84, 0.38, -1.1)]:
		J535._wheel(st, o + p, 0.13, 0.08)
		for i in 5: J535._wheel(st, o + p + Vector3(signf(p.x) * 0.045, sin(i * TAU / 5) * 0.08, cos(i * TAU / 5) * 0.08), 0.017, 0.03)

## `box` is the radio (0.6 x 0.38 x 0.26, front to -Z) with its lit dial as the only child, `wire` the aerial standing at its back.
static func radio(box: MeshInstance3D, wire: MeshInstance3D) -> void:
	if not ON: return
	box.mesh = _keep("radio", _radio); _own(box)[0].mesh = _keep("dial", _dial); wire.mesh = _keep("aerial", _aerial)
	var trim := J535._mesh(box, _keep("radio_trim", _radio_trim), wire.material_override); trim.name = "Trim"

static func _radio(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.6, 0.36, 0.24), Vector3(0, -0.005, 0.01), 0.045); J535._box(st, Vector3(0.24, 0.02, 0.02), Vector3(0.12, 0.095, -0.12), 0.006); J535._box(st, Vector3(0.24, 0.02, 0.02), Vector3(0.12, -0.095, -0.12), 0.006)
	for x: float in [-0.005, 0.245]: J535._box(st, Vector3(0.02, 0.2, 0.02), Vector3(x, 0, -0.12), 0.006)

static func _dial(st: SurfaceTool) -> void: J535._box(st, Vector3(0.22, 0.16, 0.02), Vector3(0, 0, 0.015), 0.006)

static func _radio_trim(st: SurfaceTool) -> void:
	st.append_from(K511._lathe([Vector2(0, -0.012), Vector2(0.05, -0.01), Vector2(0.1, 0.004), Vector2(0.118, 0.018), Vector2(0.13, 0.018), Vector2(0.132, 0.0), Vector2(0.132, -0.02), Vector2(0, -0.02)]), 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-0.15, 0, -0.113)))
	for i in 5: J535._box(st, Vector3(0.21 - absf(i - 2) * 0.03, 0.01, 0.01), Vector3(-0.15, (i - 2) * 0.042, -0.126), 0.003)
	for x: float in [0.05, 0.19]: st.append_from(K511.tube(0.022, 0.026, 0.03), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, -0.135, -0.12)))
	J535._rod(st, Vector3(0.12, -0.07, -0.128), Vector3(0.12, 0.07, -0.128), 0.004)
	J535._rod(st, Vector3(-0.22, 0.16, 0), Vector3(-0.22, 0.235, 0), 0.012); J535._rod(st, Vector3(0.22, 0.16, 0), Vector3(0.22, 0.235, 0), 0.012); J535._rod(st, Vector3(-0.225, 0.235, 0), Vector3(0.225, 0.235, 0), 0.016)

static func _aerial(st: SurfaceTool) -> void:
	for i in 3: J535._rod(st, Vector3(0, -0.25 + i * 0.165, 0), Vector3(0, -0.075 + i * 0.165, 0), 0.009 - i * 0.002)
	var ball := SphereMesh.new(); ball.radius = 0.014; ball.height = 0.028; ball.radial_segments = 10; ball.rings = 5; J535._put(st, ball, Vector3(0, 0.25, 0))

## `body` holds the arm bar, the overalls, the head (with its eye and pot) and two gloves.
static func scarecrow(body: Node3D) -> void:
	if not ON: return
	var own := _own(body); var head := _own(own[2])
	own[0].mesh = _keep("sc_bar", _sc_bar); own[1].mesh = _keep("sc_shirt", _sc_shirt); own[2].mesh = _keep("sc_head", _sc_head)
	head[0].mesh = _keep("sc_eye", _sc_eye); head[1].mesh = _keep("sc_pot", _sc_pot)
	for i in [3, 4]: own[i].mesh = _keep("sc_glove", _sc_glove); own[i].rotation.z = signf(own[i].position.x) * 0.25

static func _sc_bar(st: SurfaceTool) -> void:
	J535._rod(st, Vector3(-0.8, 0.01, 0), Vector3(0.8, -0.02, 0), 0.045)
	for i in 3: J535._rod(st, Vector3(-0.09, -0.07 + i * 0.045, 0.02), Vector3(0.09, -0.02 + i * 0.045, 0.02), 0.075)

## Overalls hung on the bar: a soft sack with a bib, pocket and straps, torn at the hem.
static func _sc_shirt(st: SurfaceTool) -> void:
	var one := J535._tool(); var rows := [[0.36, 0.2, 0.13], [0.4, 0.33, 0.17], [0.28, 0.36, 0.19], [0.02, 0.32, 0.18], [-0.2, 0.36, 0.21], [-0.38, 0.4, 0.23]]
	for i in rows.size() - 1:
		for k in 24:
			var q := []
			for c: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
				var row: Array = rows[c.x]; var a := TAU * c.y / 24.0; var fold := 1.0 + 0.05 * sin(a * 6.0) * c.x / 5.0
				q.append(Vector3(sin(a) * float(row[1]) * fold, float(row[0]) + (0.05 * sin(a * 9.0) if c.x == 5 else 0.0), cos(a) * float(row[2]) * fold))
			var am := TAU * (k + 0.5) / 24.0
			for t: int in [0, 2, 1, 0, 3, 2]: one.set_uv(Vector2(q[t].x + q[t].z, q[t].y)); one.set_smooth_group(1); one.add_vertex(q[t])
			if i == rows.size() - 2:      # the dark inside, seen from below
				for t: int in [0, 1, 2, 0, 2, 3]: one.set_uv(Vector2(q[t].x, q[t].y)); one.set_smooth_group(1); one.add_vertex(q[t] - Vector3(sin(am), 0, cos(am)) * 0.01)
	one.index(); one.generate_normals(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)
	J535._box(st, Vector3(0.3, 0.24, 0.02), Vector3(0, 0.12, -0.19), 0.008); J535._box(st, Vector3(0.16, 0.12, 0.02), Vector3(0, 0.1, -0.205), 0.006)
	for s: float in [-0.12, 0.12]: J535._rod(st, Vector3(s, 0.22, -0.19), Vector3(s * 1.15, 0.41, -0.08), 0.018); D505._add_bolt(st, Vector3(s, 0.21, -0.2), 0.022, 0.014, Vector3.FORWARD)

static func _sc_head(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.45, 0.36, 0.43), Vector3(0, -0.01, 0), 0.06); J535._box(st, Vector3(0.41, 0.03, 0.39), Vector3(0, 0.185, 0), 0.012); J535._box(st, Vector3(0.47, 0.025, 0.45), Vector3(0, -0.12, 0), 0.01)
	st.append_from(K511._lathe([Vector2(0.085, 0.0), Vector2(0.09, 0.02), Vector2(0.115, 0.02), Vector2(0.125, 0.0), Vector2(0.125, -0.03), Vector2(0.085, -0.03)]), 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0, -0.225)))
	for x: float in [-0.225, 0.225]: J535._wheel(st, Vector3(x, 0, 0), 0.07, 0.06)
	for x: float in [-0.17, 0.17]: for y: float in [-0.07, 0.12]: D505._add_bolt(st, Vector3(x, y, -0.215), 0.016, 0.012, Vector3.FORWARD)

static func _sc_eye(st: SurfaceTool) -> void: st.append_from(K511._lathe([Vector2(0, 0.012), Vector2(0.05, 0.008), Vector2(0.088, -0.004), Vector2(0, -0.01)]), 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))

## An upturned cooking pot: rolled rim, a dent of a lid, one handle.
static func _sc_pot(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.15), Vector2(0.15, 0.15), Vector2(0.18, 0.135), Vector2(0.195, 0.1), Vector2(0.24, -0.11), Vector2(0.27, -0.12), Vector2(0.275, -0.14), Vector2(0.26, -0.15), Vector2(0.23, -0.14), Vector2(0.18, 0.09), Vector2(0, 0.1)]))
	J535._rod(st, Vector3(0.22, -0.06, 0), Vector3(0.52, -0.02, 0), 0.02); J535._put(st, K511.tube(0.03, 0.03, 0.02), Vector3(0.52, -0.02, 0))

static func _sc_glove(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.16, 0.14, 0.08), Vector3(0, -0.01, 0), 0.03); J535._put(st, K511.tube(0.075, 0.06, 0.09), Vector3(0, 0.1, 0))
	for i in 4: J535._rod(st, Vector3(-0.06 + i * 0.04, -0.06, 0), Vector3(-0.07 + i * 0.047, -0.155 - 0.012 * (i % 3), -0.01), 0.018)
	J535._rod(st, Vector3(0.07, 0.0, -0.01), Vector3(0.12, -0.08, -0.03), 0.02)

## The scrap Dodger since `had`: plinth, ball, band, eye, then an arm each side with a rotor node after it.
static func statue(L: Node, had: int) -> void:
	if not ON: return
	var own := _since(L, had)
	var ball := SphereMesh.new(); ball.radial_segments = 48; ball.rings = 24; own[1].mesh = ball
	(own[2].mesh as TorusMesh).rings = 48; (own[2].mesh as TorusMesh).ring_segments = 12; own[3].mesh = _keep("st_eye", _st_eye)
	var ring := J535._mesh(own[2], _keep("st_ring", _st_ring), own[4].material_override); ring.position = own[3].position - own[2].position
	for i in [4, 5]: own[i].mesh = _keep("st_arm", _st_arm)
	for i in range(had, L.get_child_count()):
		var n := L.get_child(i)
		if n is MeshInstance3D or not n is Node3D: continue
		var blades := _own(n); if blades.size() != 2: continue
		blades[0].mesh = _keep("st_rotor", _st_rotor); blades[1].mesh = _keep("st_hub", _st_hub)

static func _st_eye(st: SurfaceTool) -> void: st.append_from(_cap(0.29, 0.075), 0, Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO))
static func _cap(r: float, h: float) -> Mesh:
	var line: Array[Vector2] = []
	for i in 7: line.append(Vector2(r * sin(i / 6.0 * PI / 2), h * cos(i / 6.0 * PI / 2)))
	line.append(Vector2(0, 0)); return K511._lathe(line)

static func _st_ring(st: SurfaceTool) -> void:
	st.append_from(K511._lathe([Vector2(0.29, 0.0), Vector2(0.3, 0.06), Vector2(0.35, 0.07), Vector2(0.38, 0.04), Vector2(0.38, -0.08), Vector2(0.29, -0.08)]), 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))
	for i in 8: D505._add_bolt(st, Vector3(cos(i * TAU / 8) * 0.34, sin(i * TAU / 8) * 0.34, -0.06), 0.018, 0.018, Vector3.FORWARD)

static func _st_arm(st: SurfaceTool) -> void: J535._rod(st, Vector3(-0.25, 0, 0), Vector3(0.25, 0, 0), 0.04); J535._put(st, K511.tube(0.06, 0.075, 0.1), Vector3(0.25, 0.02, 0)); J535._put(st, K511.tube(0.06, 0.075, 0.1), Vector3(-0.25, 0.02, 0))

## Four bent blades, 0.9 across; the hub sits where the second bar was.
static func _st_rotor(st: SurfaceTool) -> void:
	for i in 4:
		var one := J535._tool(); J535._prism(one, [Vector2(0.04, -0.006), Vector2(0.45, -0.006), Vector2(0.45, 0.008), Vector2(0.04, 0.008)], 0.065, 0.06)
		st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, i * PI / 2) * Basis(Vector3.BACK, 0.3), Vector3.ZERO))

static func _st_hub(st: SurfaceTool) -> void: J535._put(st, K511._lathe([Vector2(0, 0.06), Vector2(0.03, 0.055), Vector2(0.055, 0.03), Vector2(0.06, 0.0), Vector2(0.06, -0.03), Vector2(0, -0.03)]))

## Four blades 1.7 long round their own middle (the root end is -Y) and the hub, axle along Y.
static func windmill(rotor: Node3D) -> void:
	if not ON: return
	var own := _own(rotor)
	for i in 4: own[i].mesh = _keep("mill", _blade)
	own[4].mesh = _keep("mill_hub", _mill_hub)

static func _blade(st: SurfaceTool) -> void:
	var one := J535._tool(); var n := 8      # a bent sheet, wide at the tip and twisted at the root
	for i in n:
		var q := []
		for c: Vector2 in [Vector2(i, -1), Vector2(i + 1, -1), Vector2(i + 1, 1), Vector2(i, 1)]:
			var u := c.x / n; q.append(Basis(Vector3.UP, lerpf(0.55, 0.12, u)) * Vector3(c.y * lerpf(0.1, 0.22, minf(u * 1.6, 1.0)), 0, 0) + Vector3(0, lerpf(-0.6, 0.85, u), 0))
		for side: float in [-1.0, 1.0]:
			var nn: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized() * side
			for t: int in ([0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]): one.set_normal(nn); one.set_uv(Vector2(q[t].x, q[t].y)); one.add_vertex(q[t] + nn * 0.012)
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)
	J535._rod(st, Vector3(0, -0.95, 0.0), Vector3(0, 0.35, 0.0), 0.028)
	for y: float in [-0.45, -0.1, 0.25]: D505._add_bolt(st, Vector3(0, y, -0.03), 0.026, 0.016, Vector3.FORWARD)

static func _mill_hub(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.2), Vector2(0.07, 0.19), Vector2(0.12, 0.14), Vector2(0.14, 0.07), Vector2(0.2, 0.06), Vector2(0.2, -0.06), Vector2(0.12, -0.08), Vector2(0.12, -0.15), Vector2(0, -0.15)]))

## Three legs, then the tube (wide end down, looking up its own +Y).
static func telescope(tel: Node3D) -> void:
	if not ON: return
	var own := _own(tel)
	for i in 3: own[i].mesh = _keep("tel_leg", _tel_leg)
	own[3].mesh = _keep("tel_tube", _tel_tube)
	var mount := J535._mesh(tel, _keep("tel_mount", _tel_mount), own[0].material_override); mount.name = "Mount"

static func _tel_leg(st: SurfaceTool) -> void: J535._put(st, K511.tube(0.028, 0.028, 0.8), Vector3(0, 0.35, 0)); J535._put(st, K511.tube(0.02, 0.018, 0.75), Vector3(0, -0.36, 0)); J535._put(st, K511.tube(0.038, 0.038, 0.07), Vector3(0, -0.04, 0)); J535._put(st, K511.tube(0.022, 0.035, 0.05), Vector3(0, -0.725, 0))
static func _tel_tube(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.72), Vector2(0.03, 0.72), Vector2(0.05, 0.71), Vector2(0.05, 0.65), Vector2(0.04, 0.64), Vector2(0.04, 0.54), Vector2(0.075, 0.53), Vector2(0.075, 0.5), Vector2(0.07, 0.49), Vector2(0.07, 0.16), Vector2(0.105, 0.15), Vector2(0.105, 0.11), Vector2(0.1, 0.1),
		Vector2(0.1, -0.26), Vector2(0.15, -0.28), Vector2(0.15, -0.65), Vector2(0.16, -0.655), Vector2(0.16, -0.69), Vector2(0.14, -0.69), Vector2(0.13, -0.62), Vector2(0, -0.6)]))
	st.append_from(K511.tube(0.022, 0.028, 0.34), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0.15))); for y: float in [-0.06, 0.16]: J535._box(st, Vector3(0.02, 0.03, 0.07), Vector3(0, y, 0.12), 0.006)
static func _tel_mount(st: SurfaceTool) -> void:
	J535._put(st, K511.tube(0.13, 0.15, 0.06), Vector3(0, 1.42, 0)); J535._put(st, K511.tube(0.04, 0.05, 0.12), Vector3(0, 1.48, 0))
	for x: float in [-0.12, 0.12]: J535._box(st, Vector3(0.025, 0.2, 0.08), Vector3(x, 1.56, 0), 0.008)
	J535._rod(st, Vector3(-0.15, 1.6, -0.0), Vector3(0.15, 1.6, 0.0), 0.02); J535._rod(st, Vector3(0, 0.55, 0), Vector3(0, 1.4, 0), 0.02)
	for i in 3: J535._rod(st, Vector3(0, 0.6, 0), Vector3(cos(i * TAU / 3), 0, sin(i * TAU / 3)) * 0.3 + Vector3(0, 0.72, 0), 0.012)

## The engine on its stand since `had`: stand, drum, four fins, nose; the last six turned so their own Y runs along -X.
static func engine(L: Node, had: int) -> void:
	if not ON: return
	var own := _since(L, had)
	own[0].mesh = _keep("en_stand", _en_stand); own[1].mesh = _keep("en_drum", _en_drum)
	for i in 4: own[2 + i].mesh = _keep("en_fin", _en_fin)
	own[6].mesh = _keep("en_nose", _en_nose)

static func _en_stand(st: SurfaceTool) -> void:      # 1.4 x 0.9 x 1.0, still filled in behind its frame
	J535._box(st, Vector3(1.24, 0.7, 0.84), Vector3(0, -0.02, 0), 0.03); J535._box(st, Vector3(1.4, 0.09, 1.0), Vector3(0, 0.405, 0), 0.02); J535._box(st, Vector3(1.4, 0.08, 1.0), Vector3(0, -0.41, 0), 0.02)
	for x: float in [-0.65, 0.65]: for z: float in [-0.45, 0.45]: J535._box(st, Vector3(0.1, 0.86, 0.1), Vector3(x, 0, z), 0.02)
	for s: float in [-1.0, 1.0]:
		for i in 3: J535._box(st, Vector3(1.1, 0.025, 0.03), Vector3(0, -0.24 + i * 0.2, s * 0.43), 0.008)
		J535._box(st, Vector3(0.24, 0.03, 0.05), Vector3(0, 0.16, s * 0.46), 0.01)
	for x: float in [-0.42, 0.42]: J535._box(st, Vector3(0.1, 0.16, 0.7), Vector3(x, 0.48, 0), 0.03)      # cradle
static func _en_drum(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.45), Vector2(0.3, 0.45), Vector2(0.42, 0.42), Vector2(0.5, 0.36), Vector2(0.5, 0.3), Vector2(0.53, 0.3), Vector2(0.53, 0.26), Vector2(0.51, 0.25), Vector2(0.54, -0.28), Vector2(0.58, -0.29), Vector2(0.58, -0.36), Vector2(0.53, -0.38), Vector2(0.47, -0.45), Vector2(0.36, -0.45), Vector2(0.32, -0.36), Vector2(0, -0.34)]))
	for i in 12: D505._add_bolt(st, Vector3(sin(i * TAU / 12) * 0.555, -0.28, cos(i * TAU / 12) * 0.555), 0.02, 0.02, Vector3.UP)
	for a: float in [0.6, 1.5, 2.6, 3.7]: J535._rod(st, Vector3(sin(a) * 0.55, -0.3, cos(a) * 0.55), Vector3(sin(a) * 0.55, 0.26, cos(a) * 0.55), 0.028)
static func _en_fin(st: SurfaceTool) -> void: J535._put(st, K511._lathe([Vector2(0, 0.012), Vector2(0.55, 0.012), Vector2(0.59, 0.012), Vector2(0.6, 0.0), Vector2(0.59, -0.012), Vector2(0.55, -0.012), Vector2(0, -0.012)]))
static func _en_nose(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.4), Vector2(0.13, 0.4), Vector2(0.13, 0.17), Vector2(0.16, 0.14), Vector2(0.19, 0.07), Vector2(0.2, 0.0), Vector2(0.27, -0.02), Vector2(0.27, -0.07), Vector2(0.3, -0.1), Vector2(0.3, -0.2), Vector2(0, -0.2)]))

## The oil tank since `had`: drum (with the collider), three hoops, lid, ten rungs, two rails.
static func tank(L: Node, had: int) -> void:
	if not ON: return
	var own := _since(L, had)
	own[0].mesh = _keep("tk_drum", _tk_drum); own[4].mesh = _keep("tk_lid", _tk_lid)
	for i in 3: own[1 + i].mesh = _keep("tk_hoop", _tk_hoop)
	for i in 10: own[5 + i].mesh = _keep("tk_rung", _tk_rung)
	for i in 2: own[15 + i].mesh = _keep("tk_rail", _tk_rail)

static func _fine(line: Array[Vector2]) -> Mesh:      # like _lathe, with 64 sides for something this wide
	var st := J535._tool()
	for i in line.size() - 1:
		var d := (line[i + 1] - line[i]).normalized(); var n := Vector2(-d.y, d.x)
		for s in 64:
			var q := [[line[i], s], [line[i + 1], s], [line[i + 1], s + 1], [line[i], s + 1]]
			for t: int in [0, 2, 1, 0, 3, 2]:
				var p: Vector2 = q[t][0]; var a: float = TAU * float(q[t][1]) / 64.0
				st.set_normal(Vector3(n.x * sin(a), n.y, n.x * cos(a))); st.set_uv(Vector2(float(q[t][1]) / 64.0, 0.5 - p.y / 3.6)); st.add_vertex(Vector3(p.x * sin(a), p.y, p.x * cos(a)))
	st.index(); return st.commit()
static func _tk_drum(st: SurfaceTool) -> void: st.append_from(_fine([Vector2(2.02, 1.8), Vector2(2.1, 1.74), Vector2(2.1, -1.8), Vector2(0, -1.8)]), 0, Transform3D.IDENTITY)
static func _tk_hoop(st: SurfaceTool) -> void:
	st.append_from(_fine([Vector2(2.09, 0.07), Vector2(2.15, 0.07), Vector2(2.165, 0.05), Vector2(2.165, -0.05), Vector2(2.15, -0.07), Vector2(2.09, -0.07)]), 0, Transform3D.IDENTITY)
	for i in 24: var d := Vector3(sin(i * TAU / 24), 0, cos(i * TAU / 24)); D505._add_bolt(st, d * 2.16, 0.026, 0.022, d)
static func _tk_lid(st: SurfaceTool) -> void:
	st.append_from(_fine([Vector2(0, 0.04), Vector2(1.98, 0.04), Vector2(2.02, 0.03), Vector2(2.1, 0.0), Vector2(2.12, -0.03), Vector2(2.1, -0.04)]), 0, Transform3D.IDENTITY)
	for i in 16: var d := Vector3(sin(i * TAU / 16), 0, cos(i * TAU / 16)); D505._add_bolt(st, d * 1.9 + Vector3(0, 0.038, 0), 0.024, 0.008, Vector3.UP)
static func _tk_rung(st: SurfaceTool) -> void: J535._rod(st, Vector3(0, 0, -0.35), Vector3(0, 0, 0.35), 0.022)
static func _tk_rail(st: SurfaceTool) -> void:
	J535._put(st, K511.tube(0.028, 0.028, 3.4)); for y: float in [-1.2, 0.0, 1.25]: J535._rod(st, Vector3(0, y, 0), Vector3(0.12, y, 0), 0.018)
