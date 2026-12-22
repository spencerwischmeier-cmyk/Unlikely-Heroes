extends RefCounted
## fork566 (PC only, `--no-fork566` leaves it out): the working forklift of the street life (life70) and the box it carries.
## It was fifteen plain boxes and eight-sided wheels. Now: a rounded body with a counterweight and bonnet seams, tyres on
## bolted hubs, a padded seat, wheel and levers, a slatted roof on a bent cage, a channel mast with a ram, chains and an
## L-shaped fork carriage; the load is a boarded crate on a pallet whose gaps the forks go into.
## Same size, places, colours and drive; one mesh and one draw each, as before (vertex colours on life_props' material).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-fork566") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const K565 := preload("res://scripts/level/kit565/kit565.gd")

const ORANGE := Color(0.95, 0.62, 0.16)
const DARK := Color(0.28, 0.27, 0.3)
const STEEL := Color(0.7, 0.72, 0.78)
const BLACK := Color(0.13, 0.13, 0.14)
const WOOD := Color(0.85, 0.62, 0.2)

static var _kept := {}

## built with the level, so the first forklift to turn up in play costs nothing
static func warm() -> void:
	if ON: _join("lift", _lift); _join("crate", _crate)

static func dress(lift: MeshInstance3D, crate: MeshInstance3D) -> void:
	if not ON: return
	lift.mesh = _join("lift", _lift)
	crate.mesh = _join("crate", _crate); crate.material_override = lift.material_override

static func _join(key: String, make: Callable) -> Mesh:     # load614: kept on disk between launches
	if not _kept.has(key): _kept[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("f566 " + key, func() -> Mesh: return _join614(key, make))
	return _kept[key]
static func _join614(key: String, make: Callable) -> Mesh:
	if not _kept.has(key):
		var st := J535._tool()
		for p: Array in make.call(): K565._tint(st, K565._part(p[0]), p[1], Transform3D.IDENTITY)
		st.index(); _kept[key] = st.commit()
	return _kept[key]

const WHEELS := [[-0.5, 0.28], [0.5, 0.24]]      # z, radius (back, front)

static func _lift() -> Array:
	return [
		[func(st: SurfaceTool):      # the painted body: frame, bonnet, counterweight, mudguards, roof frame
			J535._box(st, Vector3(0.86, 0.3, 1.36), Vector3(0, 0.45, -0.08), 0.03)
			J535._box(st, Vector3(1.0, 0.2, 1.42), Vector3(0, 0.7, -0.1), 0.05)
			J535._box(st, Vector3(0.94, 0.46, 0.2), Vector3(0, 0.56, -0.8), 0.07)
			J535._box(st, Vector3(0.9, 0.4, 0.09), Vector3(0, 0.98, 0.55), 0.03)
			for s: float in [-0.46, 0.46]: J535._box(st, Vector3(0.09, 0.08, 0.92), Vector3(s, 1.92, -0.35), 0.02)
			for z: float in [-0.77, 0.07]: J535._box(st, Vector3(0.9, 0.08, 0.09), Vector3(0, 1.92, z), 0.02)
			for i in 5: J535._box(st, Vector3(0.05, 0.035, 0.8), Vector3((i - 2) * 0.15, 1.93, -0.35), 0.01), ORANGE],
		[func(st: SurfaceTool):      # seams, cage, seat frame, carriage, forks
			for z: float in [-0.68, 0.3]: J535._box(st, Vector3(1.006, 0.13, 0.014), Vector3(0, 0.7, z), 0.004)
			for i in 5: J535._box(st, Vector3(0.44, 0.018, 0.02), Vector3(0, 0.45 + i * 0.05, -0.895), 0.005)
			for s: float in [-0.43, 0.43]:
				J535._rod(st, Vector3(s, 0.78, 0.36), Vector3(s, 1.15, 0.28), 0.035); J535._rod(st, Vector3(s, 1.14, 0.285), Vector3(s, 1.9, 0.06), 0.035)
				J535._rod(st, Vector3(s, 0.78, -0.72), Vector3(s, 1.9, -0.72), 0.035)
				J535._box(st, Vector3(0.14, 0.03, 0.34), Vector3(s, 0.42, 0.02), 0.008)
			for y: float in [0.3, 0.62]: J535._box(st, Vector3(0.82, 0.08, 0.03), Vector3(0, y, 0.885), 0.008)
			for i in 5: J535._box(st, Vector3(0.035, 0.62, 0.03), Vector3((i - 2) * 0.17, 0.9, 0.885), 0.008)
			J535._box(st, Vector3(0.76, 0.04, 0.04), Vector3(0, 1.21, 0.885), 0.01)
			for s: float in [-0.3, 0.3]:
				J535._box(st, Vector3(0.1, 0.52, 0.036), Vector3(s, 0.43, 0.89), 0.008)
				var tine := J535._tool(); J535._prism(tine, [Vector2(0.88, 0.17), Vector2(1.75, 0.185), Vector2(1.75, 0.2), Vector2(1.62, 0.23), Vector2(0.88, 0.23)], 0.05, 0.05); J535._put(st, tine.commit(), Vector3(s, 0, 0))
			J535._rod(st, Vector3(0, 0.95, 0.5), Vector3(0, 1.22, 0.24), 0.025)
			for i in 3: J535._rod(st, Vector3(0.24 + i * 0.06, 1.1, 0.5), Vector3(0.24 + i * 0.06, 1.26, 0.44), 0.009), DARK],
		[func(st: SurfaceTool):      # the mast: two channels, cross bars, ram; hubs
			for s: float in [-0.3, 0.3]:
				J535._box(st, Vector3(0.12, 1.5, 0.03), Vector3(s, 0.85, 0.785), 0.006)
				for t: float in [-0.05, 0.05]: J535._box(st, Vector3(0.02, 1.5, 0.08), Vector3(s + t, 0.85, 0.83), 0.005)
			for y: float in [0.14, 0.75, 1.55]: J535._box(st, Vector3(0.6, 0.07, 0.03), Vector3(0, y, 0.775), 0.008)
			J535._put(st, K511.tube(0.035, 0.035, 0.6), Vector3(0, 0.45, 0.82)); J535._put(st, K511.tube(0.02, 0.02, 0.8), Vector3(0, 1.12, 0.82))
			for w: Array in WHEELS:
				for s: float in [-1.0, 1.0]:
					var hub := K511._lathe([Vector2(0, 0.035), Vector2(0.05, 0.03), Vector2(0.06, 0.005), Vector2(w[1] * 0.5, 0.0), Vector2(w[1] * 0.58, 0.02), Vector2(w[1] * 0.6, -0.02), Vector2(0, -0.02)])
					st.append_from(hub, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5 * s), Vector3(0.632 * s, w[1], w[0]))), STEEL],
		[func(st: SurfaceTool):      # tyres, seat, steering wheel, lift chains
			for w: Array in WHEELS:
				var r: float = w[1]
				var tyre := K511._lathe([Vector2(0, 0.08), Vector2(r * 0.6, 0.08), Vector2(r * 0.64, 0.1), Vector2(r * 0.88, 0.1), Vector2(r * 0.97, 0.075), Vector2(r, 0.045), Vector2(r, 0.012), Vector2(r * 0.95, 0.008), Vector2(r * 0.95, -0.008), Vector2(r, -0.012), Vector2(r, -0.045), Vector2(r * 0.97, -0.075), Vector2(r * 0.88, -0.1), Vector2(0, -0.1)])
				for s: float in [-1.0, 1.0]: st.append_from(tyre, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5 * s), Vector3(0.55 * s, r, w[0])))
			J535._box(st, Vector3(0.56, 0.14, 0.5), Vector3(0, 0.88, -0.38), 0.05)
			var back := _pad(Vector3(0.54, 0.5, 0.12)); st.append_from(back, 0, Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0, 1.16, -0.64)))
			var ring := TorusMesh.new(); ring.inner_radius = 0.135; ring.outer_radius = 0.165; ring.rings = 28; ring.ring_segments = 8
			st.append_from(ring, 0, Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0, 1.235, 0.225)))
			for s: float in [-0.09, 0.09]: J535._box(st, Vector3(0.025, 1.2, 0.012), Vector3(s, 0.95, 0.85), 0.003), BLACK],
		[func(st: SurfaceTool):      # two headlamps (glass only, unlit)
			for s: float in [-0.36, 0.36]:
				st.append_from(K511._lathe([Vector2(0, 0.03), Vector2(0.03, 0.026), Vector2(0.052, 0.012), Vector2(0.056, -0.02), Vector2(0, -0.02)]), 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s, 1.08, 0.605))), Color(0.95, 0.92, 0.8)],
	]

