extends RefCounted
## env42: the Junkyard's first sixty seconds (builds at the area's original coordinates, from areas/junkyard.gd).
##   South lip guard: the home yard's south gap (x -2.5..2.5 at z 112) led straight into the void in front of the
##     sky pad 2.5 m on, and was the top fall spot in the beta passes (8 in 5 minutes). It is now a plank walkway
##     with the plank bridges' rope rails (edges28 style, solid colliders) across the gap and along the pad's two
##     sides. The pad's south end has a rope gate (Env42LiftGate) that sinks into the deck while the lift is docked
##     within a step of it and rises when the lift pulls away, so nobody walks off the end (the route is unchanged).
##   First view: worn yellow chevrons painted down the middle of the yard from the porch to the gate, a pulsing
##     amber beacon on each gate pillar, a barrel fire by the lane (not on phones), dark worn-dirt patches on the
##     pale yard floor, a work lantern on the porch beam.
##   Ambient life (env42_life.gd): drifting dust in the light (not on phones), crows that sit on the gate and
##     heaps and flap off when Vesk comes close (not on phones), a swinging lantern, beacon pulses.
## `--no-env42` leaves all of it out.

const C94 := preload("res://scripts/level/card94/card94.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
const Life42 := preload("res://scripts/level/junkyard/env42_life.gd")
const Edges := preload("res://scripts/level/areas/x_geo_edges28.gd")
const Chaos := preload("res://scripts/level/layout/chaos.gd")
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const C561 := preload("res://scripts/level/crow561/crow561.gd")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-env42")

static func build(L, B, life) -> void:
	if not on(): return
	var rng := RandomNumberGenerator.new(); rng.seed = 4242
	var lite := Device.phone()
	L.debug_spots["env42_lane"] = [Vector3(0, 0.1, 84.5), PI]      # shots: down the lane to the gate
	L.debug_spots["env42_lip"] = [Vector3(0, 0.1, 105.5), 0.0]      # shots: the south walkway
	var e := Life42.new(); e.name = "Env42Life"; L.add_child(e)
	_south_guard(L, rng, e)
	_dirt(L, rng, lite)
	_chevrons(L, rng)
	_gate(L, B, e)
	_lantern(L, e, life)
	if not lite:
		_drum_fire(L, B)
		_dust(L)
		_crows(L, e)

# ---------------------------------------------------------------- the south lip
static func _south_guard(L, rng: RandomNumberGenerator, e) -> void:
	var root := Node3D.new(); root.name = "Env42SouthGuard"; L.add_child(root)
	# planks across the 2.5 m gap (island edge z 112, sky pad z 114.5..119.5), one solid walkway collider
	var a := Vector3(0, 0, 111.7); var b := Vector3(0, 0, 114.8)
	JK.box_collider(root, (a + b) / 2 + Vector3(0, -0.15, 0), Vector3(4.6, 0.3, a.distance_to(b)))
	var n := int(a.distance_to(b) / 0.5)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n) + Vector3(0, -0.07 + rng.randf_range(-0.015, 0.015), 0)
		var pl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(4.5 + rng.randf_range(-0.3, 0.1), 0.12, 0.44); pl.mesh = bm
		pl.material_override = JK.mat("plank"); pl.position = p; pl.rotation.y = rng.randf_range(-0.04, 0.04)
		root.add_child(pl)
	# rope rails: both sides of the walkway and on along the pad's sides (the pad's south end stays open)
	for s in [-1.0, 1.0]:
		Edges.rope_rail(L, root, Vector3(s * 2.3, 0, 111.8), Vector3(s * 2.3, 0, 119.4), 1.1, true, true)
	# the pad's south end (beta pass 6: a fall off it while the lift was away): a rope gate across the end that
	# sinks flush into the deck while the lift is docked within a step, and rises when it pulls away
	var gate := Node3D.new(); gate.name = "Env42LiftGate"; root.add_child(gate)
	Edges.rope_rail(L, gate, Vector3(-2.3, 0, 119.7), Vector3(2.3, 0, 119.7), 1.1, true, true)
	gate.add_to_group("swim579_late")      # g1102: first moves when the lift does, long after swim579's looks
	e.gate = gate

