extends RefCounted
## stage554 (`--no-stage554` leaves it out; PC only): the Crane Bot arena's backdrop and rigging (yard/arena_look52.gd).
## The big gear behind the boss was a smooth ring with 28 loose blocks, the arch and its pylons plain slabs, the chains
## sticks with a box for a hook, the cables square, the bridge's cable reels and driver's cab a drum and a red block. The
## gear is cut from one plate with bolted rims, the pylons and arch are riveted steel, the chains have links and open hooks.
## Same places, sizes, colours, glow and lights; nothing here can be touched. life147 still sways the chains and sway301
## still steps the outer halo back (it looks for a TorusMesh, so that one stays a TorusMesh).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-stage554") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")
const TEETH := 28

## After _backdrop: `host`'s last three meshes are the gear's ring, the steel halo and the molten rim; `S` is the batch, `c` the
## arena's centre, `steel` arena_look's steel_mat.
static func backdrop(c: Vector3, host: Node3D, S, steel: Callable) -> void:
	if not ON: return
	var own := T550._meshes(host).slice(-3)
	own[0].mesh = _keep("gear", _gear); own[0].rotation = Vector3.ZERO; S.xfs.erase("tooth")
	for i in [1, 2]: (own[i].mesh as TorusMesh).rings = 128; (own[i].mesh as TorusMesh).ring_segments = 16
	var cuffs := J535._mesh(own[1], _keep("cuffs", _cuffs), own[1].material_override); cuffs.cast_shadow = own[1].cast_shadow
	for key: String in ["pylon", "pyl_haz", "pyl_cap", "arch"]: S.xfs.erase(key)
	for s: float in [-1.0, 1.0]:      # the pylon's +X is its lit inner side
		var at := Transform3D(Basis(Vector3.UP, 0.0 if s < 0.0 else PI), c + Vector3(s * 14.5, 0, -26.5))
		S.add("st_pylon", _keep("pylon", _pylon), steel.call("dark", false), at); S.add("st_haz", _keep("bands", _bands), steel.call("hazard", false), at)
		S.add("st_cap", _keep("cap", _cap), steel.call("yellow", false), at)
	S.add("st_arch", _keep("arch", _arch), steel.call("yellow", false), Transform3D(Basis.IDENTITY, c + Vector3(0, 20.6, -26.5)))
	S.xfs["brace"] = T550.angles(S.xfs["brace"], 0.25)
	# one mesh a chain, since the links keep their size and the chains differ in length
	var chains: Array = S.xfs["chain"]; S.xfs.erase("chain")
	for i in chains.size():
		var tf: Transform3D = chains[i]; S.add("chain%d" % i, _chain(tf.basis.get_scale()), S.mats["chain"], tf)
	for key: String in ["hook", "hook_t"]:
		S.meshes[key] = _keep(key, _block if key == "hook" else _hook); S.mats[key] = steel.call("yellow" if key == "hook" else "dark", false)
		for i in S.xfs[key].size(): S.xfs[key][i] = Transform3D(Basis.IDENTITY, S.xfs[key][i].origin)

## After _rigging: `parts` are what it hung on the bridge (reel and hub twice, cab, roof, window, cable), `wheels` the trolley's.
static func rigging(c: Vector3, parts: Array, wheels: Array, S, steel: Callable) -> void:
	if not ON: return
	for i in [0, 2]: parts[i].mesh = _keep("reel", _reel); parts[i + 1].mesh = _keep("hub", _hub)
	parts[4].mesh = _keep("cab", _cab); parts[5].mesh = _keep("roof", _roof); parts[6].mesh = _keep("panes", _panes)
	for w: MeshInstance3D in wheels: w.mesh = _keep("sheave", _sheave)
	S.meshes["junction"] = _keep("junction", _junction); S.mats["junction"] = steel.call("dark", false)
	for i in S.xfs["junction"].size():
		var at: Vector3 = S.xfs["junction"][i].origin; S.xfs["junction"][i] = Transform3D(Basis(Vector3.UP, 0.0 if at.x > c.x else PI), at)
	S.meshes["bulb"] = bulb(); round_cables(S)

