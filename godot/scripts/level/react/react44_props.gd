extends RefCounted
## react44: the reactive props themselves (what each one looks like and how it answers). Built from a handful of
## cached meshes and materials (a prop is one MeshInstance3D, merged from simple primitives once), no instance
## uniforms, no lights, no collision (except nothing: every prop is decoration, so none can block a route).
## `make(kind, parent, pos, yaw, rng)` adds one prop under `parent` at a WORLD position and returns its item
## dictionary for the system (react44.gd): { kind, node, home, reach, ... }.
##   kinds: knock (cans, buckets, crates, cones, scrap: tumble and settle), swing (hanging things and metal that
##   wobbles: lantern, bell, banner, drum, sheet), bend (foliage), puddle (splashes), vend (vending machine)

const G1140 := preload("res://scripts/level/g1140/g1140.gd")   # cans and bottles behind the vending machines' windows (PC)
const K524 := preload("res://scripts/level/kick524/kick524.gd")
const Mats := preload("res://scripts/mats.gd")
const X129 := preload("res://scripts/level/fix129/fix129.gd")
const Mat500 := preload("res://scripts/level/mat500/mat500.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")

static var _mesh_cache := {}
static var _mat_cache := {}

# ---------------------------------------------------------------- cached materials and merged meshes
static func mat(key: String) -> Material:
	if _mat_cache.has(key): return _mat_cache[key]
	var m: Material
	match key:
		"can_red": m = _m(Color(0.72, 0.16, 0.12), 0.15, 0.5)
		"can_blue": m = _m(Color(0.16, 0.36, 0.7), 0.15, 0.5)
		"can_steel": m = _m(Color(0.5, 0.53, 0.57), 0.3, 0.5)
		"bucket": m = _m(Color(0.42, 0.45, 0.42), 0.2, 0.6)
		"bucket_o": m = _m(Color(0.86, 0.52, 0.14), 0.3, 0.55)
		"crate": m = Mats.wood(Color(0.78, 0.6, 0.38))
		"crate_g": m = Mats.wood(Color(0.55, 0.64, 0.5))
		"cone": m = Mats.std(Color(0.95, 0.42, 0.08), 0.0, 0.6)
		"cone_w": m = Mats.std(Color(0.92, 0.9, 0.84), 0.0, 0.6)
		"base_dark": m = Mats.std(Color(0.12, 0.12, 0.13), 0.0, 0.8)
		"scrap": m = _m(Color(0.42, 0.34, 0.28), 0.25, 0.6)
		"scrap_b": m = _m(Color(0.35, 0.4, 0.46), 0.25, 0.6)
		"brass": m = _m(Color(0.78, 0.6, 0.24), 0.4, 0.45)
		"iron": m = _m(Color(0.2, 0.22, 0.25), 0.3, 0.55)
		"lamp_glow": m = Mats.glow(Color(1.0, 0.72, 0.34), 2.4)
		"cloth_r": m = Mats.cloth(Color(0.78, 0.3, 0.22))
		"cloth_t": m = Mats.cloth(Color(0.24, 0.55, 0.58))
		"cloth_y": m = Mats.cloth(Color(0.9, 0.7, 0.24))
		"leaf_a": m = Mats.leaf(Color(0.3, 0.6, 0.2))
		"leaf_b": m = Mats.leaf(Color(0.42, 0.68, 0.24))
		"leaf_c": m = Mats.leaf(Color(0.2, 0.46, 0.28))
		"drum_r": m = _m(Color(0.62, 0.22, 0.14), 0.2, 0.5)
		"drum_b": m = _m(Color(0.2, 0.34, 0.5), 0.2, 0.5)
		"sheet": m = _m(Color(0.5, 0.52, 0.55), 0.35, 0.45)
		"vend_a": m = _m(Color(0.78, 0.2, 0.2), 0.15, 0.45)
		"vend_b": m = _m(Color(0.2, 0.5, 0.7), 0.15, 0.45)
		"vend_glass": m = G1140.window() if G1140.on("vend") else Mats.glow(Color(0.5, 0.85, 1.0), 1.1)
		"vend_stripe": m = _m(Color(0.96, 0.8, 0.2), 0.1, 0.5)
		"vend_btn_r": m = _m(Color(0.86, 0.18, 0.14), 0.1, 0.4)
		"vend_btn_g": m = _m(Color(0.2, 0.7, 0.3), 0.1, 0.4)
		"vend_btn_w": m = _m(Color(0.92, 0.9, 0.84), 0.1, 0.4)
		"puddle": m = _puddle_mat(Color(0.16, 0.26, 0.34, 0.72))
		"oil": m = _puddle_mat(Color(0.05, 0.04, 0.07, 0.86))
		_: m = Mats.std(Color(0.5, 0.5, 0.5))
	_mat_cache[key] = m
	return m

