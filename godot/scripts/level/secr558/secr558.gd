extends RefCounted
## secr558 (`--no-secr558` leaves it out; PC only): the hidden extras (areas/w_secrets.gd) up close. The tool crates that burst
## open were two plain boxes with a glowing strip, the Signal Flue's "brick" walls flat pink slabs with a slab for a cap and
## eight-sided lamps, the fallen tram billboard a plank on two sticks, the roosts' parapets bare slabs. Same nodes, materials,
## places and sizes; colliders, chalk marks, lights and the lid's motion are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-secr558") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")

static func _keep(key: String, make: Callable) -> Mesh: return T550._keep("558" + key, make)

## `body` 1 x `h` x 0.7, `lid` over it, `latch` the glowing strip on the front (+Z).
static func crate(body: MeshInstance3D, lid: MeshInstance3D, latch: MeshInstance3D, h: float) -> void:
	if not ON: return
	body.mesh = _keep("body%.2f" % h, _body.bind(h)); lid.mesh = _keep("lid", _lid); latch.mesh = _keep("latch", _latch)

static func _body(st: SurfaceTool, h: float) -> void:
	J535._box(st, Vector3(0.94, h - 0.08, 0.64), Vector3(0, 0.02, 0), 0.03); J535._box(st, Vector3(0.98, 0.06, 0.68), Vector3(0, h * 0.5 - 0.03, 0), 0.015)
	for x: float in [-0.46, 0.46]: for z: float in [-0.31, 0.31]:      # corner guards on feet
		J535._box(st, Vector3(0.09, h * 0.98, 0.09), Vector3(x, 0, z), 0.02)
		for y: float in [-0.36, 0.3]: D505._add_bolt(st, Vector3(x, y * h, z + signf(z) * 0.045), 0.016, 0.012, Vector3(0, 0, signf(z)))
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(0.78, 0.035, 0.03), Vector3(0, -0.12 * h, s * 0.325), 0.01); J535._box(st, Vector3(0.78, 0.035, 0.03), Vector3(0, -0.34 * h, s * 0.325), 0.01)
		J535._box(st, Vector3(0.03, 0.03, 0.3), Vector3(s * 0.53, 0.14 * h, 0), 0.012); for z: float in [-0.14, 0.14]: J535._box(st, Vector3(0.07, 0.05, 0.04), Vector3(s * 0.495, 0.14 * h, z), 0.012)      # handles
	for x: float in [-0.34, 0.34]: J535._box(st, Vector3(0.03, 0.12, 0.02), Vector3(x, 0.1 * h, 0.345), 0.006)      # the latch bar's brackets

static func _lid(st: SurfaceTool) -> void:      # 1.05 x 0.1 x 0.75
	J535._box(st, Vector3(1.05, 0.06, 0.75), Vector3(0, -0.02, 0), 0.015); J535._box(st, Vector3(0.96, 0.06, 0.66), Vector3(0, 0.02, 0), 0.02)
	for x: float in [-0.3, 0.0, 0.3]: J535._box(st, Vector3(0.06, 0.02, 0.6), Vector3(x, 0.052, 0), 0.008)
	for x: float in [-0.485, 0.485]: for z: float in [-0.335, 0.335]: J535._box(st, Vector3(0.1, 0.09, 0.1), Vector3(x, -0.002, z), 0.02)
	for x: float in [-0.3, 0.3]: J535._wheel(st, Vector3(x, -0.05, -0.375), 0.025, 0.16)
static func _latch(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.6, 0.05, 0.02), Vector3.ZERO, 0.008); J535._box(st, Vector3(0.12, 0.08, 0.026), Vector3.ZERO, 0.008)

## The two brick bodies, the tower's cap, and the two lamps.
static func flue(wall: MeshInstance3D, tower: MeshInstance3D, cap: MeshInstance3D) -> void:
	if not ON: return
	wall.mesh = _keep("wall", _bricks.bind(Vector3(5, 9, 0.5))); tower.mesh = _keep("tower", _bricks.bind(Vector3(5, 6.2, 5))); cap.mesh = _keep("cap", _cap)
static func lamp(mi: MeshInstance3D) -> void:
	if ON: mi.mesh = _keep("lamp", _lamp)

## Bricks on all four sides, their faces at the old wall's plane, 15 mm proud of the mortar behind them.
static func _bricks(st: SurfaceTool, size: Vector3) -> void:
	const BW := 0.5; const BH := 0.225; const GAP := 0.012; const DEEP := 0.015
	var core := J535._tool(); D505._add_box(core, size - Vector3(DEEP, 0, DEEP) * 2.0, Transform3D.IDENTITY, 0.004); core.index(); st.append_from(core.commit(), 0, Transform3D.IDENTITY)
	var rng := RandomNumberGenerator.new(); rng.seed = 558; var one := J535._tool(); var rows := roundi(size.y / BH); var bh := size.y / rows
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2); var wide := size.x if side % 2 == 0 else size.z; var out := (size.z if side % 2 == 0 else size.x) * 0.5
		for r in rows:
			var x := -wide * 0.5 - (BW * 0.5 if r % 2 == 1 else 0.0)
			while x < wide * 0.5 - 0.01:
				var a := maxf(x, -wide * 0.5) + GAP; var b := minf(x + BW, wide * 0.5) - GAP; x += BW
				if b - a < 0.05: continue
				var y0 := -size.y * 0.5 + r * bh + GAP; var y1 := y0 + bh - GAP * 2.0; var z := out - rng.randf() * 0.006; var c := 0.012; var back := out - DEEP - 0.002
				var f := [Vector3(a + c, y0 + c, z), Vector3(b - c, y0 + c, z), Vector3(b - c, y1 - c, z), Vector3(a + c, y1 - c, z)]; var g := [Vector3(a, y0, back), Vector3(b, y0, back), Vector3(b, y1, back), Vector3(a, y1, back)]
				_quad(one, f, Vector3.BACK, turn)
				for k in 4: _quad(one, [g[k], g[(k + 1) % 4], f[(k + 1) % 4], f[k]], [Vector3(0, -1, 0.8), Vector3(1, 0, 0.8), Vector3(0, 1, 0.8), Vector3(-1, 0, 0.8)][k].normalized(), turn)
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