static func bulb() -> Mesh: return _keep("bulb", _bulb)
static func cable() -> Mesh: return _keep("cable", _cable)
static func round_cables(S) -> void: S.meshes["cable"] = cable(); along(S, "cable")

## The round cable runs along Y: turns each piece so its long side does.
static func along(S, key: String) -> void:
	for i in S.xfs[key].size():
		var tf: Transform3D = S.xfs[key][i]; var b := tf.basis
		if b.z.length() > b.y.length(): S.xfs[key][i] = Transform3D(Basis(b.x, b.z, -b.y), tf.origin)

static func _keep(key: String, make: Callable) -> Mesh: return T550._keep("554" + key, make)

## A flat ring in the XY plane between the corners of `line` (angle, inner radius, outer radius) from `z0` to `z1`, front edges cut
## by `cut`.
static func _ring(st: SurfaceTool, line: Array[Vector3], z0: float, z1: float, cut: float) -> void:
	var one := J535._tool()
	for i in line.size():
		var a := line[i]; var b := line[(i + 1) % line.size()]
		var da := Vector3(cos(a.x), sin(a.x), 0); var db := Vector3(cos(b.x), sin(b.x), 0); var f := Vector3(0, 0, z1); var g := Vector3(0, 0, z1 - cut); var k := Vector3(0, 0, z0)
		_quad(one, [da * (a.y + cut) + f, da * (a.z - cut) + f, db * (b.z - cut) + f, db * (b.y + cut) + f], Vector3.BACK)
		var out := (db * b.z - da * a.z).cross(Vector3.BACK).normalized()
		_quad(one, [da * (a.z - cut) + f, da * a.z + g, db * b.z + g, db * (b.z - cut) + f], (out + Vector3.BACK).normalized())
		_quad(one, [da * a.z + g, da * a.z + k, db * b.z + k, db * b.z + g], out)
		_quad(one, [da * (a.y + cut) + f, da * a.y + g, db * b.y + g, db * (b.y + cut) + f], (Vector3.BACK - da).normalized())
		_quad(one, [da * a.y + g, da * a.y + k, db * b.y + k, db * b.y + g], -da)
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

static func _quad(st: SurfaceTool, q: Array, n: Vector3) -> void:
	var flip: bool = (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0
	for k: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]): st.set_normal(n); st.set_uv(Vector2(q[k].x, q[k].y)); st.add_vertex(q[k])

static func _round(inner: float, outer: float) -> Array[Vector3]:
	var line: Array[Vector3] = []
	for i in 112: line.append(Vector3(TAU * i / 112.0, inner, outer))
	return line

## The gear, facing +Z: toothed plate, two raised rims, a bolt and a rib between them at every tooth.
static func _gear(st: SurfaceTool) -> void:
	var line: Array[Vector3] = []
	for i in TEETH:
		for p: Vector2 in [Vector2(-0.23, 12.0), Vector2(-0.14, 12.8), Vector2(0.14, 12.8), Vector2(0.23, 12.0), Vector2(0.5, 12.0)]: line.append(Vector3(TAU * (i + p.x) / TEETH, 11.0, p.y))
	_ring(st, line, -0.4, 0.28, 0.05); _ring(st, _round(11.0, 11.2), 0.2, 0.45, 0.04); _ring(st, _round(11.74, 11.98), 0.2, 0.45, 0.04)
	for i in TEETH:
		var turn := Transform3D(Basis(Vector3.BACK, TAU * i / TEETH), Vector3.ZERO); var one := J535._tool()
		D505._add_bolt(one, Vector3(11.47, 0, 0.28), 0.1, 0.09, Vector3.BACK); D505._add_bolt(one, Vector3(12.35, 0, 0.28), 0.07, 0.06, Vector3.BACK)
		st.append_from(one.commit(), 0, turn)
		var rib := J535._tool(); J535._box(rib, Vector3(0.6, 0.12, 0.2), Vector3(11.47, 0, 0.3), 0.03); st.append_from(rib.commit(), 0, Transform3D(Basis(Vector3.BACK, TAU * (i + 0.5) / TEETH), Vector3.ZERO))