## fix129: the props were flat-colour materials (a grey bucket and a short pipe read as plain primitives): the same colour and
## finish on the shared painted-metal texture set (triplanar, object space).
static func _m(c: Color, metal := 0.0, rough := 0.5) -> StandardMaterial3D:
	if X129.off: return Mats.std(c, metal, rough)
	return Mats.surface("paint", c, metal, rough, 1.6)

static func _puddle_mat(c: Color) -> StandardMaterial3D:
	var m := Mats.std(c, 0.1, 0.04)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m

## parts: [[Mesh, Transform3D, material key], ...] -> one ArrayMesh with a surface per material (cached by name)
static func merged(key: String, parts: Array) -> ArrayMesh:
	if _mesh_cache.has(key): return _mesh_cache[key]
	parts = Look501.parts(key, parts)
	var groups := {}
	for p in parts:
		if not groups.has(p[2]): groups[p[2]] = []
		groups[p[2]].append(p)
	var am := ArrayMesh.new()
	for mk in groups:
		var st := SurfaceTool.new()
		for p in groups[mk]:
			var mesh: Mesh = p[0]
			st.append_from(mesh, 0, p[1])
		st.set_material(mat(mk))
		st.commit(am)
	_mesh_cache[key] = am
	return am

static func _cyl(rt: float, rb: float, h: float, seg := 10) -> Mesh:
	var k: Mesh = K524.cyl(rt, rb, h, seg)     # kick524: round, with a rolled edge
	if k: return k
	var c := CylinderMesh.new(); c.top_radius = rt; c.bottom_radius = rb; c.height = h
	c.radial_segments = seg; c.rings = 1
	return c

static func _box(x: float, y: float, z: float) -> Mesh:
	if K524.ON: return K524.D505.box(Vector3(x, y, z))
	var b := BoxMesh.new(); b.size = Vector3(x, y, z)
	return b

static func _sph(r: float, h := 0.0, seg := 8, rings := 4) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = h if h > 0.0 else r * 2.0
	s.radial_segments = seg; s.rings = rings
	return K524.ball(s)

static func _xf(p := Vector3.ZERO, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), p)

