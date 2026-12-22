extends Node
## perf500: the engine smooths every moving Node3D between two physics ticks (120 a second). That is right for what moves in
## physics steps, but most of the level's dressing (birds, trolleys, swinging signs, citizens) is placed anew every drawn
## frame: the smoothing cost a walk through all their parts and showed them up to a tick late (jitter263 found the same
## for the camera and Dodger). So: START s after the level is up, in small slices, this
##   1. notes every Node3D's place and looks again some frames later: who moves at all;
##   2. watches those for WATCH frames, once after the physics steps and once after every script: who moves them;
##   3. turns the smoothing off for the ones only ever moved in drawn frames, unless something above them moves in physics.
## Then it frees itself. Citizens get it when they are made (person()). Bodies, cameras, and nodes that already have their
## own setting are left alone. PC only, like jitter263. `--no-perf500`; `--perf500-log` prints what it found.
const J263 := preload("res://scripts/level/jitter263/jitter263.gd")
static var ON: bool = J263.ON and not OS.get_cmdline_user_args().has("--no-perf500")
const START := 12.0
const SLICE_US := 700
const WATCH := 40

class Late extends Node:
	signal done
	func _process(_dt: float) -> void: done.emit()

var L: Node
var t := 0.0
var phase := 0
var stack: Array = []
var nodes: Array = []        # every Node3D of the level
var was: Array = []          # its transform when listed
var i := 0
var movers: Array = []       # [node, last transform, moved in physics, moved in drawn frames]
var frames := 0
var late: Late

static func person(n: Node3D) -> void:
	if ON: n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _process(dt: float) -> void:
	if get_tree().paused or Game.input_locked: return
	t += dt
	if t < START: return
	var t0 := Time.get_ticks_usec()
	match phase:
		0:
			stack = [L]; phase = 1
		1:
			while not stack.is_empty() and Time.get_ticks_usec() - t0 < SLICE_US:
				var n = stack.pop_back()
				if not is_instance_valid(n): continue
				if n is Skeleton3D or n is Camera3D: continue
				stack.append_array(n.get_children())
				if n is Node3D and not n is CollisionObject3D and not n is CollisionShape3D and n.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_INHERIT and n != L:
					nodes.append(n); was.append(n.transform)
			if stack.is_empty(): phase = 2; i = 0
		2:
			while i < nodes.size() and Time.get_ticks_usec() - t0 < SLICE_US:
				var n = nodes[i]
				if is_instance_valid(n) and n.transform != was[i]: movers.append([n, n.transform, false, false])
				i += 1
			if i >= nodes.size():
				nodes.clear(); was.clear(); phase = 3
				late = Late.new(); late.process_priority = 300000; add_child(late)
				late.done.connect(_seen.bind(3))
				get_tree().process_frame.connect(_seen.bind(2))
		4:
			_settle(); queue_free()

## k 2: right after the physics steps, 3: after every script of the drawn frame
func _seen(k: int) -> void:
	if phase != 3: return
	if k == 3: frames += 1
	for m in movers:
		var n = m[0]
		if not is_instance_valid(n): continue
		var x: Transform3D = n.transform
		if x != m[1]:
			m[1] = x
			if frames > 1: m[k] = true
	if frames > WATCH:
		phase = 4
		get_tree().process_frame.disconnect(_seen.bind(2))

func _settle() -> void:
	var phys := {}
	for m in movers: if m[2] and is_instance_valid(m[0]): phys[m[0].get_instance_id()] = true
	var off := 0; var kept := 0
	for m in movers:
		var n = m[0]
		if not is_instance_valid(n) or m[2] or not m[3]: continue
		var up: Node = n.get_parent()
		while up != null and up != L and not (phys.has(up.get_instance_id()) or up is CollisionObject3D): up = up.get_parent()
		if up != L: kept += 1; continue
		n.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF; off += 1
	# something moved in physics under one of those keeps its own smoothing
	for m in movers:
		if m[2] and is_instance_valid(m[0]) and not m[0].is_physics_interpolated(): m[0].physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_ON
	if OS.get_cmdline_user_args().has("--perf500-log"):
		print("[perf500] %d movers: %d moved only in drawn frames (smoothing off), %d of those under a physics mover (kept), %d moved in physics" % [movers.size(), off, kept, phys.size()])
