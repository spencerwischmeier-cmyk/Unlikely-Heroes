extends RefCounted
## env422 kit: the few pieces rounds 1-4 do not have. Same rules as env361_kit.gd: added to a Kit.CBatch in world space
## (plain colours merge into one draw per mesh), no colliders, no lights, no instance uniforms.
##  - hanging goods for the market stalls: strings of dried chillies, garlic plaits, herb bundles, little baskets; each
##    hangs from a point `top` straight down on a thin cord, so it only ever sits under a canopy, never on a floor.
##  - a dock standpipe (the burst one that sprays) and a windsock (its own small node, swung by env422_air.gd).
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K := preload("res://scripts/level/yard/look52_kit.gd")

static func _cord(B, a: Vector3, b: Vector3, w := 0.014) -> void:
	var d := b - a; var L := d.length()
	if L < 0.01: return
	var y := d / L
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	B.add("cord", K.ubox(), Kit.paint("cord422", Color(0.36, 0.28, 0.2), 0.9), Transform3D(Basis(x * w, y * L, z * w), (a + b) * 0.5))

## a string of dried chillies: a cord with deep-red pods in pairs down its length
static func chillies(B, top: Vector3, ln: float, rng: RandomNumberGenerator) -> void:
	_cord(B, top, top - Vector3(0, ln, 0))
	var reds := [Color(0.72, 0.12, 0.08), Color(0.6, 0.1, 0.07), Color(0.8, 0.22, 0.1)]
	var n := int(ln / 0.07)
	for i in n:
		var y := 0.06 + i * 0.07
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * 0.045
		var b := Basis(Vector3(-sin(a), 0, cos(a)), 0.5 + rng.randf() * 0.3)
		var col: Color = reds[rng.randi() % 3]
		B.add("pod", Kit.ulow(), Kit.paint("pod422_%d" % reds.find(col), col, 0.55), Transform3D(b.scaled(Vector3(0.05, 0.13, 0.05)), top - Vector3(0, y, 0) + off))

## a garlic plait: a short braid of white bulbs, smaller towards the bottom
static func garlic(B, top: Vector3, ln: float, rng: RandomNumberGenerator) -> void:
	_cord(B, top, top - Vector3(0, ln * 0.4, 0), 0.02)
	var n := int(ln / 0.085)
	for i in n:
		var t := float(i) / maxf(n - 1, 1)
		var s := lerpf(0.11, 0.07, t)
		var off := Vector3((i % 2) * 0.07 - 0.035, 0, rng.randf_range(-0.02, 0.02))
		B.add("bulb", Kit.ulow(), Kit.paint("garlic422", Color(0.94, 0.9, 0.82), 0.8), Transform3D(Basis().scaled(Vector3(s, s * 0.9, s)), top - Vector3(0, 0.08 + i * 0.085, 0) + off))

## a bundle of drying herbs hung upside down: a tied stem end and a green spray
static func herbs(B, top: Vector3, rng: RandomNumberGenerator) -> void:
	_cord(B, top, top - Vector3(0, 0.18, 0))
	var greens := [Color(0.36, 0.5, 0.22), Color(0.45, 0.55, 0.28), Color(0.55, 0.5, 0.3)]
	var col: Color = greens[rng.randi() % 3]
	B.add("herb_tie", Kit.ucyl(), Kit.paint("herbtie422", Color(0.5, 0.36, 0.22), 0.9), Transform3D(Basis().scaled(Vector3(0.06, 0.08, 0.06)), top - Vector3(0, 0.2, 0)))
	B.add("herb", Kit.ulow(), Kit.paint("herb422_%d" % greens.find(col), col, 0.85), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.2, 0.36, 0.2)), top - Vector3(0, 0.4, 0)))

## a small woven basket hung by its handle
static func basket(B, top: Vector3, rng: RandomNumberGenerator) -> void:
	_cord(B, top, top - Vector3(0, 0.2, 0))
	var s := rng.randf_range(0.26, 0.34)
	B.add("basket", Kit.ucyl(), Kit.paint("basket422", Color(0.7, 0.52, 0.3), 0.9), Transform3D(Basis().scaled(Vector3(s, s * 0.55, s)), top - Vector3(0, 0.2 + s * 0.28, 0)))
	B.add("basket_rim", Kit.ucyl(), Kit.paint("basketrim422", Color(0.5, 0.36, 0.2), 0.9), Transform3D(Basis().scaled(Vector3(s * 1.06, 0.03, s * 1.06)), top - Vector3(0, 0.2, 0)))