## The body mesh of one knockable kind, origin at its centre; returns [mesh, half_height, radius]
static func knock_mesh(sub: String) -> Array:
	var own: Array = K524.knock(sub)     # kick524: hollow buckets, toothed gears...; the sizes below stay
	if not own.is_empty():
		var sz: Array = { can_red = [0.15, 0.14], can_blue = [0.17, 0.13], bucket = [0.18, 0.24], bucket_o = [0.18, 0.24], cone = [0.26, 0.22], gear = [0.04, 0.28], bottle = [0.12, 0.07] }[sub]
		return [merged("k_" + sub, own), sz[0], sz[1]]
	match sub:
		"can_red": return [merged("k_can_red", [[_cyl(0.13, 0.13, 0.3), _xf(), "can_red"], [_cyl(0.135, 0.135, 0.03), _xf(Vector3(0, 0.15, 0)), "can_steel"]]), 0.15, 0.14]
		"can_blue": return [merged("k_can_blue", [[_cyl(0.12, 0.12, 0.34), _xf(), "can_blue"], [_cyl(0.125, 0.125, 0.03), _xf(Vector3(0, 0.17, 0)), "can_steel"]]), 0.17, 0.13]
		"bucket": return [merged("k_bucket", [[_cyl(0.23, 0.17, 0.36), _xf(), "bucket"], [_cyl(0.245, 0.245, 0.03), _xf(Vector3(0, 0.18, 0)), "can_steel"]]), 0.18, 0.24]
		"bucket_o": return [merged("k_bucket_o", [[_cyl(0.23, 0.17, 0.36), _xf(), "bucket_o"], [_cyl(0.245, 0.245, 0.03), _xf(Vector3(0, 0.18, 0)), "bucket"]]), 0.18, 0.24]
		"crate": return [merged("k_crate", [[_box(0.5, 0.5, 0.5), _xf(), "crate"], [_box(0.52, 0.06, 0.52), _xf(Vector3(0, 0.15, 0)), "scrap"], [_box(0.52, 0.06, 0.52), _xf(Vector3(0, -0.15, 0)), "scrap"]]), 0.25, 0.3]
		"crate_g": return [merged("k_crate_g", [[_box(0.36, 0.36, 0.36), _xf(), "crate_g"], [_box(0.38, 0.05, 0.38), _xf(Vector3(0, 0.1, 0)), "scrap_b"]]), 0.18, 0.22]
		"cone": return [merged("k_cone", [[_cyl(0.015, 0.17, 0.5, 8), _xf(Vector3(0, 0.03, 0)), "cone"], [_cyl(0.1, 0.12, 0.08, 8), _xf(Vector3(0, 0.03, 0)), "cone_w"], [_box(0.42, 0.04, 0.42), _xf(Vector3(0, -0.24, 0)), "base_dark"]]), 0.26, 0.22]
		"scrap": return [merged("k_scrap", [[_box(0.5, 0.05, 0.3), _xf(), "scrap"], [_box(0.3, 0.05, 0.2), _xf(Vector3(0.08, 0.05, 0.03), Vector3(0, 0.5, 0)), "scrap_b"]]), 0.06, 0.28]
		"pipe": return [merged("k_pipe", [[_cyl(0.06, 0.06, 0.8, 8), _xf(Vector3.ZERO, Vector3(0, 0, PI / 2)), "scrap_b"], [_cyl(0.075, 0.075, 0.08, 8), _xf(Vector3(0.3, 0, 0), Vector3(0, 0, PI / 2)), "scrap"]]), 0.07, 0.4]
		"gear": return [merged("k_gear", [[_cyl(0.22, 0.22, 0.06, 12), _xf(), "brass"], [_cyl(0.28, 0.28, 0.04, 8), _xf(), "iron"]]), 0.04, 0.28]
		"bottle": return [merged("k_bottle", [[_cyl(0.05, 0.06, 0.2, 8), _xf(), "leaf_c"], [_cyl(0.02, 0.025, 0.1, 8), _xf(Vector3(0, 0.14, 0)), "leaf_c"]]), 0.12, 0.07]
	return knock_mesh("can_red")

static func tuft_mesh(v: int) -> ArrayMesh:
	if Mat500.on(): return Mat500.tuft(v)
	var m := ["leaf_a", "leaf_b", "leaf_c"][v % 3] as String
	var parts := []
	var n := 5
	for i in n:
		var a := float(i) / n * TAU + v
		var lean := 0.22 + 0.1 * (i % 3)
		var h := 0.7 + 0.25 * float((i + v) % 3)
		parts.append([_cyl(0.0, 0.07, h, 4), Transform3D(Basis.from_euler(Vector3(sin(a) * lean, 0, -cos(a) * lean)), Vector3(cos(a) * 0.1, h * 0.5, sin(a) * 0.1)), m])
	return merged("tuft_%d" % v, parts)

static func shrub_mesh(v: int) -> ArrayMesh:
	var m := ["leaf_a", "leaf_c", "leaf_b"][v % 3] as String
	if Mat500.on() and Mat500.PUFF:
		return Mat500.shrub(v, mat(m), mat("leaf_b" if m != "leaf_b" else "leaf_a"), [Transform3D(Basis.from_scale(Vector3(1.0, 0.75, 1.0)), Vector3(0, 0.34, 0)),
			Transform3D(Basis.from_scale(Vector3(0.68, 0.5, 0.68)), Vector3(0.28, 0.22, 0.12)), Transform3D(Basis.from_scale(Vector3(0.6, 0.45, 0.6)), Vector3(-0.26, 0.2, -0.1))])
	return merged("shrub_%d" % v, [[_sph(0.5, 0.75, 8, 4), _xf(Vector3(0, 0.34, 0)), m], [_sph(0.34, 0.5, 8, 4), _xf(Vector3(0.28, 0.22, 0.12)), m], [_sph(0.3, 0.45, 8, 4), _xf(Vector3(-0.26, 0.2, -0.1)), "leaf_b" if m != "leaf_b" else "leaf_a"]])