# ---------------------------------------------------------------- worn dirt on the pale floor
static var _dirt_mat: StandardMaterial3D
static var _dirt_mesh: CylinderMesh
static func _dirt(L, rng: RandomNumberGenerator, lite: bool) -> void:
	if _dirt_mat == null:
		_dirt_mat = M.std(Color(0.28, 0.18, 0.1, 0.42), 0.0, 1.0); _dirt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dirt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dirt_mesh = CylinderMesh.new(); _dirt_mesh.top_radius = 0.5; _dirt_mesh.bottom_radius = 0.5; _dirt_mesh.height = 0.01
		_dirt_mesh.radial_segments = 16; _dirt_mesh.rings = 1
	var spots := [Vector3(-9, 0, 83), Vector3(9.5, 0, 80), Vector3(-2, 0, 74), Vector3(12, 0, 94), Vector3(-12.5, 0, 90),
		Vector3(0, 0, 103), Vector3(-9, 0, 106), Vector3(10, 0, 108), Vector3(6, 0, 88), Vector3(-6, 0, 78), Vector3(14, 0, 72), Vector3(-14.5, 0, 100)]
	if lite: spots = spots.slice(0, 6)
	var dirt: Mesh = C561.mark_mesh(_dirt_mesh, Vector2.ONE); var dmat: Material = C561.mark_mat(_dirt_mat, false)   # crow561
	for p: Vector3 in spots:
		var mi := MeshInstance3D.new(); mi.mesh = dirt; mi.material_override = dmat
		mi.position = p + Vector3(0, 0.018, 0); mi.scale = Vector3(rng.randf_range(4.0, 7.5), 1, rng.randf_range(3.0, 5.5)); mi.rotation.y = rng.randf() * TAU
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.add_child(mi)

# ---------------------------------------------------------------- the lane to the gate
static var _paint_mat: StandardMaterial3D
static var _paint_mesh: BoxMesh
## worn yellow chevrons painted on the floor, porch to gate (visual only; one shared mesh and material)
static func _chevrons(L, rng: RandomNumberGenerator) -> void:
	if _paint_mat == null:
		_paint_mat = M.std(Color(0.82, 0.6, 0.12), 0.0, 1.0)
		_paint_mesh = BoxMesh.new(); _paint_mesh.size = Vector3(2.0, 0.03, 0.42)
	var paint: Mesh = C561.mark_mesh(_paint_mesh, Vector2(2.0, 0.42)); var pmat: Material = C561.mark_mat(_paint_mat, true)   # crow561
	var root := Node3D.new(); root.name = "Env42Chevrons"; L.add_child(root)
	var z := 80.0
	while z > 71.0:
		for s in [-1.0, 1.0]:
			var mi := MeshInstance3D.new(); mi.mesh = paint; mi.material_override = pmat
			mi.position = Vector3(s * 0.8, 0.02, z + 0.35); mi.rotation.y = s * 0.62 + rng.randf_range(-0.03, 0.03)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi)
		z -= 3.0

# ---------------------------------------------------------------- gate beacons
static func _gate(L, B, e) -> void:
	var m := M.glow(Color(1.0, 0.55, 0.14), 3.5)
	e.pulse_mats.append({ mat = m, base = 3.5, rate = 2.4, ph = 0.0, flicker = false })
	var sm := SphereMesh.new(); sm.radius = 0.28; sm.height = 0.56; sm.radial_segments = 10; sm.rings = 6
	for x in [-5.0, 5.0]:
		var base := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.3; cm.bottom_radius = 0.36; cm.height = 0.3; cm.radial_segments = 8; cm.rings = 1
		base.mesh = cm; base.material_override = JK.mat("dark"); base.position = Vector3(x, 6.3, 68.3); L.add_child(base)
		var mi := MeshInstance3D.new(); mi.mesh = sm; mi.material_override = m; mi.position = Vector3(x, 6.6, 68.3)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; L.add_child(mi)
		preload("res://scripts/level/lamp531/lamp531.gd").signal_light(mi, 0.28, base)   # lamp531

