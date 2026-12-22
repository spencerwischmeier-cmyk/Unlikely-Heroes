extends RefCounted
## truss550 (`--no-truss550` leaves it out; PC only): the Crane Yard's shared kit up close. Its towers and girders were
## square sticks run through each other, the loudspeakers four closed cones on a box, the work lights a bucket with its wide
## end backwards, the poster boards a slab on two sticks. The bracing is angle steel now with a plate at every joint; the
## speakers have flared, open horns with a driver; the lamps a hood, a yoke and a guard; the boards a raised rim, feet and a
## lamp on arms. Each piece keeps its node, material and place. Colliders, lights, posters and texts are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-truss550") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const L531 := preload("res://scripts/level/lamp531/lamp531.gd")
static var _kept := {}

## The braces in `web` (unit boxes along Z, `w` square) become angles: two thin legs each.
static func angles(web: Array, w: float) -> Array:
	if not ON: return web
	var out := []; var t := w * 0.2
	for tf: Transform3D in web:
		var x := tf.basis.x / w; var y := tf.basis.y / w; var z := tf.basis.z
		out.append(Transform3D(Basis(x * w, y * t, z), tf.origin - y * (w - t) * 0.5)); out.append(Transform3D(Basis(x * t, y * w, z), tf.origin - x * (w - t) * 0.5))
	return out

## A tower's joints, into the same list as its legs (0.28 square, `hw` out from the middle): two plates a corner at every ring,
## bolted where Vesk can see them, and a foot plate.
static func tower(main: Array, hw: float, step: float, steps: int) -> void:
	if not ON: return
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		main.append(_box(Vector3(c.x * hw, 0.03, c.y * hw), Vector3(0.56, 0.06, 0.56)))
		for i in steps:
			var y := (i + 1) * step - 0.08
			main.append(_box(Vector3(c.x * (hw + 0.15), y, c.y * (hw - 0.12)), Vector3(0.03, 0.5, 0.56))); main.append(_box(Vector3(c.x * (hw - 0.12), y, c.y * (hw + 0.15)), Vector3(0.56, 0.5, 0.03)))
			if y > 5.0: continue
			for k in 6:
				var d := Vector2(-0.32 + 0.2 * (k % 3), 0.16 if k < 3 else -0.16)
				main.append(_box(Vector3(c.x * (hw + 0.17), y + d.y, c.y * (hw + d.x)), Vector3(0.03, 0.05, 0.05))); main.append(_box(Vector3(c.x * (hw + d.x), y + d.y, c.y * (hw + 0.17)), Vector3(0.05, 0.05, 0.03)))

## A girder's joints, one plate a bay on the outside of all four chords (0.24 square, `side` out from the middle line).
static func chords(main: Array, a: Vector3, b: Vector3, side: Vector3, gh: float, bays: int) -> void:
	if not ON: return
	var turn := Basis.looking_at(b - a); var out := side.normalized()
	for s: float in [-1.0, 1.0]:
		for i in bays + 1:
			var p := a.lerp(b, clampf(float(i) / bays, 0.25 / (b - a).length(), 1.0 - 0.25 / (b - a).length())) + side * s + out * s * 0.13
			for v: float in [0.05, gh - 0.05]: main.append(Transform3D(turn * Basis.from_scale(Vector3(0.03, 0.36, 0.5)), p + Vector3(0, v, 0)))

static func _box(at: Vector3, size: Vector3) -> Transform3D: return Transform3D(Basis.from_scale(size), at)

## `n` as yard_kit.gd built it: pole, foot, head box, four horns (cone and dark mouth), beacon (light and mirror).
static func speaker(n: Node3D, h: float) -> void:
	if not ON: return
	var own := _meshes(n)
	own[0].mesh = _keep("sp_pole%.2f" % h, _speaker_pole.bind(h)); own[1].mesh = _keep("sp_foot", _foot.bind(0.8, 0.3)); own[2].mesh = _keep("sp_head", _speaker_head)
	for c in n.get_children():
		if c is MeshInstance3D or c is Light3D: continue
		var parts := _meshes(c)
		if c.name == "beacon": parts[0].mesh = _keep("sp_lens", _beacon_lens); parts[1].mesh = _keep("sp_mirror", _mirror); parts[1].position.x = 0.0
		elif parts.size() == 2: parts[0].mesh = _keep("sp_horn", _horn); parts[1].mesh = _keep("sp_plug", _plug)

