extends RefCounted
## o632 (`--no-o632` leaves it out; PC only): groups that stopped drawing as a whole while some of their pieces were close by. A draw
## distance is measured to the middle of a group's box, and zzz_perf picks it by the size the group has while the level is built.
##   flying cars   the 103 cars of the panic traffic were still in one heap then, so they got a small prop's 88 m. The middle of
##   and trails    their loops is seldom that near, and a crashed car waits 2 km down, which pulls the middle away altogether:
##                 the traffic was heard but not drawn. The ships' trails (box round the origin) ended 144 m from the origin. Neither
##                 has a draw distance now. Beyond FAR a car is o632_car.res (600 faces instead of 7,114).
##   edge strips   the 27 hazard strips on open edges (bounds395) were one group with its middle in the plaza: gone in the far
##                 areas, right at the edge they mark. Now one group for each stretch of the level.
const Device := preload("res://scripts/device.gd")
static var OFF := OS.get_cmdline_user_args().has("--no-o632")
const FREE := &"o632_free"       # zzz_perf gives a piece with this mark no draw distance
const CELL := 60.0               # m
const FAR := 90.0                # m: a car is 40 pixels long there at 1080p

static func on() -> bool: return not OFF and not Device.phone()

static func endless(g: GeometryInstance3D) -> void: if on(): g.set_meta(FREE, true)

## the group a strip at `at` belongs to
static func stretch(key: String, at: Vector3) -> String:
	return "%s_%d_%d" % [key, floori(at.x / CELL), floori(at.z / CELL)] if on() else key

# ------------------------------------------------------------------ the cars, near and far
class Cars:
	var near: MultiMesh; var far: MultiMesh

	## `car` as traffic.gd made it: it keeps the near cars, a second node beside it takes the others
	func _init(host: Node3D, car: MultiMeshInstance3D) -> void:
		near = car.multimesh
		if near.mesh is PrimitiveMesh: return      # (no model: traffic.gd's stand-in)
		far = MultiMesh.new(); far.transform_format = MultiMesh.TRANSFORM_3D; far.use_custom_data = true
		far.mesh = load("res://scripts/level/o632/o632_car.res"); far.instance_count = near.instance_count; far.visible_instance_count = 0; near.visible_instance_count = 0
		var g := MultiMeshInstance3D.new(); g.name = "CarsFar"; g.multimesh = far; g.material_override = car.material_override
		g.cast_shadow = car.cast_shadow; g.physics_interpolation_mode = car.physics_interpolation_mode; g.set_meta(FREE, true)
		host.add_child(g)

	## every frame, from traffic.gd's one buffer (16 numbers a car). Crashed ones (2 km down) are left out.
	func put(buf: PackedFloat32Array, from: Vector3) -> void:
		var a := PackedFloat32Array(); var b := PackedFloat32Array()
		for o in range(0, buf.size(), 16):
			var y := buf[o + 7]
			if y < -1000.0: continue
			if from.distance_squared_to(Vector3(buf[o + 3], y, buf[o + 11])) < FAR * FAR: a.append_array(buf.slice(o, o + 16))
			else: b.append_array(buf.slice(o, o + 16))
		_fill(near, a, buf.size()); _fill(far, b, buf.size())

	func _fill(mm: MultiMesh, rows: PackedFloat32Array, all: int) -> void:
		mm.visible_instance_count = rows.size() / 16
		if rows.is_empty(): return
		rows.resize(all); mm.buffer = rows