# ---------------------------------------------------------------- builders
static func _mi(parent: Node, mesh: Mesh, pos := Vector3.ZERO, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 75.0
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _root(parent: Node, pos: Vector3, yaw: float, nm: String) -> Node3D:
	var n := Node3D.new(); n.name = nm
	parent.add_child(n)
	n.global_position = pos; n.rotation.y = yaw
	return n

## Adds one prop and returns its item (see react44.gd). `pos` is the floor point.
static func make(kind: String, parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator, sub := "") -> Dictionary:
	match kind:
		"knock": return _knock(parent, pos, yaw, rng, sub)
		"bend": return _bend(parent, pos, yaw, rng, sub)
		"puddle": return _puddle(parent, pos, yaw, rng, sub)
		"lamp": return _lamp(parent, pos, yaw, rng)
		"bell": return _bell(parent, pos, yaw, rng)
		"banner": return _banner(parent, pos, yaw, rng)
		"drum": return _drum(parent, pos, yaw, rng, sub)
		"vend": return _vend(parent, pos, yaw, rng)
	return {}

static func _knock(parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator, sub: String) -> Dictionary:
	if sub == "": sub = ["can_red", "can_blue", "bucket", "bucket_o", "crate_g", "cone", "scrap", "pipe", "gear", "bottle"][rng.randi() % 10]
	var km := knock_mesh(sub)
	km[1] = preload("res://scripts/level/ground321/ground321.gd").half(sub, km[1])   # ground321: scrap and bottle sat off their floor
	var n := _root(parent, pos + Vector3(0, km[1], 0), yaw, "React_" + sub)
	_mi(n, km[0])
	var upright: bool = sub in ["can_red", "can_blue", "bucket", "bucket_o", "crate", "crate_g", "cone", "bottle"]
	return { kind = "knock", sub = sub, node = n, home = n.global_position, home_q = n.quaternion, half = km[1], rad = km[2],
		upright = upright, reach = 1.7, cd = 0.0, state = 0, v = Vector3.ZERO, spin = Vector3.ZERO, t = 0.0, floor_y = pos.y,
		light = sub in ["can_red", "can_blue", "bottle", "scrap", "gear", "bucket", "bucket_o", "cone", "pipe"] }

static func _bend(parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator, sub: String) -> Dictionary:
	var shrub := sub == "shrub"
	var n := _root(parent, pos, yaw, "React_" + ("shrub" if shrub else "tuft"))
	_mi(n, shrub_mesh(rng.randi() % 3) if shrub else tuft_mesh(rng.randi() % 3))
	var s := rng.randf_range(0.9, 1.35)
	n.scale = Vector3(s, s * rng.randf_range(0.9, 1.2), s)
	return { kind = "swing", sub = "shrub" if shrub else "tuft", node = n, home = pos, reach = 1.5 if shrub else 1.1, brush = 0.9 if shrub else 0.8,
		w0 = 8.0, damp = 3.0, maxa = 0.55, D = Vector2.ZERO, W = Vector2.ZERO, fx = "leaf", cd = 0.0, awake = false, gain = 1.4,
		pivot_y = 0.0, base_scale = n.scale }

static func _puddle(parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator, sub: String) -> Dictionary:
	var oil := sub == "oil" or (sub == "" and rng.randf() < 0.3)
	var n := _root(parent, pos + Vector3(0, 0.014, 0), yaw, "React_puddle")
	var r := rng.randf_range(0.8, 1.3)
	var c := _cyl(1.0, 1.0, 0.012, 16)
	var mi := _mi(n, c); mi.material_override = mat("oil" if oil else "puddle")
	mi.scale = Vector3(r, 1, r * rng.randf_range(0.65, 1.0))
	return { kind = "puddle", sub = "oil" if oil else "water", node = n, home = pos, reach = r + 0.4, rad = r, cd = 0.0 }

static func _lamp(parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> Dictionary:
	var root := _root(parent, pos, yaw, "React_lamp")
	_mi(root, merged("lamp_post", [[_cyl(0.05, 0.07, 2.5, 8), _xf(Vector3(0, 1.25, 0)), "iron"], [_box(0.9, 0.06, 0.06), _xf(Vector3(0.45, 2.47, 0)), "iron"], [_cyl(0.12, 0.12, 0.05, 8), _xf(Vector3(0, 0.03, 0)), "iron"]]), Vector3.ZERO, true)
	var piv := Node3D.new(); piv.name = "Swing"; piv.position = Vector3(0.85, 2.44, 0)
	root.add_child(piv)
	_mi(piv, merged("lamp_hang", [[_cyl(0.012, 0.012, 0.4, 5), _xf(Vector3(0, -0.2, 0)), "iron"], [_box(0.24, 0.3, 0.24), _xf(Vector3(0, -0.52, 0)), "iron"], [_box(0.17, 0.22, 0.17), _xf(Vector3(0, -0.52, 0)), "lamp_glow"], [_cyl(0.0, 0.17, 0.12, 4), _xf(Vector3(0, -0.33, 0)), "iron"]]))
	return _swing_item("lamp", piv, 1.0, 3.4, 1.1, 0.9, "creak", 2.6, 2.7)

static func _bell(parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> Dictionary:
	var root := _root(parent, pos, yaw, "React_bell")
	_mi(root, merged("bell_post", [[_cyl(0.06, 0.08, 2.2, 8), _xf(Vector3(0, 1.1, 0)), "iron"], [_box(0.8, 0.07, 0.07), _xf(Vector3(0.38, 2.18, 0)), "iron"], [_cyl(0.13, 0.13, 0.05, 8), _xf(Vector3(0, 0.03, 0)), "iron"]]), Vector3.ZERO, true)
	var piv := Node3D.new(); piv.name = "Swing"; piv.position = Vector3(0.72, 2.15, 0)
	root.add_child(piv)
	_mi(piv, merged("bell_hang", [[_cyl(0.02, 0.02, 0.2, 5), _xf(Vector3(0, -0.1, 0)), "iron"], [_cyl(0.07, 0.22, 0.3, 12), _xf(Vector3(0, -0.35, 0)), "brass"], [_sph(0.05, 0.1, 6, 3), _xf(Vector3(0, -0.52, 0)), "iron"]]), Vector3.ZERO, true)
	return _swing_item("bell", piv, 1.0, 6.5, 1.3, 0.9, "bell", 2.6, 2.7)

static func _banner(parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> Dictionary:
	var root := _root(parent, pos, yaw, "React_banner")
	var cl := ["cloth_r", "cloth_t", "cloth_y"][rng.randi() % 3] as String
	_mi(root, merged("banner_poles", [[_cyl(0.045, 0.06, 2.3, 8), _xf(Vector3(-1.0, 1.15, 0)), "iron"], [_cyl(0.045, 0.06, 2.3, 8), _xf(Vector3(1.0, 1.15, 0)), "iron"], [_cyl(0.015, 0.015, 2.0, 5), _xf(Vector3(0, 2.2, 0), Vector3(0, 0, PI / 2)), "iron"]]), Vector3.ZERO, true)
	var piv := Node3D.new(); piv.name = "Swing"; piv.position = Vector3(0, 2.2, 0)
	root.add_child(piv)
	_mi(piv, merged("banner_" + cl, [[_box(1.5, 0.95, 0.025), _xf(Vector3(0, -0.5, 0)), cl]]), Vector3.ZERO, false)
	return _swing_item("banner", piv, 1.3, 3.0, 1.6, 1.1, "flap", 2.6, 2.7)

static func _drum(parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator, sub: String) -> Dictionary:
	var sheet := sub == "sheet"
	var root := _root(parent, pos, yaw, "React_" + ("sheet" if sheet else "drum"))
	var piv := Node3D.new(); piv.name = "Swing"
	root.add_child(piv)
	if sheet:
		# a leaning steel sheet on a stand: rings and wobbles when shot
		_mi(root, merged("sheet_stand", [[_box(0.08, 0.5, 0.5), _xf(Vector3(0, 0.25, 0)), "iron"]]), Vector3.ZERO, false)
		piv.position = Vector3(0, 0.5, 0)
		_mi(piv, merged("sheet_plate", [[_box(1.2, 1.1, 0.04), _xf(Vector3(0, 0.55, 0)), "sheet"], [_box(1.24, 0.06, 0.06), _xf(Vector3(0, 0.0, 0)), "scrap_b"]]), Vector3.ZERO, true)
	else:
		var mk := ["drum_r", "drum_b"][rng.randi() % 2] as String
		_mi(piv, merged("drum_" + mk, [[_cyl(0.3, 0.3, 0.9, 12), _xf(Vector3(0, 0.45, 0)), mk], [_cyl(0.315, 0.315, 0.06, 12), _xf(Vector3(0, 0.62, 0)), "scrap_b"], [_cyl(0.315, 0.315, 0.06, 12), _xf(Vector3(0, 0.2, 0)), "scrap_b"]]), Vector3.ZERO, true)
	return _swing_item("sheet" if sheet else "drum", piv, 1.4, 14.0, 5.0, 0.18, "ping", 1.7, 1.8)

static func _vend(parent: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> Dictionary:
	var root := _root(parent, pos, yaw, "React_vending")
	var mk := ["vend_a", "vend_b"][rng.randi() % 2] as String
	var piv := Node3D.new(); piv.name = "Swing"
	root.add_child(piv)
	_mi(piv, merged("vend_" + mk, [[_box(0.95, 1.85, 0.62), _xf(Vector3(0, 0.95, 0)), mk], [_box(0.72, 1.05, 0.03), _xf(Vector3(-0.05, 1.18, 0.32)), "vend_glass"], [_box(0.5, 0.2, 0.04), _xf(Vector3(0, 0.3, 0.31)), "iron"], [_box(0.14, 0.4, 0.03), _xf(Vector3(0.34, 1.2, 0.32)), "iron"]] + _vend_face()), Vector3.ZERO, true)
	var it := _swing_item("vend", piv, 1.6, 12.0, 4.0, 0.06, "vend", 2.6, 2.8)
	# the can it drops: sits hidden inside the machine until it is thumped
	var km := knock_mesh("can_blue")
	var can := Node3D.new(); can.name = "VendCan"
	parent.add_child(can)
	_mi(can, km[0])
	can.global_position = root.global_position + root.global_basis * Vector3(0, 0.34, 0.1)
	can.visible = false
	it.can = { kind = "knock", sub = "can_vend", node = can, home = can.global_position, home_q = can.quaternion, half = km[1], rad = km[2], upright = true,
		reach = 0.0, cd = 0.0, state = 0, v = Vector3.ZERO, spin = Vector3.ZERO, t = 0.0, floor_y = pos.y, light = true, hide_home = true }
	it.front = root.global_basis * Vector3(0, 0, 1)
	it.vend_cd = 0.0
	return it

## vis268 (N): the machine's front panel: a yellow stripe, a coin slot, a card reader, buttons (same footprint, front is +Z)
static func _vend_face() -> Array:
	if OS.get_cmdline_user_args().has("--no-vis268") or OS.get_cmdline_user_args().has("--no-vis268-vend"): return []
	var P: Array = []
	P.append([_box(0.97, 0.1, 0.64), _xf(Vector3(0, 1.8, 0)), "vend_stripe"])            # stripe wrapping the top
	P.append([_box(0.97, 0.06, 0.64), _xf(Vector3(0, 0.55, 0)), "vend_stripe"])           # and one above the tray
	P.append([_box(0.12, 0.09, 0.02), _xf(Vector3(0.34, 1.03, 0.345)), "brass"])          # coin plate
	P.append([_box(0.07, 0.014, 0.02), _xf(Vector3(0.34, 1.03, 0.355)), "base_dark"])     # coin slot
	P.append([_box(0.1, 0.07, 0.02), _xf(Vector3(0.34, 0.9, 0.345)), "base_dark"])        # card reader
	P.append([_box(0.07, 0.012, 0.02), _xf(Vector3(0.34, 0.9, 0.357)), "vend_btn_g"])
	for r in 3:
		P.append([_box(0.06, 0.05, 0.03), _xf(Vector3(0.34, 1.42 - r * 0.1, 0.345)), ["vend_btn_r", "vend_btn_w", "vend_btn_g"][r]])
	for c in 5:
		P.append([_box(0.09, 0.05, 0.03), _xf(Vector3(-0.38 + c * 0.14, 0.62, 0.325)), ["vend_btn_r", "vend_btn_w"][c % 2]])
	return P

static func _swing_item(sub: String, piv: Node3D, reach: float, w0: float, damp: float, maxa: float, fx: String, gain: float, _x: float) -> Dictionary:
	return { kind = "swing", sub = sub, node = piv, home = piv.global_position, reach = reach, brush = 0.0, w0 = w0, damp = damp, maxa = maxa,
		D = Vector2.ZERO, W = Vector2.ZERO, fx = fx, cd = 0.0, awake = false, gain = gain * 0.55, pivot_y = 0.0, base_scale = Vector3.ONE }
