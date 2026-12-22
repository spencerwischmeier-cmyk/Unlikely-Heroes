extends RefCounted
## env402 kit: the pieces env361_kit.gd and env396_kit.gd do not have. Same rules: added to a Kit.CBatch (plain colours
## merge into one draw per mesh), no colliders, no lights, no instance uniforms.
##  - press parts for a machine face: a hydraulic ram (housing + polished rod), a pressure gauge, a control box,
##    hazard chevrons, a pulsing warning lamp (one shared material, pulsed by env402_air.gd)
##  - rooftop pieces for far backdrop districts: a house (body, pitched or flat roof, chimney, water tank, antenna)
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K := preload("res://scripts/level/yard/look52_kit.gd")
const M := preload("res://scripts/mats.gd")

static var _prism: PrismMesh
static var _beacon: StandardMaterial3D

static func uprism() -> PrismMesh:   # 1 x 1 x 1 gable: ridge along local z at the top
	if _prism == null:
		_prism = PrismMesh.new(); _prism.size = Vector3.ONE
	return _prism

## the warning lamp's glass (one material, its energy is pulsed while Vesk is near)
static func beacon_mat() -> StandardMaterial3D:
	if _beacon == null:
		_beacon = StandardMaterial3D.new()
		_beacon.albedo_color = Color(1.0, 0.62, 0.18); _beacon.emission_enabled = true
		_beacon.emission = Color(1.0, 0.55, 0.12); _beacon.emission_energy_multiplier = 1.5
		_beacon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _beacon

# ------------------------------------------------------------------ press parts
## a vertical hydraulic ram between heights b0 (rod foot) and b1 (housing top), centred (a, c) out from face W
static func hyd_ram(B, W, a: float, b0: float, b1: float, c: float, r := 0.16) -> void:
	var housing := Kit.paint("hyd_body", Color(0.24, 0.26, 0.3), 0.45, 0.5)
	var rod := Kit.paint("hyd_rod", Color(0.86, 0.88, 0.9), 0.2, 0.9)
	var mid := lerpf(b0, b1, 0.5)
	B.add("hyd_body", Kit.ucyl(), housing, Transform3D(Basis().scaled(Vector3(r * 2.0, b1 - mid, r * 2.0)), W.p(a, (mid + b1) * 0.5, c)))
	B.add("hyd_ring", Kit.ucyl(), housing, Transform3D(Basis().scaled(Vector3(r * 2.5, 0.08, r * 2.5)), W.p(a, mid, c)))
	B.add("hyd_rod", Kit.ucyl(), rod, Transform3D(Basis().scaled(Vector3(r * 1.1, mid - b0, r * 1.1)), W.p(a, (b0 + mid) * 0.5, c)))
	B.add("hyd_foot", Kit.ucyl(), housing, Transform3D(Basis().scaled(Vector3(r * 1.9, 0.1, r * 1.9)), W.p(a, b0 + 0.05, c)))

## a round pressure gauge on a short stem: white dial, dark rim, red needle well into the red
static func gauge(B, W, a: float, b: float, d := 0.32) -> void:
	var rim := Kit.paint("gauge_rim", Color(0.2, 0.2, 0.22), 0.4, 0.6)
	Kit.slab(B, W, "gauge_stem", rim, a, b - d * 0.6, 0.05, d * 0.5, 0.05)
	B.add("gauge_rim", Kit.ucyl(), rim, Transform3D(Basis(W.u * d, W.n * 0.06, -Vector3.UP * d), W.p(a, b, 0.06)))
	B.add("gauge_dial", Kit.ucyl(), Kit.paint("gauge_dial", Color(0.95, 0.94, 0.88), 0.5), Transform3D(Basis(W.u * d * 0.84, W.n * 0.065, -Vector3.UP * d * 0.84), W.p(a, b, 0.065)))
	Kit.quad(B, W, "gauge_red", Kit.paint("gauge_red", Color(0.85, 0.2, 0.15), 0.5), a + d * 0.22, b + d * 0.08, d * 0.2, d * 0.1, 0.1)
	var tip: Vector3 = W.p(a + d * 0.3, b + d * 0.12, 0.105); var root: Vector3 = W.p(a, b, 0.105)
	B.add("gauge_needle", K.ubox(), Kit.paint("gauge_needle", Color(0.7, 0.1, 0.08), 0.5), K.beam_tf(root, tip, 0.025))

