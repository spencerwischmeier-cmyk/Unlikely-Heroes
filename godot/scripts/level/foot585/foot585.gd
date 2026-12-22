extends RefCounted
## foot585: the foot the Signal Mast's relay dish stands on (level_skyharbor.gd, the one cylinder under the dish). PC only;
## `--no-foot585` = off. sky171 turns dark tapered cylinders into island rock and took this one for a cone, so the city's
## biggest dish stood on a smooth clay lump. This is the steel foot it was meant to be: a bolted base plate, eight ribs, a
## service hatch and the ring the dish turns on. Same place, height and width, no collider (it had none).
## The old cylinder stays in the tree, hidden: vis190 rolls its dice over every rock cone in turn, and one fewer would hide
## different cones all over the level.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-foot585") and preload("res://scripts/device.gd").tier() == "pc"

static func _t(at: Vector3, rot := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(rot), at)

## `mi` is the cylinder: 1.2 m tall, 0.55 m wide at the top, 0.9 at the bottom, its middle at the node
static func foot(L: Node3D, mi: MeshInstance3D, dark: Material, pale: Material, brass: Material) -> void:
	if not ON: return
	mi.visible = false
	var k = P532.Kit532.new()
	# base plate, a skirt that narrows to the drum, and the drum's rolled top edge
	k.turn("a", [[0.0, -0.6], [0.9, -0.6], [0.9, -0.545], [0.88, -0.53], [0.62, -0.53], [0.58, -0.5], [0.5, -0.36], [0.47, -0.28],
		[0.46, 0.22], [0.49, 0.25], [0.53, 0.26], [0.53, 0.33], [0.0, 0.33]], Transform3D.IDENTITY, 40)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0; var d := Vector3(cos(a), 0, sin(a)); var side := Vector3(-d.z, 0, d.x) * 0.022
		# a gusset from the plate's edge up to the collar, thick enough to catch light on its edge
		_rib(k, d, side)
		var b := TAU * i / 8.0
		_bolt(k, Vector3(cos(b) * 0.76, -0.53, sin(b) * 0.76), 0.042)
	# the ring the dish turns on: a pale race between two dark lips, with its own ring of bolts
	k.turn("p", [[0.0, 0.33], [0.56, 0.33], [0.575, 0.345], [0.575, 0.425], [0.56, 0.44], [0.0, 0.44]], Transform3D.IDENTITY, 40)
	k.turn("a", [[0.0, 0.44], [0.5, 0.44], [0.51, 0.45], [0.51, 0.5], [0.42, 0.53], [0.36, 0.6], [0.0, 0.6]], Transform3D.IDENTITY, 40)
	for i in 16:
		var a := TAU * i / 16.0
		_bolt(k, Vector3(cos(a) * 0.54, 0.44, sin(a) * 0.54), 0.018)
	# hatch with two hinges and a turn handle, between two ribs on the side Vesk walks up to
	var h := _t(Vector3(0, -0.06, 0.465))
	k.box("a", h * Vector3.ZERO, Vector3(0.24, 0.34, 0.03), 0.012, 1)
	for y in [-0.1, 0.1]: k.box("b", h * Vector3(-0.115, y, 0.015), Vector3(0.05, 0.035, 0.02), 0.006, 1)
	k.box("b", h * Vector3(0.075, 0.0, 0.03), Vector3(0.02, 0.09, 0.02), 0.007, 1)
	var ms: Dictionary = k.meshes(); var root := Node3D.new(); root.name = "Foot585"; L.add_child(root); root.position = mi.position
	for e in [["a", dark], ["p", pale], ["b", brass]]:
		var n := MeshInstance3D.new(); n.mesh = ms[e[0]]; n.material_override = e[1]; root.add_child(n)

## one gusset, from under the collar out to the plate's edge: two faces and the edge between them
static func _rib(k, d: Vector3, side: Vector3) -> void:
	var rows := [Vector2(0.8, -0.535), Vector2(0.82, -0.52), Vector2(0.82, -0.47), Vector2(0.69, -0.2), Vector2(0.6, 0.02), Vector2(0.53, 0.262)]
	var up := Vector3.UP
	for s: float in [-1.0, 1.0]:
		var vs := PackedVector3Array(); var ns := PackedVector3Array()
		for q: Vector2 in rows:
			for r: float in [0.44, q.x]: vs.append(d * r + up * q.y + side * s); ns.append(side.normalized() * s)
		k._grid("a", vs, ns, 2)
	var vs := PackedVector3Array(); var ns := PackedVector3Array()
	for i in rows.size():
		var along: Vector2 = (rows[mini(i + 1, rows.size() - 1)] - rows[maxi(i - 1, 0)]).normalized()
		var n := d * along.y - up * along.x
		for s: float in [-1.0, 1.0]: vs.append(d * rows[i].x + up * rows[i].y + side * s); ns.append(n)
	k._grid("a", vs, ns, 2)

static func _bolt(k, at: Vector3, s: float) -> void:
	k.turn("b", [[s, 0.0], [s, s * 0.7], [s * 0.8, s * 0.9], [0.0, s * 0.9]], _t(at), 6)