## Pipe couplings round the outer halo, in its own space (it lies in XZ).
static func _cuffs(st: SurfaceTool) -> void:
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0; var turn := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2)
		for s: float in [-0.09, 0.09]: st.append_from(K511.tube(0.44, 0.44, 0.13), 0, Transform3D(turn, Vector3(cos(a) * 14.6, 0, -sin(a) * 14.6) + turn.y * s))

static func _pylon(st: SurfaceTool) -> void:
	J535._box(st, Vector3(1.5, 22.0, 1.5), Vector3(0, 10, 0), 0.04)
	for x: float in [-0.74, 0.74]: for z: float in [-0.74, 0.74]: J535._box(st, Vector3(0.32, 22.0, 0.32), Vector3(x, 10, z), 0.04)
	J535._box(st, Vector3(0.18, 6.4, 0.8), Vector3(0.84, 17, 0), 0.03)      # the light strip's channel
	for k in 6:
		var y := 1.9 + k * 3.2
		for z: float in [-0.77, 0.77]:
			J535._box(st, Vector3(1.3, 0.16, 0.14), Vector3(0, y, z), 0.03)
			for s: float in [-1.0, 1.0]:
				var bar := J535._tool(); J535._box(bar, Vector3(0.15, 1.75, 0.08), Vector3.ZERO, 0.02)
				st.append_from(bar.commit(), 0, Transform3D(Basis(Vector3.BACK, s * 0.72), Vector3(0, y + s * 0.62, z)))
		for x: float in [-0.74, 0.74]: for i in 5: D505._add_bolt(st, Vector3(x, y - 1.0 + i * 0.5, 0.9), 0.05, 0.04, Vector3.BACK)

static func _bands(st: SurfaceTool) -> void:
	for k in 7:
		var y := 0.3 + k * 3.2; J535._box(st, Vector3(1.92, 0.7, 1.92), Vector3(0, y, 0), 0.05)
		for i in 4: for v: float in [-0.24, 0.24]: D505._add_bolt(st, Vector3(-0.72 + i * 0.48, y + v, 0.96), 0.05, 0.04, Vector3.BACK)

static func _cap(st: SurfaceTool) -> void:
	J535._box(st, Vector3(2.3, 0.22, 2.3), Vector3(0, 21.39, 0), 0.05); J535._box(st, Vector3(2.0, 0.3, 2.0), Vector3(0, 21.15, 0), 0.05); J535._box(st, Vector3(2.3, 0.14, 2.3), Vector3(0, 20.97, 0), 0.04)

## The arch: a plate girder, 31 m long round its middle.
static func _arch(st: SurfaceTool) -> void:
	J535._box(st, Vector3(31.0, 1.3, 0.9), Vector3.ZERO, 0.03)
	for y: float in [-0.66, 0.66]: J535._box(st, Vector3(31.0, 0.18, 1.6), Vector3(0, y, 0), 0.05)
	for i in 17:
		var x := -14.4 + i * 1.8; J535._box(st, Vector3(0.12, 1.2, 1.46), Vector3(x, 0, 0), 0.03)
		if i % 4 == 0: J535._box(st, Vector3(1.3, 0.9, 1.02), Vector3(x + 0.9, 0, 0), 0.03)      # a splice plate
		if i % 4 == 0: for k in 8: D505._add_bolt(st, Vector3(x + 0.42 + 0.32 * (k % 4), 0.28 if k < 4 else -0.28, 0.51), 0.05, 0.04, Vector3.BACK)

## A chain inside a unit box that is then stretched by `size`: links 0.3 long, every other one turned.
static func _chain(size: Vector3) -> Mesh:
	var st := J535._tool(); var n := roundi(size.y / 0.21); var step := size.y / n; var back := Basis.from_scale(size).inverse()
	var link := TorusMesh.new(); link.inner_radius = 0.045; link.outer_radius = 0.095; link.rings = 14; link.ring_segments = 6
	var up := Basis.from_scale(Vector3(1, 1.55, 1)) * Basis(Vector3.RIGHT, PI / 2)
	for i in n: st.append_from(link, 0, Transform3D(back * Basis(Vector3.UP, PI / 2 * (i % 2)) * up, back * Vector3(0, size.y * 0.5 - (i + 0.5) * step, 0)))
	st.index(); return st.commit()