## pole, foot, arm, head, glass
static func lamp(n: Node3D, h: float) -> void:
	if not ON: return
	var own := _meshes(n)
	own[0].mesh = _keep("wl_pole%.2f" % h, _lamp_pole.bind(h)); own[1].mesh = _keep("wl_foot", _foot.bind(0.6, 0.2)); own[2].mesh = _keep("wl_arm", _lamp_arm)
	own[3].mesh = _keep("wl_hood", _hood); own[4].mesh = _keep("wl_glass", _glass); own[4].position = own[3].position + own[3].basis * Vector3(0, -0.13, 0)

## legs, board, picture, and when `lit` the lamp's bar and tube
static func poster(n: Node3D, size: Vector2, lit: bool) -> void:
	if not ON: return
	var own := _meshes(n); var key := "%.2f %.2f" % [size.x, size.y]; var top := 1.0 + size.y
	own[0].mesh = _keep("po_leg" + key, _leg.bind(top)); own[1].mesh = own[0].mesh; own[2].mesh = _keep("po_board" + key, _board.bind(size))
	if lit: own[-2].mesh = _keep("po_bar" + key, _bar.bind(size.x)); own[-1].mesh = _keep("po_tube" + key, _tube.bind(size.x))

static func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in n.get_children(): if c is MeshInstance3D: out.append(c)
	return out

static func _keep(key: String, make: Callable) -> Mesh:
	if not _kept.has(key):
		_kept[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("t550 " + key, func() -> Mesh:     # load614: kept on disk between launches
			var st := J535._tool(); make.call(st); st.index(); return st.commit())
		_kept[key].set_meta("made556", true)      # junk556: the Junkyard's worn finish takes it
	return _kept[key]

## A cast foot `w` wide and `t` thick round its middle, with a collar and four bolts.
static func _foot(st: SurfaceTool, w: float, t: float) -> void:
	J535._box(st, Vector3(w, t * 0.45, w), Vector3(0, -t * 0.275, 0), 0.02); J535._box(st, Vector3(w * 0.7, t * 0.5, w * 0.7), Vector3(0, t * 0.1, 0), 0.05)
	J535._put(st, K511.tube(w * 0.2, w * 0.26, t * 0.7), Vector3(0, t * 0.45, 0))
	for x: float in [-0.41, 0.41]: for z: float in [-0.41, 0.41]: J535._bolt(st, Vector3(x * w, -t * 0.05, z * w), 0.03, 0.03, Vector3.UP)

static func _speaker_pole(st: SurfaceTool, h: float) -> void:
	J535._put(st, K511.tube(0.1, 0.13, h)); J535._put(st, K511.tube(0.15, 0.15, 0.08), Vector3(0, h * 0.1, 0)); J535._put(st, K511.tube(0.13, 0.16, 0.12), Vector3(0, h * 0.5 - 0.9, 0))
	J535._rod(st, Vector3(0.13, -h * 0.5 + 0.25, 0.06), Vector3(0.12, h * 0.5 - 0.5, 0.05), 0.022)
	for i in 4: J535._box(st, Vector3(0.05, 0.05, 0.12), Vector3(0.125, lerpf(-h * 0.36, h * 0.3, i / 3.0), 0.05), 0.008)

static func _speaker_head(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.6, 0.42, 0.6), Vector3(0, -0.02, 0), 0.05); J535._box(st, Vector3(0.66, 0.06, 0.66), Vector3(0, 0.22, 0), 0.02)
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2); var one := J535._tool()
		J535._box(one, Vector3(0.4, 0.26, 0.02), Vector3(0, -0.03, 0.305), 0.008); st.append_from(one.commit(), 0, Transform3D(turn, Vector3.ZERO))