const D505 := preload("res://scripts/level/debris505/debris505.gd")
static func _pad(sz: Vector3) -> Mesh:
	var st := J535._tool(); D505._add_box(st, sz, Transform3D.IDENTITY, 0.045); st.index(); return st.commit()

## 0.9 x 0.8 x 0.9 about its middle, like the box it replaces: a pallet for the lowest 14 cm, the crate on it.
static func _crate() -> Array:
	var wood := WOOD.srgb_to_linear()      # it was a material's colour; vertex colours are taken as linear light
	return [
		[func(st: SurfaceTool):
			for ax: int in [0, 2]:
				for s: float in [-1.0, 1.0]:
					for i in 4:
						var at := Vector3(0, -0.175 + i * 0.158, 0); var sz := Vector3(0.8, 0.15, 0.8)
						at[ax] = 0.41 * s; sz[ax] = 0.03
						J535._box(st, sz, at, 0.006)
			for i in 5: J535._box(st, Vector3(0.158, 0.025, 0.84), Vector3((i - 2) * 0.166, 0.372, 0), 0.006), wood * Color(0.93, 0.92, 0.9)],
		[func(st: SurfaceTool):
			for s: float in [-0.4, 0.4]:
				for t: float in [-0.4, 0.4]: J535._box(st, Vector3(0.09, 0.64, 0.09), Vector3(s, 0.07, t), 0.01)
				for y: float in [-0.21, 0.355]:
					J535._box(st, Vector3(0.72, 0.08, 0.05), Vector3(0, y, s * 1.06), 0.008); J535._box(st, Vector3(0.05, 0.08, 0.72), Vector3(s * 1.06, y, 0), 0.008)
			for ax in 2:
				for s: float in [-0.43, 0.43]:
					var a := Vector3(-0.34, -0.18, s) if ax == 0 else Vector3(s, -0.18, -0.34); var b := Vector3(0.34, 0.32, s) if ax == 0 else Vector3(s, 0.32, 0.34)
					J535._rod(st, a, b, 0.022), wood],
		[func(st: SurfaceTool):      # the pallet: top boards, three runners, foot boards
			for i in 5: J535._box(st, Vector3(0.15, 0.022, 0.9), Vector3((i - 2) * 0.187, -0.244, 0), 0.005)
			for x: float in [-0.42, 0.0, 0.42]: J535._box(st, Vector3(0.06, 0.12, 0.88), Vector3(x, -0.315, 0), 0.006)
			for z: float in [-0.4, 0.4]: J535._box(st, Vector3(0.9, 0.022, 0.1), Vector3(0, -0.387, z), 0.005), wood * Color(0.72, 0.7, 0.7)],
	]
