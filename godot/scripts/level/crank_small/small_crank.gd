extends RefCounted
## crank_small: the hand crank for the small fun machines (Lucky Clank in the junkyard, the busker's Tootle Cart in the
## plaza), in the crank179 style: a dark bolted hub plate, a brass drive gear on a chrome axle, a brass arm with a
## counterweight, a red rubber grip and a chrome end cap. Every mesh and material is crank179's shared one
## (scripts/level/crank179/crank_prop.gd), so this adds no new resources; the size comes from the holder's scale.
## build() returns the spin pivot: turn it with `pivot.rotate_z(a)` (its axle is the holder's +Z, out of the panel).
## `--no-crank-small` keeps the old disc / stick cranks.
const CP := preload("res://scripts/level/crank179/crank_prop.gd")
const FLAG := "--no-crank-small"

static func enabled() -> bool:
	return not OS.get_cmdline_user_args().has(FLAG)

static func _mi(parent: Node3D, mesh: Mesh, k: String, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = CP.mat(k); m.position = pos; m.rotation = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m); return m

## `at` is the point on the panel face, `face_rot` turns +Z to point out of that face, `size` 1.0 = the story crank's
## handle. `arm_angle` is the resting angle of the arm (0 = straight up).
static func build(parent: Node3D, at: Vector3, face_rot: Vector3, size: float, arm_angle := 2.3) -> Node3D:
	var Z := PI / 2
	var holder := Node3D.new(); holder.name = "SmallCrank"; holder.position = at; holder.rotation = face_rot
	holder.scale = Vector3.ONE * size; parent.add_child(holder)
	# hub plate with four chrome bolts, a chrome rim (static)
	_mi(holder, CP._cyl(0.15, 0.03, 18), "housing_dark", Vector3(0, 0, 0.015), Vector3(Z, 0, 0))
	_mi(holder, CP._cyl(0.165, 0.02, 18), "chrome", Vector3(0, 0, 0.005), Vector3(Z, 0, 0))
	for i in 4:
		var a := i * Z + PI / 4
		_mi(holder, CP._cyl(0.025, 0.03, 6), "chrome", Vector3(cos(a), sin(a), 0) * 0.115 + Vector3(0, 0, 0.035), Vector3(Z, 0, 0))
	_mi(holder, CP._cyl(0.03, 0.2, 8), "chrome", Vector3(0, 0, 0.13), Vector3(Z, 0, 0))     # axle
	var pivot := Node3D.new(); pivot.position = Vector3(0, 0, 0.23); pivot.rotation.z = arm_angle; holder.add_child(pivot)
	# drive gear on the axle (turns with the handle), then the handle itself
	_mi(pivot, CP.gear_mesh(10, 0.085, 0.115, 0.04), "brass", Vector3(0, 0, -0.17))
	_mi(pivot, CP._cyl(0.045, 0.05, 10), "gear_dark", Vector3(0, 0, -0.17), Vector3(Z, 0, 0))
	_mi(pivot, CP._cyl(0.065, 0.05, 10), "chrome", Vector3.ZERO, Vector3(Z, 0, 0))
	_mi(pivot, CP._box("steel", Vector3(0.075, 0.38, 0.035)), "brass", Vector3(0, 0.15, 0))
	_mi(pivot, CP._box("steel", Vector3(0.1, 0.1, 0.035)), "gear_dark", Vector3(0, -0.1, 0))
	_mi(pivot, CP._cyl(0.04, 0.2, 10), "grip", Vector3(0, 0.3, 0.1), Vector3(Z, 0, 0))
	_mi(pivot, CP._ball(0.05), "chrome", Vector3(0, 0.3, 0.21))
	return pivot