## The horn's own Y runs out of its mouth, 0.9 long round its middle.
static func _horn(st: SurfaceTool) -> void:
	J535._put(st, K511.horn(0.44, 0.09, 0.8), Vector3(0, 0.05, 0)); st.append_from(K511.rim(0.44, 0.018), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)))
	J535._put(st, K511.tube(0.15, 0.17, 0.2), Vector3(0, -0.4, 0)); J535._put(st, K511.tube(0.11, 0.11, 0.1), Vector3(0, -0.28, 0))

## The dark mouth disc, 0.45 out from the horn's middle, becomes the plug down in its throat.
static func _plug(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, -0.3), Vector2(0.05, -0.32), Vector2(0.09, -0.4), Vector2(0.09, -0.46), Vector2(0.14, -0.5), Vector2(0, -0.52)]))
	for i in 3:
		var d := Vector3(sin(i * TAU / 3), 0, cos(i * TAU / 3)); J535._rod(st, d * 0.06 + Vector3(0, -0.42, 0), d * 0.24 + Vector3(0, -0.34, 0), 0.012)

static func _beacon_lens(st: SurfaceTool) -> void:
	var line: Array[Vector2] = [Vector2(0, 0.175), Vector2(0.08, 0.165), Vector2(0.14, 0.13)]
	for i in 6: line.append(Vector2(0.172, 0.1 - i * 0.045)); line.append(Vector2(0.158, 0.085 - i * 0.045))
	line.append_array([Vector2(0.17, -0.175), Vector2(0, -0.175)]); J535._put(st, K511._lathe(line))

## A bent mirror behind the light, seven strips round one side.
static func _mirror(st: SurfaceTool) -> void:
	for i in 7:
		var one := J535._tool(); J535._box(one, Vector3(0.012, 0.3, 0.078), Vector3(0.2, 0, 0), 0.003); st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, (i - 3) * 0.36), Vector3.ZERO))
	J535._put(st, K511.tube(0.21, 0.21, 0.03), Vector3(0, -0.165, 0))

static func _lamp_pole(st: SurfaceTool, h: float) -> void:
	J535._put(st, K511.tube(0.065, 0.085, h)); J535._put(st, K511.tube(0.095, 0.1, minf(0.3, h * 0.25)), Vector3(0, h * 0.5 - 0.15, 0))
	if h > 2.0: J535._box(st, Vector3(0.18, 0.3, 0.13), Vector3(0, -h * 0.5 + 1.2, 0.09), 0.02); J535._rod(st, Vector3(0, -h * 0.5 + 1.3, 0.11), Vector3(0, h * 0.5 - 0.1, 0.085), 0.014)

## Round the arm's middle, (0, h, 0.35) on the lamp; the head turns in its fork at (0, h - 0.1, 0.7).
static func _lamp_arm(st: SurfaceTool) -> void:
	J535._rod(st, Vector3(0, 0, -0.38), Vector3(0, 0.02, 0.34), 0.045); J535._rod(st, Vector3(0, -0.3, -0.34), Vector3(0, 0, 0.0), 0.025)
	J535._rod(st, Vector3(-0.27, 0.02, 0.35), Vector3(0.27, 0.02, 0.35), 0.022)
	for s: float in [-1.0, 1.0]: J535._rod(st, Vector3(s * 0.27, 0.02, 0.35), Vector3(s * 0.27, -0.12, 0.35), 0.02); J535._wheel(st, Vector3(s * 0.25, -0.1, 0.35), 0.045, 0.07)
	var head := Transform3D(Basis(Vector3.RIGHT, -1.1), Vector3(0, -0.1, 0.35)); var one := J535._tool()      # the guard, in the head's space
	for i in 3: J535._rod(one, Vector3((i - 1) * 0.16, -0.235, -0.27 if i == 1 else -0.22), Vector3((i - 1) * 0.16, -0.235, 0.27 if i == 1 else 0.22), 0.011)
	J535._rod(one, Vector3(-0.28, -0.235, 0), Vector3(0.28, -0.235, 0), 0.011); st.append_from(one.commit(), 0, head)