## The pulley block over a hook: cheek plates, a wheel between them, a crosshead.
static func _block(st: SurfaceTool) -> void:
	for z: float in [-0.17, 0.17]:
		J535._box(st, Vector3(0.52, 0.42, 0.06), Vector3(0, 0.0, z), 0.02); J535._box(st, Vector3(0.34, 0.6, 0.05), Vector3(0, 0, z), 0.02)
		st.append_from(K511.tube(0.08, 0.08, 0.07), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.03, z * 1.2)))
	st.append_from(K511._lathe([Vector2(0, 0.08), Vector2(0.23, 0.08), Vector2(0.25, 0.06), Vector2(0.2, 0.0), Vector2(0.25, -0.06), Vector2(0.23, -0.08), Vector2(0, -0.08)]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.03, 0)))
	J535._box(st, Vector3(0.36, 0.1, 0.36), Vector3(0, -0.25, 0), 0.03); J535._put(st, K511.tube(0.05, 0.05, 0.14), Vector3(0, 0.3, 0))

static func _hook(st: SurfaceTool) -> void:
	J535._put(st, K511.tube(0.1, 0.075, 0.16), Vector3(0, 0.16, 0))
	var p := Vector3(0, 0.12, 0); var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 12; ball.rings = 6
	for i in 17:
		var a := TAU * 0.76 * i / 16.0; var thick := 0.058 if i < 11 else lerpf(0.058, 0.025, (i - 10) / 6.0); var q := Vector3(sin(a) * 0.2, cos(a) * 0.2 - 0.16, 0)
		J535._rod(st, p, q, thick); st.append_from(ball, 0, Transform3D(Basis.from_scale(Vector3.ONE * thick), q)); p = q
	J535._rod(st, p, Vector3(-0.03, 0.06, 0), 0.015)

## A cable reel on its own Y axle: two flanges and the cable wound between them.
static func _reel(st: SurfaceTool) -> void:
	var line: Array[Vector2] = [Vector2(0, 0.25), Vector2(0.86, 0.25), Vector2(0.9, 0.235), Vector2(0.9, 0.205), Vector2(0.86, 0.19), Vector2(0.72, 0.19)]
	for i in 6: line.append_array([Vector2(0.755, 0.18 - i * 0.063), Vector2(0.755, 0.145 - i * 0.063), Vector2(0.72, 0.127 - i * 0.063)])
	line.append_array([Vector2(0.86, -0.19), Vector2(0.9, -0.205), Vector2(0.9, -0.235), Vector2(0.86, -0.25), Vector2(0, -0.25)]); J535._put(st, K511._lathe(line))

static func _hub(st: SurfaceTool) -> void:
	J535._put(st, K511.tube(0.3, 0.3, 0.6)); J535._put(st, K511.tube(0.13, 0.13, 0.7))
	for i in 6:
		var one := J535._tool(); for y: float in [-0.265, 0.265]: J535._box(one, Vector3(0.6, 0.05, 0.09), Vector3(0.52, y, 0), 0.015)
		st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, i * TAU / 6), Vector3.ZERO))
		var d := Vector3(cos((i + 0.5) * TAU / 6), 0, sin((i + 0.5) * TAU / 6)) * 0.21
		for s: float in [-1.0, 1.0]: D505._add_bolt(st, d + Vector3(0, s * 0.3, 0), 0.03, 0.025, Vector3(0, s, 0))

static func _sheave(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.1), Vector2(0.1, 0.1), Vector2(0.11, 0.045), Vector2(0.3, 0.04), Vector2(0.33, 0.07), Vector2(0.4, 0.07), Vector2(0.42, 0.055), Vector2(0.36, 0.0),
		Vector2(0.42, -0.055), Vector2(0.4, -0.07), Vector2(0.33, -0.07), Vector2(0.3, -0.04), Vector2(0.11, -0.045), Vector2(0.1, -0.1), Vector2(0, -0.1)]))