## a grey control box with a big red stop button, a dead green lamp and a lit amber one
static func control_box(B, W, a: float, b: float) -> void:
	Kit.slab(B, W, "cbox", Kit.paint("cbox", Color(0.5, 0.55, 0.58), 0.55, 0.3), a, b, 0.45, 0.6, 0.18)
	Kit.slab(B, W, "cbox_lid", Kit.paint("cbox_lid", Color(0.36, 0.4, 0.44), 0.55, 0.3), a, b + 0.32, 0.5, 0.05, 0.22)
	B.add("cbox_btn", Kit.ucyl(), Kit.paint("cbox_btn", Color(0.82, 0.12, 0.1), 0.4), Transform3D(Basis(W.u * 0.14, W.n * 0.06, -Vector3.UP * 0.14), W.p(a, b - 0.1, 0.2)))
	B.add("cbox_lamp_g", Kit.usph(), Kit.paint("cbox_dead", Color(0.16, 0.3, 0.18), 0.3), Transform3D(Basis().scaled(Vector3.ONE * 0.07), W.p(a - 0.1, b + 0.15, 0.19)))
	B.add("cbox_lamp_a", Kit.usph(), Kit.glow("e402_amber", Color(1.0, 0.65, 0.2), 2.0), Transform3D(Basis().scaled(Vector3.ONE * 0.07), W.p(a + 0.1, b + 0.15, 0.19)))

## yellow/black chevron band on a face (the shared hazard material, world-triplanar)
static func chevrons(B, W, a: float, b: float, w: float, h: float, c := 0.02) -> void:
	Kit.quad(B, W, "e402_hazard", M.hazard(), a, b, w, h, c)

## a wall-hung warning lamp: bracket, cage cap and the pulsing amber glass
static func warn_lamp(B, W, a: float, b: float) -> void:
	var br := Kit.paint("wl_brk", Color(0.2, 0.21, 0.23), 0.5, 0.6)
	Kit.slab(B, W, "wl_arm", br, a, b - 0.2, 0.08, 0.08, 0.26)
	Kit.slab(B, W, "wl_base", br, a, b - 0.17, 0.24, 0.06, 0.24, 0.12)
	B.add("wl_glass", Kit.ucyl(), beacon_mat(), Transform3D(Basis().scaled(Vector3(0.2, 0.24, 0.2)), W.p(a, b - 0.02, 0.24)))
	B.add("wl_cap", Kit.usph(), br, Transform3D(Basis().scaled(Vector3(0.22, 0.1, 0.22)), W.p(a, b + 0.11, 0.24)))

# ------------------------------------------------------------------ backdrop rooftops
const WALLS := [Color(0.93, 0.88, 0.78), Color(0.86, 0.8, 0.7), Color(0.78, 0.84, 0.88), Color(0.94, 0.82, 0.7), Color(0.82, 0.78, 0.84)]
const ROOFS := [Color(0.74, 0.38, 0.27), Color(0.66, 0.32, 0.26), Color(0.32, 0.5, 0.56), Color(0.42, 0.6, 0.5), Color(0.78, 0.6, 0.3)]

