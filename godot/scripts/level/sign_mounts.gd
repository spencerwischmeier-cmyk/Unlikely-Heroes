extends Node
## Fixes the boards zz_signs.gd built for floating lettering to the world, once physics knows the level:
## standoff brackets to a wall just behind the board, else two hanging rods to whatever is overhead, else two
## posts down to the floor. Boards with nothing near stay as they were. Runs once, then frees itself.
## (Part of the sign dressing; `--no-sign-mounts` skips it.)

const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
const Dress := preload("res://scripts/level/sign_dress.gd")

var frames := 0
var made := {"wall": 0, "hang": 0, "post": 0, "none": 0}

func _physics_process(_dt: float) -> void:
	frames += 1
	if frames < 2: return
	set_physics_process(false)
	var space := get_viewport().world_3d.direct_space_state
	for m in Dress.mounts:
		var l: Label3D = F1167.here(m[0])
		if not is_instance_valid(l): continue
		_mount(space, l, m[1], m[2], m[3])
	if OS.get_cmdline_user_args().has("--sign-log"): print("[signs] mounts ", made)
	Dress.mounts = []
	queue_free()

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3):
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collide_with_areas = false
	var r := space.intersect_ray(q)
	return r.get("position", null)

func _mount(space: PhysicsDirectSpaceState3D, l: Label3D, root: Node3D, face: Rect2, z: float) -> void:
	var g := l.global_transform.orthonormalized()
	var c := face.get_center()
	var W := face.size.x; var H := face.size.y
	var back := -g.basis.z
	var up := Vector3.UP
	var P: Array = []
	var xs := [c.x - W * 0.32, c.x + W * 0.32]
	var inv := g.affine_inverse()
	# 1. a wall within reach behind the board
	var hits: Array = []
	for x in xs:
		var a: Vector3 = g * Vector3(x, c.y, z - 0.03)
		var h = _ray(space, a, a + back * 1.4)
		if h != null: hits.append([x, h])
	if hits.size() == 2:
		for hx in hits:
			var lp: Vector3 = inv * (hx[1] as Vector3)
			var depth := absf(lp.z - (z - 0.03))
			if depth < 0.04: continue
			var mid := Vector3(hx[0], c.y, (z - 0.03 + lp.z) / 2.0)
			P.append([Dress._boxm(Vector3(0.06, 0.06, depth)), Transform3D(Basis(), mid), "dark"])
			P.append([Dress._boxm(Vector3(0.16, 0.22, 0.02)), Transform3D(Basis(), Vector3(hx[0], c.y, lp.z + 0.01)), "dark"])
		made.wall += 1
		_finish(root, P, l)
		return
	# 2. hang it from whatever is overhead
	hits = []
	for x in xs:
		var a: Vector3 = g * Vector3(x, c.y + H / 2.0 + 0.06, z - 0.02)
		var h = _ray(space, a, a + up * 4.5)
		if h != null: hits.append([x, h])
	if hits.size() == 2:
		for hx in hits:
			var top: Vector3 = hx[1]
			var a: Vector3 = g * Vector3(hx[0], c.y + H / 2.0, z - 0.02)
			var len := top.distance_to(a)
			var lp_a := Vector3(hx[0], c.y + H / 2.0, z - 0.02)
			var lp_t: Vector3 = inv * top
			var mid := (lp_a + lp_t) / 2.0
			var dir := (lp_t - lp_a).normalized()
			var b := Basis(Quaternion(Vector3.UP, dir)) if dir.cross(Vector3.UP).length() > 0.001 else Basis()
			P.append([Dress._cylm(0.016, len, 6), Transform3D(b, mid), "dark"])
			P.append([Dress._cylm(0.05, 0.03, 8), Transform3D(Basis(), lp_t + Vector3(0, -0.015, 0)), "dark"])
			var eye := TorusMesh.new(); eye.inner_radius = 0.02; eye.outer_radius = 0.045; eye.rings = 8; eye.ring_segments = 6
			P.append([eye, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), lp_a + Vector3(0, 0.03, 0)), "bolt"])
		made.hang += 1
		_finish(root, P, l)
		return
	# 3. posts down to the floor
	hits = []
	for x in xs:
		var a: Vector3 = g * Vector3(x, c.y - H / 2.0 - 0.06, z - 0.03)
		var h = _ray(space, a, a - up * 6.0)
		if h != null: hits.append([x, h])
	if hits.size() == 2:
		for hx in hits:
			var lp_b := Vector3(hx[0], c.y + H * 0.3, z - 0.03)
			var lp_f: Vector3 = inv * (hx[1] as Vector3)
			var len := lp_b.distance_to(lp_f)
			if len < 0.1: continue
			var mid := (lp_b + lp_f) / 2.0
			var dir := (lp_b - lp_f).normalized()
			var b := Basis(Quaternion(Vector3.UP, dir)) if dir.cross(Vector3.UP).length() > 0.001 else Basis()
			P.append([Dress._cylm(0.045, len, 10), Transform3D(b, mid), "dark"])
			P.append([Dress._cylm(0.09, 0.06, 10), Transform3D(Basis(), lp_f + Vector3(0, 0.03, 0)), "dark"])
		made.post += 1
		_finish(root, P, l)
		return
	made.none += 1

func _finish(root: Node3D, P: Array, l: Label3D) -> void:
	# root is scaled to metres in the label's frame; our transforms are in the label's orthonormal frame (metres)
	# and the root may have been pushed back when the lettering was raised
	var off := root.position * l.global_basis.get_scale().x
	for p in P: p[1] = Transform3D(p[1].basis, p[1].origin - off)
	var holder := Node3D.new(); holder.name = "Mount"
	root.add_child(holder)
	Dress._merge(holder, P)