# ---------------------------------------------------------------- a work lantern on the porch beam
static func _lantern(L, e, life) -> void:
	var by := 1.2 if (Device.phone() or Device.touch()) else 0.0
	var m := M.glow(Color(1.0, 0.72, 0.36), 3.0)
	e.pulse_mats.append({ mat = m, base = 3.0, rate = 0.0, ph = 1.7, flicker = true })
	for x in [-2.6, 2.9]:
		var piv := Node3D.new(); piv.position = Vector3(x, 3.24 + by, 90.8); L.add_child(piv)
		var rod := MeshInstance3D.new(); var rm := CylinderMesh.new(); rm.top_radius = 0.025; rm.bottom_radius = 0.025; rm.height = 0.8; rm.radial_segments = 5; rm.rings = 1
		rod.mesh = rm; rod.material_override = JK.mat("chain"); rod.position.y = -0.4; piv.add_child(rod)
		var cage := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.3, 0.4, 0.3); cage.mesh = bm
		cage.material_override = JK.mat("dark"); cage.position.y = -1.0; piv.add_child(cage)
		var core := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(0.22, 0.28, 0.22); core.mesh = cb
		core.material_override = m; core.position.y = -1.0; core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; piv.add_child(core)
		var hat := MeshInstance3D.new(); var hm := CylinderMesh.new(); hm.top_radius = 0.0; hm.bottom_radius = 0.26; hm.height = 0.16; hm.radial_segments = 8; hm.rings = 1
		hat.mesh = hm; hat.material_override = JK.mat("rust_obj"); hat.position.y = -0.74; piv.add_child(hat)
		preload("res://scripts/level/clank537/clank537.gd").lantern(cage, core, hat)   # clank537
		life.swing(piv, Vector3(0.05, 0.0, 0.13), 1.15, x)

# ---------------------------------------------------------------- a barrel fire by the lane
static func _drum_fire(L, B) -> void:
	var p := Vector3(6.4, 0, 77.2)
	var d := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.42; cm.bottom_radius = 0.38; cm.height = 0.95; cm.radial_segments = 12; cm.rings = 1
	d.mesh = cm; d.material_override = JK.mat("rust_obj"); d.position = p + Vector3(0, 0.47, 0); L.add_child(d)
	preload("res://scripts/level/clank537/clank537.gd").drum(d)   # clank537
	for y in [0.2, 0.75]:
		var band := MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.top_radius = 0.43; bm.bottom_radius = 0.43; bm.height = 0.06; bm.radial_segments = 12; bm.rings = 1
		band.mesh = bm; band.material_override = JK.mat("dark"); band.position = p + Vector3(0, y, 0); L.add_child(band)
		preload("res://scripts/level/clank537/clank537.gd").hoop(band)   # clank537
	JK.cyl_collider(L, p, 0.45, 0.95)
	var C: Node3D = Chaos.make(L, "junk_drum_fire")
	C.center = p; C.radius = 30.0
	C.fire(p + Vector3(0, 0.9, 0), 0.55, true)

# ---------------------------------------------------------------- dust in the light
static func _dust(L) -> void:
	var cp := CPUParticles3D.new(); cp.name = "Env42Dust"
	cp.amount = 36; cp.lifetime = 9.0; cp.preprocess = 9.0; cp.fixed_fps = 20
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; cp.emission_box_extents = Vector3(15, 2.0, 14)
	cp.direction = Vector3(0.6, 0.15, -0.3); cp.spread = 35.0; cp.gravity = Vector3.ZERO
	cp.initial_velocity_min = 0.12; cp.initial_velocity_max = 0.4
	cp.scale_amount_min = 0.5; cp.scale_amount_max = 1.2
	var q := QuadMesh.new(); q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.82, 0.55, 0.5); m.no_depth_test = false
	C94.soften(m); q.size = Vector2(0.1, 0.1)
	q.material = m; cp.mesh = q
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cp.position = Vector3(0, 2.4, 83); L.add_child(cp)

