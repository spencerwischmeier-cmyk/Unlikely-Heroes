extends Node
## o736: puts groups to sleep and wakes them, once the camera has its place for the frame.
const O736 := preload("res://scripts/level/o736/o736.gd")
const O775 := preload("res://scripts/level/o775/o775.gd")
const NEAR := 12.0        # m from Vesk to the box
const FAR := 90.0         # m: from here a group that is in view moves every other call (terrace_life has done so from 75 m)
const SETTLE := 15.0      # s before a group is measured (the level's pieces come in and are dressed up to then)
const AGAIN := 40.0       # s: measured once more, for late pieces
const LOOK := 10          # frames between looks at a group that is awake

var groups: Array = []
var f := 0
var t := 0.0
var pl: Array = []

func _init() -> void:
	process_priority = 1800            # after the camera has its place for this frame (cam462 at 1700)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	f += 1
	if not get_tree().paused: t += dt
	var cam := get_viewport().get_camera_3d()
	if cam: pl = cam.get_frustum()
	var pp := Vector3.INF
	if Game.player and is_instance_valid(Game.player) and (Game.player as Node3D).is_inside_tree(): pp = (Game.player as Node3D).global_position
	var gone := false
	var measured := false
	for i in groups.size():
		var r: RefCounted = groups[i]
		if not is_instance_valid(r.o): gone = true; continue
		if r.never: continue
		r.looked += 1
		if r.asleep:
			r.slept += 1
			if not O736.ON or cam == null or pp == Vector3.INF or seen(r, pp): r.wake()
			elif O736.CHECK: _check(r)
		elif O736.ON and cam and pp != Vector3.INF and (f + i) % LOOK == 0:
			if r.measured < (1 if t < AGAIN else 2):
				if t < SETTLE or measured or not r.o.is_inside_tree(): continue
				measured = true; r.measure()
				if r.never: continue
			if not seen(r, pp): r.asleep = true
			r.far = pp.distance_squared_to(pp.clamp(r.box.position, r.box.end)) > FAR * FAR
	if O775.CHECK: O775.look(cam)
	if gone: groups = groups.filter(func(r): return is_instance_valid(r.o))

func seen(r: RefCounted, pp: Vector3) -> bool:
	var b: AABB = r.box
	if pp.distance_squared_to(pp.clamp(b.position, b.end)) < NEAR * NEAR: return true
	b = r.seen_box
	var p: Plane = pl[r.edge]           # (their normals point out of the picture)
	if p.is_point_over(b.get_support(-p.normal)): return false
	for i in pl.size():
		p = pl[i]
		if p.is_point_over(b.get_support(-p.normal)): r.edge = i; return false
	return true

func _check(r: RefCounted) -> void:
	O736.checks += 1
	r.step.call(r.saved); r.saved = 0.0        # (where its things really are now)
	for n in r.nodes.call():
		if not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree(): continue
		var parts: Array = [n]
		parts.append_array((n as Node).find_children("*", "VisualInstance3D", true, false))
		for x in parts:
			var v := x as VisualInstance3D
			if v == null or not v.is_visible_in_tree(): continue
			var b := v.global_transform * v.get_aabb()
			if not r.box.encloses(b) or not pl.any(func(p): return p.is_point_over(b.get_support(-p.normal))):
				O736.misses += 1
				if O736.misses <= 20: print("[o736-check] MISS %s: %s %s, its box %s" % [r.tag, v.name, b, r.box])
				return

func _exit_tree() -> void:
	if not O736.LOG: return
	for r in groups: print("[o736] %s asleep %d%% of the time, woke %d times" % [r.tag, roundi(100.0 * r.slept / maxf(r.looked, 1)), r.wakes])
	if O736.CHECK: print("[o736-check] %d looks at sleeping groups, %d misses" % [O736.checks, O736.misses])