static func _quad(st: SurfaceTool, q: Array, n: Vector3, turn: Basis) -> void:
	for k: int in [0, 2, 1, 0, 3, 2]: st.set_normal(turn * n); st.set_uv(Vector2(q[k].x, -q[k].y)); st.add_vertex(turn * q[k])

static func _cap(st: SurfaceTool) -> void:      # 5.2 x 0.1 x 5.2, walked on at the brick's top: only the rim changes
	J535._box(st, Vector3(5.2, 0.1, 5.2), Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]: J535._box(st, Vector3(5.3, 0.16, 0.12), Vector3(0, -0.04, s * 2.6), 0.03); J535._box(st, Vector3(0.12, 0.16, 5.3), Vector3(s * 2.6, -0.04, 0), 0.03)

static func _lamp(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.3), Vector2(0.05, 0.295), Vector2(0.1, 0.275), Vector2(0.14, 0.24), Vector2(0.165, 0.19), Vector2(0.17, 0.13), Vector2(0.17, -0.2), Vector2(0.21, -0.22), Vector2(0.22, -0.25), Vector2(0.22, -0.3), Vector2(0, -0.3)]))

## The billboard lying across the lane (3.7 x 0.26 x 3.6; Vesk slides under it) and a crumpled leg (0.2 x 1.2 x 0.2).
static func billboard(board: MeshInstance3D, legs: Array) -> void:
	if not ON: return
	board.mesh = _keep("board", _board); for l: MeshInstance3D in legs: l.mesh = _keep("leg", _leg)

static func _board(st: SurfaceTool) -> void:
	J535._box(st, Vector3(3.6, 0.1, 3.5), Vector3(0, 0.07, 0), 0.01)
	for s: float in [-1.0, 1.0]: J535._box(st, Vector3(3.7, 0.26, 0.1), Vector3(0, 0, s * 1.75), 0.025); J535._box(st, Vector3(0.1, 0.26, 3.6), Vector3(s * 1.8, 0, 0), 0.025)
	for i in 5: J535._box(st, Vector3(0.07, 0.14, 3.4), Vector3(-1.2 + i * 0.6, -0.04, 0), 0.015)
	for z: float in [-0.85, 0.85]: J535._box(st, Vector3(3.5, 0.09, 0.07), Vector3(0, -0.06, z), 0.015)

static func _leg(st: SurfaceTool) -> void:
	var line := [Vector3(0, -0.58, 0), Vector3(0.03, -0.2, 0.01), Vector3(-0.05, 0.02, -0.02), Vector3(0.02, 0.3, 0.0), Vector3(0, 0.6, 0)]
	for i in line.size() - 1: for x: float in [-0.07, 0.07]: J535._rod(st, line[i] + Vector3(x, 0, 0), line[i + 1] + Vector3(x, 0, 0), 0.03)
	for i in line.size(): J535._rod(st, line[i] + Vector3(-0.07, 0, 0), line[i] + Vector3(0.07, 0, 0), 0.026)
	J535._box(st, Vector3(0.28, 0.04, 0.24), Vector3(0, -0.58, 0), 0.012); for x: float in [-0.1, 0.1]: for z: float in [-0.08, 0.08]: D505._add_bolt(st, Vector3(x, -0.56, z), 0.02, 0.018, Vector3.UP)

## A low parapet, `size` big, long along X or Z: panels between posts under a coping.
static func parapet(mi: MeshInstance3D, size: Vector3) -> void:
	if not ON: return
	mi.mesh = _keep("para%s" % size, _parapet.bind(size))      # (turned inside the mesh: its collider hangs under the node)
static func _parapet(out: SurfaceTool, size: Vector3) -> void:
	var len := maxf(size.x, size.z); var h := size.y; var st := J535._tool()
	J535._box(st, Vector3(len, h - 0.06, 0.1), Vector3(0, -0.02, 0), 0.01); J535._box(st, Vector3(len + 0.04, 0.09, 0.24), Vector3(0, h * 0.5 - 0.045, 0), 0.025); J535._box(st, Vector3(len, 0.1, 0.2), Vector3(0, -h * 0.5 + 0.05, 0), 0.02)
	var n := roundi(len / 1.2)
	for i in n + 1:
		var x := lerpf(-len * 0.5 + 0.08, len * 0.5 - 0.08, float(i) / n); J535._box(st, Vector3(0.16, h - 0.04, 0.2), Vector3(x, -0.02, 0), 0.025)
		for s: float in [-1.0, 1.0]: for y: float in [-0.25, 0.25]: D505._add_bolt(st, Vector3(x, y * h, s * 0.1), 0.025, 0.02, Vector3(0, 0, s))
	out.append_from(st.commit(), 0, Transform3D(Basis(Vector3.UP, PI / 2 if size.z > size.x else 0.0), Vector3.ZERO))