# ---------------------------------------------------------------- crows
static var _cm: Dictionary = {}
static func _crow_parts() -> void:
	if not _cm.is_empty(): return
	var body := SphereMesh.new(); body.radius = 0.5; body.height = 1.0; body.radial_segments = 8; body.rings = 4
	var wing := BoxMesh.new(); wing.size = Vector3(0.34, 0.025, 0.2)
	var beak := CylinderMesh.new(); beak.top_radius = 0.0; beak.bottom_radius = 0.03; beak.height = 0.1; beak.radial_segments = 4; beak.rings = 1
	_cm = { body = body, wing = wing, beak = beak, dark = M.std(Color(0.1, 0.11, 0.14), 0.0, 0.7), bm = M.std(Color(0.9, 0.55, 0.15), 0.0, 0.7) }

static func _make_crow(L, scale_: float) -> Dictionary:
	_crow_parts()
	var n := Node3D.new(); L.add_child(n)
	n.scale = Vector3.ONE * scale_
	var b := MeshInstance3D.new(); b.mesh = _cm.body; b.material_override = _cm.dark; b.scale = Vector3(0.2, 0.18, 0.34); b.position.y = 0.1; n.add_child(b)
	var h := MeshInstance3D.new(); h.mesh = _cm.body; h.material_override = _cm.dark; h.scale = Vector3(0.13, 0.12, 0.13); h.position = Vector3(0, 0.22, -0.15); n.add_child(h)
	var k := MeshInstance3D.new(); k.mesh = _cm.beak; k.material_override = _cm.bm; k.position = Vector3(0, 0.21, -0.25); k.rotation.x = -PI / 2; n.add_child(k)
	var wl := Node3D.new(); wl.position = Vector3(0.09, 0.15, 0); n.add_child(wl)
	var wr := Node3D.new(); wr.position = Vector3(-0.09, 0.15, 0); n.add_child(wr)
	var a := MeshInstance3D.new(); a.mesh = _cm.wing; a.material_override = _cm.dark; a.position.x = 0.17; wl.add_child(a)
	var c := MeshInstance3D.new(); c.mesh = _cm.wing; c.material_override = _cm.dark; c.position.x = -0.17; wr.add_child(c)
	for mi in [b, h, k, a, c]: (mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return { node = n, wl = wl, wr = wr, fold = C561.crow(b, h, k, [a, c]) }   # crow561

static func _crows(L, e) -> void:
	# perches: gate arch beam, the porch beam, the Scrap Heap's first tower, the hull trestle, the tank
	var spots := [[Vector3(-3.2, 5.95, 68.3), 0.5], [Vector3(2.1, 5.95, 68.3), -0.3], [Vector3(-4.0, 3.5, 90.8), 2.8], [Vector3(15.6, 2.45, 105.0), 1.0],
		[Vector3(-12.5, 3.55, 74.5), 0.2], [Vector3(-27.5, 1.25, 84.0), -1.0]]
	var i := 0
	for s in spots:
		var c := _make_crow(L, 1.0)
		c.perch = s[0]; c.yaw = s[1]; c.state = 0; c.t = 0.0; c.vel = Vector3.ZERO; c.ph = i * 1.37
		c.node.position = c.perch; c.node.rotation.y = c.yaw
		C561.sit(c, true)
		e.crows.append(c); i += 1
	# two far crows circling over the yard
	for j in 2:
		var c := _make_crow(L, 2.2)
		c.c = Vector3(0, 0, 84); c.r = 24.0 + j * 7.0; c.h = 18.0 + j * 3.0; c.spd = 0.18 - j * 0.04; c.ph = j * 3.1
		e.circlers.append(c)
