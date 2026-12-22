extends RefCounted
## strut560 (`--no-strut560` = off; PC only): the dark struts of the plaza's clock tower hold something (areas/plaza.gd _clock_tower).
## The four under the gallery leaned the wrong way, so their feet hung in the air 1 m from the tower; the arm of the lower ledge
## ran past its ledge more than 1 m to the side. Each now runs from the tower to what it carries, with a plate at both ends.
## Same pieces and material (the plaza still merges them), no colliders, before or after.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-strut560")

static func _pc() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

## a gallery strut: from under the gallery's corner to the tower's corner
static func knee(mi: MeshInstance3D, tower: Vector3, gallery: float) -> void:
	if not _pc(): return
	var s := Vector3(signf(mi.position.x - tower.x), 0, signf(mi.position.z - tower.z))
	_span(mi, tower + s * 2.24 + Vector3(0, gallery - 2.9, 0), tower + s * 3.45 + Vector3(0, gallery - 0.6, 0), 0.25, Vector3(0.24, 0.62, 0.24), Vector3(0.62, 0.1, 0.62))

## the lower ledge's arm (the upper one meets its ledge already)
static func arm(mi: MeshInstance3D, top: Vector3, tower: Vector3) -> void:
	if not _pc() or top.z < tower.z + 3.0: return
	_span(mi, tower + Vector3(-2.24, top.y - 1.75, 2.24), top + Vector3(0.45, -0.7, -0.45), 0.26, Vector3(0.24, 0.62, 0.24), Vector3(0.7, 0.1, 0.7))

## a beam from the wall `a` to the underside `b`, a plate standing on the wall and one lying under the deck
static func _span(mi: MeshInstance3D, a: Vector3, b: Vector3, w: float, wall: Vector3, deck: Vector3) -> void:
	var d := (b - a).normalized(); var x := d.cross(Vector3.UP).normalized()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(size: Vector3, xf: Transform3D) -> void:
		var bm := BoxMesh.new(); bm.size = size
		st.append_from(bm, 0, xf)
	var along := Basis(x, d, x.cross(d))
	var len := a.distance_to(b)
	put.call(Vector3(w * 0.55, len, w * 0.7), Transform3D(along, (b - a) * 0.5))                      # the web and its two flanges
	for s: float in [-1.0, 1.0]: put.call(Vector3(w, len, w * 0.2), Transform3D(along, (b - a) * 0.5 + along.z * s * w * 0.42))
	put.call(wall, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	put.call(deck, Transform3D(Basis.IDENTITY, b - a))
	mi.transform = Transform3D(Basis.IDENTITY, a)
	mi.mesh = _with(st.commit(), mi.mesh)

static func _with(m: ArrayMesh, old: Mesh) -> ArrayMesh:
	if old.surface_get_material(0): m.surface_set_material(0, old.surface_get_material(0))
	return m