## Lamp hood, its mouth down its own -Y: a finned can that opens into a flared, hollow shade.
static func _hood(st: SurfaceTool) -> void:
	var line: Array[Vector2] = [Vector2(0, 0.22), Vector2(0.08, 0.215), Vector2(0.11, 0.19)]
	for i in 4: line.append_array([Vector2(0.11, 0.18 - i * 0.035), Vector2(0.15, 0.175 - i * 0.035), Vector2(0.15, 0.16 - i * 0.035), Vector2(0.11, 0.155 - i * 0.035)])
	line.append_array([Vector2(0.16, 0.03), Vector2(0.24, -0.03), Vector2(0.3, -0.12), Vector2(0.32, -0.21), Vector2(0.335, -0.215), Vector2(0.335, -0.235), Vector2(0.305, -0.235), Vector2(0.285, -0.13), Vector2(0.22, -0.05), Vector2(0, -0.03)])
	J535._put(st, K511._lathe(line))

static func _glass(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.02), Vector2(0.26, 0.02), Vector2(0.275, 0.0), Vector2(0.26, -0.02), Vector2(0.18, -0.045), Vector2(0.09, -0.06), Vector2(0, -0.063)]))

static func _leg(st: SurfaceTool, top: float) -> void:
	J535._box(st, Vector3(0.12, top, 0.05), Vector3(0, 0, 0.04), 0.012); J535._box(st, Vector3(0.05, top, 0.14), Vector3(0, 0, -0.02), 0.012); J535._box(st, Vector3(0.34, 0.04, 0.46), Vector3(0, -top * 0.5 + 0.02, 0), 0.01)
	J535._rod(st, Vector3(0, -top * 0.5 + 0.04, -0.2), Vector3(0, -top * 0.5 + 0.7, -0.04), 0.028)
	for x: float in [-0.12, 0.12]: for z: float in [-0.17, 0.17]: J535._bolt(st, Vector3(x, -top * 0.5 + 0.04, z), 0.022, 0.02, Vector3.UP)

## The board behind the picture: its face stays 0.01 behind the paper, the rim stands 0.03 in front.
static func _board(st: SurfaceTool, size: Vector2) -> void:
	J535._box(st, Vector3(size.x + 0.2, size.y + 0.2, 0.08), Vector3(0, 0, 0.01), 0.01)
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(0.1, size.y + 0.24, 0.15), Vector3(s * (size.x * 0.5 + 0.07), 0, 0.02), 0.02); J535._box(st, Vector3(size.x + 0.24, 0.1, 0.15), Vector3(0, s * (size.y * 0.5 + 0.07), 0.02), 0.02)
		J535._box(st, Vector3(size.x, 0.1, 0.05), Vector3(0, s * size.y * 0.28, -0.05), 0.012)
		for t: float in [-1.0, 1.0]: J535._bolt(st, Vector3(s * (size.x * 0.5 + 0.07), t * (size.y * 0.5 + 0.07), 0.095), 0.026, 0.016)

## The lamp over it, round its bar's middle (0.3 over the board's legs, 0.4 out).
static func _bar(st: SurfaceTool, w: float) -> void:
	J535._box(st, Vector3(w * 0.6, 0.03, 0.2), Vector3(0, 0.02, 0.02), 0.01)
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(w * 0.6, 0.09, 0.02), Vector3(0, -0.02, 0.02 + s * 0.1), 0.006); J535._box(st, Vector3(0.025, 0.11, 0.21), Vector3(s * w * 0.3, -0.02, 0.02), 0.006)
		J535._rod(st, Vector3(s * w * 0.2, 0.03, 0.0), Vector3(s * w * 0.2, 0.0, -0.36), 0.02); J535._rod(st, Vector3(s * w * 0.2, 0.0, -0.36), Vector3(s * w * 0.2, -0.3, -0.42), 0.02)

static func _tube(st: SurfaceTool, w: float) -> void:
	st.append_from(K511.tube(0.032, 0.032, w * 0.55), 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.03, 0)))
