extends RefCounted
## g908 (`--no-g908` = as before; PC only): thrown pieces land on the floor instead of in it (chars/scrap_burst.gd).
## Every bolt, plate and sprocket off a broken bot, and its head, the Crane Bot's cab and magnet, was put down with its middle
## 4 cm over the floor whatever its size or the way it lay: a third to a half of each piece was in the floor, a Roller's
## head half a metre. They also stopped dead at whatever angle they had, on edge or on a corner, and a head turned about the
## bot's feet, not about itself. Now a piece rests on its lowest point, turns about its own middle, and once it stops
## bouncing tips over onto its nearest flat side.
## The Crane Bot's pieces last until they have landed.
## Knocked cans, buckets, bottles and crates (react44) tumbled and then swung upright by themselves, every time. They now stay
## on the side they were nearest to. Cones still stand up, and everything goes home upright as before.
## Looks only. Same pieces, throws, bounces and dice.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g908") and preload("res://scripts/device.gd").tier() == "pc"
const TIP := 9.0         # rad/s
const FLAT := 1.35       # a side counts as one to lie on while the piece is at most this much thicker that way than its thinnest

## the Crane Bot's pieces are thrown higher and were gone while still in the air: they get the time to come down
static func longer(scale: float) -> float: return 1.7 if ON and scale > 2.0 else 1.0

## the piece's middle and half size, in its own space (measured once, kept in its entry)
static func _shape(p: Dictionary, n: Node3D) -> void:
	var box := AABB(); var any := false
	var inv := n.global_transform.affine_inverse()
	var ms := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: ms.append(n)
	for m: MeshInstance3D in ms:
		if m.mesh == null or not m.visible: continue     # (not is_visible_in_tree: o802 keeps a burst hidden for its first frame)
		var b := (inv * m.global_transform) * m.get_aabb() if m != n else m.get_aabb()
		box = box.merge(b) if any else b; any = true
	p.g908c = box.get_center(); p.g908h = box.size * 0.5

## where the piece's middle is
static func mid(p: Dictionary, n: Node3D) -> Vector3:
	if not p.has("g908h"): _shape(p, n)
	return n.global_transform * (p.g908c as Vector3)

## how far its middle is above its lowest point, as it lies now
static func low(p: Dictionary, n: Node3D) -> float:
	var h: Vector3 = p.g908h; var b := n.global_basis
	return absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z

## its lowest point's height (for debris236's checks; its origin 4 cm lower when this is off, as they expect)
static func base(p: Dictionary, n: Node3D) -> float:
	return mid(p, n).y - low(p, n) if ON else n.global_position.y - 0.04

## puts its middle at `at`, turned by the spin `sp` for `dt`; lying still (`rest`) it tips onto its nearest flat side instead
static func place(p: Dictionary, n: Node3D, at: Vector3, sp: Vector3, dt: float, rest: bool) -> void:
	if rest: _tip(p, n, dt)
	else: n.rotate_x(sp.x * dt); n.rotate_y(sp.y * dt); n.rotate_z(sp.z * dt)
	n.global_position = at - n.global_basis * (p.g908c as Vector3)

static func _tip(p: Dictionary, n: Node3D, dt: float) -> void:
	var b := n.global_basis
	var h: Vector3 = (p.g908h as Vector3) * b.get_scale()
	var thin := minf(h.x, minf(h.y, h.z)) * FLAT
	var o := b.orthonormalized()
	var side := Vector3.ZERO
	for i in 3:
		if preload("res://scripts/level/g931/g931.gd").roof_down(n, i, o.y): continue     # g931: the Crane Bot's cab, not on its roof
		if h[i] <= thin and (side == Vector3.ZERO or absf(o[i].y) > absf(side.y)): side = o[i]
	if side.y < 0.0: side = -side
	var a := side.angle_to(Vector3.UP)
	if a < 0.01: return
	n.global_basis = Basis(side.cross(Vector3.UP).normalized(), minf(a, TIP * dt)) * b

## react44: the height of the prop's node over the floor, for its lowest point to touch
static func foot(it: Dictionary, n: Node3D) -> float:
	if not it.has("g908h"): _shape(it, n)
	return low(it, n) - (n.global_basis * (it.g908c as Vector3)).y

static func tips(it: Dictionary) -> bool: return ON and it.sub != "cone"

## react44: the turn that lays the prop on the side it is nearest to (flat things flat, things made to stand may stand)
static func side(it: Dictionary, n: Node3D) -> Quaternion:
	if not it.has("g908h"): _shape(it, n)
	var h: Vector3 = it.g908h; var thin := minf(h.x, minf(h.y, h.z)) * FLAT
	var b := n.global_basis.orthonormalized()
	var up := Vector3.ZERO
	for i in 3:
		if (h[i] <= thin or (i == 1 and it.upright)) and (up == Vector3.ZERO or absf(b[i].y) > absf(up.y)): up = b[i]
	if up.y < 0.0: up = -up
	if up.angle_to(Vector3.UP) < 0.001: return b.get_rotation_quaternion()
	return (Basis(Quaternion(up, Vector3.UP)) * b).get_rotation_quaternion()