## a small house standing on `p` (its floor), footprint w x d, wall height h, turned `yaw`
static func house(B, rng: RandomNumberGenerator, p: Vector3, yaw: float, w: float, d: float, h: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var wc: Color = WALLS[rng.randi() % WALLS.size()]
	var rc: Color = ROOFS[rng.randi() % ROOFS.size()]
	B.add("h_body", K.ubox(), Kit.paint("h_w_" + wc.to_html(false), wc, 0.85), Transform3D(bs.scaled_local(Vector3(w, h, d)), p + Vector3.UP * h * 0.5))
	Kit.K565.trim(B, bs, p, Vector3(w, h, d), Kit.paint("h_t_" + wc.to_html(false), wc.darkened(0.12), 0.85), K.ubox())   # kit565
	var flat := rng.randf() < 0.3
	var top := p + Vector3.UP * h
	if flat:
		B.add("h_parapet", K.ubox(), Kit.paint("h_w_" + wc.darkened(0.15).to_html(false), wc.darkened(0.15), 0.85), Transform3D(bs.scaled_local(Vector3(w + 0.3, 0.4, d + 0.3)), top + Vector3.UP * 0.2))
		# a water tank on legs
		var tp := top + bs * Vector3(rng.randf_range(-w, w) * 0.2, 0, rng.randf_range(-d, d) * 0.2)
		var tc := Color(0.55, 0.42, 0.32) if rng.randf() < 0.6 else Color(0.5, 0.56, 0.6)
		B.add("h_tank", Kit.ucyl(), Kit.paint("h_tank_" + tc.to_html(false), tc, 0.8), Transform3D(Basis().scaled(Vector3(1.6, 1.8, 1.6)), tp + Vector3.UP * 2.0))
		B.add("h_tank_cap", uprism(), Kit.paint("h_r_" + rc.to_html(false), rc, 0.8), Transform3D(Basis().scaled(Vector3(1.7, 0.6, 1.7)), tp + Vector3.UP * 3.2))
		B.add("h_tank_legs", K.ubox(), Kit.paint("h_legs", Color(0.25, 0.24, 0.24), 0.7), Transform3D(Basis().scaled(Vector3(1.2, 1.1, 1.2)), tp + Vector3.UP * 0.55))
	else:
		var rh := minf(w, d) * rng.randf_range(0.35, 0.55)
		B.add("h_roof", uprism(), Kit.paint("h_r_" + rc.to_html(false), rc, 0.8), Transform3D(bs.scaled_local(Vector3(w + 0.5, rh, d + 0.4)), top + Vector3.UP * rh * 0.5))
		if rng.randf() < 0.75:   # a chimney poking through the slope
			var cp := top + bs * Vector3(w * rng.randf_range(0.15, 0.3) * (1.0 if rng.randf() < 0.5 else -1.0), 0, d * rng.randf_range(-0.3, 0.3))
			B.add("h_chim", K.ubox(), Kit.paint("h_chim", Color(0.55, 0.36, 0.3), 0.85), Transform3D(bs.scaled_local(Vector3(0.7, rh + 1.2, 0.7)), cp + Vector3.UP * (rh + 1.2) * 0.5))
			Kit.K565.pots(B, bs, cp + Vector3.UP * (rh + 1.2), Kit.paint("h_chim", Color(0.55, 0.36, 0.3), 0.85), K.ubox())   # kit565
	if rng.randf() < 0.25:   # a thin aerial
		B.add("h_aerial", K.ubox(), Kit.paint("h_legs", Color(0.25, 0.24, 0.24), 0.7), Transform3D(Basis().scaled(Vector3(0.12, 3.5, 0.12)), top + bs * Vector3(-w * 0.3, 0, -d * 0.25) + Vector3.UP * 1.75))
	# a warm window or two on the side (tiny emissive quads, read as lit rooms from far)
	if rng.randf() < 0.45:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var wp := p + bs * Vector3(rng.randf_range(-w, w) * 0.25, h * 0.55, side * (d * 0.5 + 0.03))
		B.add("h_win", K.ubox(), Kit.glow("e402_win", Color(1.0, 0.78, 0.45), 1.2), Transform3D(bs.scaled_local(Vector3(0.9, 1.1, 0.06)), wp))

## a round low tree (trunk + two blobs)
static func tree(B, rng: RandomNumberGenerator, p: Vector3) -> void:
	var s := rng.randf_range(3.5, 6.0)
	B.add("t_trunk", Kit.ucyl(), Kit.paint("t_trunk", Color(0.4, 0.3, 0.22), 0.9), Transform3D(Basis().scaled(Vector3(0.4, s * 0.6, 0.4)), p + Vector3.UP * s * 0.3))
	var g: Color = [Color(0.36, 0.56, 0.3), Color(0.3, 0.5, 0.32), Color(0.44, 0.6, 0.32)][rng.randi() % 3]
	B.add("t_crown", Kit.usph(), Kit.paint("t_" + g.to_html(false), g, 0.9), Transform3D(Basis().scaled(Vector3(s, s * 0.85, s)), p + Vector3.UP * s * 0.95))