## one hanging piece chosen by `kind` (0 chillies, 1 garlic, 2 herbs, 3 basket)
static func goods(B, top: Vector3, kind: int, rng: RandomNumberGenerator) -> void:
	match kind:
		0: chillies(B, top, rng.randf_range(0.5, 0.75), rng)
		1: garlic(B, top, rng.randf_range(0.45, 0.6), rng)
		2: herbs(B, top, rng)
		_: basket(B, top, rng)

## a dock standpipe: a short painted riser with a valve wheel and a split collar (the spray comes from the collar)
static func standpipe(B, p: Vector3, yaw: float) -> Vector3:
	var red := Kit.paint("standpipe422", Color(0.74, 0.2, 0.16), 0.5, 0.3)
	var dark := Kit.paint("standpipe422d", Color(0.24, 0.26, 0.28), 0.5, 0.4)
	var bs := Basis(Vector3.UP, yaw)
	B.add("sp_riser", Kit.ucyl(), red, Transform3D(bs.scaled(Vector3(0.18, 0.8, 0.18)), p + Vector3(0, 0.4, 0)))
	B.add("sp_base", Kit.ucyl(), dark, Transform3D(bs.scaled(Vector3(0.3, 0.08, 0.3)), p + Vector3(0, 0.04, 0)))
	B.add("sp_collar", Kit.ucyl(), dark, Transform3D(bs.scaled(Vector3(0.24, 0.1, 0.24)), p + Vector3(0, 0.62, 0)))
	B.add("sp_cap", Kit.ucyl(), red, Transform3D(bs.scaled(Vector3(0.22, 0.06, 0.22)), p + Vector3(0, 0.83, 0)))
	var side := bs * Vector3(1, 0, 0)
	B.add("sp_wheel", Kit.ucyl(), dark, Transform3D(Basis(bs * Vector3(0, 0, 1), side, Vector3.UP).orthonormalized().scaled(Vector3(0.22, 0.03, 0.22)), p + Vector3(0, 0.72, 0) + side * 0.14))
	return p + Vector3(0, 0.62, 0)

## a windsock on a short mast: the mast is batched; the sock is a small node of its own (a tapered striped tube) that
## env422_air.gd swings round to the shared wind while Vesk is near. Returns the sock's pivot node.
static var _sock_mesh: CylinderMesh
static var _sock_mat: StandardMaterial3D
static func windsock(B, host: Node3D, p: Vector3, h := 3.2) -> Node3D:
	B.add("ws_mast", Kit.ucyl(), Kit.paint("wsmast422", Color(0.85, 0.86, 0.84), 0.5, 0.4), Transform3D(Basis().scaled(Vector3(0.11, h, 0.11)), p + Vector3(0, h * 0.5, 0)))
	B.add("ws_ring", Kit.ucyl(), Kit.paint("wsring422", Color(0.25, 0.27, 0.3), 0.5, 0.4), Transform3D(Basis().scaled(Vector3(0.5, 0.06, 0.5)), p + Vector3(0, h - 0.15, 0)))
	if _sock_mesh == null:
		_sock_mesh = CylinderMesh.new(); _sock_mesh.top_radius = 0.26; _sock_mesh.bottom_radius = 0.11; _sock_mesh.height = 1.9
		_sock_mesh.radial_segments = 10; _sock_mesh.rings = 4; _sock_mesh.cap_top = false; _sock_mesh.cap_bottom = false
		var img := Image.create(4, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			var c := Color(0.95, 0.42, 0.12) if (y / 4) % 2 == 0 else Color(0.96, 0.94, 0.9)
			for x in 4: img.set_pixel(x, y, c)
		_sock_mat = StandardMaterial3D.new(); _sock_mat.albedo_texture = ImageTexture.create_from_image(img)
		_sock_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_sock_mat.roughness = 0.9; _sock_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pivot := Node3D.new(); pivot.name = "E422_sock"; host.add_child(pivot, preload("res://scripts/level/f968/f968.gd").ON)     # f968: a readable name (E451_flag2 ...), or the wind finds only the first one of an area
	pivot.global_position = p + Vector3(0, h - 0.15, 0)
	var mi := MeshInstance3D.new(); mi.mesh = _sock_mesh; mi.material_override = _sock_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Kit.Img.wanted("shadows") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	# the tube lies along the pivot's +x (wide end at the mast), drooping a little
	mi.transform = Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(0.98, 0, 0))
	pivot.add_child(mi)
	return pivot
