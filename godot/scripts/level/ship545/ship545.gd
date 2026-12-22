extends RefCounted
## ship545 (`--no-ship545` leaves it out; PC only): the four airships circling far out were pills with two crossed boards
## for a tail and a glowing brown box underneath. They have a tapered envelope in twelve panels with a nose cap and tail
## bands, swept tail fins, and a cabin with a lit window strip and two engine pods. The flock over the plaza's tower was
## three boxes a bird; the birds have bodies and bent wings that flap from the shoulder. Same sizes, colours and paths.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-ship545") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const PANELS := 12
## half the envelope's outline: along the ship (nose at +5.5) and its radius
const LINE := [[5.5, 0.0], [5.42, 0.35], [5.15, 0.8], [4.6, 1.3], [3.7, 1.75], [2.5, 2.07], [1.2, 2.2], [0.0, 2.18], [-1.4, 2.0], [-2.8, 1.66], [-4.0, 1.18], [-4.9, 0.68], [-5.35, 0.32], [-5.5, 0.0]]
static var _kept := {}

## `env` lies on its side (+Y is the nose); `cab` and `fins` hang from the same node, nose at +Z.
static func airship(env: MeshInstance3D, cab: MeshInstance3D, fins: Array) -> void:
	if not ON: return
	if _kept.is_empty() or not _kept.has("env"):
		_kept["env"] = _envelope(); _kept["fin"] = _tail(); _kept["win"] = _windows(); _kept["hull"] = _cabin()
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.3, 0.24, 0.2); m.roughness = 0.6; _kept["dark"] = m
	env.mesh = _kept["env"]
	(env.material_override as StandardMaterial3D).vertex_color_use_as_albedo = true; (env.material_override as StandardMaterial3D).vertex_color_is_srgb = true   # true558: dark bands and seams read as linear on Forward+
	for f: MeshInstance3D in fins: f.mesh = _kept["fin"]
	cab.mesh = _kept["win"]
	J535._mesh(cab, _kept["hull"], _kept["dark"]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A flock bird facing +Z: wings turn about their own origin, so that moves to the shoulder.
static func bird(body: MeshInstance3D, wings: Array) -> void:
	if not ON: return
	if not _kept.has("bird"):
		var b := MeshInstance3D.new(); var k := MeshInstance3D.new(); var w := [MeshInstance3D.new(), MeshInstance3D.new()]
		J535.gull(b, k, w)
		if b.mesh == null: b.free(); k.free(); w[0].free(); w[1].free(); return      # --no-jib535
		var turn := Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.5)
		var st := J535._tool(); st.append_from(b.mesh, 0, Transform3D(turn, Vector3.ZERO)); _kept["bird"] = st.commit()
		for i in 2:
			st = J535._tool(); st.append_from(w[1 - i].mesh, 0, Transform3D(turn, Vector3(-0.27 if i == 0 else 0.27, 0, 0))); _kept["birdwing%d" % i] = st.commit()
		b.free(); k.free(); w[0].free(); w[1].free()
	body.mesh = _kept["bird"]
	for i in 2:
		var wing: MeshInstance3D = wings[i]; wing.mesh = _kept["birdwing%d" % i]; wing.position.x = -0.03 if i == 0 else 0.03

# ---------------------------------------------------------------- shapes
static func _at(i: int, a: float) -> Vector3:
	var p: Array = LINE[i]; var r: float = p[1] * (1.0 - 0.03 * pow(absf(cos(a * PANELS * 0.5)), 6.0))
	return Vector3(sin(a) * r, p[0], cos(a) * r)

static func _envelope() -> Mesh:
	var st := J535._tool(); var around := PANELS * 6
	for i in LINE.size() - 1:
		var band := i < 3 or i == 9 or i == 10
		for j in around:
			var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			var c := Color(0.62, 0.62, 0.62) if band else (Color(0.86, 0.86, 0.86) if j % 6 == 0 or j % 6 == 5 else Color.WHITE)
			for k in [0, 2, 1, 0, 3, 2]:
				var n: int = q[k][0]; var a: float = TAU * q[k][1] / around
				var before: Array = LINE[maxi(n - 1, 0)]; var after: Array = LINE[mini(n + 1, LINE.size() - 1)]
				var side := Vector2(before[0] - after[0], after[1] - before[1]).normalized()      # (out, along)
				st.set_color(c); st.set_normal(Vector3(sin(a) * side.x, side.y, cos(a) * side.x)); st.add_vertex(_at(n, a))
	st.index(); return st.commit()

## Two swept fins on opposite sides, crossed by a second pair a quarter turn round.
static func _tail() -> Mesh:
	var st := J535._tool()
	for s in [1.0, -1.0]:
		var line := [Vector2(1.7, 0.7 * s), Vector2(0.6, 1.45 * s), Vector2(-0.35, 1.6 * s), Vector2(-0.6, 1.45 * s), Vector2(-0.45, 0.2 * s)]
		J535._prism(st, line, 0.09 if s > 0.0 else 0.03, 0.03 if s > 0.0 else 0.09)
	return st.commit()

static func _windows() -> Mesh:
	var st := J535._tool()
	for s in [-1.0, 1.0]: J535._box(st, Vector3(0.03, 0.3, 2.3), Vector3(s * 0.69, 0.05, 0.1), 0.01)
	J535._box(st, Vector3(1.0, 0.3, 0.03), Vector3(0, 0.05, 1.6), 0.01)
	return st.commit()

static func _cabin() -> Mesh:
	var st := J535._tool()
	J535._prism(st, [Vector2(1.25, 0.6), Vector2(1.62, 0.25), Vector2(1.62, -0.2), Vector2(1.2, -0.5), Vector2(-1.1, -0.5), Vector2(-1.6, -0.1), Vector2(-1.45, 0.6)], 0.5, 0.72)
	for s in [-1.0, 1.0]:
		for z in [-0.85, -0.3, 0.25, 0.8]: J535._box(st, Vector3(0.05, 0.36, 0.08), Vector3(s * 0.69, 0.05, z), 0.01)
		var pod: Mesh = K511._lathe([Vector2(0, 0.6), Vector2(0.14, 0.52), Vector2(0.24, 0.3), Vector2(0.26, 0.0), Vector2(0.2, -0.4), Vector2(0.08, -0.62), Vector2(0, -0.62)])
		st.append_from(pod, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(s * 1.55, 0.1, -1.0)))
		J535._rod(st, Vector3(s * 0.6, 0.0, -1.0), Vector3(s * 1.4, 0.1, -1.0), 0.06); J535._rod(st, Vector3(s * 0.6, 0.55, -1.0), Vector3(s * 1.4, 0.2, -1.0), 0.05)
	return st.commit()
