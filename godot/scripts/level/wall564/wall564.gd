extends RefCounted
## wall564 (PC only, `--no-wall564` leaves it out): the hard fittings of the env361 wall kit (env361_kit.gd), which
## dresses the fronts in every area. The kit stretches one plain box, one 8-sided rod and one 8-sided ball into all of
## them. The same pieces now use their own unit shape: louvred shutters with frame and hinges, vent boxes with a rain
## lip, flanges and side slits, junction boxes with a lid and glands, finned floodlights, skirted insulators, a flared
## lamp cap; rods and globes are round. Same places, sizes, colours; still batched, one more batch per shape.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-wall564") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")

static var _kept := {}

## The unit shape for the kit's piece `key` (1 x 1 x 1 about its middle, front towards +Z), or `mesh` as it was.
static func shape(key: String, mesh: Mesh) -> Mesh:
	if not ON: return mesh
	match key:
		"shut": return _unit("shut", _shut, Vector3(0.34, 1.2, 0.07))
		"ventbox": return _unit("vent", _vent, Vector3(0.8, 0.6, 0.3))
		"junction": return _unit("junction", _junction, Vector3(0.2, 0.2, 0.12))
		"flood_box": return _unit("flood", _flood, Vector3(0.7, 0.5, 0.3))
		"insul": return _unit("knob", _knob, Vector3(0.1, 0.1, 0.13))
		"insul_disc": return _unit("disc", _disc, Vector3(0.4, 0.07, 0.4))
		"lampcap": return _unit("cap", _cap, Vector3(0.17, 0.09, 0.17))
		"lampbulb": return _unit("globe", _globe, Vector3(0.24, 0.24, 0.24))
	return mesh

## The kit's rod: round enough to look like a pipe up close.
static func rod(c: CylinderMesh) -> void:
	if ON: c.radial_segments = 18

## Builds at real size, then shrinks to the unit the kit stretches.
static func _unit(key: String, make: Callable, size: Vector3) -> Mesh:
	if not _kept.has(key):
		var st := J535._tool(); make.call(st)
		var out := J535._tool(); out.append_from(st.commit(), 0, Transform3D(Basis.from_scale(Vector3.ONE / size), Vector3.ZERO)); out.index()
		_kept[key] = out.commit()
	return _kept[key]

static func _shut(st: SurfaceTool) -> void:
	for s in [-1.0, 1.0]:
		J535._box(st, Vector3(0.05, 1.2, 0.05), Vector3(0.145 * s, 0, -0.01), 0.006)
	for y: float in [-0.565, 0.0, 0.565]: J535._box(st, Vector3(0.25, 0.07, 0.046), Vector3(0, y, -0.012), 0.006)
	for half in [-1.0, 1.0]:
		for i in 9:
			var y: float = half * 0.283 + (i - 4) * 0.055
			J535._put(st, _slat(), Vector3(0, y, -0.012))
	J535._box(st, Vector3(0.012, 0.9, 0.012), Vector3(0, 0.0, 0.02), 0.003)          # the tilt rod
	for y: float in [-0.42, 0.42]: J535._box(st, Vector3(0.09, 0.035, 0.014), Vector3(-0.12, y, 0.02), 0.004)
static func _slat() -> Mesh:
	if not _kept.has("slat"):
		var one := J535._tool(); D505._add_box(one, Vector3(0.25, 0.072, 0.009), Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3.ZERO), 0.002); one.index(); _kept["slat"] = one.commit()
	return _kept["slat"]

static func _vent(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.72, 0.52, 0.29), Vector3(0, 0, 0.0), 0.02)
	J535._box(st, Vector3(0.8, 0.6, 0.02), Vector3(0, 0, -0.14), 0.006)                    # wall flange
	J535._box(st, Vector3(0.76, 0.56, 0.03), Vector3(0, 0, 0.12), 0.01)                    # front rim
	J535._box(st, Vector3(0.79, 0.02, 0.33), Vector3(0, 0.285, 0.015), 0.008)              # rain lip
	for x: float in [-0.375, 0.375]: for y: float in [-0.27, 0.0, 0.25]: D505._add_bolt(st, Vector3(x, y, -0.13), 0.014, 0.01)
	for s in [-1.0, 1.0]: for i in 5: J535._box(st, Vector3(0.02, 0.02, 0.16), Vector3(0.363 * s, (i - 2) * 0.075, -0.005), 0.004)

static func _junction(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.18, 0.18, 0.09), Vector3(0, 0, -0.015), 0.012)
	J535._box(st, Vector3(0.2, 0.2, 0.034), Vector3(0, 0, 0.046), 0.006)
	for x: float in [-0.078, 0.078]:
		for y: float in [-0.078, 0.078]: D505._add_bolt(st, Vector3(x, y, 0.063), 0.011, 0.009)
		J535._rod(st, Vector3(signf(x) * 0.08, 0, -0.015), Vector3(signf(x) * 0.125, 0, -0.015), 0.034)

static func _flood(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.7, 0.5, 0.1), Vector3(0, 0, 0.1), 0.02)
	J535._box(st, Vector3(0.6, 0.4, 0.12), Vector3(0, 0, 0.0), 0.03)
	for i in 9: J535._box(st, Vector3(0.018, 0.36, 0.1), Vector3((i - 4) * 0.065, 0, -0.1), 0.005)
	for s in [-1.0, 1.0]: J535._rod(st, Vector3(0.33 * s, 0, 0.02), Vector3(0.37 * s, 0, 0.02), 0.04)

static func _knob(st: SurfaceTool) -> void:
	var k := K511._lathe([Vector2(0, 0.065), Vector2(0.03, 0.063), Vector2(0.044, 0.05), Vector2(0.046, 0.034), Vector2(0.03, 0.022), Vector2(0.03, 0.008), Vector2(0.048, -0.004), Vector2(0.05, -0.02), Vector2(0.034, -0.034), Vector2(0.034, -0.065), Vector2(0, -0.065)])
	st.append_from(k, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))

static func _disc(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.05), Vector2(0.07, 0.05), Vector2(0.08, 0.03), Vector2(0.1, 0.018), Vector2(0.17, 0.0), Vector2(0.198, -0.018), Vector2(0.2, -0.03), Vector2(0.19, -0.035), Vector2(0.15, -0.022), Vector2(0.14, -0.034), Vector2(0.1, -0.02), Vector2(0.07, -0.05), Vector2(0, -0.05)]))

static func _cap(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.06), Vector2(0.012, 0.057), Vector2(0.015, 0.046), Vector2(0.01, 0.038), Vector2(0.035, 0.034), Vector2(0.055, 0.02), Vector2(0.068, 0.0), Vector2(0.09, -0.022), Vector2(0.104, -0.03), Vector2(0.104, -0.038), Vector2(0.08, -0.034), Vector2(0, -0.034)]))

static func _globe(st: SurfaceTool) -> void:
	var s := SphereMesh.new(); s.radius = 0.12; s.height = 0.24; s.radial_segments = 28; s.rings = 14
	J535._put(st, s)