## The driver's cab, 2.6 x 1.9 x 2.2, looking down -X: panelled below, posts and window bars above, a step under the door.
static func _cab(st: SurfaceTool) -> void:
	J535._box(st, Vector3(2.5, 0.72, 2.1), Vector3(0, -0.57, 0), 0.05); J535._box(st, Vector3(2.6, 0.12, 2.2), Vector3(0, -0.89, 0), 0.03); J535._box(st, Vector3(2.6, 0.1, 2.2), Vector3(0, -0.2, 0), 0.03)
	J535._box(st, Vector3(2.6, 0.24, 2.2), Vector3(0, 0.83, 0), 0.04); J535._box(st, Vector3(2.3, 1.2, 1.9), Vector3(0, 0.3, 0), 0.03)
	for x: float in [-1.22, 0.3, 1.22]: for z: float in [-1.02, 1.02]: J535._box(st, Vector3(0.16, 1.2, 0.16), Vector3(x, 0.3, z), 0.03)
	J535._box(st, Vector3(0.1, 1.2, 0.07), Vector3(-1.24, 0.3, 0), 0.02)
	for s: float in [-1.0, 1.0]:
		for i in 4: J535._box(st, Vector3(0.08, 0.6, 0.05), Vector3(-0.9 + i * 0.6, -0.55, s * 1.06), 0.015)
		J535._box(st, Vector3(0.05, 0.5, 0.8), Vector3(-1.26, -0.55, s * 0.5), 0.02)
	J535._box(st, Vector3(0.05, 1.5, 0.8), Vector3(1.27, 0.0, 0), 0.02); J535._rod(st, Vector3(1.36, -0.1, 0.28), Vector3(1.36, 0.25, 0.28), 0.02)

## The cab's lit glass, round the old window's place (1.35 in front of the cab's middle, 0.15 above it): front and both sides.
static func _panes(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.04, 0.84, 1.84), Vector3(0.16, 0.13, 0), 0.01)
	for z: float in [-0.965, 0.965]: J535._box(st, Vector3(1.4, 0.84, 0.04), Vector3(0.89, 0.13, z), 0.01)

static func _roof(st: SurfaceTool) -> void:
	J535._box(st, Vector3(2.8, 0.1, 2.4), Vector3(0, -0.05, 0), 0.03); J535._box(st, Vector3(2.6, 0.12, 2.2), Vector3(0, 0.05, 0), 0.04)
	J535._box(st, Vector3(0.35, 0.04, 2.0), Vector3(-1.5, -0.06, 0), 0.015)

## A wall box 0.5 x 1.1 x 0.8 with its door on -X and the cable's gland on top.
static func _junction(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.44, 1.06, 0.76), Vector3(0.02, 0, 0), 0.03); J535._box(st, Vector3(0.04, 0.96, 0.68), Vector3(-0.22, -0.02, 0), 0.015); J535._box(st, Vector3(0.5, 0.05, 0.84), Vector3(0, 0.54, 0), 0.015)
	for y: float in [-0.3, 0.25]: J535._rod(st, Vector3(-0.235, y - 0.07, 0.35), Vector3(-0.235, y + 0.07, 0.35), 0.022)
	J535._box(st, Vector3(0.05, 0.16, 0.05), Vector3(-0.255, -0.05, -0.27), 0.012); J535._put(st, K511.tube(0.06, 0.08, 0.14), Vector3(0, 0.62, 0.15)); J535._put(st, K511.tube(0.05, 0.05, 0.12), Vector3(0, 0.62, -0.15))
	for y: float in [-0.46, 0.44]: for z: float in [-0.29, 0.29]: D505._add_bolt(st, Vector3(-0.24, y - 0.01, z), 0.022, 0.02, Vector3.LEFT)

static func _bulb(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.5), Vector2(0.2, 0.5), Vector2(0.24, 0.3), Vector2(0.36, 0.15), Vector2(0.47, -0.02), Vector2(0.47, -0.18), Vector2(0.38, -0.34), Vector2(0.22, -0.45), Vector2(0, -0.5)]))

static func _cable(st: SurfaceTool) -> void:
	var m := CylinderMesh.new(); m.top_radius = 0.5; m.bottom_radius = 0.5; m.height = 1.0; m.radial_segments = 10; m.rings = 1; J535._put(st, m)
