extends RefCounted
## o736: one group of things that move for the eye only (o736.gd says what may go in a step).
const O736 := preload("res://scripts/level/o736/o736.gd")
const Late := preload("res://scripts/level/o736/late736.gd")
const MARGIN := 3.0       # m round the box
const LOW := -8.0         # the lowest ground a shadow is followed to

var o: Node
var step: Callable
var nodes: Callable
var grow := Vector3.ZERO   # m its things swing or circle from wherever they are when measured
var way: Callable          # optional: the world points a path runs through
var tag := ""
var asleep := false
var far := false           # FAR metres or more from Vesk: every other call, with both calls' time
var odd := false
var halves := true         # false: its owner already moves it less often from afar
var never := false
var saved := 0.0
var wakes := 0
var box := AABB()          # its meshes and their motion
var seen_box := AABB()     # with the shadow
var measured := 0
var edge := 0              # the picture edge it was last outside of (asked first)
var slept := 0
var looked := 0

func _init(owner_: Node, tag_: String, step_: Callable, nodes_: Callable, grow_: Vector3, way_ := Callable()) -> void:
	way = way_
	o = owner_; tag = tag_; step = step_; nodes = nodes_; grow = grow_
	if O736.ON: _join()

func run(dt: float) -> void:
	if asleep: saved += dt; return
	if far and halves:
		odd = not odd
		if odd: saved += dt; return
	if saved > 0.0: dt += saved; saved = 0.0
	step.call(dt)

func wake() -> void:
	asleep = false; wakes += 1
	var s := saved
	saved = 0.0
	if s <= 0.0 or not is_instance_valid(o) or not o.is_inside_tree(): return
	step.call(s)
	for n in nodes.call():       # no slide from the old place to the new one
		if is_instance_valid(n) and (n as Node3D).is_physics_interpolated_and_enabled(): (n as Node3D).reset_physics_interpolation()

func measure() -> void:
	measured += 1
	var first := true
	var casts := false
	box = AABB()
	for n in nodes.call():
		if not is_instance_valid(n) or not (n as Node).is_inside_tree(): continue
		(n as Node).set_meta(&"o736", weakref(self))
		var parts: Array = [n]
		parts.append_array((n as Node).find_children("*", "", true, false))
		for x: Node in parts:
			if x is CollisionObject3D or x is AudioStreamPlayer3D: never = true
			var v := x as VisualInstance3D
			if v == null: continue
			var b := v.global_transform * v.get_aabb()
			box = b if first else box.merge(b)
			first = false
			if v is GeometryInstance3D and (v as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: casts = true
	if first: never = true
	if never:
		if O736.LOG: print("[o736] %s never sleeps (a collider, a sound or nothing to measure)" % tag)
		return
	if way.is_valid():
		for p: Vector3 in way.call(): box = box.expand(p)
	box = AABB(box.position - grow, box.size + grow * 2.0).grow(MARGIN)
	seen_box = box
	var sun: DirectionalLight3D = Game.main.get("sun") if Game.main else null
	if casts and sun:
		var d := -sun.global_basis.z.normalized()
		var fall := maxf(box.end.y - LOW, 0.0)
		if d.y < -0.05: seen_box = box.merge(AABB(box.position + d * (fall / -d.y), box.size))
	if O736.LOG: print("[o736] %s measured: %s, with its shadow %s" % [tag, box, seen_box])

func _join() -> void:
	if not is_instance_valid(O736.late):
		var l := Late.new(); l.name = "O736"
		O736.late = l
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(l)
	O736.late.groups.append(self)
