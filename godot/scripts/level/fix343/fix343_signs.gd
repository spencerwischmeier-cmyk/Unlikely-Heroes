extends Node
## fix343 hint sign backstop (see fix343.gd item 1). PC / web only; one box test per sign per frame, rays only for signs within 2 m.
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const C293 := preload("res://scripts/level/cam293/cam293.gd")
const NEAR := 2.0
const REACH := 3.0
const HOLD := 0.5
const RAYS: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.2, 0.25), Vector2(0.8, 0.25), Vector2(0.2, 0.75), Vector2(0.8, 0.75)]
var held := {}      # instance id of the sign's first mesh (a stable key: the unit Dictionary changes, so it can't be one) -> seconds left
var _boxes := {}    # the same key -> the sign's box
var hides := 0

func _ready() -> void: process_priority = 138     # after cam187 (135), before cam293's lettering follow (140)

func _process(dt: float) -> void:
	if not is_inside_tree() or Game.level == null or not is_instance_valid(Game.level) or not Game.level.is_inside_tree() or Game.level.is_queued_for_deletion(): return     # (a level rebuild / reload: its signs are being freed)
	var cam := get_viewport().get_camera_3d()
	if cam == null or C293._signs.is_empty(): return
	var lens: Vector3 = cam.get_global_transform_interpolated().origin
	var lens2 := lens
	if cam.get_parent() is SpringArm3D:     # (the lens cam187 reads: the arm's end, which the rendered camera follows)
		var arm := cam.get_parent() as SpringArm3D
		lens2 = arm.global_transform * Vector3(0, 0, arm.spring_length)
	var vs := Vector2.ZERO
	var dirs: Array = []
	for u in C293._signs:
		if u.ms.is_empty() or not is_instance_valid(u.ms[0]) or not (u.ms[0] as Node).is_inside_tree(): continue
		var k: int = (u.ms[0] as Node).get_instance_id()     # (soak495: its id, never the node)
		var bx := _box(u)
		var close := bx.grow(NEAR).has_point(lens) or bx.grow(NEAR).has_point(lens2)
		if close:
			if dirs.is_empty():
				vs = get_viewport().get_visible_rect().size
				for sp in RAYS: dirs.append(cam.project_ray_normal(sp * vs))
			var seen := bx.has_point(lens) or bx.has_point(lens2)
			if not seen:
				for d in dirs:
					if bx.intersects_segment(lens, lens + (d as Vector3) * REACH) or bx.intersects_segment(lens2, lens2 + (d as Vector3) * REACH): seen = true; break
			if seen:
				if not held.has(k):
					for m in u.ms: if is_instance_valid(m): LH.hide(m)
					hides += 1
					if OS.get_cmdline_user_args().has("--fix343-log"): print("[fix343-sign] hides at lens ", lens.snapped(Vector3.ONE * 0.1))
				held[k] = HOLD
				continue
		if held.has(k):
			if bx.grow(1.2).has_point(lens) or bx.grow(1.2).has_point(lens2): held[k] = maxf(held[k], 0.1); continue
			held[k] -= dt
			if held[k] <= 0.0:
				for m in u.ms: if is_instance_valid(m): LH.show(m)
				held.erase(k)

func _box(u: Dictionary) -> AABB:
	var k: int = (u.ms[0] as Node).get_instance_id()
	if _boxes.has(k): return _boxes[k]     # (signs stand still: worked out once)
	var first := true; var box := AABB()
	for m in u.ms:
		if not is_instance_valid(m) or not (m as Node).is_inside_tree(): continue
		var g := m as MeshInstance3D
		var b: AABB = g.global_transform * g.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if not first: _boxes[k] = box     # (nothing in the tree yet: not cached)
	return box
